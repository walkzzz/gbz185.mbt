// GB/Z 185.2 身份管理黑盒测试（AIC 编码结构 / wire 往返 / 状态 wire 映射）

///|
test "aic_validate accepts dotted OIDs with digit or letter arcs (GB/Z 185.2 §5.1, case-insensitive)" {
  assert_true(@identity.aic_validate("1.2.156.185.2.1.42"))
  assert_true(@identity.aic_validate("1.2"))
  assert_false(@identity.aic_validate("1"))
  assert_false(@identity.aic_validate(""))
  assert_false(@identity.aic_validate("1.2..3"))
  // §5.1：每位标识符 0~9 或 A~Z，字母不区分大小写（0.2.x 曾误拒字母，0.3.0 修正）
  assert_true(@identity.aic_validate("1.2.x.3"))
  assert_true(@identity.aic_validate("1.2.X.3"))
  assert_true(@identity.aic_validate("1.2.156.3088.1.1.34C2.478BDF.3GF546"))
  assert_false(@identity.aic_validate("1.2.3."))
  assert_false(@identity.aic_validate("1. 2.3"))
  assert_true(@identity.aic_has_stack_prefix("1.2.156.185.2.1.42"))
  assert_false(@identity.aic_has_stack_prefix("1.2.999.1"))
}

///|
test "aic_parse accepts the standard Appendix C example" {
  match @identity.aic_parse("1.2.156.3088.1.1.34C2.478BDF.3GF546") {
    Some(c) => {
      assert_eq(c.version, "1")
      assert_eq(c.service_provider, "1")
      assert_eq(c.registration_requester, "34C2")
      assert_eq(c.ontology_serial, "478BDF")
      assert_eq(c.instance_serial, Some("3GF546"))
    }
    None => panic()
  }
}

///|
test "aic_parse accepts the ontology-self form with instance serial 0" {
  match @identity.aic_parse("1.2.156.3088.1.1.34C2.478BDF.0") {
    Some(c) => assert_eq(c.instance_serial, Some("0"))
    None => panic()
  }
}

///|
test "aic_parse accepts 8-arc form without instance serial" {
  match @identity.aic_parse("1.2.156.3088.1.A.34C2.478BDF") {
    Some(c) => {
      assert_eq(c.instance_serial, None)
      assert_eq(c.service_provider, "A")
    }
    None => panic()
  }
}

///|
test "aic_parse is case-insensitive on letter arcs" {
  match @identity.aic_parse("1.2.156.3088.1.1.34c2.478bdf.3gf546") {
    Some(c) => assert_eq(c.registration_requester, "34c2")
    None => panic()
  }
}

///|
test "aic_parse rejects non-standard prefix and arc-count/length violations" {
  // 本栈示意段前缀：骨架合法但非标准形态
  assert_true(@identity.aic_validate("1.2.156.185.2.1.42"))
  assert_true(@identity.aic_parse("1.2.156.185.2.1.42") is None)
  // 非标准前缀 / 弧数错误
  assert_true(
    @identity.aic_parse("1.2.156.3089.1.1.34C2.478BDF.3GF546") is None,
  )
  assert_false(@identity.aic_parse("1.2.156.3088.1.1.34C2.478BDF") is None) // 8 弧为合法形态
  assert_true(@identity.aic_parse("1.2.156.3088.1.1.34C2") is None)
  assert_true(
    @identity.aic_parse("1.2.156.3088.1.1.34C2.478BDF.3GF546.X") is None,
  )
  // 版本 0 不在 1~Z 标识范围
  assert_true(
    @identity.aic_parse("1.2.156.3088.0.1.34C2.478BDF.3GF546") is None,
  )
  // 服务方/请求方超 6 位、序列号超 9 位
  assert_true(
    @identity.aic_parse("1.2.156.3088.1.1234567.34C2.478BDF.3GF546") is None,
  )
  assert_true(
    @identity.aic_parse("1.2.156.3088.1.1.34C2.478BDF.0123456789") is None,
  )
}

///|
test "identity wire roundtrip preserves all fields" {
  let id = @identity.AgentIdentity::{
    aic: "1.2.156.185.2.1.42",
    identity_status: Active,
    cai_ref: Some("caicert-001"),
    registered_at: Some(100L),
  }
  let back = @identity.AgentIdentity::from_json(id.to_json()) catch {
    _ => panic()
  }
  assert_eq(back, id)
}

///|
test "identity wire roundtrip with None optionals" {
  let id = @identity.AgentIdentity::{
    aic: "",
    identity_status: NoIdentity,
    cai_ref: None,
    registered_at: None,
  }
  let back = @identity.AgentIdentity::from_json(id.to_json()) catch {
    _ => panic()
  }
  assert_eq(back, id)
}

///|
test "aic_parse rejects trailing dot, internal empty arc, multi-digit version and zero-ish instance serial" {
  // 尾部点：点计数与段数相等 → 拒绝
  assert_true(@identity.aic_parse("1.2.156.3088.1.1.34C2.478BDF.") is None)
  // 内部空段
  assert_true(@identity.aic_parse("1.2.156.3088.1..34C2.478BDF.0") is None)
  // 版本须恰好 1 位
  assert_true(
    @identity.aic_parse("1.2.156.3088.12.1.34C2.478BDF.3GF546") is None,
  )
  // 实例序列号 "00"：既非特定字符 "0" 也不在 1~Z 标识空间
  assert_true(@identity.aic_parse("1.2.156.3088.1.1.34C2.478BDF.00") is None)
}

///|
test "identity_status wire mapping includes unknown rejection" {
  assert_eq(@identity.IdentityStatus::to_wire(Active), "active")
  assert_true(@identity.IdentityStatus::from_wire("banned") is None)
  assert_true(@identity.IdentityStatus::from_wire("locked") is Some(Locked))
}

///|
test "agent identity from_json rejects unknown status wire value" {
  let mut bad = ""
  try {
    let _ = @identity.AgentIdentity::from_json({
      "aic": "1.2.156.3088.1.1.34C2.478BDF.1",
      "identity_status": "weird",
      "cai_ref": null,
      "registered_at": null,
    })
    panic()
  } catch {
    BadValue(field, _) => bad = field
    _ => panic()
  }
  assert_eq(bad, "identity_status")
}

///|
test "aic_parse rejects trailing dot after the last arc" {
  assert_true(@identity.aic_parse("1.2.156.3088.1.1.34C2.478BDF.") is None)
}

///|
/// 尾点必须拒：`split` 会丢掉尾部空段，靠「点数 == 段数」把「以 '.' 结尾」恢复出来。
/// A trailing dot must be rejected: split drops the empty tail, so the dot count
/// restores the "must not end with '.'" rule.
test "aic_parse rejects a trailing dot that split would otherwise swallow" {
  assert_true(@identity.aic_parse("1.2.156.3088.1.1.34C2.478BDF.") is None)
  // 对照：去掉尾点的同一串是合法形态，不允许被上面的判定误伤。
  assert_false(@identity.aic_parse("1.2.156.3088.1.1.34C2.478BDF") is None)
}
