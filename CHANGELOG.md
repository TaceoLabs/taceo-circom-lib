# Changelog

## [0.11.0](https://github.com/TaceoLabs/taceo-circom-lib/compare/v0.10.0...v0.11.0) (2026-12-21)


### ⛰️ Features

* add BinaryMerkleRootBls12381 ([e911779](https://github.com/TaceoLabs/taceo-circom-lib/commit/e9117791ee26595d44919d9971719290d618a48f))


### ⚡ Performance

* reveal the public beta before UHF in compression to drop N - 1 MPC rounds ([cd02e80](https://github.com/TaceoLabs/taceo-circom-lib/commit/cd02e805b8a6fffb17c40caf0f8addd2478545e8))

## [0.10.0](https://github.com/TaceoLabs/taceo-circom-lib/compare/v0.9.0...v0.10.0) (2026-12-14)


### ⛰️ Features

* add BLS12-381 instances of Poseidon2 ([841e822](https://github.com/TaceoLabs/taceo-circom-lib/commit/841e822274d8add18862a2dad2b8c1b11a989c6c))
* add BLS12-381 variants of compression and the Poseidon2 precomputation ([ef9e84f](https://github.com/TaceoLabs/taceo-circom-lib/commit/ef9e84f6b5dc9aa8bb2942f5ec194e4e355efe50))
* add field-generic AliasCheck, Num2Bits_strict, Bits2Num_strict, CompConstant and Sign ([a005899](https://github.com/TaceoLabs/taceo-circom-lib/commit/a0058996a0672e6836bc93e2efe5c793d4012720))


### 🐛 Bug Fixes

* reject a ct wider than n bits in FieldGtConstant and FieldLeqConstant ([8de15a0](https://github.com/TaceoLabs/taceo-circom-lib/commit/8de15a0cbc9f48903dc6b7906c9a8ded3d9c4ce6))


### 📚 Documentation

* generate CHANGELOG.md ([c959f76](https://github.com/TaceoLabs/taceo-circom-lib/commit/c959f767e2e5e7641697863bd2431eaf4bada5f2))


### 🧪 Testing

* cover the sponge's absorption boundaries over both fields ([31f8772](https://github.com/TaceoLabs/taceo-circom-lib/commit/31f877288ab488bfb14e9c0ab35119b184740cb2))

## [0.9.0](https://github.com/TaceoLabs/taceo-circom-lib/compare/v0.8.0...v0.9.0) (2026-08-28)


### ⛰️ Features

* add compression without precomputation ([792e0dc](https://github.com/TaceoLabs/taceo-circom-lib/commit/792e0dc8b38b44f40e571f5e6e641ade64079480))

## [0.8.0](https://github.com/TaceoLabs/taceo-circom-lib/compare/v0.7.0...v0.8.0) (2026-08-28)


### ⛰️ Features

* use SAFE tag (without keccak) for DS in compression ([6daa627](https://github.com/TaceoLabs/taceo-circom-lib/commit/6daa62799a60013ee92d3069b6c9437703c03e00))


### 🚜 Refactor

* remove injection template ([c1e3083](https://github.com/TaceoLabs/taceo-circom-lib/commit/c1e3083b1b49b29c5f58aed43a86a91760fd2e69))


### 🧪 Testing

* restore kats and make script deterministic ([460a20b](https://github.com/TaceoLabs/taceo-circom-lib/commit/460a20bf7cb5a998daa13c70141ef0b2472f9544))

## [0.7.0](https://github.com/TaceoLabs/taceo-circom-lib/compare/v0.6.0...v0.7.0) (2026-08-27)


### ⚠ BREAKING CHANGES

* use consistent naming schemes

### ⛰️ Features

* add injection and reveal methods ([09ea40e](https://github.com/TaceoLabs/taceo-circom-lib/commit/09ea40ee359ff0809534843af6708b2977e123fc))


### 🚜 Refactor

* remove Poseidon2SpongeWithDs ([4586e90](https://github.com/TaceoLabs/taceo-circom-lib/commit/4586e90d10ddb3a907993d328d5cfa92ce51734f))
* smaller clean up ([3d18d60](https://github.com/TaceoLabs/taceo-circom-lib/commit/3d18d602b27fa06a9012fafe2eba087dd587b259))
* use consistent naming schemes ([acff76d](https://github.com/TaceoLabs/taceo-circom-lib/commit/acff76d20c4539a5d331e65a6eb80f8a41c17df0))


### 🧪 Testing

* test cleanup ([6f3f802](https://github.com/TaceoLabs/taceo-circom-lib/commit/6f3f802fc9c5b15c8a3aa0d66c237ae9f8b57716))

## [0.6.0](https://github.com/TaceoLabs/taceo-circom-lib/compare/v0.5.0...v0.6.0) (2026-07-27)


### ⚠ BREAKING CHANGES

* removed ds for merkle-tree for compression mode

### 🚜 Refactor

* removed ds for merkle-tree for compression mode ([35d0ec8](https://github.com/TaceoLabs/taceo-circom-lib/commit/35d0ec8fc393b5ffb720c54a1d1e94c522122a98))

## [0.5.0](https://github.com/TaceoLabs/taceo-circom-lib/compare/v0.4.0...v0.5.0) (2026-07-24)


### ⛰️ Features

* use dedicated compression domain separator ([bec499a](https://github.com/TaceoLabs/taceo-circom-lib/commit/bec499a4e8222917a2f47a1ee1144c90b4013cf5))


### 🧪 Testing

* regenerate kats for compression ([02f4f97](https://github.com/TaceoLabs/taceo-circom-lib/commit/02f4f97fe105f386e8971d740fc87ecd9fc5317d))

## [0.4.0](https://github.com/TaceoLabs/taceo-circom-lib/compare/v0.3.0...v0.4.0) (2026-07-23)


### ⛰️ Features

* remove bbf ([9e5d783](https://github.com/TaceoLabs/taceo-circom-lib/commit/9e5d783275031fd1f670b79ea626dcba2175ccdf))

## [0.3.0](https://github.com/TaceoLabs/taceo-circom-lib/compare/v0.2.0...v0.3.0) (2026-07-23)


### ⛰️ Features

* add bbf support for witnes-rs ([a9528a7](https://github.com/TaceoLabs/taceo-circom-lib/commit/a9528a744c8c9c074fe054a4524d9e197482a729))


### 🐛 Bug Fixes

* use RC in poseidon2 as inputs for trace layouting ([95ea872](https://github.com/TaceoLabs/taceo-circom-lib/commit/95ea872ddb9d808ef32d8fffea4067b6b2497f38))

## [0.2.0](https://github.com/TaceoLabs/taceo-circom-lib/compare/v0.1.0...v0.2.0) (2026-07-23)


### ⛰️ Features

* added binary merkle tree template ([26e07d8](https://github.com/TaceoLabs/taceo-circom-lib/commit/26e07d89b1ba72a5266a826cd8f6c23266d6fcfd))
* use pnpm instead of npm ([#5](https://github.com/TaceoLabs/taceo-circom-lib/issues/5)) ([d46c8f0](https://github.com/TaceoLabs/taceo-circom-lib/commit/d46c8f01fa77c8cf7470d62491495856023ddc48))


### 🚜 Refactor

* reuse template for compressionWithDs ([f858e5c](https://github.com/TaceoLabs/taceo-circom-lib/commit/f858e5c8b2da6a0840d45473f93218a127cb2164))
* update import strategy ([#4](https://github.com/TaceoLabs/taceo-circom-lib/issues/4)) ([2efd2a0](https://github.com/TaceoLabs/taceo-circom-lib/commit/2efd2a091f28670dd3cd9e2a871fffa874983344))

## 0.1.0 (2026-07-23)


### ⛰️ Features

* added circuits ([bf674b8](https://github.com/TaceoLabs/taceo-circom-lib/commit/bf674b8983e4919d34e25eca98c7248198d3839b))
