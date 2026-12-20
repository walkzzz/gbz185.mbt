// registry 快照隔离回归（第四轮加固）：AgentNode 的 ACS 数组是可变引用，
// 注册表在存入与对外返回时都必须拷贝数组，避免绕过审计与世代推进改写能力集。

///|
struct SnapAccept {}

///|
impl @registry.CAIVerifier for SnapAccept with fn verify(_self, _cai, subject) {
  Some(@registry.CredentialVerdict::new(subject_urn=subject))
}

///|
fn snap_node(urn : String, caps : Array[String]) -> @discovery.AgentNode {
  @discovery.AgentNode::from_frontmatter(
    urn,
    "N",
    NoIdentity,
    true,
    caps,
    ["in"],
    ["out"],
  )
}

///|
test "registry snapshots isolate ACS arrays on register, update and read" {
  let reg = @registry.TokenRegistry::new()
  let urn = "urn:agent:snap"
  let node = snap_node(urn, ["skill:demo"])
  let _ = @registry.TokenRegistry::register(reg, node, SnapAccept::{ }) catch {
    _ => panic()
  }
  // 调用方持有原 node 的数组不应影响注册表
  let caller_caps = node.acs.capabilities
  caller_caps.push("skill:admin")
  assert_eq(
    @registry.TokenRegistry::lookup(reg, urn).unwrap().acs.capabilities,
    ["skill:demo"],
  )
  assert_eq(
    @registry.TokenRegistry::find_by_capability(reg, ["skill:admin"]).length(),
    0,
  )
  // 从 lookup / list_active / find_by_capability 拿到的节点也不能改写内部数组
  let leaked = @registry.TokenRegistry::lookup(reg, urn).unwrap()
  leaked.acs.capabilities.push("skill:leak")
  let active = @registry.TokenRegistry::list_active(reg)
  assert_eq(active[0].acs.capabilities, ["skill:demo"])
  active[0].acs.capabilities.push("skill:list-leak")
  let found = @registry.TokenRegistry::find_by_capability(reg, ["skill:demo"])
  assert_eq(found[0].acs.capabilities, ["skill:demo"])
  found[0].acs.capabilities.push("skill:find-leak")
  assert_eq(
    @registry.TokenRegistry::lookup(reg, urn).unwrap().acs.capabilities,
    ["skill:demo"],
  )
  assert_eq(
    @registry.TokenRegistry::find_by_capability(reg, ["skill:leak"]).length(),
    0,
  )
  assert_eq(
    @registry.TokenRegistry::find_by_capability(reg, ["skill:list-leak"]).length(),
    0,
  )
  assert_eq(
    @registry.TokenRegistry::find_by_capability(reg, ["skill:find-leak"]).length(),
    0,
  )
  // update 的参数数组同样隔离
  let next = snap_node(urn, ["skill:next"])
  @registry.TokenRegistry::update(reg, urn, next, SnapAccept::{ }) catch {
    _ => panic()
  }
  let next_caps = next.acs.capabilities
  next_caps.push("skill:update-leak")
  assert_eq(
    @registry.TokenRegistry::lookup(reg, urn).unwrap().acs.capabilities,
    ["skill:next"],
  )
  assert_eq(
    @registry.TokenRegistry::find_by_capability(reg, ["skill:update-leak"]).length(),
    0,
  )
}
