#!/usr/bin/env python3
"""Generate KAT JSON files for the templates in circuits/compression.circom
and circuits/binary_merkle_root.circom.

Reimplements the Poseidon2 permutation, the sponge, the UHF and the binary
Merkle root in pure Python, parsing the round constants directly out of
circuits/poseidon2_constants_bn254.circom and
circuits/poseidon2_constants_bls12_381.circom. Before writing anything, the
permutation is self-checked against the kat0 vectors hardcoded in
tests/poseidon2_t*.test.js and tests/poseidon2_bls12_381.test.js. Output goes
to tests/kats/*.json; the BLS12-381 compression vectors go to
compression_bls12_381_t*.json, the BLS12-381 Merkle vectors to
binary_merkle_root_bls12_381.json, and the absorption-boundary vectors for both
fields to compression_boundaries_*.json.

Usage: python3 scripts/generate_kats.py
"""

import json
import random
import re
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
CONSTANTS_DIR = ROOT / "circuits"
KAT_DIR = ROOT / "tests" / "kats"

# BN254 scalar field
P = 21888242871839275222246405745257275088548364400416034343698204186575808495617
# BLS12-381 scalar field
P_BLS = 52435875175126190479447740508185965837690552500527637822603658699938581184513

STATE_SIZES = [2, 3, 4, 8, 12, 16]
KATS_PER_FILE = 2
SEED = 0x7ACE0
SEED_BLS = 0xB1512381
SEED_BOUNDARIES = 0xB0DA7E
# Domain separator used by the historical poseidon2_sponge_t* KATs.
DS = 1
UHF_N = 4
MERKLE_MAX_DEPTH = 10
MERKLE_DEPTHS = [0, 1, 5, 10]


# --- constant extraction from poseidon2_constants_*.circom ---------------------

def extract_function_body(source, name):
    start = source.index(f"function {name}(t)")
    start = source.index("{", start)
    depth = 0
    for i in range(start, len(source)):
        if source[i] == "{":
            depth += 1
        elif source[i] == "}":
            depth -= 1
            if depth == 0:
                return source[start : i + 1]
    raise ValueError(f"unbalanced braces in {name}")


def extract_branches(body):
    """Map t -> flat list of constants, pairing each return block with the
    nearest preceding `t == N` (works for both if-conditions and the
    assert(t==16) in the else branch)."""
    branches = {}
    current_t = None
    for m in re.finditer(r"t\s*==\s*(\d+)|return\s*\[", body):
        if m.group(1) is not None:
            current_t = int(m.group(1))
            continue
        depth = 0
        for i in range(m.end() - 1, len(body)):
            if body[i] == "[":
                depth += 1
            elif body[i] == "]":
                depth -= 1
                if depth == 0:
                    block = body[m.end() : i]
                    branches[current_t] = [
                        int(h, 16) for h in re.findall(r"0x[0-9a-fA-F]+", block)
                    ]
                    break
    return branches


def load_constants(p, file, suffix):
    """Constants of the Poseidon2 instance over the prime p, from the
    load*<suffix>(t) functions in circuits/<file>."""
    source = (CONSTANTS_DIR / file).read_text()
    consts = {}
    diag = extract_branches(extract_function_body(source, f"loadDiag{suffix}"))
    full1 = extract_branches(extract_function_body(source, f"loadRcFull1{suffix}"))
    partial = extract_branches(extract_function_body(source, f"loadRcPartial{suffix}"))
    full2 = extract_branches(extract_function_body(source, f"loadRcFull2{suffix}"))
    for t in STATE_SIZES:
        consts[t] = {
            "p": p,
            "diag": diag.get(t),  # None for t=2,3 (no diagonal needed)
            "rc_full1": [full1[t][i * t : (i + 1) * t] for i in range(4)],
            "rc_partial": partial[t],
            "rc_full2": [full2[t][i * t : (i + 1) * t] for i in range(4)],
        }
        assert len(full1[t]) == 4 * t and len(full2[t]) == 4 * t
        assert len(consts[t]["rc_partial"]) == (56 if t <= 4 else 57)
    return consts


# --- Poseidon2 permutation (mirrors circuits/poseidon2.circom) ----------------

def matmul_m4(s, P):
    a, b, c, d = s
    t0 = a + b
    t1 = c + d
    t2 = 2 * b + t1
    t3 = 2 * d + t0
    t4 = 4 * t1 + t3
    t5 = 4 * t0 + t2
    return [(t3 + t5) % P, t5 % P, (t2 + t4) % P, t4 % P]


