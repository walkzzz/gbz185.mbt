// GB/Z 185.5 智能体发现 ADP：检索/匹配/discoverable 可见性过滤
// GB/Z 185.5 Agent discovery ADP: retrieval, matching, discoverable visibility filtering

///|
#derive(Eq, Debug)
pub(all) struct AgentNode {
  urn : String
  display_name : String
  identity : @identity.AgentIdentity
  acs : @capability.AgentCapabilitySet
  discoverable : Bool
  endpoint : String?
  description : String?
}

///|
pub fn AgentNode::from_frontmatter(
  urn : String,
  display_name : String,
  identity_status : @identity.IdentityStatus,
  discoverable : Bool,
  capabilities : Array[String],
  default_input_types : Array[String],
  default_output_types : Array[String],
  description~ : String? = None,
) -> AgentNode {
  {
    urn,
    display_name,
    identity: { aic: "", identity_status, cai_ref: None, registered_at: None, },
    acs: {
      capabilities,
      default_input_types,
      default_output_types,
      constraints: [],
    },
    discoverable,
    endpoint: None,
    description,
  }
}

///|
pub fn AgentNode::to_json(self : AgentNode) -> Json {
  let endpoint_json = match self.endpoint {
    Some(e) => Json::string(e)
    None => Json::null()
  }
  {
    "urn": Json(self.urn),
    "display_name": Json(self.display_name),
    "identity": self.identity.to_json(),
    "acs": self.acs.to_json(),
    "discoverable": Json(self.discoverable),
    "endpoint": endpoint_json,
    "description": @wire.opt_string_to_json(self.description),
  }
}

///|
pub fn AgentNode::from_json(j : Json) -> AgentNode raise @wire.JsonWireError {
  let urn = @wire.json_string_field(j, "urn")
  let display_name = @wire.json_string_field(j, "display_name")
  let identity = @identity.AgentIdentity::from_json(
    @wire.json_object_field(j, "identity"),
  )
  let acs = @capability.AgentCapabilitySet::from_json(
    @wire.json_object_field(j, "acs"),
  )
  let discoverable = @wire.json_bool_field(j, "discoverable")
  let endpoint = @wire.json_optional_string(j, "endpoint")
  let description = @wire.json_optional_string(j, "description")
  { urn, display_name, identity, acs, discoverable, endpoint, description, }
}

///|
/// 单节点匹配（ADP 检索的原子判定）：可见性过滤 + 能力覆盖过滤（filter 为空表示不过滤）
/// + 发现条件多维过滤（185.5 §6.1a2)：conditions 为 None 表示不启用
/// Single-node match (the atom of ADP retrieval): visibility + capability coverage
/// (an empty filter means no filtering) + multi-dimensional discovery conditions.
pub fn AgentNode::matches(
  self : AgentNode,
  filter_capabilities : ArrayView[String],
  require_discoverable~ : Bool = true,
  conditions~ : DiscoveryFilter? = None,
) -> Bool {
  if require_discoverable && !self.discoverable {
    return false
  }
  if filter_capabilities.length() > 0 && !self.acs.covers(filter_capabilities) {
    return false
  }
  match conditions {
    Some(c) => if !c.matches(self) { return false }
    None => ()
  }
  true
}

///|
/// ADP 检索与匹配：discoverable 可见性过滤 + 能力覆盖过滤（filter 为空表示不过滤）
/// + 发现条件多维过滤（185.5 §6.1a2)：conditions 为 None 表示不启用
/// ADP retrieval and matching: discoverable visibility + capability coverage
/// (an empty filter means no filtering) + multi-dimensional discovery conditions.
pub fn match_nodes(
  nodes : ArrayView[AgentNode],
  filter_capabilities : ArrayView[String],
  require_discoverable~ : Bool = true,
  conditions~ : DiscoveryFilter? = None,
) -> Array[AgentNode] {
  let out : Array[AgentNode] = []
  for node in nodes {
    if node.matches(filter_capabilities, require_discoverable~, conditions~) {
      out.push(node)
    }
  }
  out
}

///|
/// GB/Z 185.5 §6.1a2) 发现条件：自然语言描述宜作为必要条件，同时可组合包含智能体
/// 名称、身份码等一种或多种其他信息。本库将三维建模为可选过滤器
///（None 或空串 = 该维度不约束）：description/name 子串匹配，aic 精确匹配。
#derive(Eq, Debug)
pub(all) struct DiscoveryFilter {
  description : String?
  name : String?
  aic : String?
}

///|
/// 发现条件匹配：None/空串维度不约束；description/name 子串，aic 精确
pub fn DiscoveryFilter::matches(
  self : DiscoveryFilter,
  node : AgentNode,
) -> Bool {
  match self.description {
    Some(d) =>
      if d.length() > 0 {
        match node.description {
          Some(nd) => if !nd.contains(d) { return false }
          None => return false
        }
      }
    None => ()
  }
  match self.name {
    Some(n) =>
      if n.length() > 0 && !node.display_name.contains(n) {
        return false
      }
    None => ()
  }
  match self.aic {
    Some(a) => if a.length() > 0 && node.identity.aic != a { return false }
    None => ()
  }
  true
}

///|
pub extend AgentNode with Eq::{equal, not_equal}

///|
pub extend AgentNode with @moonbitlang/core/debug.Debug::{to_repr}

///|
pub extend DiscoveryFilter with Eq::{equal, not_equal}

///|
pub extend DiscoveryFilter with @moonbitlang/core/debug.Debug::{to_repr}
