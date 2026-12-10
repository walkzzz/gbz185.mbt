///|
/// `registry.EventDigest` 的 SM3 实现：为审计哈希链（GB/Z 185.3 §7.2 c)）提供摘要。
/// 放在 signer 包而非 registry，是为了让 registry 保持可跨 target 编译（本包 native-only）。
/// `sm3_hex` 已把摘要压成 64 位小写十六进制，直接作为链上 mac 使用。

///|
pub(all) struct Sm3EventDigest {}

///|
pub fn Sm3EventDigest::new() -> Sm3EventDigest {
  Sm3EventDigest::{ }
}

///|
pub impl @registry.EventDigest for Sm3EventDigest with fn digest(_self, body) {
  @sm.sm3_hex(@utf8.encode(body))
}
