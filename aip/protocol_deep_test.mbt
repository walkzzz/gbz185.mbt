// GB/Z 185.6 AIP 协议状态机深度测试（0.4.0 覆盖率回填）：
// 注册响应分支（拒绝原因/无 AIC 保留/注册时间保留）、发现响应跳过与更新、
// 能力交换（未知对端拒绝/已知对端成功）、接收裁决（非本端收件/自环）。
// AIP protocol state-machine deep tests: register-response branches, discover
// skip/update, capability exchange, receive adjudication.

///|
test "register response rejected without reason" {
  let node = @discovery.AgentNode::from_frontmatter(
    "urn:agent:a",
    "A",
    NoIdentity,
    true,
    [],
    [],
    [],
  )
  let proto = @aip.AipProtocol::new(node)
  let mut why = ""
  try {
    let _ = @aip.AipProtocol::handle_register_response(proto, {
      accepted: false,
      aic: None,
      reason: None,
    })
    panic()
  } catch {
    Registry(m) => why = m
    _ => panic()
  }
  assert_true(why.contains("no reason given"))
}

///|
test "register response rejects legacy placeholder AIC (GB/Z 185.2 §5 standard form only)" {
  let identity : @identity.AgentIdentity = {
    aic: "",
    identity_status: NoIdentity,
    cai_ref: None,
    registered_at: None,
  }
  let node : @discovery.AgentNode = {
    urn: "urn:agent:a",
    display_name: "A",
    identity,
    acs: @capability.AgentCapabilitySet::empty(),
    discoverable: true,
    endpoint: None,
    description: None,
  }
  let proto = @aip.AipProtocol::new(node)
  let mut rejected = false
  @aip.AipProtocol::handle_register_response(proto, {
    accepted: true,
    aic: Some("1.2.156.185.2.1.42"),
    reason: None,
  }) catch {
    Registry(_) => rejected = true
    _ => panic()
  }
  assert_true(rejected)
  // 拒收后身份不得进入 Active，也不留下半截 AIC
  assert_eq(@aip.AipProtocol::identity(proto).aic, "")
  assert_false(@aip.AipProtocol::is_registered(proto))
}

///|
test "register response accepted keeps existing aic and registered_at when aic absent" {
  let identity : @identity.AgentIdentity = {
    aic: "1.2.156.3088.1.1.1.7",
    identity_status: NoIdentity,
    cai_ref: None,
    registered_at: Some(42L),
  }
  let node : @discovery.AgentNode = {
    urn: "urn:agent:a",
    display_name: "A",
    identity,
    acs: @capability.AgentCapabilitySet::empty(),
    discoverable: true,
    endpoint: None,
    description: None,
  }
  let proto = @aip.AipProtocol::new(node)
  @aip.AipProtocol::handle_register_response(proto, {
    accepted: true,
    aic: None,
    reason: None,
  }) catch {
    _ => panic()
  }
  assert_eq(@aip.AipProtocol::identity(proto).aic, "1.2.156.3088.1.1.1.7")
  assert_eq(@aip.AipProtocol::identity(proto).registered_at, Some(42L))
  assert_true(@aip.AipProtocol::is_registered(proto))
}

///|
test "discover request carries the self urn" {
  let node = @discovery.AgentNode::from_frontmatter(
    "urn:agent:me",
    "Me",
    Active,
    true,
    [],
    [],
    [],
  )
  let proto = @aip.AipProtocol::new(node)
  let req = @aip.AipProtocol::discover_request(proto)
  assert_eq(req.requester_urn, "urn:agent:me")
  assert_eq(req.filter_capabilities, [])
}

///|
test "discover response skips self, skips non-discoverable, updates changed peer" {
  let me = @discovery.AgentNode::from_frontmatter(
    "urn:agent:me",
    "Me",
    Active,
    true,
    [],
    [],
    [],
  )
  let proto = @aip.AipProtocol::new(me)
  let hidden = @discovery.AgentNode::from_frontmatter(
    "urn:agent:hidden",
    "H",
    Active,
    false,
    [],
    [],
    [],
  )
  let peer_v1 = @discovery.AgentNode::from_frontmatter(
    "urn:agent:p",
    "P v1",
    Active,
    true,
    ["skill:demo"],
    [],
    [],
  )
  let peer_v2 = @discovery.AgentNode::from_frontmatter(
    "urn:agent:p",
    "P v2",
    Active,
    true,
    ["skill:demo"],
    [],
    [],
  )
  let self_other = @discovery.AgentNode::from_frontmatter(
    "urn:agent:me",
    "Me-Other",
    Active,
    true,
    [],
    [],
    [],
  )
  let added1 = @aip.AipProtocol::handle_discover_response(proto, {
    nodes: [self_other, hidden, peer_v1],
  })
  assert_eq(added1, 1)
  assert_true(@aip.AipProtocol::peer(proto, "urn:agent:hidden") is None)
  let added2 = @aip.AipProtocol::handle_discover_response(proto, {
    nodes: [peer_v1, peer_v2],
  })
  assert_eq(added2, 1)
  assert_eq(
    @aip.AipProtocol::peer(proto, "urn:agent:p").map(fn(n) { n.display_name }),
    Some("P v2"),
  )
}

