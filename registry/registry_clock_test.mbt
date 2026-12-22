// 凭证有效期与缺时钟 guard 回归（第六轮加固）：
// 缺时钟（now 默认 0）不得等价于「永不过期」，与断言/委托/会话授权同口径。

///|
struct ClockAccept {}

///|
impl @registry.CAIVerifier for ClockAccept with fn verify(_self, _cai, subject) {
  Some(@registry.CredentialVerdict::new(subject_urn=subject))
}

///|
struct ClockSigner {}

///|
impl @registry.AssertionSigner for ClockSigner with fn sign(_self, claims) {
  "mac:" + claims
}

///|
impl @registry.AssertionSigner for ClockSigner with fn verify(
  _self,
  claims,
  mac,
) {
  mac == "mac:" + claims
}

///|
fn clock_node(urn : String) -> @discovery.AgentNode {
  @discovery.AgentNode::from_frontmatter(
    urn,
    "Clock",
    NoIdentity,
    true,
    ["skill:clock"],
    [],
    [],
  )
}

///|
test "credential expiry rejects missing clock at authenticate/renew/issue_assertion" {
  let reg = @registry.TokenRegistry::new()
  let urn = "urn:agent:clock"
  let _ = @registry.TokenRegistry::register_with_validity(
    reg,
    clock_node(urn),
    ClockAccept::{ },
    now=100L,
    validity=50L,
  ) catch {
    _ => panic()
  }
  // 缺时钟的 authenticate 必须 fail-closed，带时钟正常通过
  assert_false(
    @registry.TokenRegistry::authenticate(reg, urn, "cai", ClockAccept::{ }) catch {
      _ => panic()
    },
  )
  assert_true(
    @registry.TokenRegistry::authenticate(
      reg,
      urn,
      "cai",
      ClockAccept::{ },
      now=120L,
    ) catch {
      _ => panic()
    },
  )
  // 缺时钟的 renew 必须按凭证过期拒绝
  let mut renew_expired = false
  try {
    let _ = @registry.TokenRegistry::renew(
      reg,
      urn,
      ClockAccept::{ },
      validity=50L,
    )
    panic()
  } catch {
    CredentialExpired(_) => renew_expired = true
    _ => panic()
  }
  assert_true(renew_expired)
  // 缺时钟的 issue_assertion 同样拒绝
  let mut issue_expired = false
  try {
    let _ = @registry.TokenRegistry::issue_assertion(
      reg,
      urn,
      "cai",
      ClockAccept::{ },
      ClockSigner::{ },
      session_id="s-clock",
      ttl=10L,
    )
    panic()
  } catch {
    CredentialExpired(_) => issue_expired = true
    _ => panic()
  }
  assert_true(issue_expired)
}
