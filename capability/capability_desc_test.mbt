// GB/Z 185.4 表 1/表 2：AgentDescription/AgentSkill 黑盒测试
// （wire 往返 / 必需属性校验 / 缺省访问方法 / ACS 投影）

///|
fn test_skill() -> @capability.AgentSkill {
  {
    skill_id: "sk-001",
    skill_name: "文本摘要",
    skill_description: "将长文总结为摘要",
    tags: ["nlp", "summary"],
    examples: ["输入：长文… 输出：摘要…"],
    input_types: ["text"],
    output_types: ["text"],
    dependencies: [],
  }
}

///|
fn test_description() -> @capability.AgentDescription {
  {
    agent_id: "1.2.156.3088.1.1.34C2.478BDF.0",
    name: "客服助手",
    alias_name: Some("小丽"),
    version: "1.4.0",
    description: "自然语言客服问答",
    icon_address: Some("https://example.com/icon.png"),
    provider: "提供方 A",
    access_address: Some("https://example.com/agent"),
    access_method: ["url", "ip"],
    serving_area: Some("CN"),
    authentication: Some("token"),
    capabilities: ["sse", "async_message"],
    default_input_types: ["text"],
    default_output_types: ["text"],
    skills: [test_skill()],
  }
}

///|
test "agent description wire roundtrip preserves all Table 1 attributes" {
  let desc = test_description()
  let back = @capability.AgentDescription::from_json(desc.to_json()) catch {
    _ => panic()
  }
  assert_eq(back, desc)
}

///|
test "agent description roundtrip with absent optional attributes" {
  let desc : @capability.AgentDescription = {
    agent_id: "1.2.156.3088.1.1.34C2.478BDF.0",
    name: "最小智能体",
    alias_name: None,
    version: "0.1.0",
    description: "最小描述",
    icon_address: None,
    provider: "提供方 B",
    access_address: None,
    access_method: [],
    serving_area: None,
    authentication: None,
    capabilities: [],
    default_input_types: ["text"],
    default_output_types: ["text"],
    skills: [],
  }
  let back = @capability.AgentDescription::from_json(desc.to_json()) catch {
    _ => panic()
  }
  assert_eq(back, desc)
}

///|
test "agent skill wire roundtrip" {
  let s = test_skill()
  let back = @capability.AgentSkill::from_json(s.to_json()) catch {
    _ => panic()
  }
  assert_eq(back, s)
}

///|
test "agent description from_json rejects missing skills attribute" {
  let missing = try {
    let _ = @capability.AgentDescription::from_json({})
    ""
  } catch {
    @wire.MissingField(field) => field
    _ => "unexpected"
  }
  assert_eq(missing, "skills")
}

///|
test "agent description from_json rejects non-array skills" {
  let mut got = false
  try {
    let _ = @capability.AgentDescription::from_json({ "skills": "x" })
    panic()
  } catch {
    @wire.BadType(_, _) => got = true
    _ => panic()
  }
  assert_true(got)
}

///|
test "agent skill from_json rejects missing required tags" {
  let missing = try {
    let _ = @capability.AgentSkill::from_json({
      "skillId": "sk-001",
      "skillName": "n",
      "skillDescription": "d",
      "inputTypes": ["text"],
      "outputTypes": ["text"],
    })
    ""
  } catch {
    @wire.MissingField(field) => field
    _ => "unexpected"
  }
  assert_eq(missing, "tags")
}

///|
test "default access method is the first array element" {
  assert_eq(test_description().default_access_method(), Some("url"))
  let desc : @capability.AgentDescription = {
    ..test_description(),
    access_method: [],
  }
  assert_eq(desc.default_access_method(), None)
}

///|
test "agent description from_json rejects missing required capabilities" {
  let missing = try {
    let _ = @capability.AgentDescription::from_json({
      "agentId": "1.2.156.3088.1.1.34C2.478BDF.0",
      "name": "n",
      "alias": Json::null(),
      "version": "1.0.0",
      "description": "d",
      "iconAddress": Json::null(),
      "provider": "p",
      "accessAddress": Json::null(),
      "accessMethod": [],
      "servingArea": Json::null(),
      "authentication": Json::null(),
      "defaultInputTypes": ["text"],
      "defaultOutputTypes": ["text"],
      "skills": [],
    })
    ""
  } catch {
    @wire.MissingField(f) => f
    _ => "unexpected"
  }
  assert_eq(missing, "capabilities")
}

///|
test "capability_set projects the three shared Table 1 attributes" {
  let acs = test_description().capability_set()
  assert_true(acs.covers(["sse"][:]))
  assert_true(acs.covers_any(["async_message", "nope"][:]))
  assert_eq(acs.missing(["sse", "nope"][:]), ["nope"])
  assert_eq(acs.default_input_types, ["text"])
  assert_eq(acs.default_output_types, ["text"])
}

///|
test "agent description from_json rejects non-object root" {
  let mut bad = ""
  try {
    let _ = @capability.AgentDescription::from_json("x")
    panic()
  } catch {
    @wire.BadType(_, _) => bad = "bad-type"
    _ => panic()
  }
  assert_eq(bad, "bad-type")
}
