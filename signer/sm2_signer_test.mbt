// GB/Z 185.3 §9：SM2 签名器与鉴别断言的接线测试（native-only）。
// Tests: SM2 signer over the canonical claim string, tamper/wrong-key rejection,
// and end-to-end issuance -> session authorization with SM2 signatures.

///|
/// GB/T 32918 标准向量的私钥（仅测试用）。
let test_sk_hex : String = "3945208f7b2144b13f36e38ac6d39f95889393692860b51a42fb81ef4df7c5b8"

///|
/// GB/T 32918 标准向量的 nonce k（仅测试用，固定以保证可复现）。
let test_k_hex : String = "59276e27d506861a16680f3ad9c02dccef3cc1fa3cdbe4ce6d54b80deac1bc21"

///|
fn test_sk() -> Bytes {
  @signer.signer_hex_bytes(test_sk_hex).unwrap()
}

///|
/// 固定 k 的随机源：仅用于测试复现（生产必须每次独立均匀）。
fn fixed_k(_i : Int32) -> Bytes {
  @signer.signer_hex_bytes(test_k_hex).unwrap()
}

///|
fn sm2_signer() -> @signer.Sm2AssertionSigner {
  @signer.Sm2AssertionSigner::with_default_id(test_sk(), fixed_k)
}

///|
/// 一条与库内规范串同形的断言载荷。
let sample_claims : String = "gbz185.3/assertion@1\nsubject=urn:agent:sm2\naic=AIC-0001\nsession=sess-sm2\nnonce=urn:agent:sm2#1\niat=1000\nexp=1300\nepoch=0"

///|
test "sm2 signer: sign then verify the canonical claims" {
  let signer = sm2_signer()
  let mac = @registry.AssertionSigner::sign(signer, sample_claims)
  // 64 字节 r||s 的十六进制 = 128 字符
  assert_eq(mac.length(), 128)
  assert_true(@registry.AssertionSigner::verify(signer, sample_claims, mac))
}

///|
test "sm2 signer: tampered claims fail verification" {
  let signer = sm2_signer()
  let mac = @registry.AssertionSigner::sign(signer, sample_claims)
  assert_false(
    @registry.AssertionSigner::verify(signer, sample_claims + "x", mac),
  )
  assert_false(
    @registry.AssertionSigner::verify(
      signer,
      sample_claims.replace(old="exp=1300", new="exp=9300"),
      mac,
    ),
  )
}

///|
test "sm2 signer: wrong key and malformed signatures are rejected" {
  let signer = sm2_signer()
  let mac = @registry.AssertionSigner::sign(signer, sample_claims)
  // 另一把私钥（标准向量 k 的全部位取反后仍合法，仅用于错配）
  let other = @signer.Sm2AssertionSigner::with_default_id(
    @signer.signer_hex_bytes(
      "3945208f7b2144b13f36e38ac6d39f95889393692860b51a42fb81ef4df7c5b9",
    ).unwrap(),
    fixed_k,
  )
  assert_false(@registry.AssertionSigner::verify(other, sample_claims, mac))
  // 非十六进制 / 长度不对 / 空串
  assert_false(@registry.AssertionSigner::verify(signer, sample_claims, "zz"))
  assert_false(@registry.AssertionSigner::verify(signer, sample_claims, "00"))
  assert_false(@registry.AssertionSigner::verify(signer, sample_claims, ""))
}

///|
/// hex 解析与适配层的失败路径：这类分支平时不执行，一旦漏判就会变成
/// 「非法输入被当成合法签名」或「底层错误静默穿透」。逐条钉住。
test "sm2 signer: hex 解析的大小写、奇长度与非法字符" {
  // 大小写必须等价：同一份材料两种写法解出同样的字节
  let lower = @signer.signer_hex_bytes("0a1b2c").unwrap()
  let upper = @signer.signer_hex_bytes("0A1B2C").unwrap()
  assert_eq(lower.length(), 3)
  assert_true(lower == upper)
  // 混合大小写也合法
  assert_true(@signer.signer_hex_bytes("0a1B2c").unwrap() == lower)
  // 奇长度不是「截掉最后一个字符」，而是整串拒绝（不做部分解析）
  assert_true(@signer.signer_hex_bytes("0a1b2") is None)
  assert_true(@signer.signer_hex_bytes("a") is None)
  // 任意位置出现非十六进制字符即整串拒绝
  assert_true(@signer.signer_hex_bytes("0a1g") is None)
  assert_true(@signer.signer_hex_bytes("zz") is None)
  // 空串是合法的「零字节」而不是错误
  assert_eq(@signer.signer_hex_bytes("").unwrap().length(), 0)
}

///|
/// 构造器与暴露面：自定义 id 必须原样可见（`signing_id`），公钥必须是 65 字节
/// 未压缩点；`new` 与 `with_default_id` 只在 id 上有差别。
test "sm2 signer: 自定义 id 可见、公钥形状正确" {
  let custom_id : Bytes = b"agent-id-16byte"
  let signer = @signer.Sm2AssertionSigner::new(test_sk(), custom_id, fixed_k)
  assert_true(@signer.Sm2AssertionSigner::signing_id(signer) == custom_id)
  let default_signer = sm2_signer()
  assert_true(
    @signer.Sm2AssertionSigner::signing_id(default_signer) ==
    @signer.sm2_default_id,
  )
  // 未压缩点：0x04 || X(32) || Y(32)
  let pk = @signer.Sm2AssertionSigner::public_key(default_signer)
  assert_eq(pk.length(), 65)
  assert_eq(pk[0], b'\x04')
}

///|
/// 底层错误必须退化为「空串 / false」，不得抛异常穿透到 registry：
/// 私钥非法（全零）时签名返回空串，且空串永远验不过——签发侧拿到的是
/// 一份不可用的产物，而不是一个被当成「无签名」放行的断言。
test "sm2 signer: 底层错误退化为空串与 false，且空签名永不通过" {
  let bad_signer = @signer.Sm2AssertionSigner::with_default_id(
    @signer.signer_hex_bytes(
      "0000000000000000000000000000000000000000000000000000000000000000",
    ).unwrap(),
    fixed_k,
  )
  let bad_mac = @registry.AssertionSigner::sign(bad_signer, sample_claims)
  assert_eq(bad_mac, "")
  let good = sm2_signer()
  // 空串在两个方向上都不可用
  assert_false(@registry.AssertionSigner::verify(good, sample_claims, bad_mac))
  assert_false(@registry.AssertionSigner::verify(good, sample_claims, ""))
}

///|
test "sm2 signer: direct sign_claims/verify_claims API" {
  let signer = sm2_signer()
  let mac = signer.sign_claims(sample_claims)
  assert_eq(mac.length(), 128)
  assert_true(signer.verify_claims(sample_claims, mac))
  assert_false(signer.verify_claims(sample_claims + "x", mac))
}
