// GB/Z 185.7 表 1/2/3/4/5/6 可选字段的缺省边界：
// 省略 `timestamp` 必须写成 JSON null（不是省略键、不是 0）、结果项的三个可选属性各自缺省、
// 参数缺省的描述在「描述 ↔ 单源投影」之间必须落成空对象而不是 panic。

///|
fn bare_desc() -> @tooling.ToolDescription {
  {
    tool_id: "Aabbcc010",
    tool_name: "ping",
    tool_description: "可达性探测",
    tool_version: "0.1",
    tool_input_param: None,
    tool_output_param: None,
  }
}

///|
fn has_null(j : Json, key : String) -> Bool {
  match j {
    Object(fields) =>
      match fields.get(key) {
        Some(Null) => true
        _ => false
      }
    _ => false
  }
}

///|
test "omitted timestamps serialize as explicit null on every Table 2-6 message" {
  // 表 2 工具请求
  let req : @tooling.ToolRequest = {
    request_type: RequestList,
    timestamp: None,
    tool_request_list: ["Aabbcc001"],
  }
  assert_true(has_null(req.to_json(), "timestamp"))
  let req_back = @tooling.ToolRequest::from_json(req.to_json()) catch {
    _ => panic()
  }
  assert_eq(req_back.timestamp, None)
  // 表 3 工具同步
  let sync : @tooling.ToolSync = {
    sync_type: FullList,
    timestamp: None,
    tool_sync_list: [bare_desc()],
  }
  assert_true(has_null(sync.to_json(), "timestamp"))
  let sync_back = @tooling.ToolSync::from_json(sync.to_json()) catch {
    _ => panic()
  }
  assert_eq(sync_back.timestamp, None)
  // 表 4 工具更新
  let upd : @tooling.ToolUpdate = {
    sync_type: UpdateList,
    timestamp: None,
    tool_update_list: [bare_desc()],
  }
  assert_true(has_null(upd.to_json(), "timestamp"))
  let upd_back = @tooling.ToolUpdate::from_json(upd.to_json()) catch {
    _ => panic()
  }
  assert_eq(upd_back.timestamp, None)
  // 表 5 请求工具调用
  let invoke : @tooling.ToolInvokeRequest = {
    session_id: "s-1",
    timestamp: None,
    tool_invoke_list: [
      { tool_id: "Aabbcc001", tool_version: "1.0", tool_input_param: {}, },
    ],
  }
  assert_true(has_null(invoke.to_json(), "timestamp"))
  let invoke_back = @tooling.ToolInvokeRequest::from_json(invoke.to_json()) catch {
    _ => panic()
  }
  assert_eq(invoke_back.timestamp, None)
  // 表 6 返回工具调用结果
  let res : @tooling.ToolInvokeResult = {
    session_id: "s-1",
    timestamp: None,
    tool_result_list: [
      {
        tool_id: "Aabbcc001",
        output_param: None,
        status_code: None,
        status_message: None,
      },
    ],
  }
  assert_true(has_null(res.to_json(), "timestamp"))
  let res_back = @tooling.ToolInvokeResult::from_json(res.to_json()) catch {
    _ => panic()
  }
  assert_eq(res_back.timestamp, None)
}

///|
test "tool result item keeps present and absent optional attributes distinguishable" {
  // 三个可选属性全给：值必须原样写出、再读回（不能退化成 null）
  let full : @tooling.ToolResultItem = {
    tool_id: "Aabbcc001",
    output_param: Some({ "code": 0 }),
    status_code: Some(0L),
    status_message: Some("ok"),
  }
  let full_json = full.to_json()
  assert_false(has_null(full_json, "outputParam"))
  assert_false(has_null(full_json, "code"))
  let full_back = @tooling.ToolResultItem::from_json(full_json) catch {
    _ => panic()
  }
  assert_eq(full_back, full)
  // 只给 toolId：三个可选属性都应是 null，读回全是 None
  let bare : @tooling.ToolResultItem = {
    tool_id: "Aabbcc002",
    output_param: None,
    status_code: None,
    status_message: None,
  }
  let bare_json = bare.to_json()
  assert_true(has_null(bare_json, "outputParam"))
  assert_true(has_null(bare_json, "code"))
  assert_true(has_null(bare_json, "message"))
  let bare_back = @tooling.ToolResultItem::from_json(bare_json) catch {
    _ => panic()
  }
  assert_eq(bare_back, bare)
  // 部分给：outputParam 缺、code 有值——两侧不能互相顶替
  let partial : @tooling.ToolResultItem = {
    tool_id: "Aabbcc003",
    output_param: None,
    status_code: Some(7L),
    status_message: None,
  }
  let partial_back = @tooling.ToolResultItem::from_json(partial.to_json()) catch {
    _ => panic()
  }
  assert_eq(partial_back.output_param, None)
  assert_eq(partial_back.status_code, Some(7L))
}

