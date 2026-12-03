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

///|
test "message artifact wire round trip both variants" {
  assert_eq(
    @aip.MessageArtifact::to_wire(@aip.MessageArtifact::WorkCommunication),
    "work_communication",
  )
  assert_eq(
    @aip.MessageArtifact::to_wire(@aip.MessageArtifact::WorkResult),
    "work_result",
  )
  assert_true(
    @aip.MessageArtifact::from_wire("work_communication")
    is Some(@aip.MessageArtifact::WorkCommunication),
  )
  assert_true(
    @aip.MessageArtifact::from_wire("work_result")
    is Some(@aip.MessageArtifact::WorkResult),
  )
}

///|
// 非对象根由首个字段助手（artifact）拒绝：外层 "message" BadType 臂不可达
//（json_optional_string 先行抛出），该死臂记入 known-gaps 覆盖率余量。
test "content message from_json rejects non-object root via first field helper" {
  let mut bad = ""
  try {
    let _ = @aip.AipContentMessage::from_json("x")
    panic()
  } catch {
    @wire.BadType(f, _) => bad = f
    _ => panic()
  }
  assert_eq(bad, "artifact")
}

///|
test "session info: null context serializes and decodes as None" {
  let session : @aip.AipSessionInfo = {
    session_id: "s-none",
    sender: {
      aic: "1.2.156.3088.1.1.34C2.478BDF.1",
      access_address: "https://svc.example.com",
      interaction_mode: None,
    },
    receivers: [],
    context: None,
  }
  let j = session.to_json()
  // to_json 的 None 分支输出 JSON null（直接看字段值，不经过 json_optional_any 的 null→None 归并）
  match j {
    Json::Object(fields) =>
      match fields.get("context") {
        Some(Json::Null) => ()
        _ => panic()
      }
    _ => panic()
  }
  let with_null : Json = {
    "id": "s-null",
    "sender": { "aic": "aic-1", "accessAddress": "u" },
    "receivers": [],
    "context": Json::null(),
  }
  let back = @aip.AipSessionInfo::from_json(with_null) catch { _ => panic() }
  assert_true(back.context is None)
  assert_eq(back.session_id, "s-null")
}
