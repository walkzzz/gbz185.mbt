// GB/Z 185.3 §9 → 185.6 会话授权门禁黑盒测试：
// 未授权不得收包、授权后可收包、撤销/到期即失效、非断言来源的策略同样可注入。

///|
test "authorized sessions: grant, revoke and expiry" {
  let auth = @aip.AuthorizedSessions::new()
  assert_false(auth.is_granted("s1"))
  assert_eq(auth.count(), 0)
  auth.grant("s1")
  assert_true(auth.is_granted("s1"))
  assert_true(auth.is_granted("s1", now=9999999999L))
  // 到期条目
  auth.grant("s2", expires_at=100L)
  assert_true(auth.is_granted("s2", now=100L))
  assert_false(auth.is_granted("s2", now=101L))
  assert_eq(auth.count(), 2)
  assert_eq(auth.purge(now=101L), 1)
  assert_eq(auth.count(), 1)
  // 撤销幂等
  auth.revoke("s1")
  auth.revoke("s1")
  assert_false(auth.is_granted("s1"))
  assert_eq(auth.count(), 0)
}

///|
/// 无时钟（`now` 取默认 0）不得等于「永不过期」：带到期时刻的授权在没有时钟时一律拒绝，
/// 不带到期的授权不受影响。
test "authorized sessions: expiring grant requires a clock" {
  let auth = @aip.AuthorizedSessions::new()
  auth.grant("s1", expires_at=100L)
  assert_false(auth.is_granted("s1"))
  assert_true(auth.is_granted("s1", now=1L))
  assert_true(auth.is_granted("s1", now=100L))
  assert_false(auth.is_granted("s1", now=101L))
  auth.grant("s2")
  assert_true(auth.is_granted("s2"))
}

///|
test "recv_authorized rejects before watermark advance, then accepts" {
  let session = @aip.AipSession::open("sess-auth", "urn:agent:a", "urn:agent:b")
  let out = session.send(Event, Json::empty_object()) catch { _ => panic() }
  let incoming = {
    ..out,
    sender_urn: "urn:agent:b",
    recipient_urn: "urn:agent:a",
    seq: 1L,
  }
  let auth = @aip.AuthorizedSessions::new()
  let mut denied = false
  try {
    let _ = session.recv_authorized(incoming, auth, now=10L)
    panic()
  } catch {
    Authorization(_) => denied = true
    _ => panic()
  }
  assert_true(denied)
  // 未授权被拒时不得推进水位、不得计数
  assert_eq(session.inbox_watermark(), 0L)
  assert_eq(session.message_count(), 0)
  // 授权后放行
  auth.grant("sess-auth", expires_at=20L)
  let msg = session.recv_authorized(incoming, auth, now=10L) catch {
    _ => panic()
  }
  assert_eq(msg.message_id, "sess-auth#1")
  assert_eq(session.inbox_watermark(), 1L)
  // 撤销后同一会话再次被拒
  auth.revoke("sess-auth")
  let mut revoked = false
  try {
    let next = { ..incoming, seq: 2L, }
    let _ = session.recv_authorized(next, auth, now=11L)
    panic()
  } catch {
    Authorization(_) => revoked = true
    _ => panic()
  }
  assert_true(revoked)
}

///|
test "recv_authorized honours injected policy authorizer" {
  let session = @aip.AipSession::open(
    "sess-policy", "urn:agent:a", "urn:agent:b",
  )
  let out = session.send(Heartbeat, Json::empty_object()) catch { _ => panic() }
  let incoming = {
    ..out,
    sender_urn: "urn:agent:b",
    recipient_urn: "urn:agent:a",
    seq: 1L,
  }
  let policy = DenyAll::{ }
  let mut denied = false
  try {
    let _ = session.recv_authorized(incoming, policy, now=0L)
    panic()
  } catch {
    Authorization(_) => denied = true
    _ => panic()
  }
  assert_true(denied)
  let allow = AllowAll::{ }
  let _ = session.recv_authorized(incoming, allow, now=0L) catch {
    _ => panic()
  }
  assert_eq(session.inbox_watermark(), 1L)
}

///|
struct DenyAll {}

///|
pub impl @aip.SessionAuthorizer for DenyAll with fn authorize(
  _self,
  _session_id,
  _now,
) -> Bool {
  false
}

///|
struct AllowAll {}

///|
pub impl @aip.SessionAuthorizer for AllowAll with fn authorize(
  _self,
  _session_id,
  _now,
) -> Bool {
  true
}

///|
test "authorized sessions: empty session id is never granted" {
  let auth = @aip.AuthorizedSessions::new()
  auth.grant("")
  auth.grant("", expires_at=100L)
  auth.grant("negative", expires_at=-1L)
  assert_eq(auth.count(), 0)
  assert_false(auth.is_granted(""))
  assert_false(auth.is_granted("", now=10L))
  assert_false(auth.is_granted("negative", now=10L))
}
