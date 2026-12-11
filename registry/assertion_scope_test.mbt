// GB/Z 185.3 §9.2 b)3)/b)4) 与 §9.2 a)2、§9.2 b)1 回归：
// 授权范围（scope）、委托链（delegation）、挑战-应答绑定（challenge）、可信签发方（trust anchor）。

///|
struct ScAccept {}

///|
impl @registry.CAIVerifier for ScAccept with fn verify(_self, _cai, subject) {
  Some(@registry.CredentialVerdict::new(subject_urn=subject))
}

///|
struct ScSigner {}

///|
impl @registry.AssertionSigner for ScSigner with fn sign(_self, claims) {
  "mac:" + claims
}

///|
impl @registry.AssertionSigner for ScSigner with fn verify(_self, claims, mac) {
  mac == "mac:" + claims
}

///|
fn sc_node(urn : String) -> @discovery.AgentNode {
  @discovery.AgentNode::from_frontmatter(
    urn,
    urn,
    NoIdentity,
    true,
    ["skill:demo"],
    [],
    [],
  )
}

///|
/// 注册并返回 (registry, assertion)；断言带 scope/challenge/iss/aud。
fn sc_setup(
  scope : Array[String],
  challenge : String,
  issuer : String,
  audience : String,
) -> (@registry.TokenRegistry, @registry.AuthAssertion) {
  let urn = "urn:agent:sc:1"
  let reg = @registry.TokenRegistry::new()
  let _ = @registry.TokenRegistry::register(reg, sc_node(urn), ScAccept::{ }) catch {
    _ => panic()
  }
  let a = @registry.TokenRegistry::issue_assertion(
    reg,
    urn,
    "cai:ok",
    ScAccept::{ },
    ScSigner::{ },
    session_id="sess-sc",
    now=0L,
    ttl=10L,
    issuer~,
    audience~,
    scope~,
    challenge~,
  ) catch {
    _ => panic()
  }
  (reg, a)
}

///|
test "scope: 具名范围进 @3 规范串，覆盖判定通过" {
  let (reg, a) = sc_setup(["cap:read", "cap:write"], "", "", "")
  assert_eq(a.claims_version(), 3)
  assert_true(a.claims().has_prefix("gbz185.3/assertion@3\n"))
  assert_true(a.claims().contains("scope=cap:read,cap:write\n"))
  let ok = reg.check_assertion(a, ScSigner::{ }, now=1L, scope=["cap:read"])
  assert_true(ok is Ok(_))
  let denied = reg.check_assertion(a, ScSigner::{ }, now=1L, scope=[
    "cap:delete",
  ])
  assert_eq(denied, Err(ScopeDenied))
  // 空请求 = 不限制范围
  assert_true(reg.check_assertion(a, ScSigner::{ }, now=1L) is Ok(_))
}

///|
test "challenge: 挑战值绑定后必须逐字匹配" {
  let (reg, a) = sc_setup([], "nonce-abc", "", "")
  assert_eq(a.claims_version(), 3)
  assert_true(a.claims().contains("chal=nonce-abc\n"))
  assert_true(
    reg.check_assertion(a, ScSigner::{ }, now=1L, challenge="nonce-abc")
    is Ok(_),
  )
  assert_eq(
    reg.check_assertion(a, ScSigner::{ }, now=1L, challenge="nonce-xyz"),
    Err(ChallengeMismatch),
  )
  // 未提供挑战值也拒绝（fail-closed，不允许「不声明就跳过」）
  assert_eq(
    reg.check_assertion(a, ScSigner::{ }, now=1L),
    Err(ChallengeMismatch),
  )
}

///|
test "trust anchor: 可信签发方集合外一律拒绝" {
  let (reg, a) = sc_setup([], "", "urn:agent:issuer:a", "")
  assert_true(
    reg.check_assertion(a, ScSigner::{ }, now=1L, issuer="urn:agent:issuer:a", trusted_issuers=[
      "urn:agent:issuer:a",
    ])
    is Ok(_),
  )
  assert_eq(
    reg.check_assertion(a, ScSigner::{ }, now=1L, issuer="urn:agent:issuer:a", trusted_issuers=[
      "urn:agent:issuer:b",
    ]),
    Err(UntrustedIssuer),
  )
}

///|
test "@2 字节不变：只带 iss/aud 时不升 @3" {
  let (_reg, a) = sc_setup([], "", "iss:x", "aud:y")
  assert_eq(a.claims_version(), 2)
  assert_true(a.claims().has_prefix("gbz185.3/assertion@2\nsubject="))
  assert_false(a.claims().contains("scope="))
  assert_false(a.claims().contains("chal="))
}
