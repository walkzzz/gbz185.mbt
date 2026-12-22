// tooling 错误分型与工具描述 wire 测试（GB/Z 185.7 全变体 + 绑定编解码错误分支）

///|
test "tooling error variants expose unified contract" {
  let errors : Array[@tooling.ToolingError] = [
    UnknownTool("t"),
    DuplicateTool("t"),
    RegistryFull(256),
    InvalidDescriptor("t"),
  ]
  let codes : Array[String] = []
  for e in errors {
    codes.push(e.code())
    assert_eq(e.part(), "gbz185.7")
    assert_true(e.message().length() > 0)
    assert_true(e.to_string().length() > 0)
  }
  assert_eq(codes, ["TOOL-7001", "TOOL-7002", "TOOL-7003", "TOOL-7004"])
}

///|
test "tool descriptor round-trips both bindings" {
  let mcp : @tooling.ToolDescriptor = {
    name: "net_fetch",
    description: "fetch a URL",
    input_schema: { "type": "object" },
    version: "1.0",
    output_schema: { "type": "object" },
    binding: McpBinding("server-a"),
  }
  let back = @tooling.ToolDescriptor::from_json(mcp.to_json()) catch {
    _ => panic()
  }
  assert_eq(back, mcp)
  assert_true(mcp.to_mcp_entry().stringify().contains("inputSchema"))

  let native : @tooling.ToolDescriptor = { ..mcp, binding: NativeBinding, }
  let native_back = @tooling.ToolDescriptor::from_json(native.to_json()) catch {
    _ => panic()
  }
  assert_eq(native_back, native)
}

///|
test "tool descriptor rejects malformed binding" {
  let cases : Array[(Json, String)] = [
    (
      {
        "name": "t",
        "description": "d",
        "input_schema": {},
        "toolVersion": "1.0",
        "toolOutputParam": {},
        "binding": { "kind": "bogus" },
      },
      "bad-value",
    ),
    (
      {
        "name": "t",
        "description": "d",
        "input_schema": {},
        "toolVersion": "1.0",
        "toolOutputParam": {},
        "binding": { "kind": 1.0 },
      },
      "bad-type",
    ),
    (
      (
        {
          "name": "t",
          "description": "d",
          "input_schema": {},
          "toolVersion": "1.0",
          "toolOutputParam": {},
          "binding": {},
        } : Json),
      "missing-field",
    ),
    (
      {
        "name": "t",
        "description": "d",
        "input_schema": {},
        "toolVersion": "1.0",
        "toolOutputParam": {},
        "binding": "native",
      },
      "bad-type",
    ),
  ]
  for pair in cases {
    let doc = pair.0
    let expect = pair.1
    let kind : String = try {
      let _ = @tooling.ToolDescriptor::from_json(doc)
      "unexpected"
    } catch {
      BadValue(_, _) => "bad-value"
      BadType(_, _) => "bad-type"
      MissingField(_) => "missing-field"
    }
    assert_eq(kind, expect)
  }
}

///|
test "mcp binding requires server field" {
  let missing = try {
    let _ = @tooling.ToolDescriptor::from_json({
      "name": "t",
      "description": "d",
      "input_schema": {},
      "toolVersion": "1.0",
      "toolOutputParam": {},
      "binding": { "kind": "mcp" },
    })
    ""
  } catch {
    MissingField(f) => f
    _ => "unexpected"
  }
  assert_eq(missing, "binding.server")
}

///|
test "descriptor validate rejects empty name or non-object schema" {
  let empty_name : @tooling.ToolDescriptor = {
    name: "",
    description: "d",
    input_schema: Json::empty_object(),
    version: "1.0",
    output_schema: Json::empty_object(),
    binding: NativeBinding,
  }
  let empty_desc : @tooling.ToolDescriptor = {
    ..empty_name,
    name: "t",
    description: "",
  }
  let bad_schema : @tooling.ToolDescriptor = {
    ..empty_name,
    name: "t",
    description: "d",
    input_schema: ("x" : Json),
  }
  assert_false(empty_name.validate())
  assert_false(empty_desc.validate())
  assert_false(bad_schema.validate())
}

