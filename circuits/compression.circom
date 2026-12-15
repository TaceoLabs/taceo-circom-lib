pragma circom 2.2.2;

include "precomputations.circom";
include "reveal.circom";

// Public input compression via "hybrid compression" (https://eprint.iacr.org/2025/1500,
// "Data Matching in Unequal Worlds and Applications to Smart Contracts").
//
// Instead of exposing a long statement `q` as public inputs to the verifier, `q` is moved
// into the witness and only three field elements remain public: `alpha`, `beta`, `gamma`.
// The statement is hashed with two different hash functions, each on the side where it is
// cheap: the smart contract computes `alpha` (e.g. Keccak256 of `q`, truncated to the
// scalar field - cheap in gas), while this circuit computes `beta` (a Poseidon2 sponge
// over `q` - cheap in constraints). Both sides then evaluate the universal hash
// `gamma = UHF(alpha + beta, q)`, and the verifier checks the proof against
// (alpha, beta, gamma). Soundness reduces to the "joint UHF hardness" of the two hash
// functions (Definition 4 of the paper): finding q != q' with matching UHF outputs under
// the seed `alpha + beta` is infeasible, so matching `gamma` values bind the on-chain
// statement to the in-circuit one.

/// In-circuit side of hybrid compression: derives `beta` and `gamma` for a
/// statement `q`, so the verifier only needs (alpha, beta, gamma) as public inputs.
/// `alpha` must be the on-chain hash of `q` (e.g. Keccak256 truncated to the scalar
/// field) and is expected to be a public input of the enclosing circuit. `beta` is the
/// Poseidon2 sponge hash of `q` and `gamma = UHF(alpha + beta, q)`; the contract
/// recomputes `gamma` from `q`, its own `alpha`, and the prover-supplied `beta`. See
/// https://eprint.iacr.org/2025/1500, Construction 2.
///
/// The sponge is domain-separated per the SAFE framework
/// (https://eprint.iacr.org/2023/522): its capacity element is initialized
/// with a tag derived from the sponge's IO pattern and a protocol-specific
/// domain string, computed at compile time from N (see the derivation in the
/// template body). Distinct instantiations - different input length or
/// protocol - therefore produce unrelated hashes even on identical inputs
/// (different state sizes T do so already via the permutation).
/// * N length of the statement `q`
/// * T Poseidon2 state size used by the sponge (2, 3, 4, 8, 12, or 16)
template Compression(N, T) {
    signal input q[N];
    signal input alpha;
    signal output beta;
    signal output gamma;

    component compression = CompressionInternal(N, T, 0, 0);
    compression.q <== q;
    compression.alpha <== alpha;
    beta <== compression.beta;
    gamma <== compression.gamma;
}

/// Precomputation-enabled variant of `Compression`. Its interface and outputs are
/// identical to `Compression`, but each Poseidon2 permutation is marked as a
/// TACEO precomputation for MPC proving.
template CompressionWithPrecomputation(N, T) {
    signal input q[N];
    signal input alpha;
    signal output beta;
    signal output gamma;

    component compression = CompressionInternal(N, T, 1, 0);
    compression.q <== q;
    compression.alpha <== alpha;
    beta <== compression.beta;
    gamma <== compression.gamma;
}

/// `Compression` over BLS12-381 (--prime bls12381).
template CompressionBls12381(N, T) {
    signal input q[N];
    signal input alpha;
    signal output beta;
    signal output gamma;

    component compression = CompressionInternal(N, T, 0, 1);
    compression.q <== q;
    compression.alpha <== alpha;
    beta <== compression.beta;
    gamma <== compression.gamma;
}

/// Precomputation-enabled variant of `CompressionBls12381`.
template CompressionBls12381WithPrecomputation(N, T) {
    signal input q[N];
    signal input alpha;
    signal output beta;
    signal output gamma;

    component compression = CompressionInternal(N, T, 1, 1);
    compression.q <== q;
    compression.alpha <== alpha;
    beta <== compression.beta;
    gamma <== compression.gamma;
}

