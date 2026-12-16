// GB/Z 185.7 §6 工具调用数据格式：表 1 工具属性 / 表 2 工具请求 / 表 3 工具同步 /
// 表 4 工具更新 / 表 5 请求工具调用 / 表 6 返回工具调用结果
// GB/Z 185.7 §6 tool invocation data formats (Tables 1-6).
// wire key 按标准表英文变量名（camelCase）；timestamp「字符串或整型」（GB/T 7408）
// 本包建模为自由 Json。表 4 更新项是表 1 的 4 字段子集、标准附录 A 同步示例进一步
// 省略参数属性——ToolDescription 的 codec 对参数属性接受缺失（None），
// validate_full 负责表 1 六属性完备性。

///|
/// 表 2 请求类型：1 为申请工具列表，2 为更新工具列表
#derive(Eq, Debug)
pub(all) enum ToolRequestType {
  RequestList
  UpdateList
}

///|
pub fn ToolRequestType::to_wire(self : ToolRequestType) -> Int64 {
  match self {
    RequestList => 1L
    UpdateList => 2L
  }
}

///|
pub fn ToolRequestType::from_wire(n : Int64) -> ToolRequestType? {
  match n {
    1L => Some(RequestList)
    2L => Some(UpdateList)
    _ => None
  }
}

///|
/// 表 3/表 4 同步类型：1 为获取完整列表，2 为更新列表
#derive(Eq, Debug)
pub(all) enum ToolSyncType {
  FullList
  UpdateList
}

///|
pub fn ToolSyncType::to_wire(self : ToolSyncType) -> Int64 {
  match self {
    FullList => 1L
    UpdateList => 2L
  }
}

///|
pub fn ToolSyncType::from_wire(n : Int64) -> ToolSyncType? {
  match n {
    1L => Some(FullList)
    2L => Some(UpdateList)
    _ => None
  }
}

///|
/// 表 1 工具属性描述（六属性：标识符/名称/描述/版本/输入参数/输出参数）
/// tool_input_param/tool_output_param 在表 1 为必须，但表 4 更新项为标准子集，
/// codec 接受缺失（None）；完备性由 validate_full 强制。
#derive(Eq, Debug)
pub(all) struct ToolDescription {
  tool_id : String
  tool_name : String
  tool_description : String
  tool_version : String
  tool_input_param : Json?
  tool_output_param : Json?
}

///|
/// 表 1 完备性校验：四个字符串属性非空、两个参数属性为 JSON 对象
pub fn ToolDescription::validate_full(self : ToolDescription) -> Bool {
  if self.tool_id.length() == 0 ||
    self.tool_name.length() == 0 ||
    self.tool_description.length() == 0 ||
    self.tool_version.length() == 0 {
    return false
  }
  match self.tool_input_param {
    Some(Object(_)) =>
      match self.tool_output_param {
        Some(Object(_)) => true
        _ => false
      }
    _ => false
  }
}

///|
pub fn ToolDescription::to_json(self : ToolDescription) -> Json {
  {
    "toolId": Json(self.tool_id),
    "toolName": Json(self.tool_name),
    "toolDescription": Json(self.tool_description),
    "toolVersion": Json(self.tool_version),
    "toolInputParam": match self.tool_input_param {
      Some(v) => v
      None => Json::null()
    },
    "toolOutputParam": match self.tool_output_param {
      Some(v) => v
      None => Json::null()
    },
  }
}

///|
pub fn ToolDescription::from_json(
  j : Json,
) -> ToolDescription raise @wire.JsonWireError {
  let description = match @wire.json_optional_string(j, "toolDescription") {
    Some(s) => s
    None => ""
  }
  {
    tool_id: @wire.json_string_field(j, "toolId"),
    tool_name: @wire.json_string_field(j, "toolName"),
    tool_description: description,
    tool_version: @wire.json_string_field(j, "toolVersion"),
    // 表 1 的输入/输出参数为 JSON 对象（省略允许，存在时严格对象校验）
    tool_input_param: @wire.json_optional_object(j, "toolInputParam"),
    tool_output_param: @wire.json_optional_object(j, "toolOutputParam"),
  }
}

///|
/// 表 2 工具请求数据（requestType 必须；timestamp 可选；toolRequestList 可选——
/// 请求类型为 2 时为需要更新工具的 toolId）
#derive(Eq, Debug)
pub(all) struct ToolRequest {
  request_type : ToolRequestType
  timestamp : Json?
  tool_request_list : Array[String]
}

