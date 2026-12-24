// registry/challenge.mbt 的测试：一次性、限时、会话绑定、序号唯一性、清理。

///|
struct ChSeqSource {
  mut i : Int32
}

///|
impl @registry.ChallengeSource for ChSeqSource with fn next(self) {
  let bytes = Bytes::makei(16, fn(i) { (i + self.i).to_byte() })
  self.i = self.i + 1
  bytes
}

///|
fn ch_is_unknown(r : Result[Unit, @registry.ChallengeRejection]) -> Bool {
  match r {
    Err(ChallengeUnknown) => true
    _ => false
  }
}

///|
fn ch_is_expired(r : Result[Unit, @registry.ChallengeRejection]) -> Bool {
  match r {
    Err(ChallengeExpired) => true
    _ => false
  }
}

///|
fn ch_is_session_mismatch(
  r : Result[Unit, @registry.ChallengeRejection],
) -> Bool {
  match r {
    Err(ChallengeSessionMismatch) => true
    _ => false
  }
}

///|
test "challenge: 签发后可消耗一次，第二次为 ChallengeUnknown" {
  let book = @registry.ChallengeBook::new()
  let src = ChSeqSource::{ i: 0, }
  let c = book.issue(src, session="s1", now=1000L)
  assert_true(c.has_prefix("chal:"))
  assert_eq(book.len(), 1)
  assert_true(book.consume(c, session="s1", now=1001L) is Ok(_))
  assert_eq(book.len(), 0)
  assert_eq(book.consumed_count(), 1)
  assert_true(ch_is_unknown(book.consume(c, session="s1", now=1001L)))
}

///|
test "challenge: 会话不符拒绝，且不消耗（换对会话仍可用）" {
  let book = @registry.ChallengeBook::new()
  let src = ChSeqSource::{ i: 7, }
  let c = book.issue(src, session="s1", now=1000L, ttl=100L)
  assert_true(ch_is_session_mismatch(book.consume(c, session="s2", now=1001L)))
  assert_eq(book.len(), 1)
  assert_true(book.consume(c, session="s1", now=1001L) is Ok(_))
}

///|
test "challenge: 过期拒绝，purge 回收" {
  let book = @registry.ChallengeBook::new()
  let src = ChSeqSource::{ i: 0, }
  let c1 = book.issue(src, session="s1", now=1000L, ttl=10L)
  let _ = book.issue(src, session="s1", now=1000L, ttl=1000L)
  assert_eq(book.purge(now=1005L), 0)
  assert_true(ch_is_expired(book.consume(c1, session="s1", now=1010L)))
  assert_eq(book.len(), 1)
  assert_eq(book.purge(now=2000L), 1)
  assert_eq(book.len(), 0)
}

///|
test "challenge: 序号保证同一随机源下不重复" {
  let book = @registry.ChallengeBook::new()
  let src = ChSeqSource::{ i: 0, }
  let a = book.issue(src, session="s1", now=1000L)
  let b = book.issue(src, session="s1", now=1000L)
  assert_true(a != b)
  assert_eq(book.issued_count(), 2)
  assert_eq(book.len(), 2)
  assert_true(book.consume(a, session="s1", now=1001L) is Ok(_))
  assert_true(book.consume(b, session="s1", now=1001L) is Ok(_))
  assert_eq(book.len(), 0)
}

///|
test "challenge: 未知挑战即使会话/时间都对也拒绝" {
  let book = @registry.ChallengeBook::new()
  assert_true(
    ch_is_unknown(book.consume("chal:deadbeef-0", session="s1", now=1000L)),
  )
  assert_eq(book.consumed_count(), 0)
}

///|
struct ChShortSource {
  len : Int32
}

///|
impl @registry.ChallengeSource for ChShortSource with fn next(self) {
  Bytes::makei(self.len, fn(_i) { (0).to_byte() })
}

///|
test "challenge: 随机材料不足 16 字节 fail-closed（不可被消耗）" {
  let book = @registry.ChallengeBook::new()
  let src = ChShortSource::{ len: 15, }
  let c = book.issue(src, session="s1", now=1000L)
  assert_eq(book.issued_count(), 1)
  // 即使时钟回拨，也不得把短材料挑战当成有效挑战
  assert_true(ch_is_expired(book.consume(c, session="s1", now=1000L)))
  let c2 = book.issue(src, session="s1", now=1000L)
  assert_true(ch_is_expired(book.consume(c2, session="s1", now=0L)))
  // 不可用条目按回收口径直接清理，不留在表里
  let _c3 = book.issue(src, session="s1", now=1000L)
  assert_eq(book.purge(now=0L), 1)
  assert_eq(book.len(), 0)
  // 空材料同样拒绝，且不影响后续正常 16 字节源
  let empty = ChShortSource::{ len: 0, }
  let c4 = book.issue(empty, session="s1", now=1000L)
  assert_true(ch_is_expired(book.consume(c4, session="s1", now=1000L)))
  let good = ChSeqSource::{ i: 3, }
  let ok = book.issue(good, session="s1", now=1000L)
  assert_true(book.consume(ok, session="s1", now=1001L) is Ok(_))
  assert_eq(book.consumed_count(), 1)
}

///|
test "challenge: non-positive ttl fail-closed even with clock rollback" {
  let book = @registry.ChallengeBook::new()
  let src = ChSeqSource::{ i: 0, }
  let zero = book.issue(src, session="s1", now=1000L, ttl=0L)
  assert_true(ch_is_expired(book.consume(zero, session="s1", now=0L)))
  let neg = book.issue(src, session="s1", now=1000L, ttl=-10L)
  assert_true(ch_is_expired(book.consume(neg, session="s1", now=0L)))
  let _bad = book.issue(src, session="s1", now=1000L, ttl=-5L)
  assert_eq(book.purge(now=0L), 1)
  assert_eq(book.len(), 0)
  assert_eq(book.issued_count(), 3)
}

///|
test "challenge: 缺时钟（now <= 0）不放行有效挑战" {
  let book = @registry.ChallengeBook::new()
  let src = ChSeqSource::{ i: 0, }
  let c = book.issue(src, session="s1", now=1000L, ttl=100L)
  assert_true(ch_is_expired(book.consume(c, session="s1", now=0L)))
  assert_eq(book.len(), 0)
  assert_eq(book.consumed_count(), 0)
  let c2 = book.issue(src, session="s1", now=1000L, ttl=100L)
  assert_true(ch_is_expired(book.consume(c2, session="s1", now=-5L)))
  assert_eq(book.len(), 0)
  assert_eq(book.consumed_count(), 0)
}
