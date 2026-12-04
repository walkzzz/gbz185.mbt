// GB/Z 185 国密 sm 包：错误分型——实现 wire.ProtocolError 统一契约（GB/T 32905/32907/32918）
// GB/Z 185 sm package: error taxonomy — implements the wire.ProtocolError unified contract (GB/T 32905/32907/32918)

///|
pub(all) suberror SmError {
  InvalidKey(String)
  InvalidIv(String)
  InvalidData(String)
  InvalidId(String)
  InvalidPublicKey(String)
  InvalidSignature(String)
  AuthFailed(String)
  InvalidPadding(String)
}

///|
pub impl Show for SmError with fn output(self, logger) -> Unit {
  match self {
    InvalidKey(m) => logger.write_string("sm/invalid-key: \{m}")
    InvalidIv(m) => logger.write_string("sm/invalid-iv: \{m}")
    InvalidData(m) => logger.write_string("sm/invalid-data: \{m}")
    InvalidId(m) => logger.write_string("sm/invalid-id: \{m}")
    InvalidPublicKey(m) => logger.write_string("sm/invalid-public-key: \{m}")
    InvalidSignature(m) => logger.write_string("sm/invalid-signature: \{m}")
    AuthFailed(m) => logger.write_string("sm/auth-failed: \{m}")
    InvalidPadding(m) => logger.write_string("sm/invalid-padding: \{m}")
  }
}

///|
pub impl ToJson for SmError with fn to_json(self) -> Json {
  match self {
    InvalidKey(m) =>
      { "part": "gbz185.sm", "kind": "invalid-key", "message": m }
    InvalidIv(m) => { "part": "gbz185.sm", "kind": "invalid-iv", "message": m }
    InvalidData(m) =>
      { "part": "gbz185.sm", "kind": "invalid-data", "message": m }
    InvalidId(m) => { "part": "gbz185.sm", "kind": "invalid-id", "message": m }
    InvalidPublicKey(m) =>
      { "part": "gbz185.sm", "kind": "invalid-public-key", "message": m }
    InvalidSignature(m) =>
      { "part": "gbz185.sm", "kind": "invalid-signature", "message": m }
    AuthFailed(m) =>
      { "part": "gbz185.sm", "kind": "auth-failed", "message": m }
    InvalidPadding(m) =>
      { "part": "gbz185.sm", "kind": "invalid-padding", "message": m }
  }
}

///|
pub impl @wire.ProtocolError for SmError with fn part(_self) -> String {
  "gbz185.sm"
}

///|
pub impl @wire.ProtocolError for SmError with fn code(self) -> String {
  match self {
    InvalidKey(_) => "SM-1001"
    InvalidIv(_) => "SM-1002"
    InvalidData(_) => "SM-1003"
    InvalidId(_) => "SM-1004"
    InvalidPublicKey(_) => "SM-1005"
    InvalidSignature(_) => "SM-1006"
    AuthFailed(_) => "SM-1007"
    InvalidPadding(_) => "SM-1008"
  }
}

///|
pub impl @wire.ProtocolError for SmError with fn message(self) -> String {
  match self {
    InvalidKey(m) => "invalid key: \{m}"
    InvalidIv(m) => "invalid iv: \{m}"
    InvalidData(m) => "invalid data: \{m}"
    InvalidId(m) => "invalid id: \{m}"
    InvalidPublicKey(m) => "invalid public key: \{m}"
    InvalidSignature(m) => "invalid signature: \{m}"
    AuthFailed(m) => "authentication failed: \{m}"
    InvalidPadding(m) => "invalid padding: \{m}"
  }
}

///|
/// 错误域：国密为协议栈横切安全模块，统一归属 gbz185.sm
/// Error domain: SM crypto is a cross-cutting security module of the stack, uniformly gbz185.sm.
pub fn SmError::error_domain(_self : SmError) -> String {
  "gbz185.sm"
}

///|
pub extend SmError with Show::{to_string, output}

///|
pub extend SmError with @moonbitlang/core/json.ToJson::{to_json}

///|
pub extend SmError with @wire.ProtocolError::{part, code, message}
