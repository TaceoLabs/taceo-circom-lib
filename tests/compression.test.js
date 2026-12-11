const { wasm } = require("circom_tester");
const path = require("path");

const STATE_SIZES = [2, 3, 4, 8, 12, 16];

describe("Compression kats", function () {
  this.timeout(60000);

  for (const t of STATE_SIZES) {
    describe(`t=${t}`, function () {
      const kats = require(`./kats/compression_t${t}.json`);

      let circuit;
      before(async () => {
        circuit = await wasm(
          path.join(__dirname, `circuits/compression_t${t}_test.circom`),
          {
            include: [
              path.join(__dirname, "../circuits"),
              path.join(__dirname, "../node_modules"),
            ],
          },
        );
        await circuit.loadConstraints();
      });

      kats.forEach((kat, i) => {
        it(`kat${i}`, async () => {
          const witness = await circuit.calculateWitness(
            { q: kat.q.map(BigInt), alpha: BigInt(kat.alpha) },
            true,
          );
          await circuit.assertOut(witness, {
            beta: BigInt(kat.beta),
            gamma: BigInt(kat.gamma),
            betaWithPrecomputation: BigInt(kat.beta),
            gammaWithPrecomputation: BigInt(kat.gamma),
          });
          await circuit.checkConstraints(witness);
        });
      });
    });
  }
});

// Compression's domain separator for input length n.
function compressionDs(n) {
  const suffix = 0x323032352f313530302b506f7332n; // "2025/1500+Pos2"
  return ((0x80000000n + BigInt(n)) * 2n ** 32n + 1n) * 256n ** 14n + suffix;
}

describe("Compression BLS12-381 kats", function () {
  this.timeout(60000);

  for (const t of STATE_SIZES) {
    describe(`t=${t}`, function () {
      const kats = require(`./kats/compression_bls12_381_t${t}.json`);

      let circuit;
      before(async () => {
        circuit = await wasm(
          path.join(__dirname, `circuits/compression_bls12_381_t${t}_test.circom`),
          {
            include: [
              path.join(__dirname, "../circuits"),
              path.join(__dirname, "../node_modules"),
            ],
            prime: "bls12381",
          },
        );
        await circuit.loadConstraints();
      });

      kats.forEach((kat, i) => {
        it(`kat${i}`, async () => {
          const witness = await circuit.calculateWitness(
            { q: kat.q.map(BigInt), alpha: BigInt(kat.alpha), ds: compressionDs(t) },
            true,
          );
          await circuit.assertOut(witness, {
            beta: BigInt(kat.beta),
            gamma: BigInt(kat.gamma),
            betaWithPrecomputation: BigInt(kat.beta),
            gammaWithPrecomputation: BigInt(kat.gamma),
            spongeOut: BigInt(kat.beta),
            spongeOutWithPrecomputation: BigInt(kat.beta),
          });
          await circuit.checkConstraints(witness);
        });
      });
    });
  }
});

// Absorption boundaries, both fields, with runtime domain separators.
for (const [field, prime] of [["bn254", "bn128"], ["bls12_381", "bls12381"]]) {
  describe(`Compression and Poseidon2Sponge boundaries over ${field}`, function () {
    this.timeout(60000);

    const kats = require(`./kats/compression_boundaries_${field}.json`);
    for (const kat of kats) {
      it(`t=${kat.t}, lengths ${kat.lengths.join(", ")}`, async () => {
        const circuit = await wasm(
          path.join(__dirname, `circuits/compression_boundaries_${field}_t${kat.t}_test.circom`),
          {
            include: [
              path.join(__dirname, "../circuits"),
              path.join(__dirname, "../node_modules"),
            ],
            prime,
          },
        );
        await circuit.loadConstraints();
        const witness = await circuit.calculateWitness(
          { in: kat.in.map(BigInt), ds: kat.ds.map(BigInt), alpha: BigInt(kat.alpha) },
          true,
        );
        const sponge = kat.sponge.map(BigInt);
        const beta = kat.beta.map(BigInt);
        const gamma = kat.gamma.map(BigInt);
        await circuit.assertOut(witness, {
          sponge,
          spongeWithPrecomputation: sponge,
          beta,
          gamma,
          betaWithPrecomputation: beta,
          gammaWithPrecomputation: gamma,
        });
        await circuit.checkConstraints(witness);
      });
    }
  });
}
