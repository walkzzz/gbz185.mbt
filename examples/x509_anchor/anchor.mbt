// GB/Z 185.3 §9.2 b)1)「应能验签并追溯到可信发行方根证书」的端到端演示：
// 用 MoonBit 生态的 moonbitstack/mooncred 生成/解析 X.509 证书并验证信任链，
// 再把证书结论（CN = 发行方 URN）注入 gbz185 的 `trusted_issuers~` 信任锚。
// End-to-end demo for GB/Z 185.3 §9.2 b)1): a real X.509 chain is generated and
// verified with moonbitstack/mooncred, then its CN (an issuer URN) is fed into
// gbz185's `trusted_issuers~` trust anchor.

///|
priv struct XaAccept {}

///|
impl @registry.CAIVerifier for XaAccept with fn verify(_self, _cai) {
  true
}

///|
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
/// 确定性的 P-256 私钥（Replay 源给固定字节，结果可复现）。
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
/// 自签根证书（CN 即发行方 URN），返回 DER。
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
/// 用 mooncred 验证「证书 → 根锚」链，返回验过的证书条数或拒绝原因。
pub fn verify_chain(
  der : Bytes,
  roots_der : Bytes,
  now~ : Int64 = 1765000000L,
) -> Result[Int32, String] {
  let roots = @x509.Roots::new(certs=[roots_der]) catch {
    e => return Err("roots: " + e.to_string())
  }
  let path = @x509.verify([der], roots, now~) catch {
    e => return Err("verify: " + e.to_string())
  }
  Ok(path.length())
}

///|
/// 一次性跑完「证书链 → 信任锚 → 断言校验」：
/// 返回 (链验通过条数, 锚内放行, 锚外拒绝)。
pub fn demo_run() -> (Int32, Bool, Bool) {
  let cn = "urn:agent:root:ca"
  let der = ca_der(cn)
  let path_len = match verify_chain(der, der) {
    Ok(n) => n
    Err(_) => panic() // 演示前置失败
  }
  let urn = "urn:agent:xa:1"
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
  let _ = @registry.TokenRegistry::register(reg, node, XaAccept::{ }) catch {
    _ => panic()
  }
  let a = @registry.TokenRegistry::issue_assertion(
    reg,
    urn,
    "cai:ok",
    XaAccept::{ },
    XaSigner::{ },
    session_id="sess-xa",
    now=1000L,
    ttl=100L,
    issuer=cn,
  ) catch {
    _ => panic()
  }
  let ok = reg.check_assertion(a, XaSigner::{ }, now=1001L, issuer=cn, trusted_issuers=[
      cn,
    ])
    is Ok(_)
  let denied = match
    reg.check_assertion(a, XaSigner::{ }, now=1001L, issuer=cn, trusted_issuers=[
      "urn:agent:root:other",
    ]) {
    Err(UntrustedIssuer) => true
    _ => false
  }
  (path_len, ok, denied)
}

///|
/// 一行摘要，供 demo 壳打印。
pub fn report() -> String {
  let (path_len, ok, denied) = demo_run()
  "X.509 chain verified: path=" +
  path_len.to_string() +
  " leaf_cn=urn:agent:root:ca | trust anchor: issuer_in_anchor=" +
  ok.to_string() +
  " issuer_out_of_anchor_rejected=" +
  denied.to_string()
}
