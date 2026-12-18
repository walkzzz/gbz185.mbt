// GB/Z 185.5 §6.1a2) 发现条件多维化黑盒测试（自然语言描述/名称/身份码可选维度）

///|
fn node_full(
  urn : String,
  name : String,
  description : String?,
  aic : String,
  discoverable : Bool,
) -> @discovery.AgentNode {
  let base = @discovery.AgentNode::from_frontmatter(
    urn,
    name,
    Active,
    discoverable,
    ["skill:demo"],
    [],
    [],
    description~,
  )
  { ..base, identity: { ..base.identity, aic, }, }
}

///|
test "discovery filter: name dimension substring match" {
  let a = node_full(
    "urn:agent:a",
    "search-agent",
    None,
    "1.2.156.3088.1.1.A.1",
    true,
  )
  let b = node_full(
    "urn:agent:b",
    "chat-agent",
    None,
    "1.2.156.3088.1.1.B.1",
    true,
  )
  let f : @discovery.DiscoveryFilter = {
    name: Some("search"),
    description: None,
    aic: None,
  }
  assert_true(f.matches(a))
  assert_false(f.matches(b))
  let matched = @discovery.match_nodes([a, b][:], [], conditions=Some(f))
  assert_eq(matched.length(), 1)
  assert_eq(matched[0].urn, "urn:agent:a")
}

///|
test "discovery filter: description dimension needs described node" {
  let with_desc = node_full(
    "urn:agent:a",
    "A",
    Some("日历与日程管理工具"),
    "aic-a",
    true,
  )
  let no_desc = node_full("urn:agent:b", "B", None, "aic-b", true)
  let f : @discovery.DiscoveryFilter = {
    description: Some("日程"),
    name: None,
    aic: None,
  }
  assert_true(f.matches(with_desc))
  assert_false(f.matches(no_desc))
}

///|
test "discovery filter: aic dimension exact match" {
  let a = node_full("urn:agent:a", "A", None, "1.2.156.3088.1.1.A.1", true)
  let b = node_full("urn:agent:b", "B", None, "1.2.156.3088.1.1.B.1", true)
  let f : @discovery.DiscoveryFilter = {
    description: None,
    name: None,
    aic: Some("1.2.156.3088.1.1.B.1"),
  }
  assert_false(f.matches(a))
  assert_true(f.matches(b))
  // 身份码是标识符：前缀不命中（区别于名称/描述子串语义）
  let prefix : @discovery.DiscoveryFilter = {
    description: None,
    name: None,
    aic: Some("1.2.156.3088.1.1"),
  }
  assert_false(prefix.matches(a))
  assert_false(prefix.matches(b))
}

///|
test "discovery filter: combined dimensions AND, None unconstrained" {
  let hit = node_full(
    "urn:agent:a",
    "search-agent",
    Some("企业文档全文检索"),
    "aic-a",
    true,
  )
  let name_only = node_full("urn:agent:b", "search-agent", None, "aic-b", true)
  let desc_only = node_full(
    "urn:agent:c",
    "chat-agent",
    Some("企业文档全文检索"),
    "aic-c",
    true,
  )
  let f : @discovery.DiscoveryFilter = {
    description: Some("企业"),
    name: Some("search"),
    aic: None,
  }
  assert_true(f.matches(hit))
  assert_false(f.matches(name_only))
  assert_false(f.matches(desc_only))
  let none_filter : @discovery.DiscoveryFilter = {
    description: None,
    name: None,
    aic: None,
  }
  assert_true(none_filter.matches(hit))
  assert_true(none_filter.matches(name_only))
  assert_true(none_filter.matches(desc_only))
}

///|
test "discovery filter composes with discoverable and capability filters" {
  let visible = node_full(
    "urn:agent:a",
    "search-agent",
    Some("检索"),
    "aic-a",
    true,
  )
  let hidden = node_full(
    "urn:agent:b",
    "search-agent",
    Some("检索"),
    "aic-b",
    false,
  )
  let f : @discovery.DiscoveryFilter = {
    description: Some("检索"),
    name: None,
    aic: None,
  }
  let matched = @discovery.match_nodes(
    [visible, hidden][:],
    [],
    conditions=Some(f),
  )
  assert_eq(matched.length(), 1)
  assert_eq(matched[0].urn, "urn:agent:a")
}

///|
test "agent node description wire roundtrip (present and absent)" {
  let with_desc = node_full(
    "urn:agent:a",
    "A",
    Some("企业文档全文检索"),
    "aic-a",
    true,
  )
  let back = @discovery.AgentNode::from_json(with_desc.to_json()) catch {
    _ => panic()
  }
  assert_eq(back, with_desc)
  let no_desc = node_full("urn:agent:b", "B", None, "aic-b", true)
  let back2 = @discovery.AgentNode::from_json(no_desc.to_json()) catch {
    _ => panic()
  }
  assert_eq(back2, no_desc)
}

///|
test "discovery filter: empty-string dimensions unconstrained" {
  let a = node_full("urn:agent:a", "search-agent", None, "aic-a", true)
  let f : @discovery.DiscoveryFilter = {
    description: Some(""),
    name: Some(""),
    aic: Some(""),
  }
  assert_true(f.matches(a))
}

///|
/// 有描述但不含过滤词：必须判 false。子串语义是「包含」，不是「存在即通过」。
test "discovery filter: described node lacking the term does not match" {
  let node = node_full(
    "urn:agent:a",
    "A",
    Some("日历与日程管理工具"),
    "aic-a",
    true,
  )
  let miss : @discovery.DiscoveryFilter = {
    description: Some("结算"),
    name: None,
    aic: None,
  }
  assert_false(miss.matches(node))
  // 对照：同一节点换一个确实出现的词则匹配。
  let hit : @discovery.DiscoveryFilter = {
    description: Some("日历"),
    name: None,
    aic: None,
  }
  assert_true(hit.matches(node))
}
