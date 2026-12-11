pragma circom 2.2.2;

include "compression.circom";

template CompressionVariants(N, T) {
    signal input q[N];
    signal input alpha;
    signal output beta;
    signal output gamma;
    signal output betaWithPrecomputation;
    signal output gammaWithPrecomputation;

    component standard = Compression(N, T);
    standard.q <== q;
    standard.alpha <== alpha;
    beta <== standard.beta;
    gamma <== standard.gamma;

    component precomputation = CompressionWithPrecomputation(N, T);
    precomputation.q <== q;
    precomputation.alpha <== alpha;
    betaWithPrecomputation <== precomputation.beta;
    gammaWithPrecomputation <== precomputation.gamma;
}

template Poseidon2SpongeVariants(N, T) {
    signal input in[N];
    signal input ds;
    signal output out;
    signal output outWithPrecomputation;

    out <== Poseidon2Sponge(N, T)(in, ds);
    outWithPrecomputation <== Poseidon2SpongeWithPrecomputation(N, T)(in, ds);
}

// All four BLS12-381 templates; ds is passed in so the sponges can be checked
// against Compression's beta.
template CompressionBls12381Variants(N, T) {
    signal input q[N];
    signal input alpha;
    signal input ds;
    signal output beta;
    signal output gamma;
    signal output betaWithPrecomputation;
    signal output gammaWithPrecomputation;
    signal output spongeOut;
    signal output spongeOutWithPrecomputation;

    (beta, gamma) <== CompressionBls12381(N, T)(q, alpha);
    (betaWithPrecomputation, gammaWithPrecomputation) <== CompressionBls12381WithPrecomputation(N, T)(q, alpha);
    spongeOut <== Poseidon2SpongeBls12381(N, T)(q, ds);
    spongeOutWithPrecomputation <== Poseidon2SpongeBls12381WithPrecomputation(N, T)(q, ds);
}