///|
pub fn ToolRequest::to_json(self : ToolRequest) -> Json {
  let ids : Array[Json] = []
  for s in self.tool_request_list {
    ids.push(Json(s))
  }
  {
    "requestType": Json::number(self.request_type.to_wire().to_double()),
    "timestamp": match self.timestamp {
      Some(v) => v
      None => Json::null()
    },
    "toolRequestList": Json(ids),
  }
}

///|
pub fn ToolRequest::from_json(
  j : Json,
) -> ToolRequest raise @wire.JsonWireError {
  let n = @wire.json_int64_field(j, "requestType")
  match ToolRequestType::from_wire(n) {
    Some(t) => {
      let ids : Array[String] = []
      for s in @wire.json_string_array_opt(j, "toolRequestList") {
        ids.push(s)
      }
      {
        request_type: t,
        timestamp: @wire.json_optional_any(j, "timestamp"),
        tool_request_list: ids,
      }
    }
    None => raise BadValue("requestType", "\{n}")
  }
}

///|
/// 表 3 工具同步数据（syncType 必须；toolSyncList 必须——由表 1 工具属性描述组成）
#derive(Eq, Debug)
pub(all) struct ToolSync {
  sync_type : ToolSyncType
  timestamp : Json?
  tool_sync_list : Array[ToolDescription]
}

///|
pub fn ToolSync::to_json(self : ToolSync) -> Json {
  let items : Array[Json] = []
  for d in self.tool_sync_list {
    items.push(d.to_json())
  }
  {
    "syncType": Json::number(self.sync_type.to_wire().to_double()),
    "timestamp": match self.timestamp {
      Some(v) => v
      None => Json::null()
    },
    "toolSyncList": Json(items),
  }
}

///|
pub fn ToolSync::from_json(j : Json) -> ToolSync raise @wire.JsonWireError {
  let items : Array[ToolDescription] = []
  let n = @wire.json_int64_field(j, "syncType")
  let t = match ToolSyncType::from_wire(n) {
    Some(t) => t
    None => raise BadValue("syncType", "\{n}")
  }
  match j {
    Object(fields) =>
      match fields.get("toolSyncList") {
        Some(Array(list)) =>
          for item in list {
            items.push(ToolDescription::from_json(item))
          }
        Some(_) => raise BadType("toolSyncList", "array")
        None => raise MissingField("toolSyncList")
      }
    // 不可达但保留（GAP-42）：`json_int64_field` 已对非对象负载先报 BadType("syncType","object")，
    // 故本臂在有字段级守卫的现状下走不到；保留是为了「某个报文整体形状错」与「某个字段类型错」
    // 在任何一次守卫顺序调整后仍然分得清，而不是被静默当成空列表。
    // Unreachable but kept (GAP-42): the field-level guard rejects non-object payloads first;
    // this arm keeps the message-level shape error distinguishable if guard order ever changes.
    _ => raise BadType("sync", "object")
  }
  {
    sync_type: t,
    timestamp: @wire.json_optional_any(j, "timestamp"),
    tool_sync_list: items,
  }
}

///|
/// 表 4 工具更新数据（syncType 此处应为 2——validate 强制；toolUpdateList 必须，
/// 项为表 1 的 4 字段子集：标识符/名称/描述/版本）
#derive(Eq, Debug)
pub(all) struct ToolUpdate {
  sync_type : ToolSyncType
  timestamp : Json?
  tool_update_list : Array[ToolDescription]
}

///|
/// 表 4 约束校验：syncType 应为 2（更新列表）
pub fn ToolUpdate::validate(self : ToolUpdate) -> Bool {
  self.sync_type is UpdateList
}

///|
pub fn ToolUpdate::to_json(self : ToolUpdate) -> Json {
  let items : Array[Json] = []
  for d in self.tool_update_list {
    items.push(d.to_json())
  }
  {
    "syncType": Json::number(self.sync_type.to_wire().to_double()),
    "timestamp": match self.timestamp {
      Some(v) => v
      None => Json::null()
    },
    "toolUpdateList": Json(items),
  }
}

