pragma circom 2.2.2;

include "poseidon2.circom";
include "circomlib/circuits/aliascheck.circom";
include "circomlib/circuits/bitify.circom";
include "circomlib/circuits/comparators.circom";

template TACEO_PRECOMPUTATION_Poseidon2(T) {
    signal input in[T];
    signal output out[T];

    out <== Poseidon2(T)(in);
}

// TACEO_PRECOMPUTATION_Poseidon2 over BLS12-381.
template TACEO_PRECOMPUTATION_Poseidon2Bls12381(T) {
    signal input in[T];
    signal output out[T];

    out <== Poseidon2Bls12381(T)(in);
}

template TACEO_PRECOMPUTATION_Num2Bits(n) {
    signal input in;
    signal output out[n];

    out <== Num2Bits(n)(in);
}

template TACEO_PRECOMPUTATION_AliasCheck() {
    signal input in[254];

    AliasCheck()(in);
}

template TACEO_PRECOMPUTATION_IsZero() {
    signal input in;
    signal output out;

    out <== IsZero()(in);
}
