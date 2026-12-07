pragma circom 2.2.2;

include "poseidon2_constants_bn254.circom";
include "poseidon2_constants_bls12_381.circom";

// The amount of partial rounds, which is the same for BN254 and BLS12-381
function amountPartialRounds(t) {
    if (t<=4) {
        return 56;
    } else {
        return 57;
    }
}

template Acc(t) {
    signal input in[t];
    signal output out;
    signal sums[t];
    sums[0] <== in[0];
    for (var i = 1;i<t;i++) {
        sums[i] <== sums[i-1] + in[i];
    }
    out <== sums[t-1];
}

template ExternalMatMul2 {
    signal input in[2];
    signal output out[2];
    signal sum <== in[0] + in[1];
    out[0] <== in[0] + sum;
    out[1] <== in[1] + sum;
}

template ExternalMatMul3 {
    signal input in[3];
    signal output out[3];
    signal sum <== in[0] + in[1] + in[2];
    out[0] <== in[0] + sum;
    out[1] <== in[1] + sum;
    out[2] <== in[2] + sum;
}

template ExternalMatMul4 {
    signal input in[4];
    signal output out[4];

    signal doubleIn1 <== 2 * in[1];
    signal doubleIn3 <== 2 * in[3];

    signal t0 <== in[0] + in[1];
    signal t1 <== in[2] + in[3];

    signal quadT0 <== 4 * t0;
    signal quadT1 <== 4 * t1;

    signal t2 <== doubleIn1 + t1;
    signal t3 <== doubleIn3 + t0;
    signal t4 <== quadT1 + t3;
    signal t5 <== quadT0 + t2;

    out[0] <== t3 + t5;
    out[1] <== t5;
    out[2] <== t2 + t4;
    out[3] <== t4;
}

template ExternalMatMulT(t) {
    signal input in[t];
    signal output out[t];

    if (t == 2) {
        out <== ExternalMatMul2()(in);
    } else if (t == 3) {
        out <== ExternalMatMul3()(in);
    } else if (t== 4) {
        out <== ExternalMatMul4()(in);
    } else {
        var amountMds = t / 4;
        component mds[amountMds];

        for (var i = 0;i<amountMds;i++) {
            var offset = 4 * i;
            mds[i] = ExternalMatMul4();
            for (var j = 0;j<4;j++) {
                mds[i].in[j] <== in[offset + j];
            }
        }

        component accs[4];
        for (var l = 0;l<4;l++) {
            accs[l] = Acc(amountMds);
            accs[l].in[0] <== mds[0].out[l];
            for (var j = 1;j<amountMds;j++) {
                accs[l].in[j] <== mds[j].out[l];
            }
        }

        for (var i = 0;i<amountMds;i++) {
            for (var j = 0;j<4;j++) {
                out[i * 4 + j] <== mds[i].out[j] + accs[j].out;
            }
        }
    }
}

template InternalMatMul2() {
    signal input in[2];
    signal output out[2];

    signal sum <== in[0] + in[1];
    out[0] <== in[0] + sum;
    out[1] <== 2 * in[1] + sum;
}

template InternalMatMul3() {
    signal input in[3];
    signal output out[3];

    signal sum <== in[0] + in[1] + in[2];
    out[0] <== in[0] + sum;
    out[1] <== in[1] + sum;
    out[2] <== 2 * in[2] + sum;
}

// diag is the diagonal of the internal matrix (each element minus 1). It is
// unused for t = 2 and t = 3, where the matrix is hardcoded.
template InternalMatMulT(t) {
    signal input in[t];
    signal input diag[t];
    signal output out[t];

    if (t == 2) {
        out <== InternalMatMul2()(in);
    } else if (t == 3) {
        out <== InternalMatMul3()(in);
    } else {
        signal acc <== Acc(t)(in);
        for (var i = 0;i<t;i++) {
            out[i] <== in[i] * diag[i] + acc;
        }
    }
}

template SboxE() {
    signal input in;
    signal output out;
    signal square <== in * in;
    signal pow4 <== square * square;
    out <== pow4 * in;
}

template Sbox(t) {
    signal input in[t];
    signal output out[t];

    for (var i = 0;i<t;i++) {
        out[i] <== SboxE()(in[i]);
    }
}

template FullRound(t) {
    signal input in[t];
    signal input rc[t];
    signal output out[t];

    // add full round constants
    signal linearLayer[t];
    for (var i=0;i<t;i++) {
        linearLayer[i] <== in[i] + rc[i];
    }
    // apply sbox for all elements
    signal sbox[t] <== Sbox(t)(linearLayer);

    // apply external mds matrix
    out <== ExternalMatMulT(t)(sbox);
}

