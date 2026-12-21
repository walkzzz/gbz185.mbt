// 注册入口的标准身份码接线（GB/Z 185.2 §5）：生成码必须能被本栈解析器接受，
// 外部正式码必须能原样接入。对应组委会 2026-12-21 驳回点「标准身份码没有接入注册流程」。

///|
test "register mints an AIC the stack's own standard-form parser accepts" {
  let reg = @registry.TokenRegistry::new()
  let aic = @registry.TokenRegistry::register(reg, sample_node("urn:agent:a"), AcceptAll::{
  }) catch {
    _ => panic()
  }
  // 标准形态：1.2.156.3088.<版本>.<服务方>.<请求方>.<本体序列>
  assert_eq(aic, "1.2.156.3088.1.1.1.1")
  match @identity.aic_parse(aic) {
    Some(c) => {
      assert_eq(c.version, "1")
      assert_eq(c.service_provider, "1")
      assert_eq(c.registration_requester, "1")
      assert_eq(c.ontology_serial, "1")
      assert_true(c.instance_serial is None)
    }
    None => panic() // 0.15.0 及以前：生成的码在这里解析失败，正是被驳回的那条
  }
}

///|
test "allocated serial uses 1~Z arcs so it survives the decimal boundary" {
  let reg = @registry.TokenRegistry::new(max_entries=16)
  let mut last = ""
  for i in 0..<10 {
    last = @registry.TokenRegistry::register(
      reg,
      sample_node("urn:agent:\{i}"),
      AcceptAll::{ },
    ) catch {
      _ => panic()
    }
  }
  // 第 10 个序号不能写成 "10"（段字符集是 1~Z，不含 '0'），改用 35 进制的 "A"
  assert_eq(last, "1.2.156.3088.1.1.1.A")
  match @identity.aic_parse(last) {
    Some(c) => assert_eq(c.ontology_serial, "A")
    None => panic()
  }
}

///|
test "register_with_aic admits an externally issued standard-form code" {
  let reg = @registry.TokenRegistry::new()
  // GB/Z 185.2 附录 C 示例码：版本 1 / 服务方 1 / 请求方 34C2 / 本体 478BDF / 实例 3GF546
  let issued = "1.2.156.3088.1.1.34C2.478BDF.3GF546"
  @registry.TokenRegistry::register_with_aic(
    reg,
    sample_node("urn:agent:ext"),
    AcceptAll::{ },
    aic=issued,
  ) catch {
    _ => panic()
  }
  assert_eq(@registry.TokenRegistry::aic_of(reg, "urn:agent:ext"), Some(issued))
  assert_true(@registry.TokenRegistry::is_registered(reg, "urn:agent:ext"))
}

///|
test "register_with_aic rejects codes outside the standard form" {
  let reg = @registry.TokenRegistry::new()
  // 历史示意段：本栈自己过去生成的码，必须被拒（否则「接入了标准码」仍是空话）
  let mut legacy_rejected = false
  try {
    @registry.TokenRegistry::register_with_aic(
      reg,
      sample_node("urn:agent:legacy"),
      AcceptAll::{ },
      aic="1.2.156.185.2.1.1",
    )
    panic()
  } catch {
    InvalidAic(_) => legacy_rejected = true
    _ => panic()
  }
  assert_true(legacy_rejected)
  let mut tail_dot_rejected = false
  try {
    @registry.TokenRegistry::register_with_aic(
      reg,
      sample_node("urn:agent:dot"),
      AcceptAll::{ },
      aic="1.2.156.3088.1.1.34C2.478BDF.",
    )
    panic()
  } catch {
    InvalidAic(_) => tail_dot_rejected = true
    _ => panic()
  }
  assert_true(tail_dot_rejected)
  assert_false(@registry.TokenRegistry::is_registered(reg, "urn:agent:legacy"))
}

///|
test "one AIC cannot be bound to two subjects (185.2 unique identity)" {
  let reg = @registry.TokenRegistry::new()
  let issued = "1.2.156.3088.1.1.34C2.478BDF.3GF546"
  @registry.TokenRegistry::register_with_aic(
    reg,
    sample_node("urn:agent:first"),
    AcceptAll::{ },
    aic=issued,
  ) catch {
    _ => panic()
  }
  let mut refused = false
  try {
    @registry.TokenRegistry::register_with_aic(
      reg,
      sample_node("urn:agent:second"),
      AcceptAll::{ },
      aic=issued,
    )
    panic()
  } catch {
    InvalidAic(msg) => refused = msg.contains("already bound")
    _ => panic()
  }
  assert_true(refused)
  assert_eq(
    @registry.TokenRegistry::aic_of(reg, "urn:agent:first"),
    Some(issued),
  )
  assert_false(@registry.TokenRegistry::is_registered(reg, "urn:agent:second"))
}

///|
test "external AIC does not consume the local allocation serial" {
  let reg = @registry.TokenRegistry::new()
  @registry.TokenRegistry::register_with_aic(
    reg,
    sample_node("urn:agent:ext"),
    AcceptAll::{ },
    aic="1.2.156.3088.1.1.34C2.478BDF.3GF546",
  ) catch {
    _ => panic()
  }
  let minted = @registry.TokenRegistry::register(
    reg,
    sample_node("urn:agent:own"),
    AcceptAll::{ },
  ) catch {
    _ => panic()
  }
  // 外部码不占本段序号：自建码仍是本段第一个，不出现「借了一个号」的空洞
  assert_eq(minted, "1.2.156.3088.1.1.1.1")
}

///|
test "custom provider/requester segments are honored, illegal ones fail closed" {
  let reg = @registry.TokenRegistry::new(
    aic_provider="34C2",
    aic_requester="478BDF",
  )
  let aic = @registry.TokenRegistry::register(
    reg,
    sample_node("urn:agent:seg"),
    AcceptAll::{ },
  ) catch {
    _ => panic()
  }
  assert_eq(aic, "1.2.156.3088.1.34C2.478BDF.1")
  // 段里出现 '0'（不在 1~Z 字符集）时必须拒绝，且退回刚取的序号
  let bad = @registry.TokenRegistry::new(max_entries=8, aic_provider="0")
  let mut rejected = false
  try {
    let _ = @registry.TokenRegistry::register(
      bad,
      sample_node("urn:agent:bad"),
      AcceptAll::{ },
    )
    panic()
  } catch {
    InvalidAic(_) => rejected = true
    _ => panic()
  }
  assert_true(rejected)
  assert_eq(@registry.TokenRegistry::count(bad), 0)
}
