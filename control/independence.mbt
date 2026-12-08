// 冗余独立性（融合框架 §一 第三项主张）：软件副本常共享同一二进制、配置、数据库，
// 失效高度相关——三副本不能自动把缺陷概率变成三次方。本模块只回答一个可检验的问题：
// 这些副本之间是否存在共同原因（共享依赖）；存在时，有效冗余度为 1。
// Replica independence (§一 claim 3): software replicas often share binaries,
// configuration and databases, so failures are correlated. This module answers one
// checkable question — do the replicas share a dependency? If so, effective
// redundancy is 1, regardless of the copy count.

///|
/// 副本画像：名称 + 共享依赖（配置中心/数据库/证书/基础镜像/同一团队等）
/// Replica profile: name plus shared dependencies (config store, database,
/// certificate, base image, same team, ...).
#derive(Eq, Debug)
pub(all) struct ReplicaProfile {
  name : String
  shared_dependencies : Array[String]
}

///|
pub extend ReplicaProfile with Eq::{equal, not_equal}

///|
pub extend ReplicaProfile with @moonbitlang/core/debug.Debug::{to_repr}

///|
pub fn ReplicaProfile::new(
  name : String,
  shared_dependencies : Array[String],
) -> ReplicaProfile {
  { name, shared_dependencies, }
}

///|
/// 共同原因（出现在 ≥2 个副本中的依赖；去重 + shortlex 确定性顺序）
///
/// 排序口径与 `urn_list` / `queue_urns` 一致（MoonBit String Compare 为
/// shortlex，见 GAP-5）：同一输入永远得到同一清单。
/// Common causes: dependencies shared by >= 2 replicas (deduped, deterministic
/// shortlex order, same convention as urn_list).
pub fn common_causes(replicas : ArrayView[ReplicaProfile]) -> Array[String] {
  let counts : Map[String, Int32] = Map([])
  for r in replicas {
    let seen : Array[String] = []
    for dep in r.shared_dependencies {
      if !seen.contains(dep) {
        seen.push(dep)
        match counts.get(dep) {
          Some(n) => counts[dep] = n + 1
          None => counts[dep] = 1
        }
      }
    }
  }
  let out : Array[String] = []
  for dep, n in counts {
    if n >= 2 {
      out.push(dep)
    }
  }
  out.sort()
  out
}

///|
/// 有效冗余度：存在共同原因时为 1（副本数再多也只有一份失效域），否则为副本数
/// Effective redundancy: 1 when any common cause exists, otherwise the copy count.
pub fn effective_redundancy(replicas : ArrayView[ReplicaProfile]) -> Int32 {
  @verify.redundancy_effective(
    common_causes(replicas).length(),
    replicas.length(),
  )
}

///|
/// “N 副本冗余”声明是否站得住：副本数足够且无共同原因
/// Whether an "N-copy redundancy" claim holds: enough replicas and no common cause.
pub fn claim_supported(
  replicas : ArrayView[ReplicaProfile],
  claimed_copies : Int32,
) -> Bool {
  claimed_copies >= 1 &&
  replicas.length() >= claimed_copies &&
  common_causes(replicas).length() == 0
}