///|
test "capability request and capability_of reject unknown peer" {
  let me = @discovery.AgentNode::from_frontmatter(
    "urn:agent:me",
    "Me",
    Active,
    true,
    [],
    [],
    [],
  )
  let proto = @aip.AipProtocol::new(me)
  let mut cap_rejected = false
  try {
    let _ = @aip.AipProtocol::capability_request(proto, "urn:agent:ghost")
    panic()
  } catch {
    Capability(_) => cap_rejected = true
    _ => panic()
  }
  assert_true(cap_rejected)
  let mut of_rejected = false
  try {
    let _ = @aip.AipProtocol::capability_of(proto, "urn:agent:ghost")
    panic()
  } catch {
    Capability(_) => of_rejected = true
    _ => panic()
  }
  assert_true(of_rejected)
}

///|
test "capability request and capability_of succeed for a known peer" {
  let me = @discovery.AgentNode::from_frontmatter(
    "urn:agent:me",
    "Me",
    Active,
    true,
    [],
    [],
    [],
  )
  let proto = @aip.AipProtocol::new(me)
  let peer = @discovery.AgentNode::from_frontmatter(
    "urn:agent:p",
    "P",
    Active,
    true,
    ["skill:demo"],
    [],
    [],
  )
  let _ = @aip.AipProtocol::handle_discover_response(proto, { nodes: [peer], })
  let req = @aip.AipProtocol::capability_request(proto, "urn:agent:p") catch {
    _ => panic()
  }
  assert_eq(req.target_urn, "urn:agent:p")
  assert_eq(req.requester_urn, "urn:agent:me")
  let acs = @aip.AipProtocol::capability_of(proto, "urn:agent:p") catch {
    _ => panic()
  }
  assert_true(acs.covers(["skill:demo"][:]))
}

///|
test "receive rejects envelopes not addressed to self and self-addressed envelopes" {
  let me = @discovery.AgentNode::from_frontmatter(
    "urn:agent:me",
    "Me",
    Active,
    true,
    [],
    [],
    [],
  )
  let proto = @aip.AipProtocol::new(me)
  let not_for_me : @aip.AipEnvelope = {
    envelope_version: @aip.envelope_version(),
    sender_urn: "urn:agent:p",
    recipient_urn: "urn:agent:other",
    seq: 1L,
    timestamp: 0L,
    kind: Event,
    payload: ("x" : Json),
  }
  let mut reject1 = false
  try {
    let _ = @aip.AipProtocol::receive(proto, not_for_me)
    panic()
  } catch {
    Envelope(_) => reject1 = true
    _ => panic()
  }
  assert_true(reject1)
  let self_addr : @aip.AipEnvelope = {
    envelope_version: @aip.envelope_version(),
    sender_urn: "urn:agent:me",
    recipient_urn: "urn:agent:me",
    seq: 1L,
    timestamp: 0L,
    kind: Event,
    payload: ("x" : Json),
  }
  let mut reject2 = false
  try {
    let _ = @aip.AipProtocol::receive(proto, self_addr)
    panic()
  } catch {
    Envelope(_) => reject2 = true
    _ => panic()
  }
  assert_true(reject2)
}

///|
fn pd_cap_env(sender : String, seq : Int64) -> @aip.AipEnvelope {
  {
    envelope_version: @aip.envelope_version(),
    sender_urn: sender,
    recipient_urn: "urn:agent:me",
    seq,
    timestamp: 0L,
    kind: Event,
    payload: Json::empty_object(),
  }
}

///|
test "protocol: discovery peer table is bounded and skips empty URNs" {
  let me = @discovery.AgentNode::from_frontmatter(
    "urn:agent:me",
    "Me",
    NoIdentity,
    true,
    [],
    [],
    [],
  )
  let proto = @aip.AipProtocol::new(me)
  let nodes : Array[@discovery.AgentNode] = []
  nodes.push(
    @discovery.AgentNode::from_frontmatter(
      "",
      "empty",
      NoIdentity,
      true,
      [],
      [],
      [],
    ),
  )
  for i in 0..<1025 {
    nodes.push(
      @discovery.AgentNode::from_frontmatter(
        "urn:agent:p\{i}",
        "P",
        NoIdentity,
        true,
        [],
        [],
        [],
      ),
    )
  }
  let added = @aip.AipProtocol::handle_discover_response(proto, { nodes, })
  assert_eq(added, 1024)
  assert_eq(@aip.AipProtocol::peer_count(proto), 1024)
  assert_true(@aip.AipProtocol::peer(proto, "") is None)
  assert_true(@aip.AipProtocol::peer(proto, "urn:agent:p0") is Some(_))
  assert_true(@aip.AipProtocol::peer(proto, "urn:agent:p1023") is Some(_))
  assert_true(@aip.AipProtocol::peer(proto, "urn:agent:p1024") is None)
}

