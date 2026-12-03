// GB/Z 185.7 表 1-6 错误分支黑盒测试（缺失 / 类型不符 / 取值非法 的 wire 错误分型）

///|
test "tool description from_json rejects missing required string attributes" {
  let missing_id = try {
    let _ = @tooling.ToolDescription::from_json({
      "toolName": "n",
      "toolVersion": "1.0",
    })
    ""
  } catch {
    @wire.MissingField(f) => f
    _ => "unexpected"
  }
  assert_eq(missing_id, "toolId")
  let missing_name = try {
    let _ = @tooling.ToolDescription::from_json({
      "toolId": "a",
      "toolVersion": "1.0",
    })
    ""
  } catch {
    @wire.MissingField(f) => f
    _ => "unexpected"
  }
  assert_eq(missing_name, "toolName")
  let missing_version = try {
    let _ = @tooling.ToolDescription::from_json({
      "toolId": "a",
      "toolName": "n",
    })
    ""
  } catch {
    @wire.MissingField(f) => f
    _ => "unexpected"
  }
  assert_eq(missing_version, "toolVersion")
}

///|
test "tool request from_json rejects missing or unknown requestType" {
  let missing = try {
    let _ = @tooling.ToolRequest::from_json(Json::empty_object())
    ""
  } catch {
    @wire.MissingField(f) => f
    _ => "unexpected"
  }
  assert_eq(missing, "requestType")
  let unknown = try {
    let _ = @tooling.ToolRequest::from_json({ "requestType": 9.0 })
    ""
  } catch {
    @wire.BadValue(_, v) => v
    _ => "unexpected"
  }
  assert_eq(unknown, "9")
}

///|
test "tool sync from_json rejects missing list, wrong shapes and unknown syncType" {
  let missing = try {
    let _ = @tooling.ToolSync::from_json({ "syncType": 1.0 })
    ""
  } catch {
    @wire.MissingField(f) => f
    _ => "unexpected"
  }
  assert_eq(missing, "toolSyncList")
  let bad_arr = try {
    let _ = @tooling.ToolSync::from_json({
      "syncType": 1.0,
      "toolSyncList": "x",
    })
    ""
  } catch {
    @wire.BadType(_, want) => want
    _ => "unexpected"
  }
  assert_eq(bad_arr, "array")
  let bad_obj = try {
    let _ = @tooling.ToolSync::from_json(Json::number(9.0))
    ""
  } catch {
    @wire.BadType(_, want) => want
    _ => "unexpected"
  }
  assert_eq(bad_obj, "object")
  let bad_type = try {
    let _ = @tooling.ToolSync::from_json({ "syncType": 9.0, "toolSyncList": [] })
    ""
  } catch {
    @wire.BadValue(_, v) => v
    _ => "unexpected"
  }
  assert_eq(bad_type, "9")
}

///|
test "tool update from_json rejects missing list, non-array and non-object" {
  let missing = try {
    let _ = @tooling.ToolUpdate::from_json({ "syncType": 2.0 })
    ""
  } catch {
    @wire.MissingField(f) => f
    _ => "unexpected"
  }
  assert_eq(missing, "toolUpdateList")
  let bad_arr = try {
    let _ = @tooling.ToolUpdate::from_json({
      "syncType": 2.0,
      "toolUpdateList": "x",
    })
    ""
  } catch {
    @wire.BadType(_, _) => "bad-type"
    _ => "unexpected"
  }
  assert_eq(bad_arr, "bad-type")
  let bad_obj = try {
    let _ = @tooling.ToolUpdate::from_json(Json::number(9.0))
    ""
  } catch {
    @wire.BadType(_, _) => "bad-type"
    _ => "unexpected"
  }
  assert_eq(bad_obj, "bad-type")
}

