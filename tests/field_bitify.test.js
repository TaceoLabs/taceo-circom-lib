const { wasm } = require("circom_tester");
const { expect } = require("chai");
const path = require("path");
const { INCLUDE } = require("./common");

const FILE = path.join(__dirname, "../circuits/field_bitify.circom");

// Primes with different block structures of p - 1 and (p - 1) / 2.
const PRIMES = ["bn128", "bls12381", "goldilocks", "pallas", "secq256r1"];

// Pinned non-linear constraint counts (circomlib over BN254: 261 for
// AliasCheck, 262 for Sign and 515 for Num2Bits_strict).
const COUNTS = {
  bn128: { FieldAliasCheck: 132, FieldSign: 134, FieldNum2Bits_strict: 386 },
  bls12381: { FieldAliasCheck: 111, FieldSign: 112, FieldNum2Bits_strict: 366 },
  goldilocks: { FieldAliasCheck: 11, FieldSign: 12, FieldNum2Bits_strict: 75 },
  pallas: { FieldAliasCheck: 67, FieldSign: 69, FieldNum2Bits_strict: 322 },
  secq256r1: { FieldAliasCheck: 25, FieldSign: 18, FieldNum2Bits_strict: 281 },
};

function toBitsLE(x, n) {
  const bits = [];
  for (let i = 0n; i < BigInt(n); i++) {
    bits.push((x >> i) & 1n);
  }
  return bits;
}

async function compile(templateName, prime, templateParams) {
  // circom_tester appends to the include list it is given, so pass a copy.
  return wasm(FILE, { include: [...INCLUDE], prime, templateName, templateParams });
}

function primeOf(circuit) {
  return circuit.witnessCalculator.prime;
}

async function accepts(circuit, input) {
  const witness = await circuit.calculateWitness(input, true);
  await circuit.checkConstraints(witness);
  return witness;
}

async function rejects(circuit, input) {
  let failed = false;
  try {
    await circuit.calculateWitness(input, true);
  } catch {
    failed = true;
  }
  expect(failed, `expected ${input.in} to be rejected`).to.equal(true);
}

async function nonLinearConstraints(circuit) {
  await circuit.loadConstraints();
  return circuit.constraints.filter(
    ([a, b]) => Object.keys(a).length > 0 && Object.keys(b).length > 0,
  ).length;
}

// All N-bit constants cover every block structure. The range check bits are
// determined by the inputs, so a rejected honest witness means no witness.
describe("FieldLeqConstant and FieldGtConstant", function () {
  this.timeout(600000);

  const N = 5;
  it(`decide in <= ct and in > ct, for all ${N}-bit ct and in`, async () => {
    for (let ct = 0n; ct < 1n << BigInt(N); ct++) {
      const leq = await compile("FieldLeqConstant", "bn128", [N, ct]);
      const gt = await compile("FieldGtConstant", "bn128", [N, ct]);
      for (let x = 0n; x < 1n << BigInt(N); x++) {
        const input = { in: toBitsLE(x, N) };
        if (x <= ct) {
          await accepts(leq, input);
        } else {
          await rejects(leq, input);
        }
        const witness = await accepts(gt, input);
        await gt.assertOut(witness, { out: x > ct ? 1n : 0n });
      }
    }
  });
});

// 11 and 15 take FieldGtConstant's shortcuts for 3 bits, 13 does not.
describe("FieldLeqConstant and FieldGtConstant with a ct wider than n bits", function () {
  this.timeout(600000);

  it("do not compile", async () => {
    for (const t of ["FieldLeqConstant", "FieldGtConstant"]) {
      for (const ct of [8n, 11n, 13n, 15n]) {
        let failed = false;
        try {
          await compile(t, "bn128", [3, ct]);
        } catch {
          failed = true;
        }
        expect(failed, `${t}(3, ${ct})`).to.equal(true);
      }
    }
  });
});

// A bottom block of ones in ct is free.
describe("FieldLeqConstant and FieldGtConstant trailing ones", function () {
  this.timeout(600000);

  it("cost nothing for an all-ones ct", async () => {
    for (const t of ["FieldLeqConstant", "FieldGtConstant"]) {
      const circuit = await compile(t, "bn128", [8, 255n]);
      expect(await nonLinearConstraints(circuit), t).to.equal(0);
    }
  });

  it("do not change the constraint count", async () => {
    for (const t of ["FieldLeqConstant", "FieldGtConstant"]) {
      for (const ct of [0b10100n, 0b1100010n]) {
        const base = await compile(t, "bn128", [8, ct]);
        const widened = await compile(t, "bn128", [11, (ct << 3n) | 0b111n]);
        expect(await nonLinearConstraints(widened), `${t}, ct = ${ct}`).to.equal(
          await nonLinearConstraints(base),
        );
      }
    }
  });

  it("FieldGtConstant is the top bit, with no constraints, if only it is zero in ct", async () => {
    const circuit = await compile("FieldGtConstant", "bn128", [8, 127n]);
    expect(await nonLinearConstraints(circuit)).to.equal(0);
    for (const x of [0n, 127n, 128n, 255n]) {
      const witness = await accepts(circuit, { in: toBitsLE(x, 8) });
      await circuit.assertOut(witness, { out: x > 127n ? 1n : 0n });
    }
    const field = await compile("FieldCompConstant", "bn128", [(1n << 253n) - 1n]);
    expect(await nonLinearConstraints(field)).to.equal(0);
  });

  it("FieldCompConstant(2^32 - 1) needs 9 constraints over BN254", async () => {
    const circuit = await compile("FieldCompConstant", "bn128", [(1n << 32n) - 1n]);
    expect(await nonLinearConstraints(circuit)).to.equal(9);
  });
});

