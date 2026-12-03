// MQ 分发模型黑盒测试（GB/Z 185.6 互联面；ARCH §3.5 投递语义钉扎）

///|
fn mk_env(sender : String, recipient : String, seq : Int64) -> @aip.AipEnvelope {
  {
    envelope_version: @aip.envelope_version(),
    sender_urn: sender,
    recipient_urn: recipient,
    seq,
    timestamp: 0L,
    kind: @aip.Event,
    payload: ("ok" : Json),
  }
}

///|
test "mq publish and pop are FIFO per recipient queue" {
  let b = @aip.MqBroker::new()
  // 交错发布：a/b/c 各收件人的队列互不干扰
  @aip.MqBroker::publish(b, mk_env("urn:agent:s", "urn:agent:a", 1L))
  @aip.MqBroker::publish(b, mk_env("urn:agent:s", "urn:agent:b", 1L))
  @aip.MqBroker::publish(b, mk_env("urn:agent:s", "urn:agent:a", 2L))
  @aip.MqBroker::publish(b, mk_env("urn:agent:s", "urn:agent:c", 1L))
  @aip.MqBroker::publish(b, mk_env("urn:agent:s", "urn:agent:b", 2L))
  assert_eq(b.total_pending(), 5)
  assert_eq(b.pending_count("urn:agent:a"), 2)
  // a 队列 FIFO：1 → 2
  assert_eq(b.pop_next("urn:agent:a").unwrap().seq, 1L)
  assert_eq(b.pop_next("urn:agent:a").unwrap().seq, 2L)
  assert_eq(b.pop_next("urn:agent:a"), None)
  // b 队列 FIFO：1 → 2
  assert_eq(b.pop_next("urn:agent:b").unwrap().seq, 1L)
  assert_eq(b.pop_next("urn:agent:b").unwrap().seq, 2L)
  // c 队列：1
  assert_eq(b.pop_next("urn:agent:c").unwrap().seq, 1L)
  assert_eq(b.total_pending(), 0)
}

///|
test "mq publish with empty recipient raises Mq" {
  let b = @aip.MqBroker::new()
  try {
    @aip.MqBroker::publish(b, mk_env("urn:agent:s", "", 1L))
    panic()
  } catch {
    @aip.Mq(_) => ()
    _ => panic()
  }
  assert_eq(b.total_pending(), 0)
}

///|
test "mq queue full raises Mq and keeps existing entries" {
  let b = @aip.MqBroker::new(max_queue_length=2)
  assert_eq(b.max_queue_length(), 2)
  @aip.MqBroker::publish(b, mk_env("urn:agent:s", "urn:agent:a", 1L))
  @aip.MqBroker::publish(b, mk_env("urn:agent:s", "urn:agent:a", 2L))
  try {
    @aip.MqBroker::publish(b, mk_env("urn:agent:s", "urn:agent:a", 3L))
    panic()
  } catch {
    @aip.Mq(_) => ()
    _ => panic()
  }
  // 背压不丢弃既有消息
  assert_eq(b.pending_count("urn:agent:a"), 2)
  assert_eq(b.pop_next("urn:agent:a").unwrap().seq, 1L)
  assert_eq(b.pop_next("urn:agent:a").unwrap().seq, 2L)
}

///|
test "mq front peeks without consuming; pop on empty or unknown queue is None" {
  let b = @aip.MqBroker::new()
  assert_eq(b.pop_next("urn:agent:nobody"), None)
  assert_eq(b.front("urn:agent:nobody"), None)
  @aip.MqBroker::publish(b, mk_env("urn:agent:s", "urn:agent:a", 7L))
  // 窥视不消费
  assert_eq(b.front("urn:agent:a").unwrap().seq, 7L)
  assert_eq(b.front("urn:agent:a").unwrap().seq, 7L)
  assert_eq(b.pending_count("urn:agent:a"), 1)
  assert_eq(b.pop_next("urn:agent:a").unwrap().seq, 7L)
  assert_eq(b.front("urn:agent:a"), None)
}

