// registry 访问器与凭证续期的「缺省」分支（0.13.4）：
// 未知 URN 一律 None（不是空串/0——调用方会把默认值当真实数据）；
// 无凭证（cai_ref=None）与无期限（expires_at=None）的登记项续期时不得误判为拒绝。

///|
test "accessors return None for unknown urn instead of empty defaults" {
  let reg = @registry.TokenRegistry::new()
  let urn = "urn:agent:acc_known"
  let _ = @registry.TokenRegistry::register(reg, sample_node(urn), AcceptAll::{
  }) catch {
    _ => panic()
  }
  // 未登记的 URN：四个访问器都必须显式返回 None
  assert_true(reg.state("urn:agent:acc_missing") is None)
  assert_true(reg.registered_at_of("urn:agent:acc_missing") is None)
  assert_true(reg.last_seen_of("urn:agent:acc_missing") is None)
  assert_true(reg.aic_of("urn:agent:acc_missing") is None)
  // 正向对照：已登记的 URN 必须拿得到值，否则上面的 None 可能来自「全都查不到」
  assert_true(reg.state(urn) is Some(_))
  assert_true(reg.registered_at_of(urn) is Some(_))
  assert_true(reg.last_seen_of(urn) is Some(_))
  assert_true(reg.aic_of(urn) is Some(_))
}

///|
test "credential verdict exposes issuer urn for downstream binding" {
  let v = @registry.CredentialVerdict::new(
    subject_urn="urn:agent:acc_a",
    issuer_urn="urn:agent:acc_ca",
    fingerprint="fp",
  )
  assert_eq(v.subject_urn(), "urn:agent:acc_a")
  assert_eq(v.issuer_urn(), "urn:agent:acc_ca")
}

///|
test "renew accepts entry without credential and without prior expiry" {
  let reg = @registry.TokenRegistry::new()
  let urn = "urn:agent:acc_nocred"
  // 无 CAI（NoIdentity）且 validity=0 → cai_ref / expires_at 两个字段都是 None
  let _ = @registry.TokenRegistry::register(reg, sample_node(urn), AcceptAll::{
  }) catch {
    _ => panic()
  }
  let exp = @registry.TokenRegistry::renew(
    reg,
    urn,
    AcceptAll::{ },
    now=100L,
    validity=50L,
  ) catch {
    _ => panic()
  }
  assert_eq(exp, 150L)
  // 续期后必须留下 CredentialRenewed 事件与新的 last_seen
  let events = reg.events()
  let last = events[events.length() - 1]
  assert_true(last is CredentialRenewed(_))
  assert_eq(reg.last_seen_of(urn), Some(100L))
}
