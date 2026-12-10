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