///|
test "mq requeue inserts at head; full and mismatch raise Mq" {
  let b = @aip.MqBroker::new(max_queue_length=2)
  @aip.MqBroker::publish(b, mk_env("urn:agent:s", "urn:agent:a", 1L))
  @aip.MqBroker::publish(b, mk_env("urn:agent:s", "urn:agent:a", 2L))
  // 队列满：requeue 拒绝（背压同 publish）
  try {
    @aip.MqBroker::requeue(
      b,
      "urn:agent:a",
      mk_env("urn:agent:s", "urn:agent:a", 1L),
    )
    panic()
  } catch {
    @aip.Mq(_) => ()
    _ => panic()
  }
  // 收件人不匹配：先于容量检查拒绝
  try {
    @aip.MqBroker::requeue(
      b,
      "urn:agent:a",
      mk_env("urn:agent:s", "urn:agent:b", 1L),
    )
    panic()
  } catch {
    @aip.Mq(_) => ()
    _ => panic()
  }
  // 头部重投：pop 出 1 后重投 → 顺序保持 1 → 2
  let first = b.pop_next("urn:agent:a").unwrap()
  assert_eq(first.seq, 1L)
  @aip.MqBroker::requeue(b, "urn:agent:a", first)
  assert_eq(b.pending_count("urn:agent:a"), 2)
  assert_eq(b.pop_next("urn:agent:a").unwrap().seq, 1L)
  assert_eq(b.pop_next("urn:agent:a").unwrap().seq, 2L)
  // 空收件人：requeue 拒绝
  try {
    @aip.MqBroker::requeue(b, "", mk_env("urn:agent:s", "", 1L))
    panic()
  } catch {
    @aip.Mq(_) => ()
    _ => panic()
  }
  // 重投到不存在的队列：与 publish 同语义自动建队
  @aip.MqBroker::requeue(
    b,
    "urn:agent:new",
    mk_env("urn:agent:s", "urn:agent:new", 5L),
  )
  assert_eq(b.pending_count("urn:agent:new"), 1)
  assert_eq(b.pop_next("urn:agent:new").unwrap().seq, 5L)
}

///|
test "mq zero-capacity broker rejects all publishes" {
  let b = @aip.MqBroker::new(max_queue_length=0)
  assert_eq(b.max_queue_length(), 0)
  try {
    @aip.MqBroker::publish(b, mk_env("urn:agent:s", "urn:agent:a", 1L))
    panic()
  } catch {
    @aip.Mq(_) => ()
    _ => panic()
  }
  try {
    @aip.MqBroker::requeue(
      b,
      "urn:agent:a",
      mk_env("urn:agent:s", "urn:agent:a", 1L),
    )
    panic()
  } catch {
    @aip.Mq(_) => ()
    _ => panic()
  }
  assert_eq(b.total_pending(), 0)
}

///|
test "mq dead letter records entries" {
  let b = @aip.MqBroker::new()
  @aip.MqBroker::publish(b, mk_env("urn:agent:s", "urn:agent:a", 1L))
  let env = b.pop_next("urn:agent:a").unwrap()
  @aip.MqBroker::dead_letter(b, "urn:agent:a", env, "stale seq")
  assert_eq(b.dead_letter_count(), 1)
  let entries = b.dead_letters()
  assert_eq(entries.length(), 1)
  assert_eq(entries[0].recipient_urn, "urn:agent:a")
  assert_eq(entries[0].envelope.seq, 1L)
  assert_eq(entries[0].reason, "stale seq")
  assert_eq(b.pending_count("urn:agent:a"), 0)
}

///|
test "mq publish_fanout excludes sender, dedups members, returns delivered count" {
  let b = @aip.MqBroker::new()
  let base = mk_env("urn:agent:s", "urn:agent:group:ops", 1L)
  // 发送者在成员中（须排除）+ m1 重复（须去重）
  let members = ["urn:agent:s", "urn:agent:m1", "urn:agent:m1", "urn:agent:m2"]
  let n = @aip.MqBroker::publish_fanout(b, base, members)
  assert_eq(n, 2)
  assert_eq(b.pending_count("urn:agent:s"), 0)
  assert_eq(b.pending_count("urn:agent:m1"), 1)
  assert_eq(b.pending_count("urn:agent:m2"), 1)
  assert_eq(b.total_pending(), 2)
  // 扇出信封 recipient 已替换为成员 URN
  assert_eq(b.pop_next("urn:agent:m1").unwrap().recipient_urn, "urn:agent:m1")
  assert_eq(b.pop_next("urn:agent:m2").unwrap().recipient_urn, "urn:agent:m2")
}