///|
test "tool invoke request from_json rejects missing list, non-array and non-object" {
  let missing = try {
    let _ = @tooling.ToolInvokeRequest::from_json({ "sessionId": "s1" })
    ""
  } catch {
    @wire.MissingField(f) => f
    _ => "unexpected"
  }
  assert_eq(missing, "toolInvokeList")
  let bad_arr = try {
    let _ = @tooling.ToolInvokeRequest::from_json({
      "sessionId": "s1",
      "toolInvokeList": "x",
    })
    ""
  } catch {
    @wire.BadType(_, _) => "bad-type"
    _ => "unexpected"
  }
  assert_eq(bad_arr, "bad-type")
  let bad_obj = try {
    let _ = @tooling.ToolInvokeRequest::from_json(Json::number(9.0))
    ""
  } catch {
    @wire.BadType(_, _) => "bad-type"
    _ => "unexpected"
  }
  assert_eq(bad_obj, "bad-type")
}

///|
test "tool invoke item from_json rejects missing attributes" {
  let missing_version = try {
    let _ = @tooling.ToolInvokeItem::from_json({ "toolId": "a" })
    ""
  } catch {
    @wire.MissingField(f) => f
    _ => "unexpected"
  }
  assert_eq(missing_version, "toolVersion")
  let missing_param = try {
    let _ = @tooling.ToolInvokeItem::from_json({
      "toolId": "a",
      "toolVersion": "1.0",
    })
    ""
  } catch {
    @wire.MissingField(f) => f
    _ => "unexpected"
  }
  assert_eq(missing_param, "toolInputParam")
}

///|
test "tool invoke result from_json rejects missing list, non-object and missing item id" {
  let missing = try {
    let _ = @tooling.ToolInvokeResult::from_json({ "sessionId": "s1" })
    ""
  } catch {
    @wire.MissingField(f) => f
    _ => "unexpected"
  }
  assert_eq(missing, "toolResultList")
  let bad_obj = try {
    let _ = @tooling.ToolInvokeResult::from_json(Json::number(9.0))
    ""
  } catch {
    @wire.BadType(_, _) => "bad-type"
    _ => "unexpected"
  }
  assert_eq(bad_obj, "bad-type")
  let missing_id = try {
    let _ = @tooling.ToolInvokeResult::from_json({
      "sessionId": "s1",
      "toolResultList": [Json::empty_object()],
    })
    ""
  } catch {
    @wire.MissingField(f) => f
    _ => "unexpected"
  }
  assert_eq(missing_id, "toolId")
}

///|
test "tool description validate_full rejects empty version or non-object params" {
  let base : @tooling.ToolDescription = {
    tool_id: "Aabbcc001",
    tool_name: "add_schedule",
    tool_description: "根据输入日期及事件添加日程",
    tool_version: "1.0",
    tool_input_param: Some(Json::empty_object()),
    tool_output_param: Some(Json::empty_object()),
  }
  assert_true(base.validate_full())
  let empty_version : @tooling.ToolDescription = { ..base, tool_version: "", }
  assert_false(empty_version.validate_full())
  let bad_input : @tooling.ToolDescription = {
    ..base,
    tool_input_param: Some(Json("x")),
  }
  assert_false(bad_input.validate_full())
  let bad_output : @tooling.ToolDescription = {
    ..base,
    tool_output_param: Some(Json(false)),
  }
  assert_false(bad_output.validate_full())
}

///|
test "tool invoke item from_json rejects non-object input param" {
  let bad = try {
    let _ = @tooling.ToolInvokeItem::from_json({
      "toolId": "T001",
      "toolVersion": "1.0",
      "toolInputParam": "x",
    })
    ""
  } catch {
    @wire.BadType(f, want) => "\{f}:\{want}"
    _ => "unexpected"
  }
  assert_eq(bad, "toolInputParam:object")
}

///|
test "tool description from_json rejects non-object optional params" {
  let bad = try {
    let _ = @tooling.ToolDescription::from_json({
      "toolId": "Aabbcc001",
      "toolName": "add_schedule",
      "toolVersion": "1.0",
      "toolInputParam": "x",
    })
    ""
  } catch {
    @wire.BadType(f, _) => f
    _ => "unexpected"
  }
  assert_eq(bad, "toolInputParam")
}
