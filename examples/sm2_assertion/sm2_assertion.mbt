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
/// 演示用 CAI 过程凭证校验器：cai_ref 需为 PEM，经 mooncred x509 验链（锚 = 该主体的证书），
/// 且叶证书 CN 必须逐字等于被鉴权主体；通过后返回主体 / 签发者 / SM3 指纹。
pub struct DemoCredential {
  roots_pem : String
  now : Int64
}

///|
pub fn DemoCredential::for_subject(urn : String) -> DemoCredential {
  { roots_pem: demo_ca_pem(urn), now: 1765000000L, }
}

///|
pub fn DemoCredential::with_roots(
  roots_pem : String,
  now~ : Int64,
) -> DemoCredential {
  { roots_pem, now, }
}

///|
pub impl @registry.CAIVerifier for DemoCredential with fn verify(
  self,
  cai_ref,
  subject_urn,
) {
  if cai_ref.length() == 0 {
    return None
  }
  let ders = @x509.pems(cai_ref) catch { _ => return None }
  if ders.length() == 0 {
    return None
  }
  let roots = @x509.Roots::pem(self.roots_pem) catch { _ => return None }
  let _ = @x509.verify(ders[:], roots, now=self.now) catch { _ => return None }
  let cert = @x509.parse(ders[0][:]) catch { _ => return None }
  let subject = match cert.subject.cn() {
    Some(cn) => cn
    None => return None
  }
  if subject != subject_urn {
    return None
  }
  let issuer = match cert.issuer.cn() {
    Some(cn) => cn
    None => ""
  }
  Some(
    @registry.CredentialVerdict::new(
      subject_urn=subject,
      issuer_urn=issuer,
      fingerprint=@sm.sm3_hex(ders[0]),
    ),
  )
}

///|
/// 自签根证书 PEM（演示锚）。
pub fn demo_ca_pem(cn : String) -> String {
  let seed = @utf8.encode(
    "gbz185-x509-anchor-demo-seed-0123456789abcdef0123456789abcdef",
  )
  let sk = @ecdsa.PrivateKey::generate(@moonseed.Replay::new(seed)) catch {
    _ => abort("demo_ca_key")
  }
  let der = @x509.self_signed(
    key=Ec(sk),
    cn~,
    serial=b"\x01",
    not_before=1700000000L,
    not_after=2000000000L,
  ) catch {
    _ => abort("demo_ca_der")
  }
  @x509.pem_wrap(der, label="CERTIFICATE")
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
  let _ = @registry.TokenRegistry::register(
    reg,
    node,
    DemoCredential::for_subject(urn),
  ) catch {
    e => abort("demo_registry register: " + e.to_string())
  }
  reg
}

///|
/// 走完 §9 全链路：真实过程凭证（PEM，mooncred x509.verify）-> 断言签发（SM2）-> 会话授权。
pub fn run_section9_demo(urn : String, session_id : String) -> (Bool, Int32) {
  let reg = demo_registry(urn)
  let signer = demo_signer()
  let cred = DemoCredential::for_subject(urn)
  let pem = demo_ca_pem(urn)
  try {
    let a = @registry.TokenRegistry::issue_assertion(
      reg,
      urn,
      pem,
      cred,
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
      credential=a.credential_fingerprint(),
    )
    (ok, a.mac().length())
  } catch {
    _ => (false, 0)
  }
}
