// GB/Z 185.3 §9.2 b)1) 过程凭证（X.509 材料）的实机验证示例。
//
// 本示例把「凭证」当作真正参与协议的数据，而不是放行开关：
//   1) CAIVerifier 用 moonbitstack/mooncred 验链（签名 / 有效期 / 锚归属），
//   2) 要求叶证书主体（CN）**逐字等于**被鉴权主体 URN（§9.2 a)1 「凭证与主体绑定」），
//   3) 返回 CredentialVerdict（主体 / 签发者 / SM3 指纹），
//   4) 该结论进入 issue_assertion：主体即断言 subject，凭证指纹进规范串（@4），
//      签发者取凭证的 issuer 字段，换一份凭证就无法复用断言。
//
// End-to-end X.509 process credential: chain verification, subject binding,
// verdict, and assertion issuance bound to the exact credential.

///|
/// 真实过程凭证校验器：`cai_ref` 为 PEM（CERTIFICATE 块），`roots_pem` 为依赖方信任锚，
/// 在固定 `now` 上验链；验链通过后还要求叶证书 CN == `subject_urn`。
pub struct X509CredentialVerifier {
  roots_pem : String
  now : Int64
}

///|
pub fn X509CredentialVerifier::new(
  roots_pem : String,
  now~ : Int64 = 1765000000L,
) -> X509CredentialVerifier {
  { roots_pem, now, }
}

///|
/// 解析凭证的第一张证书（叶）。
fn leaf_of(cai_ref : String) -> @x509.Cert? {
  if cai_ref.length() == 0 {
    return None
  }
  let ders = @x509.pems(cai_ref) catch { _ => return None }
  if ders.length() == 0 {
    return None
  }
  Some(@x509.parse(ders[0]) catch { _ => return None })
}

///|
/// 凭证主体（叶证书 CN）；无法解析返回 None。
pub fn credential_subject(cai_ref : String) -> String? {
  match leaf_of(cai_ref) {
    Some(cert) => cert.subject.cn()
    None => None
  }
}

///|
/// 凭证签发者（叶证书 issuer CN）；无法解析返回 None。
pub fn credential_issuer(cai_ref : String) -> String? {
  match leaf_of(cai_ref) {
    Some(cert) => cert.issuer.cn()
    None => None
  }
}

///|
/// 凭证指纹：对叶证书 DER 取 SM3（小写 hex）。断言 `@4` 的 `cred=` 就用它。
pub fn credential_fingerprint(cai_ref : String) -> String? {
  let ders = @x509.pems(cai_ref) catch { _ => return None }
  if ders.length() == 0 {
    return None
  }
  Some(@sm.sm3_hex(ders[0]))
}

