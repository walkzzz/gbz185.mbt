// 0.13.6：AIP 域 codec 的「类型判死」与两个响应报文的往返（此前无调用点）。

///|
/// 用一个最小合法信封骨架做底，便于逐字段替换成非法值。
fn codec_env(kind : String) -> Json {
  {
    "envelope_version": "1",
    "protocol": "aip",
    "sender_urn": "urn:agent:a",
    "recipient_urn": "urn:agent:b",
    "seq": 1.0,
    "timestamp": 0.0,
    "kind": kind,
    "payload": {},
  }
}

///|
/// 取出对象字段（Json 无索引操作，黑盒侧统一走 match）。
fn field_of(j : Json, key : String) -> Json {
  match j {
    Object(fields) =>
      match fields.get(key) {
        Some(v) => v
        None => panic()
      }
    _ => panic()
  }
}

///|
/// 造一个最小可序列化节点（只填 from_json/to_json 关心的字段）。
fn codec_node(urn : String) -> @discovery.AgentNode {
  {
    urn,
    display_name: urn,
    identity: {
      aic: "aic:1",
      identity_status: Active,
      cai_ref: None,
      registered_at: None,
    },
    acs: @capability.AgentCapabilitySet::empty(),
    discoverable: true,
    endpoint: None,
    description: None,
  }
}

///|
test "aip codec: 未知 kind 必须按 BadValue(\"kind\") 判死，不得落成默认类型" {
  // 枚举之外的字符串（含大小写变体）一律拒绝：若被静默映射成某个成员，
  // 一条伪造报文就能改变接收方的处理分支。
  for bad in ["bogus", "Event", "", "task-request"] {
    let got = try {
      let _ = @aip.AipEnvelope::from_json(codec_env(bad))
      "parsed"
    } catch {
      BadValue(field, _) => field
      _ => "other"
    }
    assert_eq(got, "kind")
  }
  // 正向对照：合法 kind 必须解析成功，证明上面的拒绝来自 kind 而不是骨架本身
  let ok = try {
    let env = @aip.AipEnvelope::from_json(codec_env("event"))
    env.kind
  } catch {
    _ => panic()
  }
  assert_eq(ok, Event)
}

///|
test "aip codec: DiscoverResponse 往返保留节点与顺序" {
  let resp : @aip.DiscoverResponse = {
    nodes: [codec_node("urn:agent:da"), codec_node("urn:agent:db")],
  }
  let json = @aip.DiscoverResponse::to_json(resp)
  // 序列化侧必须是数组而非对象/单值：接收方按数组遍历
  assert_true(field_of(json, "nodes") is Array(_))
  let back = @aip.DiscoverResponse::from_json(json) catch {
    _ => panic()
  }
  assert_eq(back.nodes.length(), 2)
  assert_eq(back.nodes[0].urn, "urn:agent:da")
  assert_eq(back.nodes[1].urn, "urn:agent:db")
  // 空响应也必须编码成空数组而不是省略键
  let empty : @aip.DiscoverResponse = { nodes: [] }
  let empty_json = @aip.DiscoverResponse::to_json(empty)
  assert_true(field_of(empty_json, "nodes") is Array(_))
  let empty_back = @aip.DiscoverResponse::from_json(empty_json) catch {
    _ => panic()
  }
  assert_eq(empty_back.nodes.length(), 0)
}

///|
test "aip codec: RegisterResponse 的两个可空字段按显式 null 编码" {
  let accepted : @aip.RegisterResponse = {
    accepted: true,
    aic: Some("aic:abc"),
    reason: None,
  }
  let j1 = @aip.RegisterResponse::to_json(accepted)
  assert_eq(field_of(j1, "aic"), Json::string("aic:abc"))
  assert_eq(field_of(j1, "reason"), Json::null())
  // 拒绝侧：aic 缺省但 reason 有值——两个可空字段互不顶替
  let rejected : @aip.RegisterResponse = {
    accepted: false,
    aic: None,
    reason: Some("cai rejected"),
  }
  let j2 = @aip.RegisterResponse::to_json(rejected)
  assert_eq(field_of(j2, "aic"), Json::null())
  assert_eq(field_of(j2, "reason"), Json::string("cai rejected"))
}

///|
test "aip content: 非对象负载必须在解字段之前按 BadType(\"message\") 判死" {
  let got = try {
    let _ = @aip.AipContentMessage::from_json(Json::string("not-an-object"))
    "parsed"
  } catch {
    BadType(field, _) => field
    _ => "other"
  }
  assert_eq(got, "message")
}
