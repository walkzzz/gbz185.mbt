// GB/Z 185 wire 层：公共 JSON helpers（重叠钉扎 #4——避免各协议包复制）
// GB/Z 185 wire layer: shared JSON helpers (overlap pinning #4 — avoids duplication across protocol packages)

///|
pub fn json_string_array_opt(
  j : Json,
  key : String,
) -> Array[String] raise JsonWireError {
  match j {
    Object(fields) =>
      match fields.get(key) {
        Some(Array(items)) => {
          let out : Array[String] = []
          for item in items {
            match item {
              String(s) => out.push(s)
              _ => raise BadType(key, "string-array")
            }
          }
          out
        }
        Some(_) => raise BadType(key, "array")
        None => []
      }
    _ => raise BadType(key, "object")
  }
}

///|
/// 必需字符串数组字段：缺失或非字符串数组即报错（对照 json_string_array_opt：缺失视为空）
pub fn json_string_array(
  j : Json,
  key : String,
) -> Array[String] raise JsonWireError {
  match j {
    Object(fields) =>
      match fields.get(key) {
        Some(Array(items)) => {
          let out : Array[String] = []
          for item in items {
            match item {
              String(s) => out.push(s)
              _ => raise BadType(key, "string-array")
            }
          }
          out
        }
        Some(_) => raise BadType(key, "array")
        None => raise MissingField(key)
      }
    _ => raise BadType(key, "object")
  }
}

///|
/// 安全整数域判定：NaN / ±Inf 与 |n| ≥ 2^53 的数值不能进入整数解码。
/// 否则 `Double.to_int64()` 会饱和成 Int64 边界（NaN 甚至变成 0），畸形 JSON
/// 就能静默伪装成合法整数；落在域内的非整值再由 `reject_fractional` 拒绝。
/// Safe-integer-domain guard: NaN / ±Inf and |n| ≥ 2^53 are rejected before
/// `Double.to_int64()` can saturate (NaN becomes 0), so malformed JSON can never
/// silently turn into a plausible integer. In-domain fractional values are still
/// rejected by `reject_fractional`.
fn reject_unsafe_integer(key : String, n : Double) -> Unit raise JsonWireError {
  if !(n > -9007199254740992.0 && n < 9007199254740992.0) {
    raise BadType(key, "integer")
  }
}

///|
/// 整值性判定：JSON 用 double 表示数字，`1.9` 这类小数必须拒绝而不是悄悄截断。
/// 超出 2^53 后 double 已无法区分整数与小数，已由 `reject_unsafe_integer` 先行拒绝。
fn reject_fractional(key : String, n : Double) -> Unit raise JsonWireError {
  let i = n.to_int64()
  if n >= -9007199254740992.0 && n <= 9007199254740992.0 && n != i.to_double() {
    raise BadType(key, "integer")
  }
}

///|
pub fn json_int64_field(j : Json, key : String) -> Int64 raise JsonWireError {
  match j {
    Object(fields) =>
      match fields.get(key) {
        Some(Number(n, ..)) => {
          reject_unsafe_integer(key, n)
          reject_fractional(key, n)
          n.to_int64()
        }
        Some(_) => raise BadType(key, "number")
        None => raise MissingField(key)
      }
    _ => raise BadType(key, "object")
  }
}

///|
pub fn json_string_field(j : Json, key : String) -> String raise JsonWireError {
  match j {
    Object(fields) =>
      match fields.get(key) {
        Some(String(s)) => s
        Some(_) => raise BadType(key, "string")
        None => raise MissingField(key)
      }
    _ => raise BadType(key, "object")
  }
}

///|
pub fn json_bool_field(j : Json, key : String) -> Bool raise JsonWireError {
  match j {
    Object(fields) =>
      match fields.get(key) {
        Some(True) => true
        Some(False) => false
        Some(_) => raise BadType(key, "boolean")
        None => raise MissingField(key)
      }
    _ => raise BadType(key, "object")
  }
}

///|
pub fn json_optional_string(
  j : Json,
  key : String,
) -> String? raise JsonWireError {
  match j {
    Object(fields) =>
      match fields.get(key) {
        Some(String(s)) => Some(s)
        Some(Null) => None
        Some(_) => raise BadType(key, "string|null")
        None => None
      }
    _ => raise BadType(key, "object")
  }
}

///|
/// 宽松对象字段：存在即返回任意 Json（自由 Json 槽位用，如信封 payload）；
/// 标准字段必须为 JSON 对象（schema/metadata 等）时用 json_object_field_strict
pub fn json_object_field(j : Json, key : String) -> Json raise JsonWireError {
  match j {
    Object(fields) =>
      match fields.get(key) {
        Some(o) => o
        _ => raise MissingField(key)
      }
    _ => raise BadType(key, "object")
  }
}

