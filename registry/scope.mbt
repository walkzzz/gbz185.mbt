///|
/// 授权范围（scope）集合运算：断言与委托链共用。
/// 范围表示为能力标识数组（如 `["cap:read", "cap:write"]`），"*" 表示全部。
/// Scope set algebra shared by assertions and delegation chains.

///|
/// 子集判定：`sub` 的每个元素都在 `sup` 里；`sup` 含 "*" 视为全量。
///
/// `"*"` 是「全部能力」而不是可忽略项：`sub` 含 "*" 时，只有 `sup` 也含 "*" 才成立。
/// 早期实现把子集合里的 "*" 直接跳过，等价于「请求全量 = 无需授权」，
/// 使只授 `cap:read` 的断言/委托能通过全量请求（已修，见 `scope_test.mbt`）。
pub fn scope_subset(sub : Array[String], sup : Array[String]) -> Bool {
  for s in sub {
    let mut hit = false
    for u in sup {
      if u == "*" || u == s {
        hit = true
        break
      }
    }
    if !hit {
      return false
    }
  }
  true
}

///|
/// 请求范围是否被授予范围覆盖（空请求 = 不限制）。
pub fn scope_covers(granted : Array[String], requested : Array[String]) -> Bool {
  if requested.length() == 0 {
    return true
  }
  scope_subset(requested, granted)
}

///|
/// 规范化文本（写进签名覆盖串）：逗号分隔、保持给定顺序，空集为空串。
pub fn scope_text(scope : Array[String]) -> String {
  let mut out = ""
  let mut first = true
  for s in scope {
    if !first {
      out = out + ","
    }
    out = out + s
    first = false
  }
  out
}