///|
test "protocol: receive bounds sender watermark table but accepts known senders" {
  let me = @discovery.AgentNode::from_frontmatter(
    "urn:agent:me",
    "Me",
    NoIdentity,
    true,
    [],
    [],
    [],
  )
  let proto = @aip.AipProtocol::new(me)
  for i in 0..<1024 {
    let _ = @aip.AipProtocol::receive(proto, pd_cap_env("urn:agent:s\{i}", 1L)) catch {
      _ => panic()
    }
  }
  // 表满后已有发送者仍可推进水位
  let _ = @aip.AipProtocol::receive(proto, pd_cap_env("urn:agent:s0", 2L)) catch {
    _ => panic()
  }
  // 新发送者被容量上限拒绝，且不写入水位表
  let mut full = false
  try {
    let _ = @aip.AipProtocol::receive(proto, pd_cap_env("urn:agent:s1024", 1L))
    panic()
  } catch {
    Envelope(msg) => full = msg.contains("sender watermark table full")
    _ => ()
  }
  assert_true(full)
  assert_eq(@aip.AipProtocol::inbox_watermark(proto, "urn:agent:s1024"), 0L)
  assert_eq(@aip.AipProtocol::inbox_watermark(proto, "urn:agent:s0"), 2L)
}

///|
test "protocol: register response rejects malformed or empty aic" {
  let node = @discovery.AgentNode::from_frontmatter(
    "urn:agent:a",
    "A",
    NoIdentity,
    true,
    [],
    [],
    [],
  )
  let proto = @aip.AipProtocol::new(node)
  let mut malformed_rejected = false
  try {
    let _ = @aip.AipProtocol::handle_register_response(proto, {
      accepted: true,
      aic: Some("not an aic"),
      reason: None,
    })
    panic()
  } catch {
    Registry(_) => malformed_rejected = true
    _ => panic()
  }
  assert_true(malformed_rejected)
  assert_true(@aip.AipProtocol::identity(proto).identity_status is NoIdentity)
  assert_true(!@aip.AipProtocol::is_registered(proto))
  // aic: None with an existing empty AIC must also fail closed
  let mut missing_rejected = false
  try {
    let _ = @aip.AipProtocol::handle_register_response(proto, {
      accepted: true,
      aic: None,
      reason: None,
    })
    panic()
  } catch {
    Registry(_) => missing_rejected = true
    _ => panic()
  }
  assert_true(missing_rejected)
  assert_eq(@aip.AipProtocol::identity(proto).aic, "")
  assert_true(!@aip.AipProtocol::is_registered(proto))
  let mut empty_rejected = false
  try {
    let _ = @aip.AipProtocol::handle_register_response(proto, {
      accepted: true,
      aic: Some(""),
      reason: None,
    })
    panic()
  } catch {
    Registry(_) => empty_rejected = true
    _ => panic()
  }
  assert_true(empty_rejected)
  // valid response still activates
  @aip.AipProtocol::handle_register_response(proto, {
    accepted: true,
    aic: Some("1.2.156.3088.1.1.1.7"),
    reason: None,
  }) catch {
    _ => panic()
  }
  assert_eq(@aip.AipProtocol::identity(proto).aic, "1.2.156.3088.1.1.1.7")
  assert_true(@aip.AipProtocol::is_registered(proto))
}

///|
test "protocol: receive rejects empty sender urn without writing watermark" {
  let me = @discovery.AgentNode::from_frontmatter(
    "urn:agent:me",
    "Me",
    Active,
    true,
    [],
    [],
    [],
  )
  let proto = @aip.AipProtocol::new(me)
  let mut rejected = false
  try {
    let _ = @aip.AipProtocol::receive(proto, pd_cap_env("", 1L))
    panic()
  } catch {
    Envelope(msg) => rejected = msg.contains("empty sender urn")
    _ => ()
  }
  assert_true(rejected)
  assert_eq(@aip.AipProtocol::inbox_watermark(proto, ""), 0L)
}

///|
test "protocol: self_urn exposes the configured node urn" {
  let me = @discovery.AgentNode::from_frontmatter(
    "urn:agent:me",
    "Me",
    Active,
    true,
    [],
    [],
    [],
  )
  let proto = @aip.AipProtocol::new(me)
  assert_eq(@aip.AipProtocol::self_urn(proto), "urn:agent:me")
}

///|
test "protocol: dispatch rejects bare group prefix" {
  let me = @discovery.AgentNode::from_frontmatter(
    "urn:agent:me",
    "Me",
    Active,
    true,
    [],
    [],
    [],
  )
  let proto = @aip.AipProtocol::new(me)
  let mut rejected = false
  try {
    let _ = @aip.AipProtocol::dispatch(
      proto,
      Event,
      "urn:agent:group:",
      Json::empty_object(),
    )
    panic()
  } catch {
    Dispatch(_) => rejected = true
    _ => panic()
  }
  assert_true(rejected)
}