///|
test "description without params projects to empty schemas and back" {
  // 表 4 的 4 字段子集项允许省略输入/输出参数；投影到单源模型时必须是空对象（不是 panic、不是 null）
  let d = bare_desc()
  assert_false(d.validate_full())
  let desc = d.to_descriptor()
  assert_eq(desc.input_schema, Json::empty_object())
  assert_eq(desc.output_schema, Json::empty_object())
  assert_eq(desc.binding, NativeBinding)
  let back = desc.to_description()
  assert_eq(back.tool_id, d.tool_id)
  assert_eq(back.tool_input_param, Some(Json::empty_object()))
  assert_true(back.validate_full())
}

///|
test "list-valued fields reject non-array shapes before per-item decoding" {
  let sync_bad = try {
    let _ = @tooling.ToolSync::from_json({
      "syncType": 1.0,
      "toolSyncList": "Aabbcc001",
    })
    ""
  } catch {
    BadType(f, _) => f
    _ => "unexpected"
  }
  assert_eq(sync_bad, "toolSyncList")
  let update_bad = try {
    let _ = @tooling.ToolUpdate::from_json({
      "syncType": 2.0,
      "toolUpdateList": 5.0,
    })
    ""
  } catch {
    BadType(f, _) => f
    _ => "unexpected"
  }
  assert_eq(update_bad, "toolUpdateList")
  let result_bad = try {
    let _ = @tooling.ToolInvokeResult::from_json({
      "sessionId": "s-1",
      "toolResultList": { "toolId": "Aabbcc001" },
    })
    ""
  } catch {
    BadType(f, _) => f
    _ => "unexpected"
  }
  assert_eq(result_bad, "toolResultList")
}

///|
test "tool update keeps a present timestamp and rejects unknown syncType" {
  // timestamp 有值时不得被降级成 null（表 4 与表 3 的差异只在该字段的有无，不在语义）
  let upd : @tooling.ToolUpdate = {
    sync_type: UpdateList,
    timestamp: Some(Json::number(1763436000.0)),
    tool_update_list: [bare_desc()],
  }
  let j = upd.to_json()
  assert_false(has_null(j, "timestamp"))
  let back = @tooling.ToolUpdate::from_json(j) catch { _ => panic() }
  assert_eq(back.timestamp, Some(Json::number(1763436000.0)))
  // 表 4 的 syncType 只允许 2；未知取值必须在读列表之前判死
  let bad_type = try {
    let _ = @tooling.ToolUpdate::from_json({
      "syncType": 9.0,
      "toolUpdateList": [],
    })
    ""
  } catch {
    BadValue(_, v) => v
    _ => "unexpected"
  }
  assert_eq(bad_type, "9")
}

///|
test "non-object payload reports the field-level camera before the message-level guard" {
  // 现状（已登记 GAP-42）：报文级 `_ => BadType(\"sync\", \"object\")` 臂在 json_int64_field 之后不可达，
  // 非对象负载由字段级守卫先报——错误分型仍是 BadType(object)，只是名字取字段而非报文。
  let sync_code = try {
    let _ = @tooling.ToolSync::from_json(Json::string("not-an-object"))
    ""
  } catch {
    BadType(f, want) => f + "/" + want
    _ => "unexpected"
  }
  assert_eq(sync_code, "syncType/object")
  let update_code = try {
    let _ = @tooling.ToolUpdate::from_json(Json::array([]))
    ""
  } catch {
    BadType(f, want) => f + "/" + want
    _ => "unexpected"
  }
  assert_eq(update_code, "syncType/object")
}
