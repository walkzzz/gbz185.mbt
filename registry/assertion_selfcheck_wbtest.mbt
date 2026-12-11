// GB/Z 185.3 §9.2 c)1 防篡改：断言字段与签名覆盖串必须自洽（白盒）。
// White-box: the assertion struct fields must recompute to the signed canonical string.

///|
struct ScAccept {}

///|
impl CAIVerifier for ScAccept with fn verify(_self, _cai, subject) {
  Some(CredentialVerdict::new(subject_urn=subject))
}

///|
struct ScSigner {}

///|
impl AssertionSigner for ScSigner with fn sign(_self, claims) {
  "mac:" + claims
}

///|
impl AssertionSigner for ScSigner with fn verify(_self, claims, mac) {
  mac == "mac:" + claims
}

///|
test "assertion: a field changed without resigning claims is rejected" {
  let urn = "urn:agent:selfcheck"
  let reg = TokenRegistry::new()
  let _ = TokenRegistry::register(
    reg,
    @discovery.AgentNode::from_frontmatter(urn, urn, NoIdentity, true, [], [], []),
    ScAccept::{ },
  ) catch {
    _ => panic()
  }
  let a = TokenRegistry::issue_assertion(
    reg,
    urn,
    "cai:ok",
    ScAccept::{ },
    ScSigner::{ },
    session_id="sess-sc",
    now=0L,
    ttl=10L,
    issuer="urn:tool:iss",
    audience="urn:agent:peer",
  ) catch {
    _ => panic()
  }
  // 正例：原样通过
  assert_true(
    TokenRegistry::check_assertion(
      reg,
      a,
      ScSigner::{ },
      now=1L,
      issuer="urn:tool:iss",
      audience="urn:agent:peer",
    )
    is Ok(_),
  )
  // 延长失效时刻但不重签：claims 未变，重算不一致 → BadSignature（不是「能验签通过」）
  let forged = { ..a, expires_at: 999999L, }
  assert_eq(
    TokenRegistry::check_assertion(
      reg,
      forged,
      ScSigner::{ },
      now=1L,
      issuer="urn:tool:iss",
      audience="urn:agent:peer",
    ),
    Err(BadSignature),
  )
  // 改受众字段同样被自洽性挡住（早于 iss/aud 比较，归因仍是完整性问题）
  let retargeted = { ..a, audience: "urn:agent:other", }
  assert_eq(
    TokenRegistry::check_assertion(
      reg,
      retargeted,
      ScSigner::{ },
      now=1L,
      issuer="urn:tool:iss",
      audience="urn:agent:peer",
    ),
    Err(BadSignature),
  )
}
