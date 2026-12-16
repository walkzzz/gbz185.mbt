// registry 世代墓碑的饱和语义（白盒，0.13.4）：
// 墓碑是本 URN 上次注销时的 epoch，重新注册从墓碑 +1 起算；
// 到达 Int32 上限后必须停在原地（fail-closed：epoch_exhausted 恒真），
// 不能回绕——回绕会让上一轮注销前签发的断言重新有效。

///|
struct WbAccept {}

///|
impl CAIVerifier for WbAccept with fn verify(_self, _cai, subject) {
  Some(CredentialVerdict::new(subject_urn=subject))
}

///|
fn wb_node(urn : String) -> @discovery.AgentNode {
  @discovery.AgentNode::from_frontmatter(
    urn,
    urn,
    NoIdentity,
    true,
    ["skill:demo"],
    [],
    [],
  )
}

///|
fn wb_epoch(reg : TokenRegistry, urn : String) -> Int32 {
  match reg.entries.get(urn) {
    Some(e) => e.auth_epoch
    None => -1
  }
}

///|
test "epoch tombstone saturates at int32 max instead of wrapping" {
  let reg = TokenRegistry::new()
  let urn = "urn:agent:wb_sat"
  let _ = reg.register(wb_node(urn), WbAccept::{}) catch { _ => panic() }
  reg.epoch_tombstones[urn] = 2147483647
  let _ = reg.entries.remove(urn)
  let _ = reg.register(wb_node(urn), WbAccept::{}) catch { _ => panic() }
  // 饱和：停在上限，且对外可见为「世代耗尽」
  assert_eq(wb_epoch(reg, urn), 2147483647)
  assert_true(reg.epoch_exhausted(urn))
}

///|
test "epoch tombstone below the ceiling advances by one" {
  let reg = TokenRegistry::new()
  let urn = "urn:agent:wb_step"
  let _ = reg.register(wb_node(urn), WbAccept::{}) catch { _ => panic() }
  reg.epoch_tombstones[urn] = 7
  let _ = reg.entries.remove(urn)
  let _ = reg.register(wb_node(urn), WbAccept::{}) catch { _ => panic() }
  assert_eq(wb_epoch(reg, urn), 8)
  assert_false(reg.epoch_exhausted(urn))
}

///|
test "epoch tombstone is per urn and does not leak across subjects" {
  let reg = TokenRegistry::new()
  let a = "urn:agent:wb_a"
  let b = "urn:agent:wb_b"
  let _ = reg.register(wb_node(a), WbAccept::{}) catch { _ => panic() }
  let _ = reg.unregister(a) catch { _ => panic() }
  let _ = reg.register(wb_node(b), WbAccept::{}) catch { _ => panic() }
  // b 的世代不受 a 的注销影响（墓碑逐 URN 记录）
  assert_eq(wb_epoch(reg, b), 0)
}
