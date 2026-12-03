// GB/Z 185.7 §6 表 2-6 工具调用数据格式黑盒测试（wire 往返 / 标准附录 A 示例 / 约束校验）

///|
fn full_desc() -> @tooling.ToolDescription {
  {
    tool_id: "Aabbcc001",
    tool_name: "add_schedule",
    tool_description: "根据输入日期及事件添加日程",
    tool_version: "1.0",
    tool_input_param: Some({ "date": "事件日期，格式：yyyy-MM-dd" }),
    tool_output_param: Some({ "code": "0 表示成功，非 0 表示失败" }),
  }
}

///|
test "tool description wire roundtrip with full Table 1 attributes" {
  let d = full_desc()
  assert_true(d.validate_full())
  let back = @tooling.ToolDescription::from_json(d.to_json()) catch {
    _ => panic()
  }
  assert_eq(back, d)
}

///|
test "tool description accepts the standard 4-field subset item (Table 4)" {
  let back = @tooling.ToolDescription::from_json({
    "toolId": "Aabbcc002",
    "toolName": "check_schedule",
    "toolDescription": "根据输入日期查询当日日程",
    "toolVersion": "1.0",
  }) catch {
    _ => panic()
  }
  assert_eq(back.tool_id, "Aabbcc002")
  assert_eq(back.tool_input_param, None)
  assert_false(back.validate_full())
}

///|
test "tool request roundtrip (Table 2, requestType 1)" {
  let req : @tooling.ToolRequest = {
    request_type: @tooling.RequestList,
    timestamp: Some(Json::number(1763434694.0)),
    tool_request_list: [],
  }
  let back = @tooling.ToolRequest::from_json(req.to_json()) catch {
    _ => panic()
  }
  assert_eq(back, req)
  let upd : @tooling.ToolRequest = {
    ..req,
    request_type: @tooling.UpdateList,
    tool_request_list: ["Aabbcc001"],
  }
  let back2 = @tooling.ToolRequest::from_json(upd.to_json()) catch {
    _ => panic()
  }
  assert_eq(back2, upd)
}

///|
test "tool sync roundtrip (Table 3, full list with descriptors)" {
  let sync : @tooling.ToolSync = {
    sync_type: @tooling.FullList,
    timestamp: Some(Json::number(1763434894.0)),
    tool_sync_list: [full_desc()],
  }
  let back = @tooling.ToolSync::from_json(sync.to_json()) catch { _ => panic() }
  assert_eq(back, sync)
}

///|
test "tool update roundtrip (Table 4) and validate requires syncType 2" {
  let upd : @tooling.ToolUpdate = {
    sync_type: @tooling.UpdateList,
    timestamp: None,
    tool_update_list: [full_desc()],
  }
  assert_true(upd.validate())
  let back = @tooling.ToolUpdate::from_json(upd.to_json()) catch {
    _ => panic()
  }
  assert_eq(back, upd)
  let wrong : @tooling.ToolUpdate = { ..upd, sync_type: @tooling.FullList, }
  assert_false(wrong.validate())
}

///|
test "tool invoke request roundtrip (Table 5, Appendix A example)" {
  let req : @tooling.ToolInvokeRequest = {
    session_id: "session-001",
    timestamp: Some(Json::number(1763435000.0)),
    tool_invoke_list: [
      {
        tool_id: "Aabbcc001",
        tool_version: "1.0",
        tool_input_param: {
          "date": "2025-11-20",
          "time": "10:00",
          "event": "参加会议",
        },
      },
    ],
  }
  let back = @tooling.ToolInvokeRequest::from_json(req.to_json()) catch {
    _ => panic()
  }
  assert_eq(back, req)
}

///|
test "tool invoke result roundtrip (Table 6, Appendix A example)" {
  let res : @tooling.ToolInvokeResult = {
    session_id: "session-001",
    timestamp: Some(Json::number(1763435005.0)),
    tool_result_list: [
      {
        tool_id: "Aabbcc001",
        output_param: None,
        status_code: Some(0L),
        status_message: Some("success"),
      },
    ],
  }
  let back = @tooling.ToolInvokeResult::from_json(res.to_json()) catch {
    _ => panic()
  }
  assert_eq(back, res)
}

///|
test "request and sync type wire values and unknown rejection" {
  assert_eq(@tooling.ToolRequestType::to_wire(@tooling.RequestList), 1L)
  assert_eq(@tooling.ToolRequestType::to_wire(@tooling.UpdateList), 2L)
  assert_eq(@tooling.ToolSyncType::to_wire(@tooling.FullList), 1L)
  assert_eq(@tooling.ToolSyncType::to_wire(@tooling.UpdateList), 2L)
  assert_eq(@tooling.ToolRequestType::from_wire(3L), None)
  let got = try {
    let _ = @tooling.ToolRequest::from_json({ "requestType": 7.0 })
    "unexpected"
  } catch {
    @wire.BadValue(_, _) => "bad-value"
    _ => "other"
  }
  assert_eq(got, "bad-value")
}

///|
test "invoke request rejects missing sessionId" {
  let missing = try {
    let _ = @tooling.ToolInvokeRequest::from_json({ "toolInvokeList": [] })
    ""
  } catch {
    @wire.MissingField(field) => field
    _ => "unexpected"
  }
  assert_eq(missing, "sessionId")
}

///|
test "tool descriptor and Table 1 description convert both ways" {
  let desc : @tooling.ToolDescriptor = {
    name: "add_schedule",
    description: "根据输入日期及事件添加日程",
    input_schema: { "date": "事件日期" },
    version: "1.0",
    output_schema: { "code": "0 表示成功" },
    binding: @tooling.NativeBinding,
  }
  let std = desc.to_description()
  assert_true(std.validate_full())
  let back = std.to_descriptor()
  assert_eq(back, desc)
}