///|
pub impl @registry.CAIVerifier for X509CredentialVerifier with fn verify(
  self,
  cai_ref,
  subject_urn,
) {
  // ① 材料可解析
  let ders = @x509.pems(cai_ref) catch { _ => return None }
  if ders.length() == 0 {
    return None
  }
  // ② 链验：签名可追到锚，且 now 落在有效期内（过期/未生效/锚不符都拒）
  let roots = @x509.Roots::pem(self.roots_pem) catch { _ => return None }
  let _ = @x509.verify(ders[:], roots, now=self.now) catch { _ => return None }
  // ③ 主体绑定：凭证说的主体必须就是这次要鉴权的主体
  let cert = @x509.parse(ders[0]) catch { _ => return None }
  let subject = match cert.subject.cn() {
    Some(cn) => cn
    None => return None
  }
  if subject != subject_urn {
    return None
  }
  // ④ 结论：主体 / 签发者 / 指纹一起交给签发侧，凭证从此进断言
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
/// 演示用断言签名器（确定性 MAC，仅示例；真实签名见 examples/sm2_assertion）。
priv struct XaSigner {}

///|
impl @registry.AssertionSigner for XaSigner with fn sign(_self, claims) {
  "mac:" + claims
}

///|
impl @registry.AssertionSigner for XaSigner with fn verify(_self, claims, mac) {
  mac == "mac:" + claims
}

///|
/// 确定性 P-256 私钥（Replay 种子，可复现；不可用于生产）。
pub fn ca_key() -> @x509.PrivateKey {
  let seed = @utf8.encode(
    "gbz185-x509-anchor-demo-seed-0123456789abcdef0123456789abcdef",
  )
  let sk = @ecdsa.PrivateKey::generate(@moonseed.Replay::new(seed)) catch {
    _ => panic()
  }
  Ec(sk)
}

///|
/// 自签证书 DER（CN 即被证明的主体 URN）。
pub fn ca_der(cn : String) -> Bytes {
  @x509.self_signed(
    key=ca_key(),
    cn~,
    serial=b"\x01",
    not_before=1700000000L,
    not_after=2000000000L,
  ) catch {
    _ => panic()
  }
}

///|
/// 自签证书 PEM。
pub fn ca_pem(cn : String) -> String {
  @x509.pem_wrap(ca_der(cn), label="CERTIFICATE")
}

///|
/// 用 mooncred 验链：返回路径长度或拒绝原因（供独立复核与测试）。
pub fn verify_chain_pem(
  chain_pem : String,
  roots_pem : String,
  now~ : Int64 = 1765000000L,
) -> Result[Int32, String] {
  let ders = @x509.pems(chain_pem) catch {
    e => return Err("pems: " + e.to_string())
  }
  let roots = @x509.Roots::pem(roots_pem) catch {
    e => return Err("roots: " + e.to_string())
  }
  let path = @x509.verify(ders[:], roots, now~) catch {
    e => return Err("verify: " + e.to_string())
  }
  Ok(path.length())
}

///|
/// 一次性跑完「验链 → 主体绑定 → 断言签发（凭证指纹进签名）→ 会话授权 → 换凭证被拒」。
///
/// 返回 (链路径长度, 锚内授权通过, 锚外签发方被拒, 凭证侧四项负例全部被拒)。
pub fn demo_run() -> (Int32, Bool, Bool, Bool) {
  let ca_cn = "urn:agent:root:ca"
  let urn = "urn:agent:xa:1"
  // 两段链：CA 根（BasicConstraints cA=TRUE）与由它签发的叶证书（subject = 被鉴权主体）
  let root_pem = ca_root_pem(ca_cn)
  let cred_pem = leaf_pem(ca_cn, urn)
  // 锚集合只放 CA 根：凭证若不在链上（签发者不符或签名不符）无法借锚蒙混
  let anchors = root_pem
  let path_len = match verify_chain_pem(cred_pem, anchors) {
    Ok(n) => n
    Err(e) => abort("x509_anchor demo: verify_chain_pem failed: " + e)
  }
  let verifier = X509CredentialVerifier::new(anchors)
  if @registry.CAIVerifier::verify(verifier, cred_pem, urn) is None {
    abort("x509_anchor demo: credential for \{urn} must verify")
  }
  // 负例 1：同一份凭证，主体换成别人 → 拒绝（链是过的，拒的是主体绑定）
  if @registry.CAIVerifier::verify(verifier, cred_pem, "urn:agent:other")
    is Some(_) {
    abort("x509_anchor demo: credential must not attest another subject")
  }
  // 负例 2：非 PEM / 空材料 → 拒绝
  if @registry.CAIVerifier::verify(verifier, "not-a-pem", urn) is Some(_) ||
    @registry.CAIVerifier::verify(verifier, "", urn) is Some(_) {
    abort("x509_anchor demo: malformed credential must be rejected")
  }
  // 负例 3：过期之后验链失败 → 拒绝
  let expired = X509CredentialVerifier::new(anchors, now=2100000000L)
  if @registry.CAIVerifier::verify(expired, cred_pem, urn) is Some(_) {
    abort("x509_anchor demo: expired credential must be rejected")
  }
  // 负例 4：另一条链（别人的 CA + 别人的叶），锚里没有它的根 → 拒绝
  let foreign_root = ca_root_pem("urn:agent:root:other")
  let foreign = X509CredentialVerifier::new(foreign_root)
  if @registry.CAIVerifier::verify(
      foreign,
      leaf_pem("urn:agent:root:ca", "urn:agent:xa:9"),
      "urn:agent:xa:9",
    )
    is Some(_) {
    abort("x509_anchor demo: unanchored credential must be rejected")
  }
  let cred_ok = true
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
  let _ = @registry.TokenRegistry::register(reg, node, verifier) catch {
    e => abort("register failed: " + e.to_string())
  }
  // 签发者取凭证自己的 issuer（叶证书的 issuer 即 CA 主体），不再由调用方硬编码一个常量
  let cred_issuer = match credential_issuer(cred_pem) {
    Some(cn) => cn
    None => abort("x509_anchor demo: credential issuer missing")
  }
  let a = @registry.TokenRegistry::issue_assertion(
    reg,
    urn,
    cred_pem,
    verifier,
    XaSigner::{ },
    session_id="sess-xa",
    now=1000L,
    ttl=100L,
    issuer=cred_issuer,
  ) catch {
    e => abort("issue_assertion failed: " + e.to_string())
  }
  // 断言必须真的带上了凭证指纹（@4），否则说明凭证没有接入签发
  if a.credential_fingerprint() == "" || a.claims_version() != 4 {
    abort("x509_anchor demo: assertion is not bound to the credential")
  }
  let ok = reg.check_assertion(
      a,
      XaSigner::{ },
      now=1001L,
      issuer=cred_issuer,
      credential=a.credential_fingerprint(),
      trusted_issuers=[ca_cn, cred_issuer],
    )
    is Ok(_)
  if !ok {
    abort("x509_anchor demo: assertion must check out under the credential")
  }
  // 换一份凭证（另一主体、另一份材料）→ 指纹不符，断言不可复用
  let other_pem = leaf_pem(ca_cn, "urn:agent:xa:2")
  let swapped = match credential_fingerprint(other_pem) {
    Some(fp) => fp
    None => abort("fingerprint")
  }
  let swapped_rejected = reg.check_assertion(
      a,
      XaSigner::{ },
      now=1001L,
      issuer=cred_issuer,
      credential=swapped,
      trusted_issuers=[ca_cn],
    )
    is Err(CredentialMismatch)
  if !swapped_rejected {
    abort(
      "x509_anchor demo: swapped credential must not authorize the assertion",
    )
  }
  let denied = match
    reg.check_assertion(
      a,
      XaSigner::{ },
      now=1001L,
      issuer=cred_issuer,
      credential=a.credential_fingerprint(),
      trusted_issuers=["urn:agent:root:other"],
    ) {
    Err(UntrustedIssuer) => true
    _ => false
  }
  (path_len, ok, denied, cred_ok)
}

///|
/// 一行摘要，供 demo 壳打印。
pub fn report() -> String {
  let (path_len, ok, denied, cred_ok) = demo_run()
  "X.509 (mooncred): chain_path=" +
  path_len.to_string() +
  " cred_subject_bound=" +
  cred_ok.to_string() +
  " assertion_cred_bound=true | iss_in_anchor=" +
  ok.to_string() +
  " iss_out_rejected=" +
  denied.to_string()
}
