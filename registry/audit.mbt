///|
/// GB/Z 185.3 §7.2 c)：审计日志应可检测篡改。
/// 实现为哈希链：每条记录 mac_i = H(prev_{i-1} || seq_i || body_i)，
/// prev_0 为固定创世串；任一条被改、删、换序都会在 `first_tampered` 处暴露。
/// 摘要算法以 trait 注入（`sm` 包的 SM3 实现见 `signer/Sm3EventDigest`），
/// 以保持本包 sans-I/O、零第三方依赖、可跨 target 编译。

///|
/// 事件摘要注入点（默认实现：SM3，见 signer 包）。
pub(open) trait EventDigest {
  fn digest(Self, String) -> String
}

///|
/// 一条审计记录。
pub(all) struct AuditEntry {
  seq : Int32
  prev : String
  body : String
  mac : String
}

///|
/// 审计链。
pub(all) struct AuditChain {
  priv entries : Array[AuditEntry]
  priv mut head_mac : String
}

///|
/// 链首固定锚（genesis）。
pub fn audit_genesis() -> String {
  "gbz185.3/audit@1"
}

///|
pub fn AuditChain::new() -> AuditChain {
  { entries: [], head_mac: audit_genesis(), }
}

///|
fn audit_mac(
  digest : &EventDigest,
  prev : String,
  seq : Int32,
  body : String,
) -> String {
  digest.digest("\{prev}\n\{seq}\n\{body}")
}

///|
/// 追加一条记录，返回落链后的条目（mac 已算好）。
pub fn AuditChain::append(
  self : AuditChain,
  digest : &EventDigest,
  body : String,
) -> AuditEntry {
  let seq = self.entries.length()
  let mac = audit_mac(digest, self.head_mac, seq, body)
  let entry = { seq, prev: self.head_mac, body, mac, }
  self.entries.push(entry)
  self.head_mac = mac
  entry
}

///|
pub fn AuditChain::len(self : AuditChain) -> Int32 {
  self.entries.length()
}

///|
/// 当前链头摘要，可对外发布/锚定（第三方只需记住它）。
pub fn AuditChain::head(self : AuditChain) -> String {
  self.head_mac
}

///|
pub fn AuditChain::entries(self : AuditChain) -> Array[AuditEntry] {
  self.entries[:].to_owned()
}

///|
/// 从第 0 条起重算整链：返回第一处不一致的下标，全链完好返回 None。
pub fn AuditChain::first_tampered(
  self : AuditChain,
  digest : &EventDigest,
) -> Int32? {
  let mut prev = audit_genesis()
  let mut i = 0
  for e in self.entries {
    if e.seq != i || e.prev != prev {
      return Some(i)
    }
    if e.mac != audit_mac(digest, e.prev, e.seq, e.body) {
      return Some(i)
    }
    prev = e.mac
    i = i + 1
  }
  if prev != self.head_mac {
    return Some(i)
  }
  None
}

///|
pub fn AuditChain::verify(self : AuditChain, digest : &EventDigest) -> Bool {
  self.first_tampered(digest) is None
}
