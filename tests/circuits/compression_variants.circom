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

// All four BN254 templates at the absorption boundaries of T: input lengths
// 1, T - 1, 2(T - 1) and 2(T - 1) + 1 (prefixes of in), one ds per length.
template CompressionBoundaries(T) {
    var LENGTHS[4] = [1, T - 1, 2 * (T - 1), 2 * (T - 1) + 1];

    signal input in[2 * T - 1];
    signal input ds[4];
    signal input alpha;
    signal output sponge[4];
    signal output spongeWithPrecomputation[4];
    signal output beta[4];
    signal output gamma[4];
    signal output betaWithPrecomputation[4];
    signal output gammaWithPrecomputation[4];

    component s[4];
    component sp[4];
    component c[4];
    component cp[4];
    for (var k = 0; k < 4; k++) {
        var n = LENGTHS[k];
        s[k] = Poseidon2Sponge(n, T);
        sp[k] = Poseidon2SpongeWithPrecomputation(n, T);
        c[k] = Compression(n, T);
        cp[k] = CompressionWithPrecomputation(n, T);
        for (var i = 0; i < n; i++) {
            s[k].in[i] <== in[i];
            sp[k].in[i] <== in[i];
            c[k].q[i] <== in[i];
            cp[k].q[i] <== in[i];
        }
        s[k].ds <== ds[k];
        sp[k].ds <== ds[k];
        c[k].alpha <== alpha;
        cp[k].alpha <== alpha;
        sponge[k] <== s[k].out;
        spongeWithPrecomputation[k] <== sp[k].out;
        beta[k] <== c[k].beta;
        gamma[k] <== c[k].gamma;
        betaWithPrecomputation[k] <== cp[k].beta;
        gammaWithPrecomputation[k] <== cp[k].gamma;
    }
}

// CompressionBoundaries over BLS12-381.
template CompressionBoundariesBls12381(T) {
    var LENGTHS[4] = [1, T - 1, 2 * (T - 1), 2 * (T - 1) + 1];

    signal input in[2 * T - 1];
    signal input ds[4];
    signal input alpha;
    signal output sponge[4];
    signal output spongeWithPrecomputation[4];
    signal output beta[4];
    signal output gamma[4];
    signal output betaWithPrecomputation[4];
    signal output gammaWithPrecomputation[4];

    component s[4];
    component sp[4];
    component c[4];
    component cp[4];
    for (var k = 0; k < 4; k++) {
        var n = LENGTHS[k];
        s[k] = Poseidon2SpongeBls12381(n, T);
        sp[k] = Poseidon2SpongeBls12381WithPrecomputation(n, T);
        c[k] = CompressionBls12381(n, T);
        cp[k] = CompressionBls12381WithPrecomputation(n, T);
        for (var i = 0; i < n; i++) {
            s[k].in[i] <== in[i];
            sp[k].in[i] <== in[i];
            c[k].q[i] <== in[i];
            cp[k].q[i] <== in[i];
        }
        s[k].ds <== ds[k];
        sp[k].ds <== ds[k];
        c[k].alpha <== alpha;
        cp[k].alpha <== alpha;
        sponge[k] <== s[k].out;
        spongeWithPrecomputation[k] <== sp[k].out;
        beta[k] <== c[k].beta;
        gamma[k] <== c[k].gamma;
        betaWithPrecomputation[k] <== cp[k].beta;
        gammaWithPrecomputation[k] <== cp[k].gamma;
    }
}
