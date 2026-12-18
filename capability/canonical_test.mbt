// GB/Z 185.4 §7 d) 描述摘要的规范串：黑盒断言（只需 pub API 与构造字面量）。

///|
fn cdesc() -> @capability.AgentDescription {
  {
    agent_id: "urn:agent:x",
    name: "desk",
    alias_name: None,
    version: "1",
    description: "d",
    icon_address: None,
    provider: "acme",
    access_address: None,
    access_method: ["http"],
    serving_area: None,
    authentication: None,
    capabilities: ["cap:read"],
    default_input_types: [],
    default_output_types: [],
    skills: [],
  }
}

///|
test "canonical: 可选字段的缺失与空串必须区分" {
  let absent = cdesc()
  let empty = { ..absent, alias_name: Some(""), }
  assert_true(
    @capability.canonical_description_text(absent) !=
    @capability.canonical_description_text(empty),
  )
}

///|
test "canonical: 数组边界不产生歧义（长度前缀）" {
  let base = cdesc()
  let one = { ..base, capabilities: ["a|b"], }
  let two = { ..base, capabilities: ["a", "b"], }
  assert_true(
    @capability.canonical_description_text(one) !=
    @capability.canonical_description_text(two),
  )
}

///|
test "canonical: 长度前缀本身必须参与（拆成两段与拼成一段必须不同）" {
  let base = cdesc()
  let joined = { ..base, capabilities: ["ab"], }
  let split = { ..base, capabilities: ["a", "b"], }
  // 只做长度前缀、不留分隔符时这两者会撞成同一串；本断言钉住「长度前缀在，且真的写进去了」
  assert_true(
    @capability.canonical_description_text(joined) !=
    @capability.canonical_description_text(split),
  )
  // 同长度不同内容、以及同内容不同长度都必须区分
  let same_len_a = { ..base, capabilities: ["aa", "b"], }
  let same_len_b = { ..base, capabilities: ["ab", "b"], }
  assert_true(
    @capability.canonical_description_text(same_len_a) !=
    @capability.canonical_description_text(same_len_b),
  )
  let longer = { ..base, capabilities: ["aab"], }
  assert_true(
    @capability.canonical_description_text(longer) !=
    @capability.canonical_description_text(split),
  )
  // 载荷本身含冒号时，长度前缀是唯一的分段依据：去掉长度前缀会让这两者撞成同一串
  let colon_in_payload = { ..base, capabilities: ["a:b"], }
  assert_true(
    @capability.canonical_description_text(colon_in_payload) !=
    @capability.canonical_description_text(split),
  )
  let blank_pair = { ..base, capabilities: ["", ""], }
  let two_colons = { ..base, capabilities: ["::"], }
  assert_true(
    @capability.canonical_description_text(blank_pair) !=
    @capability.canonical_description_text(two_colons),
  )
}

///|
test "canonical: 技能字段参与摘要" {
  let base = cdesc()
  let with_skill = {
    ..base,
    skills: [
      {
        skill_id: "s1",
        skill_name: "n",
        skill_description: "d",
        tags: [],
        examples: [],
        input_types: [],
        output_types: [],
        dependencies: [],
      },
    ],
  }
  assert_true(
    @capability.canonical_description_text(base) !=
    @capability.canonical_description_text(with_skill),
  )
  // 同一个技能改名也必须改变摘要（不能只算 skillId）
  let renamed = {
    ..with_skill,
    skills: [{ ..with_skill.skills[0], skill_name: "m", }],
  }
  assert_true(
    @capability.canonical_description_text(with_skill) !=
    @capability.canonical_description_text(renamed),
  )
}