///|
test "mq publish_fanout atomic rejection when a member queue is full" {
  let b = @aip.MqBroker::new(max_queue_length=1)
  // 预占 m1 队列
  @aip.MqBroker::publish(b, mk_env("urn:agent:other", "urn:agent:m1", 9L))
  let base = mk_env("urn:agent:s", "urn:agent:group:ops", 1L)
  let members = ["urn:agent:m1", "urn:agent:m2"]
  try {
    let _ = @aip.MqBroker::publish_fanout(b, base, members)
    panic()
  } catch {
    @aip.Mq(_) => ()
    _ => panic()
  }
  // 整批拒绝：m2 零入队
  assert_eq(b.pending_count("urn:agent:m1"), 1)
  assert_eq(b.pending_count("urn:agent:m2"), 0)
  assert_eq(b.total_pending(), 1)
}

///|
test "mq end-to-end: dispatch publish pop receive; duplicate delivery is dead-lettered" {
  let a = @discovery.AgentNode::from_frontmatter(
    "urn:agent:a",
    "A",
    @identity.Active,
    true,
    [],
    [],
    [],
  )
  let b = @discovery.AgentNode::from_frontmatter(
    "urn:agent:b",
    "B",
    @identity.Active,
    true,
    [],
    [],
    [],
  )
  let pa = @aip.AipProtocol::new(a)
  let pb = @aip.AipProtocol::new(b)
  let _ = @aip.AipProtocol::handle_discover_response(pa, { nodes: [b], })
  let broker = @aip.MqBroker::new()
  let env = @aip.AipProtocol::dispatch(
    pa,
    @aip.Event,
    "urn:agent:b",
    ("hello" : Json),
  )
  @aip.MqBroker::publish(broker, env)
  let msg = @aip.AipProtocol::receive(
    pb,
    broker.pop_next("urn:agent:b").unwrap(),
  )
  assert_eq(msg.seq, 1L)
  assert_eq(msg.sender_urn, "urn:agent:a")
  // 重复投递（重投同一信封 = 重放）：receive 拒绝 → 显式死信，毒消息不循环
  @aip.MqBroker::requeue(broker, "urn:agent:b", env)
  let dup = broker.pop_next("urn:agent:b").unwrap()
  let mut rejected = false
  try {
    let _ = @aip.AipProtocol::receive(pb, dup)
    panic()
  } catch {
    @aip.Envelope(_) => rejected = true
    _ => panic()
  }
  assert_true(rejected)
  @aip.MqBroker::dead_letter(
    broker, "urn:agent:b", dup, "stale or duplicate seq",
  )
  assert_eq(broker.dead_letter_count(), 1)
  assert_eq(broker.total_pending(), 0)
}

///|
test "mq queue_urns is deterministic shortlex order" {
  let b = @aip.MqBroker::new()
  @aip.MqBroker::publish(b, mk_env("urn:agent:s", "urn:agent:bb", 1L))
  @aip.MqBroker::publish(b, mk_env("urn:agent:s", "urn:agent:a", 1L))
  @aip.MqBroker::publish(b, mk_env("urn:agent:s", "urn:agent:ba", 1L))
  @aip.MqBroker::publish(b, mk_env("urn:agent:s", "urn:agent:aaa", 1L))
  // shortlex（与 peer_urns / urn_list 同口径）：先长度后逐字符——
  // 长度 11 "a" < 长度 12 "ba" < 长度 12 "bb"（等长逐字符）< 长度 13 "aaa"
  assert_eq(b.queue_urns(), [
    "urn:agent:a", "urn:agent:ba", "urn:agent:bb", "urn:agent:aaa",
  ])
  // 队列窗口耗尽重置后 pop 返回 None
  ignore(b.pop_next("urn:agent:a"))
  assert_eq(b.pop_next("urn:agent:a"), None)
}
