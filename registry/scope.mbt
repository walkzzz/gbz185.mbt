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
/// 规范串单字段转义：反斜杠、换行、回车转义，防止字段值伪造后续 `key=value` 行。
/// Canonical claim-field escaping: backslash/newline/CR are escaped so a field value
/// cannot forge the next `key=value` line (or split one field into two).
/// 普通值（不含这三类字符）逐字不变，保持历史 `@1`–`@4` 字节兼容。
fn claim_escape(s : String) -> String {
  let buf = StringBuilder()
  for c in s {
    match c {
      '\\' => buf.write_string("\\\\")
      '\n' => buf.write_string("\\n")
      '\r' => buf.write_string("\\r")
      _ => buf.write_char(c)
    }
  }
  buf.to_string()
}

///|
/// 范围元素转义：在 `claim_escape` 基础上再转义逗号，使数组拼接单射
/// （`["a,b"]` 与 `["a", "b"]` 不再撞成同一规范文本）。
/// Scope-element escaping: also escapes commas so joining an array is injective
/// (`["a,b"]` and `["a", "b"]` can no longer collide into the same canonical text).
fn scope_escape(s : String) -> String {
  let buf = StringBuilder()
  for c in s {
    match c {
      '\\' => buf.write_string("\\\\")
      ',' => buf.write_string("\\,")
      '\n' => buf.write_string("\\n")
      '\r' => buf.write_string("\\r")
      _ => buf.write_char(c)
    }
  }
  buf.to_string()
}

///|
/// 规范化文本（写进签名覆盖串）：逗号分隔、保持给定顺序，空集为空串。
/// 元素按 `scope_escape` 转义，保证不同数组不会产生同一规范文本。
/// Canonical scope text: comma-separated in given order; elements are escaped so
/// distinct arrays never serialize identically.
pub fn scope_text(scope : Array[String]) -> String {
  let buf = StringBuilder()
  let mut first = true
  for s in scope {
    if !first {
      buf.write_string(",")
    }
    buf.write_string(scope_escape(s))
    first = false
  }
  buf.to_string()
}
