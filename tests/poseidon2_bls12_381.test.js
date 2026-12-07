const { wasm } = require("circom_tester");
const path = require("path");

// Poseidon2 over the BLS12-381 scalar field: permutation output for
// in = [0, 1, ..., t-1]. The vectors are printed by the original Poseidon2
// parameter generation script
// (https://github.com/HorizenLabs/poseidon2/blob/main/poseidon2_rust_params.sage)
// and are the KATs of the Rust implementation at
// https://github.com/TaceoLabs/eddsa-babyjubjub/tree/main/poseidon2/src/bls12_381.
const KATS = {
  2: [
    0x73c46dd530e248a87b61d19e67fa1b4ed30fc3d09f16531fe189fb945a15ce4en,
    0x1f0e305ee21c9366d5793b80251405032a3fee32b9dd0b5f4578262891b043b4n,
  ],
  3: [
    0x1b152349b1950b6a8ca75ee4407b6e26ca5cca5650534e56ef3fd45761fbf5f0n,
    0x4c5793c87d51bdc2c08a32108437dc0000bd0275868f09ebc5f36919af5b3891n,
    0x1fc8ed171e67902ca49863159fe5ba6325318843d13976143b8125f08b50dc6bn,
  ],
  4: [
    0x28ff6c4edf9768c08ae26290487e93449cc8bc155fc2fad92a344adceb3ada6dn,
    0x0e56f2b6fad25075aa93560185b70e2b180ed7e269159c507c288b6747a0db2dn,
    0x6d8196f28da6006bb89b3df94600acdc03d0ba7c2b0f3f4409a54c1db6bf30d0n,
    0x07cfb49540ee456cce38b8a7d1a930a57ffc6660737f6589ef184c5e15334e36n,
  ],
  8: [
    0x638a70e5a395c4473b2545d6cbb088d46587ddc9e1b2cff26d283d7c5557fd44n,
    0x33d32173697316533e09bf9b6e9588a6a573a8ae56fbcb18379105c1d1bfcf51n,
    0x09678cd632beacec9839a93d1c0d1792d7e485ffc6ed341a72bde371e368dda3n,
    0x29887cd46b3afb1a62852742ac1426263a96be8b8b62888241955a735d9c5c3dn,
    0x1e094b81fdf0c1de5a8ae6d1ce47944c5111eb4973e773072b85812433ba9a45n,
    0x6d4e3f00b1a85416c1917a9d3dbaaea81e9d9bf13890cc315337b5ad519ec592n,
    0x3fd728e890970bc4501d7ae022884bd3845555120798d9a11e4ff43e3b40c521n,
    0x31c246341ba23ed834987fa8494c7118a83ca625186525227758d7ee89421a48n,
  ],
  12: [
    0x41ba1052b61408439c36739482b794b21afe4cd9b8602d5b199300f5a47a75a7n,
    0x439df53d3ab9aca744628dab1b924d53a14ba8378422800f535136041460026dn,
    0x554a29ab030c5f335f20445dd17dde18d1154b790ea9b86ac59f890989c8f99bn,
    0x36072da8d1452cf24d092cfaf9ffed6858cc12c8c786f073be60e101dd754c77n,
    0x2b6efd8e6ddea2fec767a4ee2a3c58da32273156e860049064d3a6e7cfda6d7bn,
    0x00a267ef617742623706fc03b35f2e0d2bacbf295a9e96067014c6f91f27cfbcn,
    0x357ad832edefce1233d94285cd9c0ba686f51276bdef7f05e6e4cc58e61ccccen,
    0x39901111fc5a65a8ca7d1c33d7dbaa9bff94710cc2f79160d9f0918d1017cc36n,
    0x3d056868911036dd13eacc8faa1c553bcf31d2e6ac450f4fe3a5b4767b298ba8n,
    0x5bbff091d21a637f4c663af80179c0f0dd47cb2efa13db7068451f030c7d082en,
    0x6e0c8c5bad849331f80708c161e2e8a279b8e071bd9fab8bffd189b325297f8an,
    0x5f7e7d1dfa5f7a8479a1b3695a5e8e58445890392ba0241959b2a432f306161fn,
  ],
  16: [
    0x463f84707d0cf95635b0d4052e1fccd7ee18f9f4486b45d4dc16b4f58b5a55c8n,
    0x506ed18db741103618d3a35f7ded618e0f6cb5be8ce78358f696b73077795a56n,
    0x077959f5da50a125950fdc5a3d70e8910e43933c7ea91cfe914605b85b64aad2n,
    0x22f6cf8a2773870efac8e099429f311277ba37424b27491d0b27592df34b5d88n,
    0x15159f5211e7804f2f128c8cf8cb9bd1ba467b2bea7f49b516978efa3b65e59en,
    0x59305fa19d76d3f6a9ce3868911d924dabfcd5d07fcb9322649b8e08ee7932c8n,
    0x4942106777f3dc27433fcefdfc83f6b3632574cc9d8c0203bfe4c7f6b5528889n,
    0x13b8a27b12b45c2eabc7a317ee1f2da9d6b93eb8f9b7d904c0b5f619b8f97841n,
    0x55c731dd397442ae0224928cc6e3f6236b601590e96222b936e51f2074ab924fn,
    0x2c2fee65e80db647c625f9ab67ed356889c890ca935d7a5548918c1fd226c6f5n,
    0x2236faf675150c54074ef57c33fdd9e579c93ff037f7192e76bb7028f4ccbe89n,
    0x0803bb1999454ef437de3648c945541ee02982504b510a99415c5659f89b9466n,
    0x1403f911876c7fc2e0fef7b88146205ed5d674f5e52f74fab24de0d2e3fc0157n,
    0x04c1c476b8fd006a2fd11b5e40a2384ca1b876e9560cfcdea580c7231ae42fd1n,
    0x530789ae635151cd5fa61f421196a655734e1ce9c16a07d9230aebe3160d43f4n,
    0x0fc01eb625e9bd3054b607501e88c91287b7843456b4f47032b7f4b928601d96n,
  ],
};

for (const [t, out] of Object.entries(KATS)) {
  describe(`Poseidon2 BLS12-381 t=${t} kats`, function () {
    this.timeout(10000);

    let circuit;
    before(async () => {
      circuit = await wasm(
        path.join(__dirname, `circuits/poseidon2_bls12_381_t${t}_test.circom`),
        { include: [path.join(__dirname, "../circuits")], prime: "bls12381" },
      );
      await circuit.loadConstraints();
    });

    it("kat0", async () => {
      const witness = await circuit.calculateWitness(
        { in: out.map((_, i) => i) },
        true,
      );
      await circuit.assertOut(witness, { out });
      await circuit.checkConstraints(witness);
    });
  });
}