///|
/// 严格对象字段：字段必须为 JSON 对象（schema/metadata 等标准字段）；
/// 缺失 → MissingField，非对象 → BadType（对照 json_object_field 的宽松语义）
pub fn json_object_field_strict(
  j : Json,
  key : String,
) -> Json raise JsonWireError {
  match j {
    Object(fields) =>
      match fields.get(key) {
        Some(v) =>
          match v {
            Object(_) => v
            _ => raise BadType(key, "object")
          }
        None => raise MissingField(key)
      }
    _ => raise BadType(key, "object")
  }
}

///|
/// 可选对象字段：缺失/null → None；存在时必须为 JSON 对象（与严格对象字段同口径）
pub fn json_optional_object(
  j : Json,
  key : String,
) -> Json? raise JsonWireError {
  match j {
    Object(fields) =>
      match fields.get(key) {
        Some(v) =>
          match v {
            Object(_) => Some(v)
            Null => None
            _ => raise BadType(key, "object")
          }
        None => None
      }
    _ => raise BadType(key, "object")
  }
}

///|
pub fn json_optional_int64(
  j : Json,
  key : String,
) -> Int64? raise JsonWireError {
  match j {
    Object(fields) =>
      match fields.get(key) {
        Some(Number(n, ..)) => {
          reject_unsafe_integer(key, n)
          reject_fractional(key, n)
          Some(n.to_int64())
        }
        Some(Null) => None
        Some(_) => raise BadType(key, "number|null")
        None => None
      }
    _ => raise BadType(key, "object")
  }
}

///|
/// 可选布尔字段：缺失/null → None（与 opt_bool_to_json 对称）
pub fn json_optional_bool(j : Json, key : String) -> Bool? raise JsonWireError {
  match j {
    Object(fields) =>
      match fields.get(key) {
        Some(True) => Some(true)
        Some(False) => Some(false)
        Some(Null) => None
        Some(_) => raise BadType(key, "boolean|null")
        None => None
      }
    _ => raise BadType(key, "object")
  }
}

///|
/// 可选任意 Json 字段：缺失/null → None（与 to_json 的 None → null 对称）
pub fn json_optional_any(j : Json, key : String) -> Json? raise JsonWireError {
  match j {
    Object(fields) =>
      match fields.get(key) {
        Some(Null) => None
        Some(v) => Some(v)
        None => None
      }
    _ => raise BadType(key, "object")
  }
}

///|
/// 可选字符串 → wire 形态（Some → 字符串，None → null）；与 json_optional_string 对称
pub fn opt_string_to_json(s : String?) -> Json {
  match s {
    Some(v) => Json::string(v)
    None => Json::null()
  }
}

///|
/// 可选布尔 → wire 形态（Some → true/false，None → null）；与 json_optional_bool 对称
pub fn opt_bool_to_json(b : Bool?) -> Json {
  match b {
    Some(v) => Json(v)
    None => Json::null()
  }
}

///|
/// 任意字符串 → 32 字节 chacha8 种子（循环填充；小模型 mock 数据生成器用）。
/// 空串显式返回 32 个 0 字节——不能对空字节数组做取模（否则 SIGFPE 进程中止）。
/// Any string → 32-byte chacha8 seed (cyclic fill for mock generators).
/// Empty input returns 32 zero bytes explicitly; taking `% 0` would abort with SIGFPE.
pub fn seed32_bytes(s : String) -> Bytes {
  let base = @ascii.encode(s)
  let out : Array[Byte] = []
  if base.length() == 0 {
    for _ in 0..<32 {
      out.push((0).to_byte())
    }
    return Bytes::from_array(out)
  }
  for i in 0..<32 {
    out.push(base[i % base.length()])
  }
  Bytes::from_array(out)
}

///|
fn hex_digit(v : Int32) -> Char {
  // v ∈ [0,15] 保证 ASCII 安全，to_char() 恒返回 Some
  (if v < 10 { 48 + v } else { 87 + v }).to_char().unwrap()
}

///|
/// Bytes → 小写 hex 字符串（证书指纹编码用）
pub fn bytes_hex(b : Bytes) -> String {
  let buf = StringBuilder()
  for i in 0..<b.length() {
    let v = b[i].to_int()
    buf.write_char(hex_digit(v / 16))
    buf.write_char(hex_digit(v % 16))
  }
  buf.to_string()
}
