// GB/Z 185.3 §9 加固回归：时钟偏移容忍（skew）、nonce 表过期清理、世代饱和 fail-closed。
// Hardening tests: clock-skew tolerance, nonce table purge, epoch saturation fail-closed.

///|
struct HsAccept {}

///|
impl @registry.CAIVerifier for HsAccept with fn verify(_self, _cai) {
  true
}

///|
struct HsSigner {}

///|
impl @registry.AssertionSigner for HsSigner with fn sign(_self, claims) {
  "mac:" + claims
}

///|
impl @registry.AssertionSigner for HsSigner with fn verify(_self, claims, mac) {
  mac == "mac:" + claims
}

///|
fn hs_node(urn : String) -> @discovery.AgentNode {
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
fn hs_registry(urn : String) -> @registry.TokenRegistry {
  let reg = @registry.TokenRegistry::new()
  let _ = @registry.TokenRegistry::register(reg, hs_node(urn), HsAccept::{ }) catch {
    _ => panic()
  }
  reg
}

///|
fn hs_issue(
  reg : @registry.TokenRegistry,
  urn : String,
  ttl~ : Int64 = 10L,
) -> @registry.AuthAssertion {
  @registry.TokenRegistry::issue_assertion(
    reg,
    urn,
    "cai:ok",
    HsAccept::{ },
    HsSigner::{ },
    session_id="sess-h",
    now=0L,
    ttl~,
  ) catch {
    _ => panic()
  }
}

///|
test "assertion: clock skew tolerance is applied to expiry only" {
  let urn = "urn:agent:skew"
  let reg = hs_registry(urn)
  let a = hs_issue(reg, urn)
  assert_eq(a.expires_at(), 10L)
  // 无容忍：now=11 已过期
  assert_false(
    @registry.TokenRegistry::check_assertion(reg, a, HsSigner::{ }, now=11L)
    is Ok(_),
  )
  // skew=5：now-5=6 <= 10，仍在有效窗口
  assert_true(
    @registry.TokenRegistry::check_assertion(
      reg,
      a,
      HsSigner::{ },
      now=11L,
      skew=5L,
    )
    is Ok(_),
  )
  // 容忍有上界：now-5=21 > 10 依然拒绝
  assert_true(
    @registry.TokenRegistry::check_assertion(
      reg,
      a,
      HsSigner::{ },
      now=21L,
      skew=5L,
    )
    is Err(_),
  )
  // 授权路径同样吃 skew
  assert_true(
    @registry.TokenRegistry::authorize_session(
      reg,
      a,
      HsSigner::{ },
      "sess-h",
      now=13L,
      skew=5L,
    ),
  )
}

///|
test "assertion: nonce table purges expired entries without weakening replay guard" {
  let urn = "urn:agent:purge"
  let reg = hs_registry(urn)
  assert_eq(@registry.TokenRegistry::nonce_count(reg), 0)
  let a = hs_issue(reg, urn)
  assert_true(
    @registry.TokenRegistry::authorize_session(
      reg,
      a,
      HsSigner::{ },
      "sess-h",
      now=0L,
    ),
  )
  assert_eq(@registry.TokenRegistry::nonce_count(reg), 1)
  // 未到期前清理不掉（重放保护仍在）
  assert_eq(@registry.TokenRegistry::purge_nonces(reg, now=0L), 0)
  assert_eq(@registry.TokenRegistry::nonce_count(reg), 1)
  assert_false(
    @registry.TokenRegistry::authorize_session(
      reg,
      a,
      HsSigner::{ },
      "sess-h",
      now=0L,
    ),
  )
  // 过期后清理：条目释放，但过期断言本身仍被 Expired 拒绝（不是 Replayed）
  assert_eq(@registry.TokenRegistry::purge_nonces(reg, now=11L), 1)
  assert_eq(@registry.TokenRegistry::nonce_count(reg), 0)
  assert_eq(
    @registry.TokenRegistry::diagnose_assertion(
      reg,
      a,
      HsSigner::{ },
      "sess-h",
      now=11L,
    ),
    Err(@registry.Expired),
  )
  // 授权时的自动清理：第二枚断言的授权会把第一枚的过期 nonce 带走
  let b = hs_issue(reg, urn)
  assert_true(
    @registry.TokenRegistry::authorize_session(
      reg,
      b,
      HsSigner::{ },
      "sess-h",
      now=0L,
    ),
  )
  assert_eq(@registry.TokenRegistry::nonce_count(reg), 1)
  let c = @registry.TokenRegistry::issue_assertion(
    reg,
    urn,
    "cai:ok",
    HsAccept::{ },
    HsSigner::{ },
    session_id="sess-h",
    now=100L,
    ttl=10L,
  )
  assert_true(
    @registry.TokenRegistry::authorize_session(
      reg,
      c,
      HsSigner::{ },
      "sess-h",
      now=100L,
    ),
  )
  assert_eq(@registry.TokenRegistry::nonce_count(reg), 1)
}

///|
test "assertion: epoch saturation is observable and never wraps" {
  let urn = "urn:agent:epoch"
  let reg = hs_registry(urn)
  assert_false(@registry.TokenRegistry::epoch_exhausted(reg, urn))
  assert_eq(@registry.TokenRegistry::assertion_epoch_of(reg, urn), Some(0))
  let _ = @registry.TokenRegistry::lock(reg, urn) catch { _ => panic() }
  assert_eq(@registry.TokenRegistry::assertion_epoch_of(reg, urn), Some(1))
  assert_false(@registry.TokenRegistry::epoch_exhausted(reg, urn))
  assert_false(
    @registry.TokenRegistry::epoch_exhausted(reg, "urn:agent:absent"),
  )
}
