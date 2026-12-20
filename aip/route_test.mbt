// GB/Z 185.6 AIP 路由黑盒测试（classify/路由表/resolve 三分支/群组扇出）

///|
test "route target classify: group / unicast / unknown" {
  assert_true(
    @aip.RouteTarget::classify("urn:agent:group:ops", @wire.group_urn_prefix())
    is Group(_),
  )
  assert_true(
    @aip.RouteTarget::classify("urn:agent:b", @wire.group_urn_prefix())
    is Unicast(_),
  )
  assert_true(
    @aip.RouteTarget::classify("mailto:x", @wire.group_urn_prefix()) is Unknown,
  )
}

///|
test "route table: group membership join/leave idempotent" {
  let table = @aip.RouteTable::new()
  @aip.RouteTable::join(table, "urn:agent:group:ops", "urn:agent:a")
  @aip.RouteTable::join(table, "urn:agent:group:ops", "urn:agent:a")
  @aip.RouteTable::join(table, "urn:agent:group:ops", "urn:agent:b")
  assert_eq(@aip.RouteTable::members(table, "urn:agent:group:ops").length(), 2)
  assert_true(
    @aip.RouteTable::leave(table, "urn:agent:group:ops", "urn:agent:a"),
  )
  assert_false(
    @aip.RouteTable::leave(table, "urn:agent:group:ops", "urn:agent:a"),
  )
  assert_eq(@aip.RouteTable::members(table, "urn:agent:group:ops").length(), 1)
  assert_eq(@aip.RouteTable::group_count(table), 1)
}

///|
test "route resolve: fanout / direct / reject branches" {
  let table = @aip.RouteTable::new()
  @aip.RouteTable::join(table, "urn:agent:group:ops", "urn:agent:a")
  @aip.RouteTable::join(table, "urn:agent:group:ops", "urn:agent:b")
  @aip.RouteTable::add_peer(table, "urn:agent:c", "tcp://127.0.0.1:9000")
  match @aip.RouteTable::resolve(table, "urn:agent:group:ops") {
    Fanout(members) => assert_eq(members.length(), 2)
    _ => panic()
  }
  match @aip.RouteTable::resolve(table, "urn:agent:c") {
    Direct(urn) => assert_eq(urn, "urn:agent:c")
    _ => panic()
  }
  match @aip.RouteTable::resolve(table, "urn:agent:unknown") {
    Reject(_) => ()
    _ => panic()
  }
  match @aip.RouteTable::resolve(table, "urn:agent:group:empty") {
    Reject(_) => ()
    _ => panic()
  }
  match @aip.RouteTable::resolve(table, "mailto:x") {
    Reject(_) => ()
    _ => panic()
  }
}

///|
test "fanout: group envelope expands per member with fields preserved" {
  let base = @aip.AipEnvelope::from_json({
    "envelope_version": "1",
    "protocol": "aip",
    "sender_urn": "urn:agent:sender",
    "recipient_urn": "urn:agent:group:ops",
    "seq": 7.0,
    "timestamp": 0.0,
    "kind": "task_request",
    "payload": "p",
  }) catch {
    _ => panic()
  }
  let out = @aip.fanout(base, ["urn:agent:a", "urn:agent:b"][:])
  assert_eq(out.length(), 2)
  assert_eq(out[0].recipient_urn, "urn:agent:a")
  assert_eq(out[1].recipient_urn, "urn:agent:b")
  assert_eq(out[0].seq, 7L)
  assert_eq(out[1].sender_urn, "urn:agent:sender")
  // 扇出信封仍可 wire 往返
  for env in out {
    let back = @aip.AipEnvelope::from_json(env.to_json()) catch { _ => panic() }
    assert_eq(back, env)
  }
}

///|
test "fanout excludes the sender (GB/Z 185.6 §8.3)" {
  let base = @aip.AipEnvelope::from_json({
    "envelope_version": "1",
    "protocol": "aip",
    "sender_urn": "urn:agent:a",
    "recipient_urn": "urn:agent:group:ops",
    "seq": 7.0,
    "timestamp": 0.0,
    "kind": "task_request",
    "payload": "p",
  }) catch {
    _ => panic()
  }
  let out = @aip.fanout(base, ["urn:agent:a", "urn:agent:b", "urn:agent:c"][:])
  assert_eq(out.length(), 2)
  assert_eq(out[0].recipient_urn, "urn:agent:b")
  assert_eq(out[1].recipient_urn, "urn:agent:c")
  for env in out {
    assert_eq(env.sender_urn, "urn:agent:a")
  }
}

