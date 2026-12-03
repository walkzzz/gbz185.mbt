// GB/Z 185.6 表 2-5 内容平面错误分支黑盒测试（缺失 / 类型不符 / 取值非法）

///|
test "data item from_json rejects missing attributes" {
  let missing_type = try {
    let _ = @aip.AipDataItem::from_json(Json::empty_object())
    ""
  } catch {
    @wire.MissingField(f) => f
    _ => "unexpected"
  }
  assert_eq(missing_type, "type")
  let missing_metadata = try {
    let _ = @aip.AipDataItem::from_json({ "type": "t" })
    ""
  } catch {
    @wire.MissingField(f) => f
    _ => "unexpected"
  }
  assert_eq(missing_metadata, "metadata")
  let missing_payload = try {
    let _ = @aip.AipDataItem::from_json({ "type": "t", "metadata": {} })
    ""
  } catch {
    @wire.MissingField(f) => f
    _ => "unexpected"
  }
  assert_eq(missing_payload, "payload")
}

///|
test "content message from_json rejects bad artifact and malformed dataItems" {
  let bad_artifact = try {
    let _ = @aip.AipContentMessage::from_json({
      "senderRole": "requester",
      "senderId": "aic-1",
      "sessionId": "s1",
      "id": "m1",
      "dataItems": [],
      "artifact": "bogus",
    })
    ""
  } catch {
    @wire.BadValue(_, v) => v
    _ => "unexpected"
  }
  assert_eq(bad_artifact, "bogus")
  let missing_items = try {
    let _ = @aip.AipContentMessage::from_json({
      "senderRole": "requester",
      "senderId": "aic-1",
      "sessionId": "s1",
      "id": "m1",
    })
    ""
  } catch {
    @wire.MissingField(f) => f
    _ => "unexpected"
  }
  assert_eq(missing_items, "dataItems")
  let bad_items = try {
    let _ = @aip.AipContentMessage::from_json({
      "senderRole": "requester",
      "senderId": "aic-1",
      "sessionId": "s1",
      "id": "m1",
      "dataItems": "x",
    })
    ""
  } catch {
    @wire.BadType(_, _) => "bad-type"
    _ => "unexpected"
  }
  assert_eq(bad_items, "bad-type")
  let bad_obj = try {
    let _ = @aip.AipContentMessage::from_json(Json::number(9.0))
    ""
  } catch {
    @wire.BadType(_, _) => "bad-type"
    _ => "unexpected"
  }
  assert_eq(bad_obj, "bad-type")
}

///|
test "task from_json rejects non-object, missing id and non-array messages" {
  let bad_obj = try {
    let _ = @aip.AipTask::from_json(Json::number(9.0))
    ""
  } catch {
    @wire.BadType(_, _) => "bad-type"
    _ => "unexpected"
  }
  assert_eq(bad_obj, "bad-type")
  let missing_id = try {
    let _ = @aip.AipTask::from_json({ "sessionId": "s1", "state": "accepted" })
    ""
  } catch {
    @wire.MissingField(f) => f
    _ => "unexpected"
  }
  assert_eq(missing_id, "id")
  let bad_messages = try {
    let _ = @aip.AipTask::from_json({
      "id": "t1",
      "sessionId": "s1",
      "state": "accepted",
      "messages": "x",
    })
    ""
  } catch {
    @wire.BadType(_, _) => "bad-type"
    _ => "unexpected"
  }
  assert_eq(bad_messages, "bad-type")
}

///|
test "session agent and info from_json reject missing or malformed fields" {
  let missing_addr = try {
    let _ = @aip.AipSessionAgent::from_json({ "aic": "aic-1" })
    ""
  } catch {
    @wire.MissingField(f) => f
    _ => "unexpected"
  }
  assert_eq(missing_addr, "accessAddress")
  let missing_receivers = try {
    let _ = @aip.AipSessionInfo::from_json({
      "id": "s1",
      "sender": { "aic": "aic-1", "accessAddress": "u" },
    })
    ""
  } catch {
    @wire.MissingField(f) => f
    _ => "unexpected"
  }
  assert_eq(missing_receivers, "receivers")
  let bad_receivers = try {
    let _ = @aip.AipSessionInfo::from_json({
      "id": "s1",
      "sender": { "aic": "aic-1", "accessAddress": "u" },
      "receivers": "x",
    })
    ""
  } catch {
    @wire.BadType(_, _) => "bad-type"
    _ => "unexpected"
  }
  assert_eq(bad_receivers, "bad-type")
  let bad_obj = try {
    let _ = @aip.AipSessionInfo::from_json(Json::number(9.0))
    ""
  } catch {
    @wire.BadType(_, _) => "bad-type"
    _ => "unexpected"
  }
  assert_eq(bad_obj, "bad-type")
  let missing_sender = try {
    let _ = @aip.AipSessionInfo::from_json({ "id": "s1", "receivers": [] })
    ""
  } catch {
    @wire.MissingField(f) => f
    _ => "unexpected"
  }
  assert_eq(missing_sender, "sender")
}

///|
test "data item from_json rejects non-object metadata and payload (strict object)" {
  let bad_meta = try {
    let _ = @aip.AipDataItem::from_json({
      "type": "text",
      "metadata": "x",
      "payload": {},
    })
    ""
  } catch {
    @wire.BadType(f, _) => f
    _ => "unexpected"
  }
  assert_eq(bad_meta, "metadata")
  let bad_payload = try {
    let _ = @aip.AipDataItem::from_json({
      "type": "text",
      "metadata": {},
      "payload": [1.0],
    })
    ""
  } catch {
    @wire.BadType(f, _) => f
    _ => "unexpected"
  }
  assert_eq(bad_payload, "payload")
}