///|
pub fn ToolUpdate::from_json(j : Json) -> ToolUpdate raise @wire.JsonWireError {
  let items : Array[ToolDescription] = []
  let n = @wire.json_int64_field(j, "syncType")
  let t = match ToolSyncType::from_wire(n) {
    Some(t) => t
    None => raise BadValue("syncType", "\{n}")
  }
  match j {
    Object(fields) =>
      match fields.get("toolUpdateList") {
        Some(Array(list)) =>
          for item in list {
            items.push(ToolDescription::from_json(item))
          }
        Some(_) => raise BadType("toolUpdateList", "array")
        None => raise MissingField("toolUpdateList")
      }
    // 不可达但保留（GAP-42）：同 ToolSync，字段级守卫先报；保留以免守卫顺序调整后静默放行。
    // Unreachable but kept (GAP-42): same rationale as ToolSync.
    _ => raise BadType("update", "object")
  }
  {
    sync_type: t,
    timestamp: @wire.json_optional_any(j, "timestamp"),
    tool_update_list: items,
  }
}

///|
/// 表 5 工具调用列表项（工具标识符、工具版本、工具输入参数——均必须）
#derive(Eq, Debug)
pub(all) struct ToolInvokeItem {
  tool_id : String
  tool_version : String
  tool_input_param : Json
}

///|
pub fn ToolInvokeItem::to_json(self : ToolInvokeItem) -> Json {
  {
    "toolId": Json(self.tool_id),
    "toolVersion": Json(self.tool_version),
    "toolInputParam": self.tool_input_param,
  }
}

///|
pub fn ToolInvokeItem::from_json(
  j : Json,
) -> ToolInvokeItem raise @wire.JsonWireError {
  {
    tool_id: @wire.json_string_field(j, "toolId"),
    tool_version: @wire.json_string_field(j, "toolVersion"),
    // 表 5 工具输入参数必须为 JSON 对象
    tool_input_param: @wire.json_object_field_strict(j, "toolInputParam"),
  }
}

///|
/// 表 5 请求工具调用数据（sessionId 必须——标准「字符串或整型」，本包建模为
/// 字符串；timestamp 可选；toolInvokeList 必须）
#derive(Eq, Debug)
pub(all) struct ToolInvokeRequest {
  session_id : String
  timestamp : Json?
  tool_invoke_list : Array[ToolInvokeItem]
}

///|
pub fn ToolInvokeRequest::to_json(self : ToolInvokeRequest) -> Json {
  let items : Array[Json] = []
  for it in self.tool_invoke_list {
    items.push(it.to_json())
  }
  {
    "sessionId": Json(self.session_id),
    "timestamp": match self.timestamp {
      Some(v) => v
      None => Json::null()
    },
    "toolInvokeList": Json(items),
  }
}

///|
pub fn ToolInvokeRequest::from_json(
  j : Json,
) -> ToolInvokeRequest raise @wire.JsonWireError {
  let items : Array[ToolInvokeItem] = []
  match j {
    Object(fields) =>
      match fields.get("toolInvokeList") {
        Some(Array(list)) =>
          for item in list {
            items.push(ToolInvokeItem::from_json(item))
          }
        Some(_) => raise BadType("toolInvokeList", "array")
        None => raise MissingField("toolInvokeList")
      }
    _ => raise BadType("invoke", "object")
  }
  {
    session_id: @wire.json_string_field(j, "sessionId"),
    timestamp: @wire.json_optional_any(j, "timestamp"),
    tool_invoke_list: items,
  }
}

///|
/// 表 6 工具调用结果列表项（工具标识符必须；工具输出参数/执行结果状态码/原因可选）
#derive(Eq, Debug)
pub(all) struct ToolResultItem {
  tool_id : String
  output_param : Json?
  status_code : Int64?
  status_message : String?
}

///|
pub fn ToolResultItem::to_json(self : ToolResultItem) -> Json {
  {
    "toolId": Json(self.tool_id),
    "outputParam": match self.output_param {
      Some(v) => v
      None => Json::null()
    },
    "code": match self.status_code {
      Some(n) => Json::number(n.to_double())
      None => Json::null()
    },
    "message": @wire.opt_string_to_json(self.status_message),
  }
}

///|
pub fn ToolResultItem::from_json(
  j : Json,
) -> ToolResultItem raise @wire.JsonWireError {
  {
    tool_id: @wire.json_string_field(j, "toolId"),
    output_param: @wire.json_optional_any(j, "outputParam"),
    status_code: @wire.json_optional_int64(j, "code"),
    status_message: @wire.json_optional_string(j, "message"),
  }
}

