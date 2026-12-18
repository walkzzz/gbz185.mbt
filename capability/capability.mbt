// GB/Z 185.4 智能体描述 ACS（Agent Capability Statement）：能力元数据/接口/输入输出/约束
// GB/Z 185.4 Agent description ACS (Agent Capability Statement): capability metadata, interfaces, input/output types, constraints

///|
#derive(Eq, Debug)
pub(all) struct AgentCapabilitySet {
  capabilities : Array[String]
  default_input_types : Array[String]
  default_output_types : Array[String]
  constraints : Array[String]
}

///|
pub fn AgentCapabilitySet::empty() -> AgentCapabilitySet {
  {
    capabilities: [],
    default_input_types: [],
    default_output_types: [],
    constraints: [],
  }
}

///|
pub fn AgentCapabilitySet::to_json(self : AgentCapabilitySet) -> Json {
  {
    "capabilities": Json(self.capabilities),
    "default_input_types": Json(self.default_input_types),
    "default_output_types": Json(self.default_output_types),
    "constraints": Json(self.constraints),
  }
}

///|
pub fn AgentCapabilitySet::from_json(
  j : Json,
) -> AgentCapabilitySet raise @wire.JsonWireError {
  {
    capabilities: @wire.json_string_array_opt(j, "capabilities"),
    default_input_types: @wire.json_string_array_opt(j, "default_input_types"),
    default_output_types: @wire.json_string_array_opt(j, "default_output_types"),
    constraints: @wire.json_string_array_opt(j, "constraints"),
  }
}

///|
/// 能力条目数（诊断/展示用）
/// Number of capability entries (for diagnostics and display).
pub fn AgentCapabilitySet::count(self : AgentCapabilitySet) -> Int32 {
  self.capabilities.length()
}

///|
fn has_capability(caps : Array[String], req : String) -> Bool {
  for cap in caps {
    if cap == req {
      return true
    }
  }
  false
}

///|
/// ACS 匹配原语（GB/Z 185.5 发现匹配的底层）：能力集是否覆盖全部所需能力
/// ACS matching primitive (underlying the GB/Z 185.5 discovery matching): whether the capability set covers all required capabilities.
pub fn AgentCapabilitySet::covers(
  self : AgentCapabilitySet,
  required : ArrayView[String],
) -> Bool {
  for req in required {
    if !has_capability(self.capabilities, req) {
      return false
    }
  }
  true
}

///|
/// 覆盖诊断：返回 required 中尚未具备的能力（保持入参顺序并去重；空数组即完全覆盖）
/// Coverage diagnostic: capabilities from `required` that are not present (input order preserved, duplicates removed; empty means fully covered).
pub fn AgentCapabilitySet::missing(
  self : AgentCapabilitySet,
  required : ArrayView[String],
) -> Array[String] {
  let out : Array[String] = []
  for req in required {
    if out.contains(req) {
      continue
    }
    if !has_capability(self.capabilities, req) {
      out.push(req)
    }
  }
  out
}

///|
/// 任一匹配：required 中至少有一项能力被具备（空需求返回 false）
/// Any-match: at least one capability in `required` is present (an empty requirement returns false).
pub fn AgentCapabilitySet::covers_any(
  self : AgentCapabilitySet,
  required : ArrayView[String],
) -> Bool {
  for req in required {
    if has_capability(self.capabilities, req) {
      return true
    }
  }
  false
}

///|
/// GB/Z 185.4 表 2 技能属性模型（skillId/skillName/skillDescription/tags/examples/inputTypes/outputTypes/dependencies）
/// GB/Z 185.4 Table 2 skill attribute model.
/// 可选属性（examples/dependencies）沿用包约定：空数组 = 未提供。
#derive(Eq, Debug)
pub(all) struct AgentSkill {
  skill_id : String
  skill_name : String
  skill_description : String
  tags : Array[String]
  examples : Array[String]
  input_types : Array[String]
  output_types : Array[String]
  dependencies : Array[String]
}

