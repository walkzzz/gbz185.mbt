// GB/Z 185.6 表 2-5 内容平面黑盒测试（wire 往返 / 必需字段校验 / 标准变量名口径）

///|
fn data_item() -> @aip.AipDataItem {
  {
    data_type: "application/json",
    metadata: { "encoding": "utf-8" },
    payload: { "text": "hello" },
  }
}

///|
fn content_msg() -> @aip.AipContentMessage {
  {
    sender_role: "requester",
    sender_id: "1.2.156.3088.1.1.34C2.478BDF.0",
    session_id: "sess-1",
    task_id: Some("task-1"),
    message_id: "msg-1",
    artifact: Some(@aip.WorkResult),
    final_flag: Some(true),
    chunk_index: Some(0L),
    last_chunk: Some(true),
    data_items: [data_item()],
  }
}

///|
test "content message wire roundtrip preserves all Table 3 fields" {
  let msg = content_msg()
  let back = @aip.AipContentMessage::from_json(msg.to_json()) catch {
    _ => panic()
  }
  assert_eq(back, msg)
}

///|
test "content message roundtrip with absent optional fields" {
  let msg : @aip.AipContentMessage = {
    sender_role: "service",
    sender_id: "1.2.156.3088.1.1.34C2.478BDF.1",
    session_id: "sess-1",
    task_id: None,
    message_id: "msg-2",
    artifact: None,
    final_flag: None,
    chunk_index: None,
    last_chunk: None,
    data_items: [],
  }
  let back = @aip.AipContentMessage::from_json(msg.to_json()) catch {
    _ => panic()
  }
  assert_eq(back, msg)
}

///|
test "content message from_json rejects missing required field" {
  let missing = try {
    let _ = @aip.AipContentMessage::from_json({
      "senderId": "x",
      "sessionId": "s",
      "id": "m",
      "dataItems": [],
    })
    ""
  } catch {
    @wire.MissingField(field) => field
    _ => "unexpected"
  }
  assert_eq(missing, "senderRole")
}

///|
test "content wire keys follow the standard Table variable names" {
  let j = content_msg().to_json()
  match j {
    Object(fields) => {
      assert_true(fields.get("senderRole") is Some(_))
      assert_true(fields.get("senderId") is Some(_))
      assert_true(fields.get("sessionId") is Some(_))
      assert_true(fields.get("taskId") is Some(_))
      assert_true(fields.get("dataItems") is Some(_))
      assert_true(fields.get("final") is Some(_))
    }
    _ => panic()
  }
}

///|
test "task wire roundtrip with messages and artifacts" {
  let task : @aip.AipTask = {
    task_id: "task-1",
    session_id: "sess-1",
    state: "task_in_progress",
    state_changed_at: Some("2026-12-02T08:00:00Z"),
    messages: [content_msg()],
    artifacts: Some({ "result": "ok" }),
  }
  let back = @aip.AipTask::from_json(task.to_json()) catch { _ => panic() }
  assert_eq(back, task)
  let minimal : @aip.AipTask = {
    task_id: "task-2",
    session_id: "sess-1",
    state: "task_accepted",
    state_changed_at: None,
    messages: [],
    artifacts: None,
  }
  let back2 = @aip.AipTask::from_json(minimal.to_json()) catch { _ => panic() }
  assert_eq(back2, minimal)
}

///|
test "session wire roundtrip with sender, receivers and context" {
  let session : @aip.AipSessionInfo = {
    session_id: "sess-1",
    sender: {
      aic: "1.2.156.3088.1.1.34C2.478BDF.0",
      access_address: "https://req.example.com",
      interaction_mode: None,
    },
    receivers: [
      {
        aic: "1.2.156.3088.1.1.34C2.478BDF.1",
        access_address: "https://svc.example.com",
        interaction_mode: Some("group"),
      },
    ],
    context: Some({ "history": [] }),
  }
  let back = @aip.AipSessionInfo::from_json(session.to_json()) catch {
    _ => panic()
  }
  assert_eq(back, session)
}