///|
/// 表 6 返回工具调用结果数据（sessionId 必须；timestamp 可选；toolResultList 必须）
#derive(Eq, Debug)
pub(all) struct ToolInvokeResult {
  session_id : String
  timestamp : Json?
  tool_result_list : Array[ToolResultItem]
}

///|
pub fn ToolInvokeResult::to_json(self : ToolInvokeResult) -> Json {
  let items : Array[Json] = []
  for it in self.tool_result_list {
    items.push(it.to_json())
  }
  {
    "sessionId": Json(self.session_id),
    "timestamp": match self.timestamp {
      Some(v) => v
      None => Json::null()
    },
    "toolResultList": Json(items),
  }
}

///|
pub fn ToolInvokeResult::from_json(
  j : Json,
) -> ToolInvokeResult raise @wire.JsonWireError {
  let items : Array[ToolResultItem] = []
  match j {
    Object(fields) =>
      match fields.get("toolResultList") {
        Some(Array(list)) =>
          for item in list {
            items.push(ToolResultItem::from_json(item))
          }
        Some(_) => raise BadType("toolResultList", "array")
        None => raise MissingField("toolResultList")
      }
    _ => raise BadType("result", "object")
  }
  {
    session_id: @wire.json_string_field(j, "sessionId"),
    timestamp: @wire.json_optional_any(j, "timestamp"),
    tool_result_list: items,
  }
}

///|
/// 单源投影：ToolDescriptor → 表 1 工具属性描述
/// （name 兼作 toolId 与 toolName——本栈以工具名为唯一标识）
pub fn ToolDescriptor::to_description(self : ToolDescriptor) -> ToolDescription {
  {
    tool_id: self.name,
    tool_name: self.name,
    tool_description: self.description,
    tool_version: self.version,
    tool_input_param: Some(self.input_schema),
    tool_output_param: Some(self.output_schema),
  }
}

///|
/// 表 1 工具属性描述 → 单源模型（binding 缺省 NativeBinding）
pub fn ToolDescription::to_descriptor(self : ToolDescription) -> ToolDescriptor {
  {
    name: self.tool_id,
    description: self.tool_description,
    input_schema: match self.tool_input_param {
      Some(v) => v
      None => Json::empty_object()
    },
    version: self.tool_version,
    output_schema: match self.tool_output_param {
      Some(v) => v
      None => Json::empty_object()
    },
    binding: NativeBinding,
  }
}

///|
pub extend ToolRequestType with Eq::{equal, not_equal}

///|
pub extend ToolRequestType with @moonbitlang/core/debug.Debug::{to_repr}

///|
pub extend ToolSyncType with Eq::{equal, not_equal}

///|
pub extend ToolSyncType with @moonbitlang/core/debug.Debug::{to_repr}

///|
pub extend ToolDescription with Eq::{equal, not_equal}

///|
pub extend ToolDescription with @moonbitlang/core/debug.Debug::{to_repr}

///|
pub extend ToolRequest with Eq::{equal, not_equal}

///|
pub extend ToolRequest with @moonbitlang/core/debug.Debug::{to_repr}

///|
pub extend ToolSync with Eq::{equal, not_equal}

///|
pub extend ToolSync with @moonbitlang/core/debug.Debug::{to_repr}

///|
pub extend ToolUpdate with Eq::{equal, not_equal}

///|
pub extend ToolUpdate with @moonbitlang/core/debug.Debug::{to_repr}

///|
pub extend ToolInvokeItem with Eq::{equal, not_equal}

///|
pub extend ToolInvokeItem with @moonbitlang/core/debug.Debug::{to_repr}

///|
pub extend ToolInvokeRequest with Eq::{equal, not_equal}

///|
pub extend ToolInvokeRequest with @moonbitlang/core/debug.Debug::{to_repr}

///|
pub extend ToolResultItem with Eq::{equal, not_equal}

///|
pub extend ToolResultItem with @moonbitlang/core/debug.Debug::{to_repr}

///|
pub extend ToolInvokeResult with Eq::{equal, not_equal}

///|
pub extend ToolInvokeResult with @moonbitlang/core/debug.Debug::{to_repr}
