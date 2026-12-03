// GB/Z 185.3 §7.2 身份更新 / §7.3 解锁 / §8.4a 原因代码 黑盒测试

///|
struct UpdateAcceptAll {}

///|
impl @registry.CAIVerifier for UpdateAcceptAll with fn verify(_self, _cai) {
  true
}

///|
struct UpdateDenyAll {}

///|
impl @registry.CAIVerifier for UpdateDenyAll with fn verify(_self, _cai) {
  false
}

///|
fn upd_node(urn : String, caps : Array[String]) -> @discovery.AgentNode {
  @discovery.AgentNode::from_frontmatter(
    urn,
    urn,
    @identity.NoIdentity,
    true,
    caps,
    [],
    [],
  )
}

///|
test "update keeps AIC and state, replaces snapshot, logs Updated" {
  let reg = @registry.TokenRegistry::new()
  let aic = @registry.TokenRegistry::register(
    reg,
    upd_node("urn:agent:a", ["skill:demo"]),
    UpdateAcceptAll::{ },
  ) catch {
    _ => panic()
  }
  @registry.TokenRegistry::update(
    reg,
    "urn:agent:a",
    upd_node("urn:agent:a", ["skill:v2"]),
    UpdateAcceptAll::{ },
  ) catch {
    _ => panic()
  }
  // AIC 保持不变（§7.2b）
  assert_eq(@registry.TokenRegistry::aic_of(reg, "urn:agent:a"), Some(aic))
  assert_eq(
    @registry.TokenRegistry::state(reg, "urn:agent:a"),
    Some(@identity.Active),
  )
  // 节点快照已更新
  match @registry.TokenRegistry::lookup(reg, "urn:agent:a") {
    Some(node) => assert_eq(node.acs.capabilities, ["skill:v2"])
    None => panic()
  }
  // 日志记录（§7.2c）
  let events = @registry.TokenRegistry::events(reg)
  assert_eq(events.length(), 2)
  assert_true(events[1] is @registry.Updated(_))
}

///|
test "update with denied CAI raises and keeps old snapshot" {
  let reg = @registry.TokenRegistry::new()
  let _ = @registry.TokenRegistry::register(
    reg,
    upd_node("urn:agent:a", ["skill:demo"]),
    UpdateAcceptAll::{ },
  ) catch {
    _ => panic()
  }
  let base = upd_node("urn:agent:a", ["skill:v2"])
  let node_cai : @discovery.AgentNode = {
    ..base,
    identity: { ..base.identity, cai_ref: Some("cai-bad"), },
  }
  let mut got = false
  try {
    let _ = @registry.TokenRegistry::update(reg, "urn:agent:a", node_cai, UpdateDenyAll::{
    })
    panic()
  } catch {
    @registry.CredentialDenied(_) => got = true
    _ => panic()
  }
  assert_true(got)
  match @registry.TokenRegistry::lookup(reg, "urn:agent:a") {
    Some(node) => assert_eq(node.acs.capabilities, ["skill:demo"])
    None => panic()
  }
}

///|
test "lock then unlock records reason codes and restores Active" {
  let reg = @registry.TokenRegistry::new()
  let _ = @registry.TokenRegistry::register(
    reg,
    upd_node("urn:agent:a", ["skill:demo"]),
    UpdateAcceptAll::{ },
  ) catch {
    _ => panic()
  }
  @registry.TokenRegistry::lock(reg, "urn:agent:a", reason="policy_violation") catch {
    _ => panic()
  }
  @registry.TokenRegistry::unlock(reg, "urn:agent:a", reason="review_cleared") catch {
    _ => panic()
  }
  assert_eq(
    @registry.TokenRegistry::state(reg, "urn:agent:a"),
    Some(@identity.Active),
  )
  let events = @registry.TokenRegistry::events(reg)
  assert_eq(events.length(), 3)
  // 原因代码可审计（§8.4a）
  match events[1] {
    @registry.Locked(u, r) => {
      assert_eq(u, "urn:agent:a")
      assert_eq(r, "policy_violation")
    }
    _ => panic()
  }
  match events[2] {
    @registry.Unlocked(u, r) => {
      assert_eq(u, "urn:agent:a")
      assert_eq(r, "review_cleared")
    }
    _ => panic()
  }
}

///|
test "unlock on non-locked entry raises not-active" {
  let reg = @registry.TokenRegistry::new()
  let _ = @registry.TokenRegistry::register(
    reg,
    upd_node("urn:agent:a", ["skill:demo"]),
    UpdateAcceptAll::{ },
  ) catch {
    _ => panic()
  }
  let mut got = false
  try {
    let _ = @registry.TokenRegistry::unlock(reg, "urn:agent:a")
    panic()
  } catch {
    @registry.NotActive(_) => got = true
    _ => panic()
  }
  assert_true(got)
}

///|
test "update on unknown or revoked entry is rejected" {
  let reg = @registry.TokenRegistry::new()
  let mut unknown = false
  try {
    let _ = @registry.TokenRegistry::update(
      reg,
      "urn:agent:x",
      upd_node("urn:agent:x", []),
      UpdateAcceptAll::{ },
    )
    panic()
  } catch {
    @registry.UnknownAgent(_) => unknown = true
    _ => panic()
  }
  assert_true(unknown)
  let _ = @registry.TokenRegistry::register(
    reg,
    upd_node("urn:agent:a", ["skill:demo"]),
    UpdateAcceptAll::{ },
  ) catch {
    _ => panic()
  }
  @registry.TokenRegistry::revoke(reg, "urn:agent:a") catch {
    _ => panic()
  }
  let mut not_active = false
  try {
    let _ = @registry.TokenRegistry::update(
      reg,
      "urn:agent:a",
      upd_node("urn:agent:a", ["skill:v2"]),
      UpdateAcceptAll::{ },
    )
    panic()
  } catch {
    @registry.NotActive(_) => not_active = true
    _ => panic()
  }
  assert_true(not_active)
}

///|
test "unlock on unknown entry raises unknown-agent" {
  let reg = @registry.TokenRegistry::new()
  let mut got = false
  try {
    let _ = @registry.TokenRegistry::unlock(reg, "urn:agent:x")
    panic()
  } catch {
    @registry.UnknownAgent(_) => got = true
    _ => panic()
  }
  assert_true(got)
}
