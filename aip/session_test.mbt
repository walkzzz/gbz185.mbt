// GB/Z 185.6 AIP 会话黑盒测试（open/send/recv/close 生命周期 + 防重放 + 身份校验）

///|
test "session: open, send with per-session monotonic seq, receive" {
  let session = @aip.AipSession::open("sess-1", "urn:agent:a", "urn:agent:b")
  assert_true(session.is_active())
  let e1 = session.send(TaskRequest, ("q1" : Json)) catch { _ => panic() }
  let e2 = session.send(Event, ("q2" : Json)) catch { _ => panic() }
  let e3 = session.send(Heartbeat, Json::empty_object()) catch { _ => panic() }
  assert_eq(e1.seq, 1L)
  assert_eq(e2.seq, 2L)
  assert_eq(e3.seq, 3L)
  assert_eq(e1.recipient_urn, "urn:agent:b")
  assert_eq(session.message_count(), 0)
  // 对端回信（seq 独立空间）
  let reply = {
    ..e1,
    sender_urn: "urn:agent:b",
    recipient_urn: "urn:agent:a",
    seq: 1L,
  }
  let msg = session.recv(reply) catch { _ => panic() }
  assert_eq(msg.message_id, "sess-1#1")
  assert_eq(session.message_count(), 1)
  assert_eq(session.inbox_watermark(), 1L)
}

///|
test "session: recv rejects wrong peer and stale seq" {
  let session = @aip.AipSession::open("sess-2", "urn:agent:a", "urn:agent:b")
  let e1 = session.send(Event, ("x" : Json)) catch { _ => panic() }
  let _ = session.recv({
    ..e1,
    sender_urn: "urn:agent:b",
    recipient_urn: "urn:agent:a",
    seq: 1L,
  }) catch {
    _ => panic()
  }
  // 非 peer 发件人拒绝
  let mut wrong_peer = false
  try {
    let _ = session.recv({
      ..e1,
      sender_urn: "urn:agent:c",
      recipient_urn: "urn:agent:a",
      seq: 2L,
    })
    panic()
  } catch {
    Envelope(_) => wrong_peer = true
    _ => panic()
  }
  assert_true(wrong_peer)
  // 陈旧序号拒绝（防重放）
  let mut stale = false
  try {
    let _ = session.recv({
      ..e1,
      sender_urn: "urn:agent:b",
      recipient_urn: "urn:agent:a",
      seq: 1L,
    })
    panic()
  } catch {
    Envelope(_) => stale = true
    _ => panic()
  }
  assert_true(stale)
}

///|
test "session: close rejects send and recv (idempotent close)" {
  let session = @aip.AipSession::open("sess-3", "urn:agent:a", "urn:agent:b")
  session.close()
  session.close()
  let mut send_rejected = false
  try {
    let _ = session.send(Event, ("x" : Json))
    panic()
  } catch {
    Envelope(_) => send_rejected = true
    _ => panic()
  }
  assert_true(send_rejected)
  let mut recv_rejected = false
  try {
    let _ = session.recv({
      envelope_version: @aip.envelope_version(),
      sender_urn: "urn:agent:b",
      recipient_urn: "urn:agent:a",
      seq: 1L,
      timestamp: 0L,
      kind: Event,
      payload: ("x" : Json),
    })
    panic()
  } catch {
    Envelope(_) => recv_rejected = true
    _ => panic()
  }
  assert_true(recv_rejected)
}

///|
test "session: recv rejects envelope of unsupported version" {
  let session = @aip.AipSession::open("sess-4", "urn:agent:a", "urn:agent:b")
  let mut version_rejected = false
  try {
    let _ = session.recv({
      envelope_version: "999",
      sender_urn: "urn:agent:b",
      recipient_urn: "urn:agent:a",
      seq: 1L,
      timestamp: 0L,
      kind: Event,
      payload: ("x" : Json),
    })
    panic()
  } catch {
    Envelope(_) => version_rejected = true
    _ => panic()
  }
  assert_true(version_rejected)
}

///|
test "session: send injects timestamp (default 0; explicit value round-trips)" {
  let session = @aip.AipSession::open("sess-5", "urn:agent:a", "urn:agent:b")
  let e0 = session.send(Event, ("x" : Json)) catch { _ => panic() }
  assert_eq(e0.timestamp, 0L)
  let e1 = session.send(Event, ("y" : Json), timestamp=1700000000L) catch {
    _ => panic()
  }
  assert_eq(e1.timestamp, 1700000000L)
  let back = @aip.AipEnvelope::from_json(e1.to_json()) catch { _ => panic() }
  assert_eq(back, e1)
}

///|
test "session: recv rejects envelope addressed to a third party" {
  let session = @aip.AipSession::open("sess-6", "urn:agent:a", "urn:agent:b")
  let mut rejected = false
  try {
    let _ = session.recv({
      envelope_version: @aip.envelope_version(),
      sender_urn: "urn:agent:b",
      recipient_urn: "urn:agent:c",
      seq: 1L,
      timestamp: 0L,
      kind: Event,
      payload: ("x" : Json),
    })
    panic()
  } catch {
    Envelope(_) => rejected = true
    _ => panic()
  }
  assert_true(rejected)
}

///|
test "session: empty identifiers fail closed for send and recv" {
  let env : @aip.AipEnvelope = {
    envelope_version: @aip.envelope_version(),
    sender_urn: "urn:agent:b",
    recipient_urn: "urn:agent:a",
    seq: 1L,
    timestamp: 0L,
    kind: Event,
    payload: ("x" : Json),
  }
  let cases : Array[(String, String, String)] = [
    ("", "urn:agent:a", "urn:agent:b"),
    ("sess", "", "urn:agent:b"),
    ("sess", "urn:agent:a", ""),
  ]
  for c in cases {
    let (sid, self_urn, peer_urn) = c
    let session = @aip.AipSession::open(sid, self_urn, peer_urn)
    let mut send_rejected = false
    try {
      let _ = session.send(Event, ("x" : Json))
      panic()
    } catch {
      Envelope(msg) =>
        send_rejected = msg.contains("session identifiers must be non-empty")
      _ => panic()
    }
    assert_true(send_rejected)
    let mut recv_rejected = false
    try {
      let _ = session.recv(env)
      panic()
    } catch {
      Envelope(msg) =>
        recv_rejected = msg.contains("session identifiers must be non-empty")
      _ => panic()
    }
    assert_true(recv_rejected)
  }
}