template PartialRound(t) {
    signal input in[t];
    signal input rc;
    signal input diag[t];
    signal output out[t];

    // add rc to first element
    signal linearLayer <== in[0] + rc;

    // apply sbox to first element
    signal sbox <== SboxE()(linearLayer);

    // apply internal mds matrix
    component internalMm = InternalMatMulT(t);
    internalMm.diag <== diag;
    internalMm.in[0] <== sbox;
    for (var i = 1;i<t;i++) {
        internalMm.in[i] <== in[i];
    }
    out <== internalMm.out;
}

// The Poseidon2 permutation, generic over the constants of the instance,
// which are passed as inputs:
// * rcFull1 round constants of the first 4 full rounds
// * rcPartial round constants of the partial rounds
// * rcFull2 round constants of the second 4 full rounds
// * diag diagonal of the internal matrix (each element minus 1); unused for
//   t = 2 and t = 3
// Use Poseidon2 (BN254) or Poseidon2Bls12381 (BLS12-381) instead of
// instantiating this template directly.
template Poseidon2Permutation(t) {
    // sanity check that we only have valid state sizes
    assert(t == 2 || t == 3 || t == 4 || t == 8 || t == 12 || t == 16);

    var partialRounds = amountPartialRounds(t);

    signal input in[t];
    signal input rcFull1[4][t];
    signal input rcPartial[partialRounds];
    signal input rcFull2[4][t];
    signal input diag[t];
    signal output out[t];

    signal state[9+partialRounds][t];

    // Outer matrix mul
    state[0] <== ExternalMatMulT(t)(in);

    // First 4 full rounds
    for (var i = 0;i<4;i++) {
        state[i+1] <== FullRound(t)(state[i], rcFull1[i]);
    }

    // Partial Rounds
    for (var i = 0;i<partialRounds;i++) {
        state[i+5] <== PartialRound(t)(state[i+4], rcPartial[i], diag);
    }

    // Second 4 full rounds
    for (var i = 0;i<4;i++) {
        state[i+5+partialRounds] <== FullRound(t)(state[i+4+partialRounds], rcFull2[i]);
    }

    out <== state[8+partialRounds];
}

// Poseidon2 permutation over the BN254 scalar field. The circuit must be
// compiled for this field (circom's default).
template Poseidon2(t) {
    // sanity check that we compile for the BN254 scalar field
    // (-1 wraps around to p - 1)
    assert(-1 == 21888242871839275222246405745257275088548364400416034343698204186575808495616);

    signal input in[t];
    signal output out[t];

    // load amount partial rounds
    var partialRounds = amountPartialRounds(t);

    // load round constants
    var rcFull1[4][t] = loadRcFull1Bn254(t);
    var rcPartial[partialRounds] = loadRcPartialBn254(t);
    var rcFull2[4][t] = loadRcFull2Bn254(t);

    // load the diagonal of the internal matrix. For widths t = 2 and t = 3
    // there is no diagonal, as the matrix is hardcoded.
    var diag[t];
    if (t >= 4) {
        diag = loadDiagBn254(t);
    }

    out <== Poseidon2Permutation(t)(in, rcFull1, rcPartial, rcFull2, diag);
}

// Poseidon2 permutation over the BLS12-381 scalar field. The circuit must be
// compiled for this field (--prime bls12381).
template Poseidon2Bls12381(t) {
    // sanity check that we compile for the BLS12-381 scalar field
    // (-1 wraps around to p - 1)
    assert(-1 == 52435875175126190479447740508185965837690552500527637822603658699938581184512);

    signal input in[t];
    signal output out[t];

    // load amount partial rounds
    var partialRounds = amountPartialRounds(t);

    // load round constants
    var rcFull1[4][t] = loadRcFull1Bls12381(t);
    var rcPartial[partialRounds] = loadRcPartialBls12381(t);
    var rcFull2[4][t] = loadRcFull2Bls12381(t);

    // load the diagonal of the internal matrix. For widths t = 2 and t = 3
    // there is no diagonal, as the matrix is hardcoded.
    var diag[t];
    if (t >= 4) {
        diag = loadDiagBls12381(t);
    }

    out <== Poseidon2Permutation(t)(in, rcFull1, rcPartial, rcFull2, diag);
}
