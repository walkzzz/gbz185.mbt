// GB/Z 185.3 §9.2 a)2) 挑战-应答的**生成侧**。
//
// 0.7.0 只做到「断言携带 chal 并与期望值逐字比对」（消费侧，fail-closed）。
// 本文件补上生成侧的三条硬要求，使挑战值本身可被库里管起来：
//   1) 不可预测：随机材料由宿主以 `ChallengeSource` 注入（库不内置 CSPRNG）；
//   2) 一次性：`consume` 成功即删除，重放一律 `ChallengeUnknown`；
//   3) 限时 + 绑定会话：过期或会话不符都拒绝，`purge` 负责回收。
// 库只负责结构与状态机，随机性来源与传输仍归接入方（与 GAP-2 的 sans-I/O 同口径）。

///|
/// 挑战值随机材料来源。宿主接 CSPRNG / HSM，测试接确定性桩。
pub(open) trait ChallengeSource {
  fn next(Self) -> Bytes
}

///|
/// 挑战被拒的原因。
#derive(Eq, Debug)
pub(all) enum ChallengeRejection {
  /// 未知挑战（从未签发、已被消耗、已被清理）
  ChallengeUnknown
  /// 已过期
  ChallengeExpired
  /// 挑战值属于另一个会话
  ChallengeSessionMismatch
}

///|
/// 挑战值的规范前缀。
pub let challenge_prefix : String = "chal:"

///|
priv struct ChallengeEntry {
  session : String
  expires_at : Int64
  /// 随机材料是否达到最小熵要求（不足 16 字节 = 不可用，fail-closed）
  /// Whether the source material met the minimum-entropy floor (under 16 bytes = unusable).
  valid : Bool
}

///|
/// 一张挑战台账：签发、消耗、清理。
pub(all) struct ChallengeBook {
  priv entries : Map[String, ChallengeEntry]
  priv mut issued : Int32
  priv mut consumed : Int32
}

///|
pub fn ChallengeBook::new() -> ChallengeBook {
  { entries: Map([]), issued: 0, consumed: 0, }
}

///|
fn hex_of(bytes : Bytes) -> String {
  let digits : Array[Char] = [
    '0', '1', '2', '3', '4', '5', '6', '7', '8', '9', 'a', 'b', 'c', 'd', 'e', 'f',
  ]
  let buf = StringBuilder()
  for b in bytes {
    let v = b.to_int() & 0xFF
    buf.write_char(digits[v >> 4])
    buf.write_char(digits[v & 0x0F])
  }
  buf.to_string()
}

///|
/// 签发一个挑战值：`chal:<hex(随机材料)>-<序号>`。
/// 序号保证同一随机源下也不重复；随机材料须不少于 16 字节。
/// 不足 16 字节的随机源按 fail-closed 处理：仍返回挑战值并推进序号，但该条目
/// 标记为不可用，`consume` 一律 `ChallengeExpired`、`purge` 可直接回收。
/// 非正 TTL 同口径标记不可用：否则时钟回拨时负 TTL 挑战会落在未到期区间而被接受。
/// 这样「随机源退化」与「非正 TTL」不会被当成可用挑战放行。
/// Issue a challenge `chal:<hex(material)>-<seq>`. The sequence keeps values unique even
/// from a deterministic source; the material must be at least 16 bytes. A short source is
/// fail-closed: the value is still returned and the counter advances, but the entry is
/// marked unusable so `consume` always yields `ChallengeExpired` and `purge` reclaims it.
/// A non-positive TTL is marked unusable for the same reason (clock rollback could
/// otherwise put a negative-TTL expiry in the future).
pub fn ChallengeBook::issue(
  self : ChallengeBook,
  source : &ChallengeSource,
  session~ : String,
  now~ : Int64,
  ttl~ : Int64 = 60L,
) -> String {
  let material = source.next()
  let challenge = challenge_prefix +
    hex_of(material) +
    "-" +
    self.issued.to_string()
  self.entries[challenge] = {
    session,
    expires_at: now + ttl,
    valid: material.length() >= 16 && ttl > 0L,
  }
  self.issued = self.issued + 1
  challenge
}

///|
/// 消耗一个挑战值。成功即删除（一次性），失败不删除但过期项会被回收。
pub fn ChallengeBook::consume(
  self : ChallengeBook,
  challenge : String,
  session~ : String,
  now~ : Int64,
) -> Result[Unit, ChallengeRejection] {
  match self.entries.get(challenge) {
    None => Err(ChallengeUnknown)
    Some(entry) =>
      // 缺时钟（now <= 0）不放行带到期时刻的挑战：与凭证/会话授权/断言的缺时钟口径一致，
      // 忘记传 now 是配置错误，不能等价于「尚未到期」。过期条目按一次性台账口径一并回收。
      if !entry.valid || now <= 0L || now >= entry.expires_at {
        let _ = self.entries.remove(challenge)
        Err(ChallengeExpired)
      } else if entry.session != session {
        Err(ChallengeSessionMismatch)
      } else {
        let _ = self.entries.remove(challenge)
        self.consumed = self.consumed + 1
        Ok(())
      }
  }
}

///|
/// 清理全部过期挑战，返回清理条数。
pub fn ChallengeBook::purge(self : ChallengeBook, now~ : Int64) -> Int32 {
  let mut dropped = 0
  for challenge, entry in self.entries {
    if !entry.valid || now >= entry.expires_at {
      let _ = self.entries.remove(challenge)
      dropped = dropped + 1
    }
  }
  dropped
}

///|
/// 台账中尚未使用的挑战数。
pub fn ChallengeBook::len(self : ChallengeBook) -> Int32 {
  self.entries.length()
}

///|
/// 累计签发数。
pub fn ChallengeBook::issued_count(self : ChallengeBook) -> Int32 {
  self.issued
}

///|
/// 累计成功消耗数。
pub fn ChallengeBook::consumed_count(self : ChallengeBook) -> Int32 {
  self.consumed
}
