const { wasm } = require("circom_tester");
const { assert } = require("chai");
const path = require("path");

const MAX_DEPTH = 10;
const INCLUDE = [
  path.join(__dirname, "../circuits"),
  path.join(__dirname, "../node_modules"),
];

const FIELDS = [
  {
    name: "BinaryMerkleRoot",
    circuit: "binary_merkle_root_test.circom",
    kats: "binary_merkle_root.json",
    prime: "bn128",
  },
  {
    name: "BinaryMerkleRootBls12381",
    circuit: "binary_merkle_root_bls12_381_test.circom",
    kats: "binary_merkle_root_bls12_381.json",
    prime: "bls12381",
  },
];

for (const field of FIELDS) {
  describe(`${field.name} kats`, function () {
    this.timeout(60000);

    const kats = require(`./kats/${field.kats}`);

    let circuit;
    before(async () => {
      circuit = await wasm(path.join(__dirname, "circuits", field.circuit), {
        include: INCLUDE,
        prime: field.prime,
      });
      await circuit.loadConstraints();
    });

    kats.forEach((kat, i) => {
      it(`kat${i} (depth=${kat.depth})`, async () => {
        const witness = await circuit.calculateWitness(
          {
            leaf: BigInt(kat.leaf),
            indexBits: kat.index_bits.map(BigInt),
            hashPath: kat.hash_path.map(BigInt),
            depth: BigInt(kat.depth),
          },
          true,
        );
        await circuit.assertOut(witness, { out: BigInt(kat.out) });
        await circuit.checkConstraints(witness);
      });
    });

    it("rejects a non-zero index bit beyond depth", async () => {
      const kat = kats.find((k) => k.depth < MAX_DEPTH);
      const indexBits = kat.index_bits.map(BigInt);
      indexBits[MAX_DEPTH - 1] = 1n;

      let failed = false;
      try {
        await circuit.calculateWitness(
          {
            leaf: BigInt(kat.leaf),
            indexBits,
            hashPath: kat.hash_path.map(BigInt),
            depth: BigInt(kat.depth),
          },
          true,
        );
      } catch (e) {
        failed = true;
      }
      assert(failed, "witness calculation should fail");
    });
  });
}

// Each template asserts its prime at compile time (via Poseidon2 /
// Poseidon2Bls12381), so using one under the other field fails loudly
// instead of silently computing different roots.
for (const [name, circuit, prime] of [
  ["BinaryMerkleRootBls12381", "binary_merkle_root_bls12_381_test.circom", "bn128"],
  ["BinaryMerkleRoot", "binary_merkle_root_test.circom", "bls12381"],
]) {
  describe(`${name} under ${prime}`, function () {
    this.timeout(60000);

    it("fails the Poseidon2 prime assert", async () => {
      let error;
      try {
        await wasm(path.join(__dirname, "circuits", circuit), {
          include: INCLUDE,
          prime,
        });
      } catch (e) {
        error = e;
      }
      assert(error, `compiling ${name} for ${prime} should fail`);
      assert.include(String(error.message), "False assert reached");
      assert.include(String(error.message), "poseidon2.circom");
    });
  });
}