///|
test "descriptor validate rejects empty version or non-object output schema" {
  let empty_version : @tooling.ToolDescriptor = {
    name: "t",
    description: "d",
    input_schema: Json::empty_object(),
    version: "",
    output_schema: Json::empty_object(),
    binding: NativeBinding,
  }
  assert_false(empty_version.validate())
  let bad_output : @tooling.ToolDescriptor = {
    ..empty_version,
    version: "1.0",
    output_schema: Json("x"),
  }
  assert_false(bad_output.validate())
}

///|
test "descriptor from_json rejects missing toolVersion or toolOutputParam" {
  let missing_version = try {
    let _ = @tooling.ToolDescriptor::from_json({
      "name": "t",
      "description": "d",
      "input_schema": {},
      "toolOutputParam": {},
      "binding": { "kind": "native" },
    })
    ""
  } catch {
    MissingField(f) => f
    _ => "unexpected"
  }
  assert_eq(missing_version, "toolVersion")
  let missing_output = try {
    let _ = @tooling.ToolDescriptor::from_json({
      "name": "t",
      "description": "d",
      "input_schema": {},
      "toolVersion": "1.0",
      "binding": { "kind": "native" },
    })
    ""
  } catch {
    MissingField(f) => f
    _ => "unexpected"
  }
  assert_eq(missing_output, "toolOutputParam")
}

///|
test "tool descriptor from_json rejects non-object schemas (strict object)" {
  let bad_input = try {
    let _ = @tooling.ToolDescriptor::from_json({
      "name": "t",
      "description": "d",
      "input_schema": "x",
      "toolVersion": "1.0",
      "toolOutputParam": {},
      "binding": { "kind": "native" },
    })
    ""
  } catch {
    BadType(f, want) => "\{f}:\{want}"
    _ => "unexpected"
  }
  assert_eq(bad_input, "input_schema:object")
  let bad_output = try {
    let _ = @tooling.ToolDescriptor::from_json({
      "name": "t",
      "description": "d",
      "input_schema": {},
      "toolVersion": "1.0",
      "toolOutputParam": [1.0],
      "binding": { "kind": "native" },
    })
    ""
  } catch {
    BadType(f, _) => f
    _ => "unexpected"
  }
  assert_eq(bad_output, "toolOutputParam")
}

///|
test "mcp binding rejects empty server in validate and from_json" {
  let desc : @tooling.ToolDescriptor = {
    name: "net_fetch",
    description: "fetch a URL",
    input_schema: { "type": "object" },
    version: "1.0",
    output_schema: { "type": "object" },
    binding: McpBinding(""),
  }
  assert_false(desc.validate())
  let kind : String = try {
    let _ = @tooling.ToolDescriptor::from_json({
      "name": "t",
      "description": "d",
      "input_schema": {},
      "toolVersion": "1.0",
      "toolOutputParam": {},
      "binding": { "kind": "mcp", "server": "" },
    })
    "unexpected"
  } catch {
    BadValue(field, _) => field
    _ => "other"
  }
  assert_eq(kind, "binding.server")
  let reg = @tooling.ToolRegistry::new()
  let mut rejected = false
  try {
    reg.register(desc, fn(_inv) { Completed(Json::null()) })
    panic()
  } catch {
    InvalidDescriptor(_) => rejected = true
    _ => panic()
  }
  assert_true(rejected)
}

///|
test "tool descriptors reject whitespace-only fields and servers" {
  let native_blank : @tooling.ToolDescriptor = {
    name: " ",
    description: " ",
    input_schema: { "type": "object" },
    version: " ",
    output_schema: { "type": "object" },
    binding: NativeBinding,
  }
  assert_false(native_blank.validate())
  let mcp_blank : @tooling.ToolDescriptor = {
    ..native_blank,
    name: "ok",
    description: "ok",
    version: "1",
    binding: McpBinding("   "),
  }
  assert_false(mcp_blank.validate())
  let kind : String = try {
    let _ = @tooling.ToolDescriptor::from_json({
      "name": "t",
      "description": "d",
      "input_schema": {},
      "toolVersion": "1.0",
      "toolOutputParam": {},
      "binding": { "kind": "mcp", "server": "   " },
    })
    "unexpected"
  } catch {
    BadValue(field, _) => field
    _ => "other"
  }
  assert_eq(kind, "binding.server")
  let td : @tooling.ToolDescription = {
    tool_id: " ",
    tool_name: " ",
    tool_description: " ",
    tool_version: " ",
    tool_input_param: Some({}),
    tool_output_param: Some({}),
  }
  assert_false(td.validate_full())
}
