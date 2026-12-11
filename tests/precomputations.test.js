const { wasm } = require("circom_tester");
const path = require("path");
const { INCLUDE, POSEIDON2_T3_KAT0_OUT } = require("./common");

const P =
  21888242871839275222246405745257275088548364400416034343698204186575808495617n;

function toBitsLE(x, n) {
  const bits = [];
  for (let i = 0n; i < BigInt(n); i++) {
    bits.push((x >> i) & 1n);
  }
  return bits;
}

describe("Precomputations wiring", function () {
  this.timeout(60000);

  describe("TACEO_PRECOMPUTATION_Poseidon2", function () {
    it("wires to Poseidon2 (t=3 kat0)", async () => {
      const circuit = await wasm(
        path.join(__dirname, "circuits/precomputation_poseidon2_test.circom"),
        { include: INCLUDE },
      );
      const witness = await circuit.calculateWitness({ in: [0, 1, 2] }, true);
      await circuit.assertOut(witness, { out: POSEIDON2_T3_KAT0_OUT });
      await circuit.checkConstraints(witness);
    });
  });

  describe("TACEO_PRECOMPUTATION_Poseidon2Bls12381", function () {
    it("wires to Poseidon2Bls12381 (t=3 kat0)", async () => {
      const circuit = await wasm(
        path.join(__dirname, "circuits/precomputation_poseidon2_bls12_381_test.circom"),
        { include: INCLUDE, prime: "bls12381" },
      );
      const witness = await circuit.calculateWitness({ in: [0, 1, 2] }, true);
      // tests/poseidon2_bls12_381.test.js, t=3
      await circuit.assertOut(witness, {
        out: [
          0x1b152349b1950b6a8ca75ee4407b6e26ca5cca5650534e56ef3fd45761fbf5f0n,
          0x4c5793c87d51bdc2c08a32108437dc0000bd0275868f09ebc5f36919af5b3891n,
          0x1fc8ed171e67902ca49863159fe5ba6325318843d13976143b8125f08b50dc6bn,
        ],
      });
      await circuit.checkConstraints(witness);
    });
  });

  describe("TACEO_PRECOMPUTATION_Num2Bits", function () {
    it("wires to Num2Bits", async () => {
      const circuit = await wasm(
        path.join(__dirname, "circuits/precomputation_num2bits_test.circom"),
        { include: INCLUDE },
      );
      const witness = await circuit.calculateWitness({ in: 5 }, true);
      await circuit.assertOut(witness, { out: [1, 0, 1, 0, 0, 0, 0, 0] });
      await circuit.checkConstraints(witness);
    });
  });

  describe("TACEO_PRECOMPUTATION_AliasCheck", function () {
    it("wires to AliasCheck (accepts p-1)", async () => {
      const circuit = await wasm(
        path.join(__dirname, "circuits/precomputation_aliascheck_test.circom"),
        { include: INCLUDE },
      );
      const witness = await circuit.calculateWitness(
        { in: toBitsLE(P - 1n, 254) },
        true,
      );
      await circuit.checkConstraints(witness);
    });
  });

  describe("TACEO_PRECOMPUTATION_IsZero", function () {
    it("wires to IsZero", async () => {
      const circuit = await wasm(
        path.join(__dirname, "circuits/precomputation_iszero_test.circom"),
        { include: INCLUDE },
      );
      let witness = await circuit.calculateWitness({ in: 0 }, true);
      await circuit.assertOut(witness, { out: 1 });
      await circuit.checkConstraints(witness);

      witness = await circuit.calculateWitness({ in: 5 }, true);
      await circuit.assertOut(witness, { out: 0 });
      await circuit.checkConstraints(witness);
    });
  });
});