///|
/// GB/Z 185.4 表 1 智能体描述属性模型（15 属性；英文变量名按标准表 1）
/// GB/Z 185.4 Table 1 agent description attribute model (15 attributes).
/// 「自定义数据类型」属性（capabilities/accessMethod/servingArea/authentication）表 1 将具体
/// 类型留给应用定义，本包统一建模为自由字符串/字符串数组。
#derive(Eq, Debug)
pub(all) struct AgentDescription {
  agent_id : String
  name : String
  // 标识符避开 MoonBit 保留字 alias；wire key 仍为标准变量名 "alias"
  alias_name : String?
  version : String
  description : String
  icon_address : String?
  provider : String
  access_address : String?
  access_method : Array[String]
  serving_area : String?
  authentication : String?
  capabilities : Array[String]
  default_input_types : Array[String]
  default_output_types : Array[String]
  skills : Array[AgentSkill]
}

///|
pub fn AgentSkill::to_json(self : AgentSkill) -> Json {
  {
    "skillId": Json(self.skill_id),
    "skillName": Json(self.skill_name),
    "skillDescription": Json(self.skill_description),
    "tags": Json(self.tags),
    "examples": Json(self.examples),
    "inputTypes": Json(self.input_types),
    "outputTypes": Json(self.output_types),
    "dependencies": Json(self.dependencies),
  }
}

///|
pub fn AgentSkill::from_json(j : Json) -> AgentSkill raise @wire.JsonWireError {
  {
    skill_id: @wire.json_string_field(j, "skillId"),
    skill_name: @wire.json_string_field(j, "skillName"),
    skill_description: @wire.json_string_field(j, "skillDescription"),
    tags: @wire.json_string_array(j, "tags"),
    examples: @wire.json_string_array_opt(j, "examples"),
    input_types: @wire.json_string_array(j, "inputTypes"),
    output_types: @wire.json_string_array(j, "outputTypes"),
    dependencies: @wire.json_string_array_opt(j, "dependencies"),
  }
}

///|
/// 可选字符串字段的 wire 形态（与 @wire.json_optional_string 对称：Some → 字符串，None → null）
fn opt_string_json(s : String?) -> Json {
  @wire.opt_string_to_json(s)
}

///|
pub fn AgentDescription::to_json(self : AgentDescription) -> Json {
  let skills_json : Array[Json] = []
  for s in self.skills {
    skills_json.push(s.to_json())
  }
  {
    "agentId": Json(self.agent_id),
    "name": Json(self.name),
    "alias": opt_string_json(self.alias_name),
    "version": Json(self.version),
    "description": Json(self.description),
    "iconAddress": opt_string_json(self.icon_address),
    "provider": Json(self.provider),
    "accessAddress": opt_string_json(self.access_address),
    "accessMethod": Json(self.access_method),
    "servingArea": opt_string_json(self.serving_area),
    "authentication": opt_string_json(self.authentication),
    "capabilities": Json(self.capabilities),
    "defaultInputTypes": Json(self.default_input_types),
    "defaultOutputTypes": Json(self.default_output_types),
    "skills": Json(skills_json),
  }
}

///|
/// from_json 校验：必需属性（表 1「必需」列）缺失或类型不符即报错（严于 AgentCapabilitySet 的宽松缺省）
pub fn AgentDescription::from_json(
  j : Json,
) -> AgentDescription raise @wire.JsonWireError {
  let skills : Array[AgentSkill] = []
  match j {
    Object(fields) =>
      match fields.get("skills") {
        Some(Array(items)) =>
          for item in items {
            skills.push(AgentSkill::from_json(item))
          }
        Some(_) => raise BadType("skills", "array")
        None => raise MissingField("skills")
      }
    _ => raise BadType("skills", "object")
  }
  {
    agent_id: @wire.json_string_field(j, "agentId"),
    name: @wire.json_string_field(j, "name"),
    alias_name: @wire.json_optional_string(j, "alias"),
    version: @wire.json_string_field(j, "version"),
    description: @wire.json_string_field(j, "description"),
    icon_address: @wire.json_optional_string(j, "iconAddress"),
    provider: @wire.json_string_field(j, "provider"),
    access_address: @wire.json_optional_string(j, "accessAddress"),
    access_method: @wire.json_string_array_opt(j, "accessMethod"),
    serving_area: @wire.json_optional_string(j, "servingArea"),
    authentication: @wire.json_optional_string(j, "authentication"),
    capabilities: @wire.json_string_array(j, "capabilities"),
    default_input_types: @wire.json_string_array(j, "defaultInputTypes"),
    default_output_types: @wire.json_string_array(j, "defaultOutputTypes"),
    skills,
  }
}