///|
test "route classify pins the unicast prefix to the wire constant" {
  assert_true(
    @aip.RouteTarget::classify(
      "\{@wire.agent_urn_prefix()}x",
      @wire.group_urn_prefix(),
    )
    is Unicast(_),
  )
  assert_true(
    @aip.RouteTarget::classify(
      "\{@wire.group_urn_prefix()}ops",
      @wire.group_urn_prefix(),
    )
    is Group(_),
  )
  assert_true(
    @aip.RouteTarget::classify("http://x", @wire.group_urn_prefix()) is Unknown,
  )
}

///|
test "route table: leave/members on unknown group, peer endpoint, empty group reject" {
  let table = @aip.RouteTable::new()
  assert_false(
    @aip.RouteTable::leave(table, "urn:agent:group:ghost", "urn:agent:x"),
  )
  assert_eq(@aip.RouteTable::members(table, "urn:agent:group:ghost"), [])
  assert_true(@aip.RouteTable::peer_endpoint(table, "urn:agent:x") is None)
  @aip.RouteTable::add_peer(table, "urn:agent:x", "tcp://10.0.0.1:9")
  assert_eq(
    @aip.RouteTable::peer_endpoint(table, "urn:agent:x"),
    Some("tcp://10.0.0.1:9"),
  )
  @aip.RouteTable::add_group(table, "urn:agent:group:empty")
  let decision = @aip.RouteTable::resolve(table, "urn:agent:group:empty")
  assert_true(decision is Reject(_))
}

///|
test "route table: add_group 幂等且不清空已有成员" {
  let table = @aip.RouteTable::new()
  @aip.RouteTable::add_group(table, "urn:agent:group:keep")
  @aip.RouteTable::join(table, "urn:agent:group:keep", "urn:agent:a")
  // 重复注册同一个群组不得把成员表重置成空数组（0.13.6 前的 join 会走 add_group，
  // 一旦 add_group 从「保留」退化成「覆盖」，加入的成员就会凭空消失）
  @aip.RouteTable::add_group(table, "urn:agent:group:keep")
  assert_eq(@aip.RouteTable::members(table, "urn:agent:group:keep"), [
    "urn:agent:a",
  ])
}

///|
test "route: empty urns are ignored and fanout skips empty members" {
  let table = @aip.RouteTable::new()
  @aip.RouteTable::add_group(table, "")
  @aip.RouteTable::join(table, "", "urn:agent:a")
  @aip.RouteTable::join(table, "urn:agent:group:ops", "")
  @aip.RouteTable::add_peer(table, "", "tcp://x")
  @aip.RouteTable::add_peer(table, "urn:agent:x", "")
  assert_eq(@aip.RouteTable::group_count(table), 0)
  assert_true(@aip.RouteTable::peer_endpoint(table, "urn:agent:x") is None)
  assert_true(@aip.RouteTable::peer_endpoint(table, "") is None)
  @aip.RouteTable::join(table, "urn:agent:group:ops", "urn:agent:a")
  assert_eq(@aip.RouteTable::members(table, "urn:agent:group:ops"), [
    "urn:agent:a",
  ])
  let base : @aip.AipEnvelope = {
    envelope_version: @aip.envelope_version(),
    sender_urn: "urn:agent:s",
    recipient_urn: "urn:agent:group:ops",
    seq: 1L,
    timestamp: 0L,
    kind: Event,
    payload: Json::empty_object(),
  }
  let out = @aip.fanout(
    base,
    ["", "urn:agent:a", "urn:agent:s", "urn:agent:b"][:],
  )
  assert_eq(out.length(), 2)
  assert_eq(out[0].recipient_urn, "urn:agent:a")
  assert_eq(out[1].recipient_urn, "urn:agent:b")
}
