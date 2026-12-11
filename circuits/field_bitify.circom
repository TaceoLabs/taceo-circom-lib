pragma circom 2.2.2;

include "circomlib/circuits/bitify.circom";

// Field-generic replacements for circomlib's AliasCheck, Num2Bits_strict,
// Bits2Num_strict, CompConstant and Sign, which hardcode BN254's 254 bits and
// are wrong over BLS12-381. These derive everything from the prime the circuit
// is compiled for. They can be included next to circomlib's.

// Bit length of p, evaluated at compile time: -1 is p - 1, so this counts its
// bits (254 for BN254, 255 for BLS12-381).
function fieldBits() {
    var n = 0;
    while ((-1 >> n) != 0) {
        n++;
    }
    return n;
}

// Comparing n little-endian bits in against an n-bit constant ct takes one
// linear form L of the bits and one Num2Bits range check, which MPC compilers
// (co-snarks, circom-mpc-compiler) evaluate as a single gadget.
//
// Split ct into blocks, maximal runs of equal bits. A block with weight W
// deviates by W * (size - bit sum) if it is ones in ct, and by -W * (bit sum)
// if it is zeros. Going upwards, with pos and neg the largest positive and
// negative total deviation of the blocks below, a zero block gets W = neg + 1
// and a one block W = pos + 1. So the highest block where in differs from ct
// outweighs everything below it, L lies in [-pos, neg], and L >= 0 iff
// in <= ct. The bottom block of ones is skipped: it cannot make in > ct.
//
// The bounds have 111 bits over BLS12-381 and 132 over BN254 for p - 1 and
// (p - 1) / 2. The weights are computed inline with for loops and the bounds
// by scalar functions, as circom-mpc-compiler requires.

// Number of trailing ones of ct.
function trailingOnes(n, ct) {
    var r = 0;
    for (var i = 0; i < n; i++) {
        if (r == i && ((ct >> i) & 1) == 1) {
            r = i + 1;
        }
    }
    return r;
}

// Bit length of pos (which = 0) or neg (which = 1) for ct.
function blockBoundBits(n, ct, which) {
    var r = trailingOnes(n, ct);
    var pos = 0;
    var neg = 0;
    var start = r;
    for (var i = r; i < n; i++) {
        var bit = (ct >> i) & 1;
        var next = (ct >> (i + 1)) & 1;
        if (i == n - 1) {
            next = 1 - bit; // close the top block
        }
        if (next != bit) {
            var size = i - start + 1;
            if (bit == 0) {
                pos += size * (neg + 1);
            } else {
                neg += size * (pos + 1);
            }
            start = i + 1;
        }
    }
    var bound = pos;
    if (which == 1) {
        bound = neg;
    }
    var bits = 0;
    for (var k = 0; k < n; k++) {
        if ((bound >> k) != 0) {
            bits = k + 1;
        }
    }
    return bits;
}

// out = L, which is >= 0 iff in <= ct. in must be bits.
template FieldBlockDeviation(n, ct) {
    assert((ct >> n) == 0);

    signal input in[n];
    signal output out;

    var r = trailingOnes(n, ct);
    var L = 0;
    var pos = 0;
    var neg = 0;
    var start = r;
    var sum = 0; // the bit sum of the current block
    for (var i = r; i < n; i++) {
        var bit = (ct >> i) & 1;
        sum += in[i];
        var next = (ct >> (i + 1)) & 1;
        if (i == n - 1) {
            next = 1 - bit; // close the top block
        }
        if (next != bit) {
            var size = i - start + 1;
            if (bit == 0) {
                L -= (neg + 1) * sum;
                pos += size * (neg + 1);
            } else {
                L += (pos + 1) * (size - sum);
                neg += size * (pos + 1);
            }
            start = i + 1;
            sum = 0;
        }
    }

    out <== L;
}

// Constrains in <= ct by L in [0, 2^K), K the bit length of neg. For in > ct,
// L is in [-pos, -1], i.e. at least p - pos >= 2^K. in must be bits.
template FieldLeqConstant(n, ct) {
    assert((ct >> n) == 0);

    var K = blockBoundBits(n, ct, 1);
    var posBits = blockBoundBits(n, ct, 0);
    // 2^K + pos <= p; the bounds have at most about 0.7 n bits.
    assert(K < fieldBits() - 1 && posBits < fieldBits() - 1);

    signal input in[n];

    signal L <== FieldBlockDeviation(n, ct)(in);
    signal range[K] <== Num2Bits(K)(L);
}

// out = (in > ct). With K the bit length of max(pos, neg), t = 2^K - 1 - L is
// in [0, 2^(K + 1)) and its bit K is set iff L < 0. Shortcuts: 0 if ct is all
// ones, the top bit of in if only ct's top bit is zero. in must be bits.
template FieldGtConstant(n, ct) {
    assert((ct >> n) == 0);

    var K = blockBoundBits(n, ct, 0);
    var negBits = blockBoundBits(n, ct, 1);
    if (negBits > K) {
        K = negBits;
    }
    assert(K + 1 < fieldBits());

    signal input in[n];
    signal output out;

    var r = trailingOnes(n, ct);
    if (r == n) {
        out <== 0;
    } else if (r == n - 1) {
        out <== in[n - 1];
    } else {
        signal L <== FieldBlockDeviation(n, ct)(in);
        signal t[K + 1] <== Num2Bits(K + 1)((1 << K) - 1 - L);
        out <== t[K];
    }
}

// Constrains the little-endian bits in to be canonical: in <= p - 1. in must
// be bits.
template FieldAliasCheck() {
    var n = fieldBits();

    signal input in[n];

    FieldLeqConstant(n, -1)(in);
}

// out = (in > ct) for the little-endian bits in. in must be bits.
template FieldCompConstant(ct) {
    var n = fieldBits();

    signal input in[n];
    signal output out;

    out <== FieldGtConstant(n, ct)(in);
}

// sign = (in > (p - 1) / 2), i.e. "negative". in must be canonical bits, for
// example from FieldNum2Bits_strict.
template FieldSign() {
    var n = fieldBits();

    signal input in[n];
    signal output sign;

    sign <== FieldCompConstant(-1 \ 2)(in);
}

// The canonical little-endian bits of in.
template FieldNum2Bits_strict() {
    var n = fieldBits();

    signal input in;
    signal output out[n];

    out <== Num2Bits(n)(in);
    FieldAliasCheck()(out);
}

// Recomposes the little-endian bits in and checks they are canonical. Like
// circomlib's Bits2Num_strict, in must be bits.
template FieldBits2Num_strict() {
    var n = fieldBits();

    signal input in[n];
    signal output out;

    FieldAliasCheck()(in);
    out <== Bits2Num(n)(in);
}
