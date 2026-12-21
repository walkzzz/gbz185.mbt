// GB/Z 185.3 ATR 黑盒测试（注册/生命周期/注销/鉴权/CAIVerifier 注入）

///|
struct AcceptAll {}

///|
impl @registry.CAIVerifier for AcceptAll with fn verify(_self, _cai, subject) {
  Some(@registry.CredentialVerdict::new(subject_urn=subject))
}

///|
struct DenyAll {}

///|
impl @registry.CAIVerifier for DenyAll with fn verify(_self, _cai, _subject) {
  None
}

///|
fn sample_node(urn : String) -> @discovery.AgentNode {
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
test "register assigns valid AIC and activates lifecycle (GB/Z 185.3)" {
  let reg = @registry.TokenRegistry::new()
  let aic = @registry.TokenRegistry::register(reg, sample_node("urn:agent:a"), AcceptAll::{
  }) catch {
    _ => panic()
  }
  assert_true(@identity.aic_validate(aic))
  assert_eq(@registry.TokenRegistry::state(reg, "urn:agent:a"), Some(Active))
  assert_eq(@registry.TokenRegistry::count(reg), 1)
}

///|
test "duplicate register rejected" {
  let reg = @registry.TokenRegistry::new()
  let _ = @registry.TokenRegistry::register(reg, sample_node("urn:agent:a"), AcceptAll::{
  }) catch {
    _ => panic()
  }
  let mut got = false
  try {
    let _ = @registry.TokenRegistry::register(reg, sample_node("urn:agent:a"), AcceptAll::{
    })
    panic()
  } catch {
    AlreadyRegistered(_) => got = true
    _ => panic()
  }
  assert_true(got)
}

///|
test "lifecycle lock then authenticate raises not-active" {
  let reg = @registry.TokenRegistry::new()
  let _ = @registry.TokenRegistry::register(reg, sample_node("urn:agent:a"), AcceptAll::{
  }) catch {
    _ => panic()
  }
  @registry.TokenRegistry::lock(reg, "urn:agent:a") catch {
    _ => panic()
  }
  assert_eq(@registry.TokenRegistry::state(reg, "urn:agent:a"), Some(Locked))
  let mut got = false
  try {
    let _ = @registry.TokenRegistry::authenticate(
      reg,
      "urn:agent:a",
      "caicert-001",
      AcceptAll::{ },
    )
    panic()
  } catch {
    NotActive(_) => got = true
    _ => panic()
  }
  assert_true(got)
}

///|
test "authenticate reflects injected credential verdict" {
  let reg = @registry.TokenRegistry::new()
  let node = sample_node("urn:agent:a")
  let node_with_cai = {
    ..node,
    identity: { ..node.identity, cai_ref: Some("caicert-001"), },
  }
  let _ = @registry.TokenRegistry::register(reg, node_with_cai, AcceptAll::{ }) catch {
    _ => panic()
  }
  assert_true(
    @registry.TokenRegistry::authenticate(reg, "urn:agent:a", "caicert-001", AcceptAll::{
    }) catch {
      _ => panic()
    },
  )
  assert_false(
    @registry.TokenRegistry::authenticate(reg, "urn:agent:a", "caicert-001", DenyAll::{
    }) catch {
      _ => panic()
    },
  )
}

///|
test "revoke then unregister then unknown" {
  let reg = @registry.TokenRegistry::new()
  let _ = @registry.TokenRegistry::register(reg, sample_node("urn:agent:a"), AcceptAll::{
  }) catch {
    _ => panic()
  }
  @registry.TokenRegistry::revoke(reg, "urn:agent:a") catch {
    _ => panic()
  }
  assert_eq(@registry.TokenRegistry::state(reg, "urn:agent:a"), Some(Revoked))
  @registry.TokenRegistry::unregister(reg, "urn:agent:a") catch {
    _ => panic()
  }
  assert_true(@registry.TokenRegistry::lookup(reg, "urn:agent:a") is None)
  let mut got = false
  try {
    @registry.TokenRegistry::unregister(reg, "urn:agent:a")
    panic()
  } catch {
    UnknownAgent(_) => got = true
    _ => panic()
  }
  assert_true(got)
}

///|
test "credential denied at register via CAIVerifier injection" {
  let reg = @registry.TokenRegistry::new()
  let node = sample_node("urn:agent:a")
  let node_with_cai = {
    ..node,
    identity: { ..node.identity, cai_ref: Some("caicert-001"), },
  }
  let mut got = false
  try {
    let _ = @registry.TokenRegistry::register(reg, node_with_cai, DenyAll::{ })
    panic()
  } catch {
    CredentialDenied(_) => got = true
    _ => panic()
  }
  assert_true(got)
}

///|
test "capacity guard rejects registration beyond max_entries" {
  let reg = @registry.TokenRegistry::new(max_entries=2)
  let _ = @registry.TokenRegistry::register(reg, sample_node("urn:agent:a"), AcceptAll::{
  }) catch {
    _ => panic()
  }
  let _ = @registry.TokenRegistry::register(reg, sample_node("urn:agent:b"), AcceptAll::{
  }) catch {
    _ => panic()
  }
  let mut got = false
  try {
    let _ = @registry.TokenRegistry::register(reg, sample_node("urn:agent:c"), AcceptAll::{
    })
    panic()
  } catch {
    CapacityExceeded(2) => got = true
    _ => panic()
  }
  assert_true(got)
  assert_eq(@registry.TokenRegistry::capacity(reg), 2)
}

///|
test "credential lifecycle: validity window and renewal (GB/Z 185.3)" {
  let reg = @registry.TokenRegistry::new()
  let node = sample_node("urn:agent:a")
  let node_with_cai = {
    ..node,
    identity: { ..node.identity, cai_ref: Some("caicert-001"), },
  }
  let aic = @registry.TokenRegistry::register_with_validity(
    reg,
    node_with_cai,
    AcceptAll::{ },
    now=1000L,
    validity=100L,
  ) catch {
    _ => panic()
  }
  assert_true(@identity.aic_validate(aic))
  assert_true(
    @registry.TokenRegistry::authenticate(
      reg,
      "urn:agent:a",
      "caicert-001",
      AcceptAll::{ },
      now=1050L,
    ) catch {
      _ => panic()
    },
  )
  let new_exp = @registry.TokenRegistry::renew(
    reg,
    "urn:agent:a",
    AcceptAll::{ },
    now=1050L,
    validity=200L,
  ) catch {
    _ => panic()
  }
  assert_eq(new_exp, 1250L)
  assert_true(
    @registry.TokenRegistry::authenticate(
      reg,
      "urn:agent:a",
      "caicert-001",
      AcceptAll::{ },
      now=1200L,
    ) catch {
      _ => panic()
    },
  )
  assert_false(
    @registry.TokenRegistry::authenticate(
      reg,
      "urn:agent:a",
      "caicert-001",
      AcceptAll::{ },
      now=1300L,
    ) catch {
      _ => panic()
    },
  )
  let mut exp_got = false
  try {
    let _ = @registry.TokenRegistry::renew(
      reg,
      "urn:agent:a",
      AcceptAll::{ },
      now=1300L,
      validity=100L,
    )
    panic()
  } catch {
    CredentialExpired(_) => exp_got = true
    _ => panic()
  }
  assert_true(exp_got)
}

///|
test "find_by_capability and list_active (GB/Z 185.4 ACS 联动)" {
  let reg = @registry.TokenRegistry::new()
  let _ = @registry.TokenRegistry::register(reg, sample_node("urn:agent:a"), AcceptAll::{
  }) catch {
    _ => panic()
  }
  let b = @discovery.AgentNode::from_frontmatter(
    "urn:agent:b",
    "B",
    Active,
    true,
    ["tool:net_fetch"],
    [],
    [],
  )
  let _ = @registry.TokenRegistry::register(reg, b, AcceptAll::{ }) catch {
    _ => panic()
  }
  let found = @registry.TokenRegistry::find_by_capability(
    reg,
    ["skill:demo"][:],
  )
  assert_eq(found.length(), 1)
  assert_eq(found[0].urn, "urn:agent:a")
  @registry.TokenRegistry::lock(reg, "urn:agent:a") catch {
    _ => panic()
  }
  assert_eq(
    @registry.TokenRegistry::find_by_capability(reg, ["skill:demo"][:]).length(),
    0,
  )
  assert_eq(@registry.TokenRegistry::list_active(reg).length(), 1)
}

///|
test "aic_of and ops observations (GB/Z 185.3 运维查询)" {
  let reg = @registry.TokenRegistry::new()
  let aic = @registry.TokenRegistry::register(reg, sample_node("urn:agent:a"), AcceptAll::{
  }) catch {
    _ => panic()
  }
  assert_eq(@registry.TokenRegistry::aic_of(reg, "urn:agent:a"), Some(aic))
  assert_true(
    @registry.TokenRegistry::registered_at_of(reg, "urn:agent:a") is Some(0L),
  )
  let _ = @registry.TokenRegistry::authenticate(
    reg,
    "urn:agent:a",
    "caicert-x",
    AcceptAll::{ },
    now=500L,
  ) catch {
    _ => panic()
  }
  assert_eq(
    @registry.TokenRegistry::last_seen_of(reg, "urn:agent:a"),
    Some(500L),
  )
}

///|
test "audit events record full lifecycle (GB/Z 185.3)" {
  let reg = @registry.TokenRegistry::new()
  let _ = @registry.TokenRegistry::register(reg, sample_node("urn:agent:a"), AcceptAll::{
  }) catch {
    _ => panic()
  }
  @registry.TokenRegistry::lock(reg, "urn:agent:a") catch {
    _ => panic()
  }
  @registry.TokenRegistry::revoke(reg, "urn:agent:a") catch {
    _ => panic()
  }
  @registry.TokenRegistry::unregister(reg, "urn:agent:a") catch {
    _ => panic()
  }
  let events = @registry.TokenRegistry::events(reg)
  assert_eq(events.length(), 4)
  assert_true(events[0] is Registered(_, _))
  assert_true(events[1] is Locked(_, _))
  assert_true(events[2] is Revoked(_))
  assert_true(events[3] is Unregistered(_))
  @registry.TokenRegistry::clear_events(reg)
  assert_eq(@registry.TokenRegistry::events(reg).length(), 0)
}

///|
test "aic serial space exhaustion rejects further registration (185.2 uniqueness)" {
  let reg = @registry.TokenRegistry::new(max_entries=10, aic_serial_max=3)
  for i in 0..<3 {
    let _ = @registry.TokenRegistry::register(
      reg,
      sample_node("urn:agent:\{i}"),
      AcceptAll::{ },
    ) catch {
      _ => panic()
    }
  }
  let mut exhausted = false
  try {
    let _ = @registry.TokenRegistry::register(reg, sample_node("urn:agent:x"), AcceptAll::{
    })
    panic()
  } catch {
    InvalidAic(_) => exhausted = true
    _ => panic()
  }
  assert_true(exhausted)
  assert_eq(
    @registry.TokenRegistry::aic_of(reg, "urn:agent:0"),
    Some("1.2.156.3088.1.1.1.1"),
  )
  assert_eq(
    @registry.TokenRegistry::aic_of(reg, "urn:agent:2"),
    Some("1.2.156.3088.1.1.1.3"),
  )
}

///|
test "list_active and find_by_capability return deterministic urn order" {
  let reg = @registry.TokenRegistry::new()
  for urn in ["urn:agent:c", "urn:agent:a", "urn:agent:b"] {
    let _ = @registry.TokenRegistry::register(reg, sample_node(urn), AcceptAll::{
    }) catch {
      _ => panic()
    }
  }
  let active = @registry.TokenRegistry::list_active(reg)
  assert_eq(active.map(fn(n) { n.urn }), [
    "urn:agent:a", "urn:agent:b", "urn:agent:c",
  ])
  let found = @registry.TokenRegistry::find_by_capability(reg, ["skill:demo"])
  assert_eq(found.map(fn(n) { n.urn }), [
    "urn:agent:a", "urn:agent:b", "urn:agent:c",
  ])
}

///|
/// 把「抛了什么错」收敛成一个可断言值：错误类型必须精确匹配，不许「抛了就对」。
fn rg_is_unknown(f : () -> Unit raise @registry.RegistryError) -> Bool {
  try {
    f()
    false
  } catch {
    UnknownAgent(_) => true
    _ => false
  }
}

///|
fn rg_is_not_active(f : () -> Unit raise @registry.RegistryError) -> Bool {
  try {
    f()
    false
  } catch {
    NotActive(_) => true
    _ => false
  }
}

///|
test "registry: 未注册主体在 lock/unlock/revoke/unregister/renew/authenticate 一律 UnknownAgent" {
  let reg = @registry.TokenRegistry::new()
  let absent = "urn:agent:absent"
  assert_true(
    rg_is_unknown(fn() raise @registry.RegistryError {
      @registry.TokenRegistry::lock(reg, absent)
    }),
  )
  assert_true(
    rg_is_unknown(fn() raise @registry.RegistryError {
      @registry.TokenRegistry::unlock(reg, absent)
    }),
  )
  assert_true(
    rg_is_unknown(fn() raise @registry.RegistryError {
      @registry.TokenRegistry::revoke(reg, absent)
    }),
  )
  assert_true(
    rg_is_unknown(fn() raise @registry.RegistryError {
      @registry.TokenRegistry::unregister(reg, absent)
    }),
  )
  assert_true(
    rg_is_unknown(fn() raise @registry.RegistryError {
      let _ = @registry.TokenRegistry::renew(
        reg,
        absent,
        AcceptAll::{ },
        now=5L,
      )
    }),
  )
  assert_true(
    rg_is_unknown(fn() raise @registry.RegistryError {
      let _ = @registry.TokenRegistry::authenticate(
        reg,
        absent,
        "cai:x",
        AcceptAll::{ },
        now=5L,
      )
    }),
  )
}

///|
test "registry: 已吊销主体的 lock/renew/authenticate 判 NotActive（不是静默成功）" {
  let reg = @registry.TokenRegistry::new()
  let urn = "urn:agent:revoked-arm"
  let _ = @registry.TokenRegistry::register(reg, sample_node(urn), AcceptAll::{
  }) catch {
    _ => panic()
  }
  let _ = @registry.TokenRegistry::revoke(reg, urn) catch { _ => panic() }
  assert_true(
    rg_is_not_active(fn() raise @registry.RegistryError {
      @registry.TokenRegistry::lock(reg, urn)
    }),
  )
  assert_true(
    rg_is_not_active(fn() raise @registry.RegistryError {
      let _ = @registry.TokenRegistry::renew(reg, urn, AcceptAll::{ }, now=5L)
    }),
  )
  assert_true(
    rg_is_not_active(fn() raise @registry.RegistryError {
      let _ = @registry.TokenRegistry::authenticate(
        reg,
        urn,
        "cai:x",
        AcceptAll::{ },
        now=5L,
      )
    }),
  )
}