/// * BLS12_381 1 for Poseidon2Bls12381, 0 for Poseidon2 (BN254)
template CompressionInternal(N, T, PRECOMPUTATION, BLS12_381) {
    signal input q[N];
    signal input alpha;
    signal output beta;
    signal output gamma;

    assert(N > 0 && N < 2147483648); // N must fit the 31-bit IO length field
    assert(T >= 2 && T <= 16);
    assert(PRECOMPUTATION <= 1);
    assert(BLS12_381 <= 1);

    // Domain separator for the sponge, derived following the SAFE framework
    // (https://eprint.iacr.org/2023/522): the sponge's IO pattern - one
    // ABSORB(N) call and one SQUEEZE(1) call, each encoded as a big-endian
    // 32-bit word with the MSB set for absorb - followed by the domain string
    // "2025/1500+Pos2" (the TwoHash paper's eprint id and the hash function):
    //
    //     DS = 0x80000000+N || 0x00000001 || "2025/1500+Pos2"
    //
    // interpreted as a big-endian integer. SAFE hashes this string with
    // SHA3-256 and truncates the digest to 128 bits before placing it in the
    // capacity; we skip the hash and pack the bytes directly instead, which is
    // fine here: at 22 bytes (176 bits) the string fits into a single field
    // element, so the packing is injective and the capacity IV commits to N
    // and the protocol just as SAFE's truncated tag would. The state
    // size T is not encoded, since different T already give different
    // permutations and thus unrelated hashes.
    var suffix = 0x323032352F313530302B506F7332; // "2025/1500+Pos2"
    var DS = ((2147483648 + N) * 4294967296 + 1) * (256 ** 14) + suffix;

    beta <== Poseidon2SpongeInternal(N, T, PRECOMPUTATION, BLS12_381)(q, DS);
    // `beta` is public, so revealing it leaks nothing. A public seed makes each UHF Horner step a
    // local multiplication, saving N - 1 MPC rounds. Outside MPC the reveal is a no-op (R1CS unchanged).
    signal betaRevealed[1] <== TACEO_REVEAL(1)([beta]);
    gamma <== UHF(N)(alpha, betaRevealed[0], q);
}

/// Universal hash function UHF(seed, x) = sum_i seed^i * x[i], evaluated via
/// Horner's method with `seed = alpha + beta` (Definition 3 of
/// https://eprint.iacr.org/2025/1500). For a seed the adversary cannot predict before
/// fixing the inputs, two distinct inputs collide with probability O(N / |F|).
template UHF(N) {
    signal input alpha;
    signal input beta;
    signal input x[N];
    signal output gamma;

    assert(N >= 1);

    signal seed <== alpha + beta;
    signal muls[N];
    muls[N - 1] <== 0;
    for (var i = N - 1; i > 0; i--) {
        muls[i - 1] <== seed * (muls[i] + x[i]);
    }
    gamma <== muls[0] + x[0];
}

/// Poseidon2 in sponge mode: rate T-1, one capacity element initialized with the
/// domain separator `ds` (a runtime signal), zero-initialized state. Absorbs `in` in chunks of T-1 (the last
/// chunk may be partial, without padding), permuting after each chunk; the output is the
/// first state element. Note: like the paper's nested hashing, this is only safe when the
/// input length N is fixed by the protocol.
template Poseidon2Sponge(N, T) {
    signal input in[N];
    signal input ds;
    signal output out;

    out <== Poseidon2SpongeInternal(N, T, 0, 0)(in, ds);
}

/// Precomputation-enabled variant of `Poseidon2Sponge`. Its interface and output
/// are identical to `Poseidon2Sponge`, but each permutation is marked as a TACEO
/// precomputation for MPC proving.
template Poseidon2SpongeWithPrecomputation(N, T) {
    signal input in[N];
    signal input ds;
    signal output out;

    out <== Poseidon2SpongeInternal(N, T, 1, 0)(in, ds);
}

/// `Poseidon2Sponge` over BLS12-381 (--prime bls12381).
template Poseidon2SpongeBls12381(N, T) {
    signal input in[N];
    signal input ds;
    signal output out;

    out <== Poseidon2SpongeInternal(N, T, 0, 1)(in, ds);
}

/// Precomputation-enabled variant of `Poseidon2SpongeBls12381`.
template Poseidon2SpongeBls12381WithPrecomputation(N, T) {
    signal input in[N];
    signal input ds;
    signal output out;

    out <== Poseidon2SpongeInternal(N, T, 1, 1)(in, ds);
}

/// * BLS12_381 1 for Poseidon2Bls12381, 0 for Poseidon2 (BN254)
template Poseidon2SpongeInternal(N, T, PRECOMPUTATION, BLS12_381) {
    signal input in[N];
    signal input ds;
    signal output out;

    assert(T >= 2);
    assert(N >= 1);
    assert(PRECOMPUTATION <= 1);
    assert(BLS12_381 <= 1);

    var permutations = (N + T - 2) \ (T-1);
    var states[permutations + 1][T];

    for (var i = 0; i < T - 1; i++) {
        states[0][i] = 0;
    }
    states[0][T - 1] = ds;

    var absorbed = 0;
    for (var p = 0; p < permutations; p++) {
        var remaining = N - absorbed;
        if (remaining > T - 1) {
            remaining = T - 1;
        }
        for (var i = 0; i < remaining; i++) {
            states[p][i] = states[p][i] + in[absorbed + i];
        }
        absorbed += remaining;
        if (BLS12_381 == 1) {
            if (PRECOMPUTATION == 1) {
                states[p + 1] = TACEO_PRECOMPUTATION_Poseidon2Bls12381(T)(states[p]);
            } else {
                states[p + 1] = Poseidon2Bls12381(T)(states[p]);
            }
        } else if (PRECOMPUTATION == 1) {
            states[p + 1] = TACEO_PRECOMPUTATION_Poseidon2(T)(states[p]);
        } else {
            states[p + 1] = Poseidon2(T)(states[p]);
        }
    }
    out <== states[permutations][0];
}