def external_matmul(state, P):
    t = len(state)
    if t in (2, 3):
        s = sum(state) % P
        return [(x + s) % P for x in state]
    if t == 4:
        return matmul_m4(state, P)
    blocks = [matmul_m4(state[i * 4 : (i + 1) * 4], P) for i in range(t // 4)]
    acc = [sum(b[j] for b in blocks) % P for j in range(4)]
    return [(blocks[i][j] + acc[j]) % P for i in range(t // 4) for j in range(4)]


def internal_matmul(state, diag, P):
    t = len(state)
    s = sum(state) % P
    if t == 2:
        return [(state[0] + s) % P, (2 * state[1] + s) % P]
    if t == 3:
        return [(state[0] + s) % P, (state[1] + s) % P, (2 * state[2] + s) % P]
    return [(x * d + s) % P for x, d in zip(state, diag)]


def sbox(x, P):
    return pow(x, 5, P)


def poseidon2(state, consts):
    P = consts["p"]
    state = external_matmul(state, P)
    for rc in consts["rc_full1"]:
        state = external_matmul([sbox((x + c) % P, P) for x, c in zip(state, rc)], P)
    for rc in consts["rc_partial"]:
        state = internal_matmul(
            [sbox((state[0] + rc) % P, P)] + state[1:], consts["diag"], P
        )
    for rc in consts["rc_full2"]:
        state = external_matmul([sbox((x + c) % P, P) for x, c in zip(state, rc)], P)
    return state


# --- sponge and UHF (mirror circuits/compression.circom) ----------------------

def compression_ds(n):
    """SAFE-style domain separator computed at compile time by the Compression
    template: IO pattern ABSORB(n) || SQUEEZE(1) as big-endian 32-bit words
    (MSB set for absorb), followed by the domain string "2025/1500+Pos2",
    packed directly into a field element instead of SAFE's hash-and-truncate."""
    io = (0x80000000 | n).to_bytes(4, "big") + (1).to_bytes(4, "big")
    return int.from_bytes(io + b"2025/1500+Pos2", "big")


def poseidon2_sponge(inputs, t, ds, consts):
    P = consts["p"]
    state = [0] * (t - 1) + [ds % P]
    n = len(inputs)
    permutations = (n + t - 2) // (t - 1)
    absorbed = 0
    for _ in range(permutations):
        remaining = min(n - absorbed, t - 1)
        for i in range(remaining):
            state[i] = (state[i] + inputs[absorbed + i]) % P
        absorbed += remaining
        state = poseidon2(state, consts)
    return state[0]


# --- binary Merkle root (mirrors circuits/binary_merkle_root.circom) -----------

def merkle_node(left, right, consts):
    """Poseidon2 t=2 in compression mode: perm([left, right])[0] + left."""
    return (poseidon2([left, right], consts)[0] + left) % consts["p"]


def merkle_root(leaf, index_bits, hash_path, depth, consts):
    node = leaf
    for i in range(depth):
        if index_bits[i]:
            node = merkle_node(hash_path[i], node, consts)
        else:
            node = merkle_node(node, hash_path[i], consts)
    return node


def uhf(alpha, beta, x, P=P):
    seed = (alpha + beta) % P
    acc = 0
    for xi in reversed(x[1:]):
        acc = seed * (acc + xi) % P
    return (acc + x[0]) % P


# --- self-check against the kat0 vectors in tests/poseidon2_t*.test.js --------

PERMUTATION_KAT0_OUT0 = {
    2: 0x1D01E56F49579CEC72319E145F06F6177F6C5253206E78C2689781452A31878B,
    3: 0x0BB61D24DACA55EEBCB1929A82650F328134334DA98EA4F847F760054F4A3033,
    4: 0x01BD538C2EE014ED5141B29E9AE240BF8DB3FE5B9A38629A9647CF8D76C01737,
    8: 0x1D1A50BCDE871247856DF135D56A4CA61AF575F1140ED9B1503C77528CF345DF,
    12: 0x3014E0EC17029F7E4F5CFE8C7C54FC3DF6A5F7539F6AA304B2F3C747A9105618,
    16: 0x0FC2E6B758F493969E1D860F9A44EE3BDFFDF796F382AA4FFB16FA4E9BCC333F,
}
PERMUTATION_KAT0_OUT_LAST = {
    2: 0x0D189EC589C41B8CFFA88CFC523618A055ABE8192C70F75AA72FC514560F6C61,
    3: 0x1ED25194542B12EEF8617361C3BA7C52E660B145994427CC86296242CF766EC8,
    4: 0x2E11C5CFF2A22C64D01304B778D78F6998EFF1AB73163A35603F54794C30847A,
    8: 0x0B19BFA00C8F1D505074130E7F8B49A8624B1905E280CECA5BA11099B081B265,
    12: 0x0905469A776B7D5A3F18841EDB90FA0D8C6DE479C2789C042DAFEFB367AD1A2B,
    16: 0x0E2CEB1F8FDE5F80BE1F41BD239FABDC2F6133A6A98920A55C42891C3A925152,
}


# The same for BLS12-381, from tests/poseidon2_bls12_381.test.js.
BLS_PERMUTATION_KAT0_OUT0 = {
    2: 0x73C46DD530E248A87B61D19E67FA1B4ED30FC3D09F16531FE189FB945A15CE4E,
    3: 0x1B152349B1950B6A8CA75EE4407B6E26CA5CCA5650534E56EF3FD45761FBF5F0,
    4: 0x28FF6C4EDF9768C08AE26290487E93449CC8BC155FC2FAD92A344ADCEB3ADA6D,
    8: 0x638A70E5A395C4473B2545D6CBB088D46587DDC9E1B2CFF26D283D7C5557FD44,
    12: 0x41BA1052B61408439C36739482B794B21AFE4CD9B8602D5B199300F5A47A75A7,
    16: 0x463F84707D0CF95635B0D4052E1FCCD7EE18F9F4486B45D4DC16B4F58B5A55C8,
}
BLS_PERMUTATION_KAT0_OUT_LAST = {
    2: 0x1F0E305EE21C9366D5793B80251405032A3FEE32B9DD0B5F4578262891B043B4,
    3: 0x1FC8ED171E67902CA49863159FE5BA6325318843D13976143B8125F08B50DC6B,
    4: 0x07CFB49540EE456CCE38B8A7D1A930A57FFC6660737F6589EF184C5E15334E36,
    8: 0x31C246341BA23ED834987FA8494C7118A83CA625186525227758D7EE89421A48,
    12: 0x5F7E7D1DFA5F7A8479A1B3695A5E8E58445890392BA0241959B2A432F306161F,
    16: 0x0FC01EB625E9BD3054B607501E88C91287B7843456B4F47032B7F4B928601D96,
}


def self_check(consts, out0, out_last, name):
    for t in STATE_SIZES:
        out = poseidon2(list(range(t)), consts[t])
        if out[0] != out0[t] or out[-1] != out_last[t]:
            sys.exit(f"self-check FAILED for Poseidon2 {name} t={t}")
    print(f"self-check passed for Poseidon2 {name} t={STATE_SIZES}")


# --- KAT generation ------------------------------------------------------------

def hexstr(x):
    return f"0x{x:064x}"


def main():
    consts = load_constants(P, "poseidon2_constants_bn254.circom", "Bn254")
    self_check(consts, PERMUTATION_KAT0_OUT0, PERMUTATION_KAT0_OUT_LAST, "BN254")
    consts_bls = load_constants(P_BLS, "poseidon2_constants_bls12_381.circom", "Bls12381")
    self_check(consts_bls, BLS_PERMUTATION_KAT0_OUT0, BLS_PERMUTATION_KAT0_OUT_LAST, "BLS12-381")

    # The retained corpora were committed from two historical generator
    # layouts. Keep both streams so regenerating KATs remains byte-stable.
    legacy_rng = random.Random(SEED)
    current_rng = random.Random(SEED)

    def fe(rng):
        return rng.randrange(P)

    KAT_DIR.mkdir(exist_ok=True)

    files = {}
    for t in STATE_SIZES:
        n = t  # 2 permutations, final block partially filled
        sponge_kats, comp_kats = [], []
        for _ in range(KATS_PER_FILE):
            inputs = [fe(legacy_rng) for _ in range(n)]
            sponge_kats.append(
                {
                    "in": [hexstr(x) for x in inputs],
                    "out": hexstr(poseidon2_sponge(inputs, t, DS, consts[t])),
                }
            )

            # Advance past the removed runtime-DS sponge, compression, and
            # runtime-DS compression vectors from the original generator.
            for _ in range(3 * n + 4):
                fe(legacy_rng)

            # Compression vectors were regenerated after runtime-DS
            # compression was removed, so they use the later stream layout.
            for _ in range(2 * n + 1):
                fe(current_rng)

            q = [fe(current_rng) for _ in range(n)]
            alpha = fe(current_rng)
            beta = poseidon2_sponge(q, t, compression_ds(n), consts[t])
            comp_kats.append(
                {
                    "q": [hexstr(x) for x in q],
                    "alpha": hexstr(alpha),
                    "beta": hexstr(beta),
                    "gamma": hexstr(uhf(alpha, beta, q)),
                }
            )

        files[f"poseidon2_sponge_t{t}.json"] = sponge_kats
        files[f"compression_t{t}.json"] = comp_kats

    uhf_kats = []
    for _ in range(KATS_PER_FILE):
        x = [fe(legacy_rng) for _ in range(UHF_N)]
        alpha, beta = fe(legacy_rng), fe(legacy_rng)
        uhf_kats.append(
            {
                "alpha": hexstr(alpha),
                "beta": hexstr(beta),
                "x": [hexstr(v) for v in x],
                "gamma": hexstr(uhf(alpha, beta, x)),
            }
        )
    files["uhf.json"] = uhf_kats

    # The Merkle vectors use the later stream after its UHF draws.
    for _ in range(KATS_PER_FILE * (UHF_N + 2)):
        fe(current_rng)

    def merkle_kat(depth):
        leaf = fe(current_rng)
        index_bits = [current_rng.randrange(2) for _ in range(depth)] + [0] * (
            MERKLE_MAX_DEPTH - depth
        )
        hash_path = [fe(current_rng) for _ in range(MERKLE_MAX_DEPTH)]
        return {
            "leaf": hexstr(leaf),
            "depth": depth,
            "index_bits": index_bits,
            "hash_path": [hexstr(x) for x in hash_path],
            "out": hexstr(merkle_root(leaf, index_bits, hash_path, depth, consts[2])),
        }

    merkle_kats = []
    for depth in MERKLE_DEPTHS:
        for _ in range(KATS_PER_FILE):
            merkle_kats.append(merkle_kat(depth))
    files["binary_merkle_root.json"] = merkle_kats

    # BLS12-381 compression vectors, from their own stream.
    bls_rng = random.Random(SEED_BLS)
    for t in STATE_SIZES:
        n = t  # 2 permutations, final block partially filled
        comp_kats = []
        for _ in range(KATS_PER_FILE):
            q = [bls_rng.randrange(P_BLS) for _ in range(n)]
            alpha = bls_rng.randrange(P_BLS)
            beta = poseidon2_sponge(q, t, compression_ds(n), consts_bls[t])
            comp_kats.append(
                {
                    "q": [hexstr(x) for x in q],
                    "alpha": hexstr(alpha),
                    "beta": hexstr(beta),
                    "gamma": hexstr(uhf(alpha, beta, q, P_BLS)),
                }
            )
        files[f"compression_bls12_381_t{t}.json"] = comp_kats

    # BLS12-381 Merkle vectors continue the BLS12-381 stream after its
    # compression draws, so the compression vectors stay unchanged.
    def merkle_kat_bls(depth):
        leaf = bls_rng.randrange(P_BLS)
        index_bits = [bls_rng.randrange(2) for _ in range(depth)] + [0] * (
            MERKLE_MAX_DEPTH - depth
        )
        hash_path = [bls_rng.randrange(P_BLS) for _ in range(MERKLE_MAX_DEPTH)]
        return {
            "leaf": hexstr(leaf),
            "depth": depth,
            "index_bits": index_bits,
            "hash_path": [hexstr(x) for x in hash_path],
            "out": hexstr(merkle_root(leaf, index_bits, hash_path, depth, consts_bls[2])),
        }

    files["binary_merkle_root_bls12_381.json"] = [
        merkle_kat_bls(depth) for depth in MERKLE_DEPTHS for _ in range(KATS_PER_FILE)
    ]

    # Absorption boundaries: input lengths 1, T - 1, 2(T - 1) and 2(T - 1) + 1
    # (prefixes of one input), the sponge with a random runtime domain
    # separator, and Compression.
    boundary_rng = random.Random(SEED_BOUNDARIES)
    for name, p, cs in [("bn254", P, consts), ("bls12_381", P_BLS, consts_bls)]:
        kats = []
        for t in STATE_SIZES:
            lengths = [1, t - 1, 2 * (t - 1), 2 * (t - 1) + 1]
            inputs = [boundary_rng.randrange(p) for _ in range(2 * t - 1)]
            ds = [boundary_rng.randrange(p) for _ in lengths]
            alpha = boundary_rng.randrange(p)
            betas = [poseidon2_sponge(inputs[:n], t, compression_ds(n), cs[t]) for n in lengths]
            kats.append(
                {
                    "t": t,
                    "lengths": lengths,
                    "in": [hexstr(x) for x in inputs],
                    "ds": [hexstr(x) for x in ds],
                    "alpha": hexstr(alpha),
                    "sponge": [
                        hexstr(poseidon2_sponge(inputs[:n], t, d, cs[t]))
                        for n, d in zip(lengths, ds)
                    ],
                    "beta": [hexstr(b) for b in betas],
                    "gamma": [
                        hexstr(uhf(alpha, b, inputs[:n], p)) for n, b in zip(lengths, betas)
                    ],
                }
            )
        files[f"compression_boundaries_{name}.json"] = kats

    for name, kats in files.items():
        (KAT_DIR / name).write_text(json.dumps(kats, indent=2) + "\n")
    print(f"wrote {len(files)} KAT files to {KAT_DIR.relative_to(ROOT)}/")


if __name__ == "__main__":
    main()
