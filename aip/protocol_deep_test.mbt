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
    @identity.NoIdentity,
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
    @aip.Registry(m) => why = m
    _ => panic()
  }
  assert_true(why.contains("no reason given"))
}

///|
test "register response accepted keeps existing aic and registered_at when aic absent" {
  let identity : @identity.AgentIdentity = {
    aic: "1.2.156.185.2.1.7",
    identity_status: @identity.NoIdentity,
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
  assert_eq(@aip.AipProtocol::identity(proto).aic, "1.2.156.185.2.1.7")
  assert_eq(@aip.AipProtocol::identity(proto).registered_at, Some(42L))
  assert_true(@aip.AipProtocol::is_registered(proto))
}

///|
test "discover request carries the self urn" {
  let node = @discovery.AgentNode::from_frontmatter(
    "urn:agent:me",
    "Me",
    @identity.Active,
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
    @identity.Active,
    true,
    [],
    [],
    [],
  )
  let proto = @aip.AipProtocol::new(me)
  let hidden = @discovery.AgentNode::from_frontmatter(
    "urn:agent:hidden",
    "H",
    @identity.Active,
    false,
    [],
    [],
    [],
  )
  let peer_v1 = @discovery.AgentNode::from_frontmatter(
    "urn:agent:p",
    "P v1",
    @identity.Active,
    true,
    ["skill:demo"],
    [],
    [],
  )
  let peer_v2 = @discovery.AgentNode::from_frontmatter(
    "urn:agent:p",
    "P v2",
    @identity.Active,
    true,
    ["skill:demo"],
    [],
    [],
  )
  let self_other = @discovery.AgentNode::from_frontmatter(
    "urn:agent:me",
    "Me-Other",
    @identity.Active,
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
    @identity.Active,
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
    @aip.Capability(_) => cap_rejected = true
    _ => panic()
  }
  assert_true(cap_rejected)
  let mut of_rejected = false
  try {
    let _ = @aip.AipProtocol::capability_of(proto, "urn:agent:ghost")
    panic()
  } catch {
    @aip.Capability(_) => of_rejected = true
    _ => panic()
  }
  assert_true(of_rejected)
}

///|
test "capability request and capability_of succeed for a known peer" {
  let me = @discovery.AgentNode::from_frontmatter(
    "urn:agent:me",
    "Me",
    @identity.Active,
    true,
    [],
    [],
    [],
  )
  let proto = @aip.AipProtocol::new(me)
  let peer = @discovery.AgentNode::from_frontmatter(
    "urn:agent:p",
    "P",
    @identity.Active,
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
    @identity.Active,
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
    kind: @aip.Event,
    payload: ("x" : Json),
  }
  let mut reject1 = false
  try {
    let _ = @aip.AipProtocol::receive(proto, not_for_me)
    panic()
  } catch {
    @aip.Envelope(_) => reject1 = true
    _ => panic()
  }
  assert_true(reject1)
  let self_addr : @aip.AipEnvelope = {
    envelope_version: @aip.envelope_version(),
    sender_urn: "urn:agent:me",
    recipient_urn: "urn:agent:me",
    seq: 1L,
    timestamp: 0L,
    kind: @aip.Event,
    payload: ("x" : Json),
  }
  let mut reject2 = false
  try {
    let _ = @aip.AipProtocol::receive(proto, self_addr)
    panic()
  } catch {
    @aip.Envelope(_) => reject2 = true
    _ => panic()
  }
  assert_true(reject2)
}