for (const prime of PRIMES) {
  describe(`Field-generic bitify over ${prime}`, function () {
    this.timeout(600000);

    let P, n, valid;
    const circuits = {};
    before(async () => {
      for (const t of [
        "FieldAliasCheck",
        "FieldSign",
        "FieldNum2Bits_strict",
        "FieldBits2Num_strict",
      ]) {
        circuits[t] = await compile(t, prime);
      }
      P = primeOf(circuits.FieldAliasCheck);
      n = P.toString(2).length;
      const half = (P - 1n) / 2n;
      valid = [0n, 1n, 2n, half, half + 1n, 2n ** BigInt(n - 1) - 1n, P - 2n, P - 1n];
    });

    describe("FieldAliasCheck", function () {
      it("accepts canonical values", async () => {
        for (const x of valid) {
          await accepts(circuits.FieldAliasCheck, { in: toBitsLE(x, n) });
        }
      });

      it("rejects p, p + 1 and 2^n - 1", async () => {
        for (const x of [P, P + 1n, 2n ** BigInt(n) - 1n]) {
          await rejects(circuits.FieldAliasCheck, { in: toBitsLE(x, n) });
        }
      });

      it("flipping any bit of p - 1 is accepted iff it lowers the value", async () => {
        for (let i = 0n; i < BigInt(n); i++) {
          const x = (P - 1n) ^ (1n << i);
          const input = { in: toBitsLE(x, n) };
          if (x < P) {
            await accepts(circuits.FieldAliasCheck, input);
          } else {
            await rejects(circuits.FieldAliasCheck, input);
          }
        }
      });
    });

    describe("FieldCompConstant", function () {
      it("is in > ct for constants with different block structures", async () => {
        const half = (P - 1n) / 2n;
        const constants = [0n, 1n, 7n, (1n << 32n) - 1n, 0b0111n << 40n, 0b0111n << 100n, half, P - 1n]
          .filter((ct) => ct < P);
        for (const ct of constants) {
          const circuit = await compile("FieldCompConstant", prime, [ct]);
          // P and 2^n - 1 are not canonical, but in > ct is still defined.
          const inputs = [0n, 1n, ct, ct + 1n, half, P - 1n, P, 2n ** BigInt(n) - 1n];
          if (ct > 0n) inputs.push(ct - 1n);
          for (const x of inputs) {
            const witness = await accepts(circuit, { in: toBitsLE(x, n) });
            await circuit.assertOut(witness, { out: x > ct ? 1n : 0n });
          }
        }
      });
    });

    describe("FieldSign", function () {
      it("is 1 iff in > (p - 1) / 2", async () => {
        const half = (P - 1n) / 2n;
        for (const x of valid.concat([half - 1n, half + 2n])) {
          const witness = await accepts(circuits.FieldSign, { in: toBitsLE(x, n) });
          await circuits.FieldSign.assertOut(witness, { sign: x > half ? 1n : 0n });
        }
      });
    });

    describe("FieldNum2Bits_strict", function () {
      it("decomposes into the canonical bits", async () => {
        for (const x of valid) {
          const witness = await accepts(circuits.FieldNum2Bits_strict, { in: x });
          await circuits.FieldNum2Bits_strict.assertOut(witness, { out: toBitsLE(x, n) });
        }
      });
    });

    describe("FieldBits2Num_strict", function () {
      it("recomposes canonical bits", async () => {
        for (const x of valid) {
          const witness = await accepts(circuits.FieldBits2Num_strict, { in: toBitsLE(x, n) });
          await circuits.FieldBits2Num_strict.assertOut(witness, { out: x });
        }
      });

      it("rejects the bits of p", async () => {
        await rejects(circuits.FieldBits2Num_strict, { in: toBitsLE(P, n) });
      });
    });

    if (COUNTS[prime]) {
      it("has the pinned constraint counts", async () => {
        for (const [t, count] of Object.entries(COUNTS[prime])) {
          expect(await nonLinearConstraints(circuits[t]), t).to.equal(count);
        }
      });
    }
  });
}
