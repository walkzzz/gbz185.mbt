///|
/// 审计链演示用摘要（SM3）。
pub fn demo_digest() -> @signer.Sm3EventDigest {
  @signer.Sm3EventDigest::new()
}

// GB/Z 185.3 §9 的可运行范例：用 sm 包的 SM2 真签名保护身份鉴别断言。
// Runnable example for GB/Z 185.3 §9: identity-authentication assertions protected
// by a real SM2 signature (signer/Sm2AssertionSigner) instead of a placeholder MAC.
//
// 演示私钥取自 GB/T 32918 公开测试向量，绝不可用于生产；生产私钥应托管在
// KMS/HSM，随机数 k 必须每次独立均匀（这里用 SM3 派生的确定性 k，仅为可复现）。

///|
/// 演示私钥（GB/T 32918 公开测试向量）。
pub let demo_sk_hex : String = "3945208f7b2144b13f36e38ac6d39f95889393692860b51a42fb81ef4df7c5b8"

///|
/// 演示 nonce 源：k = SM3("gbz185-demo-k-" + 计数)，确定性但不可用于生产。
pub fn demo_rand(i : Int32) -> Bytes {
  @sm.sm3(@utf8.encode("gbz185-demo-k-" + i.to_string()))
}

///|
/// 演示用 SM2 断言签名器。
pub fn demo_signer() -> @signer.Sm2AssertionSigner {
  @signer.Sm2AssertionSigner::with_default_id(
    @signer.signer_hex_bytes(demo_sk_hex).unwrap(),
    demo_rand,
  )
}

///|
/// 用另一把私钥构造签名器（用于演示"密钥错配必须验签失败"）。
pub fn other_key_signer() -> @signer.Sm2AssertionSigner {
  @signer.Sm2AssertionSigner::with_default_id(
    @signer.signer_hex_bytes(
      "3945208f7b2144b13f36e38ac6d39f95889393692860b51a42fb81ef4df7c5ba",
    ).unwrap(),
    demo_rand,
  )
}

///|
/// 演示用「凭证一律通过」的 CAI 过程凭证校验器。
pub struct DemoCredential {}

///|
/// 构造演示凭证校验器（字段对外不可见，故提供构造函数）。
pub fn DemoCredential::new() -> DemoCredential {
  DemoCredential::{ }
}

///|
pub impl @registry.CAIVerifier for DemoCredential with fn verify(_self, _cai) {
  true
}

///|
/// 建一个只登记了演示节点的注册表（供示例与集成测试复用）。
pub fn demo_registry(urn : String) -> @registry.TokenRegistry {
  let reg = @registry.TokenRegistry::new()
  let node = @discovery.AgentNode::from_frontmatter(
    urn,
    urn,
    NoIdentity,
    true,
    ["skill:demo"],
    [],
    [],
  )
  let _ = @registry.TokenRegistry::register(reg, node, DemoCredential::{ }) catch {
    _ => panic()
  }
  reg
}

///|
/// 走完 §9 全链路：过程凭证验证 → 断言签发 → 会话授权，返回 (是否授权, mac 长度)。
pub fn run_section9_demo(urn : String, session_id : String) -> (Bool, Int32) {
  let reg = demo_registry(urn)
  let signer = demo_signer()
  try {
    let a = @registry.TokenRegistry::issue_assertion(
      reg,
      urn,
      "cai:demo",
      DemoCredential::{ },
      signer,
      session_id~,
      now=1000L,
      ttl=300L,
    )
    let ok = @registry.TokenRegistry::authorize_session(
      reg,
      a,
      signer,
      session_id,
      now=1001L,
    )
    (ok, a.mac().length())
  } catch {
    _ => (false, 0)
  }
}