///|
/// 缺省访问方法：accessMethod 数组第 1 个元素（185.4 表 1 c）；空数组 → None
pub fn AgentDescription::default_access_method(
  self : AgentDescription,
) -> String? {
  if self.access_method.length() == 0 {
    None
  } else {
    Some(self.access_method[0])
  }
}

///|
/// 投影到 ACS 匹配原语：表 1 中三个同名属性（capabilities/默认输入输出类型）
pub fn AgentDescription::capability_set(
  self : AgentDescription,
) -> AgentCapabilitySet {
  {
    capabilities: self.capabilities,
    default_input_types: self.default_input_types,
    default_output_types: self.default_output_types,
    constraints: [],
  }
}

///|
pub extend AgentCapabilitySet with Eq::{equal, not_equal}

///|
pub extend AgentCapabilitySet with @moonbitlang/core/debug.Debug::{to_repr}

///|
pub extend AgentSkill with Eq::{equal, not_equal}

///|
pub extend AgentSkill with @moonbitlang/core/debug.Debug::{to_repr}

///|
pub extend AgentDescription with Eq::{equal, not_equal}

///|
pub extend AgentDescription with @moonbitlang/core/debug.Debug::{to_repr}

///|
/// 长度前缀编码：`len:payload`。拼接多字段时用它而不是裸分隔符——
/// `["a|b", "c"]` 与 `["a", "b|c"]` 用 `|` 拼出来完全相同，摘要就会把两份不同的描述认成一份。
/// Length-prefixed encoding (`len:payload`): used instead of a bare separator because
/// `["a|b","c"]` and `["a","b|c"]` concatenate identically with `|`, which would make two
/// different descriptions share one digest.
fn canonical_field(buf : StringBuilder, s : String) -> Unit {
  buf.write_string(s.length().to_string())
  buf.write_string(":")
  buf.write_string(s)
}

///|
fn canonical_array(buf : StringBuilder, items : Array[String]) -> Unit {
  canonical_field(buf, items.length().to_string())
  for item in items {
    canonical_field(buf, item)
  }
}

///|
fn canonical_opt(buf : StringBuilder, s : String?) -> Unit {
  match s {
    None => canonical_field(buf, "-")
    Some(v) => {
      canonical_field(buf, "+")
      canonical_field(buf, v)
    }
  }
}

///|
/// 描述摘要的规范串（GB/Z 185.4 §7 d) 发布回执里的摘要来源）。
/// 覆盖表 1 的 15 个属性与每条技能的 8 个属性，声明顺序即语义（同内容不同顺序视为不同描述）。
/// 摘要算法本身不在此处：库只产出确定性规范串，`H(...)` 由接入方注入（生产用 SM3）。
/// Canonical byte string of a description (source of the digest in the §7 d) publication
/// receipt). Covers all 15 Table-1 attributes plus each skill's 8 attributes; declaration
/// order is semantic. The hash itself is injected by the host (SM3 in production).
pub fn canonical_description_text(desc : AgentDescription) -> String {
  let buf = StringBuilder()
  canonical_field(buf, "gbz185.4/description@1")
  canonical_field(buf, desc.agent_id)
  canonical_field(buf, desc.name)
  canonical_opt(buf, desc.alias_name)
  canonical_field(buf, desc.version)
  canonical_field(buf, desc.description)
  canonical_opt(buf, desc.icon_address)
  canonical_field(buf, desc.provider)
  canonical_opt(buf, desc.access_address)
  canonical_array(buf, desc.access_method)
  canonical_opt(buf, desc.serving_area)
  canonical_opt(buf, desc.authentication)
  canonical_array(buf, desc.capabilities)
  canonical_array(buf, desc.default_input_types)
  canonical_array(buf, desc.default_output_types)
  canonical_field(buf, desc.skills.length().to_string())
  for skill in desc.skills {
    canonical_field(buf, skill.skill_id)
    canonical_field(buf, skill.skill_name)
    canonical_field(buf, skill.skill_description)
    canonical_array(buf, skill.tags)
    canonical_array(buf, skill.examples)
    canonical_array(buf, skill.input_types)
    canonical_array(buf, skill.output_types)
    canonical_array(buf, skill.dependencies)
  }
  buf.to_string()
}
