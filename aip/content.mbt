// GB/Z 185.6 智能体交互内容元素：数据（表 2）/ 消息（表 3）/ 任务（表 4）/ 会话（表 5）
// GB/Z 185.6 interaction content plane: data (Table 2), message (Table 3), task (Table 4), session (Table 5).
// wire key 按标准表英文变量名（camelCase）；「自定义数据结构」属性本包建模为自由 Json 结构。

///|
/// GB/Z 185.6 表 2 数据结构定义（type/metadata/payload）
#derive(Eq, Debug)
pub(all) struct AipDataItem {
  data_type : String
  metadata : Json
  payload : Json
}

///|
pub fn AipDataItem::to_json(self : AipDataItem) -> Json {
  {
    "type": Json(self.data_type),
    "metadata": self.metadata,
    "payload": self.payload,
  }
}

///|
pub fn AipDataItem::from_json(
  j : Json,
) -> AipDataItem raise @wire.JsonWireError {
  {
    data_type: @wire.json_string_field(j, "type"),
    // 表 2 元数据/数据内容为「自定义数据结构」（JSON 对象，严格校验）
    metadata: @wire.json_object_field_strict(j, "metadata"),
    payload: @wire.json_object_field_strict(j, "payload"),
  }
}

///|
/// GB/Z 185.6 表 3 信息类型标识（artifact：工作沟通 / 工作成果）
#derive(Eq, Debug)
pub(all) enum MessageArtifact {
  WorkCommunication
  WorkResult
}

///|
pub fn MessageArtifact::to_wire(self : MessageArtifact) -> String {
  match self {
    WorkCommunication => "work_communication"
    WorkResult => "work_result"
  }
}

///|
pub fn MessageArtifact::from_wire(s : String) -> MessageArtifact? {
  match s {
    "work_communication" => Some(WorkCommunication)
    "work_result" => Some(WorkResult)
    _ => None
  }
}

///|
/// GB/Z 185.6 表 3 消息结构定义
/// sender_role：请求智能体/服务智能体二选一；sender_id：发送方 AIC；
/// final_flag 对应表 3 的 final（标识符避开语言保留字，wire key 仍为 "final"）。
#derive(Eq, Debug)
pub(all) struct AipContentMessage {
  sender_role : String
  sender_id : String
  session_id : String
  task_id : String?
  message_id : String
  artifact : MessageArtifact?
  final_flag : Bool?
  chunk_index : Int64?
  last_chunk : Bool?
  data_items : Array[AipDataItem]
}

///|
pub fn AipContentMessage::to_json(self : AipContentMessage) -> Json {
  let items : Array[Json] = []
  for d in self.data_items {
    items.push(d.to_json())
  }
  {
    "senderRole": Json(self.sender_role),
    "senderId": Json(self.sender_id),
    "sessionId": Json(self.session_id),
    "taskId": @wire.opt_string_to_json(self.task_id),
    "id": Json(self.message_id),
    "artifact": match self.artifact {
      Some(a) => Json(a.to_wire())
      None => Json::null()
    },
    "final": @wire.opt_bool_to_json(self.final_flag),
    "chunkIndex": match self.chunk_index {
      Some(n) => Json::number(n.to_double())
      None => Json::null()
    },
    "lastChunk": @wire.opt_bool_to_json(self.last_chunk),
    "dataItems": Json(items),
  }
}

///|
pub fn AipContentMessage::from_json(
  j : Json,
) -> AipContentMessage raise @wire.JsonWireError {
  // 先判负载是不是对象：否则第一个取字段（artifact）就会抛 BadType("artifact")，
  // 调用方看到的是「字段类型错」而不是「整条消息形状错」，排查方向会被带偏。
  guard j is Object(fields) else { raise BadType("message", "object") }
  let data_items : Array[AipDataItem] = []
  let artifact_raw = @wire.json_optional_string(j, "artifact")
  let artifact : MessageArtifact? = match artifact_raw {
    Some(s) =>
      match MessageArtifact::from_wire(s) {
        Some(a) => Some(a)
        None => raise BadValue("artifact", s)
      }
    None => None
  }
  match fields.get("dataItems") {
    Some(Array(items)) =>
      for item in items {
        data_items.push(AipDataItem::from_json(item))
      }
    Some(_) => raise BadType("dataItems", "array")
    None => raise MissingField("dataItems")
  }
  {
    sender_role: @wire.json_string_field(j, "senderRole"),
    sender_id: @wire.json_string_field(j, "senderId"),
    session_id: @wire.json_string_field(j, "sessionId"),
    task_id: @wire.json_optional_string(j, "taskId"),
    message_id: @wire.json_string_field(j, "id"),
    artifact,
    final_flag: @wire.json_optional_bool(j, "final"),
    chunk_index: @wire.json_optional_int64(j, "chunkIndex"),
    last_chunk: @wire.json_optional_bool(j, "lastChunk"),
    data_items,
  }
}

///|
/// GB/Z 185.6 表 4 任务结构定义
/// state：任务状态自由字符串（标准列举：任务接受/任务拒绝/任务完成/任务失败/任务取消/
/// 任务进行中/任务进度信息）；artifacts：「消息数组或任务数组」，本包建模为自由 Json。
#derive(Eq, Debug)
pub(all) struct AipTask {
  task_id : String
  session_id : String
  state : String
  state_changed_at : String?
  messages : Array[AipContentMessage]
  artifacts : Json?
}

///|
pub fn AipTask::to_json(self : AipTask) -> Json {
  let msgs : Array[Json] = []
  for m in self.messages {
    msgs.push(m.to_json())
  }
  {
    "id": Json(self.task_id),
    "sessionId": Json(self.session_id),
    "state": Json(self.state),
    "stateChangedAt": @wire.opt_string_to_json(self.state_changed_at),
    "messages": Json(msgs),
    "artifacts": match self.artifacts {
      Some(v) => v
      None => Json::null()
    },
  }
}

///|
pub fn AipTask::from_json(j : Json) -> AipTask raise @wire.JsonWireError {
  let messages : Array[AipContentMessage] = []
  let mut artifacts : Json? = None
  match j {
    Object(fields) => {
      match fields.get("messages") {
        Some(Array(items)) =>
          for item in items {
            messages.push(AipContentMessage::from_json(item))
          }
        Some(_) => raise BadType("messages", "array")
        None => ()
      }
      match fields.get("artifacts") {
        Some(Null) => artifacts = None
        Some(v) => artifacts = Some(v)
        None => ()
      }
    }
    _ => raise BadType("task", "object")
  }
  {
    task_id: @wire.json_string_field(j, "id"),
    session_id: @wire.json_string_field(j, "sessionId"),
    state: @wire.json_string_field(j, "state"),
    state_changed_at: @wire.json_optional_string(j, "stateChangedAt"),
    messages,
    artifacts,
  }
}

///|
/// GB/Z 185.6 表 5 会话参与智能体信息（请求智能体/服务智能体：身份码 + 访问地址）
/// interaction_mode：其参与的交互模式（点对点模式或群组模式）及交互模式相关参数；请求智能体为空。
#derive(Eq, Debug)
pub(all) struct AipSessionAgent {
  aic : String
  access_address : String
  interaction_mode : String?
}

///|
pub fn AipSessionAgent::to_json(self : AipSessionAgent) -> Json {
  {
    "aic": Json(self.aic),
    "accessAddress": Json(self.access_address),
    "interactionMode": @wire.opt_string_to_json(self.interaction_mode),
  }
}

///|
pub fn AipSessionAgent::from_json(
  j : Json,
) -> AipSessionAgent raise @wire.JsonWireError {
  {
    aic: @wire.json_string_field(j, "aic"),
    access_address: @wire.json_string_field(j, "accessAddress"),
    interaction_mode: @wire.json_optional_string(j, "interactionMode"),
  }
}

///|
/// GB/Z 185.6 表 5 会话结构定义
/// context：会话历史上下文（「消息数组或任务数组」），本包建模为自由 Json。
#derive(Eq, Debug)
pub(all) struct AipSessionInfo {
  session_id : String
  sender : AipSessionAgent
  receivers : Array[AipSessionAgent]
  context : Json?
}

///|
pub fn AipSessionInfo::to_json(self : AipSessionInfo) -> Json {
  let recvs : Array[Json] = []
  for r in self.receivers {
    recvs.push(r.to_json())
  }
  {
    "id": Json(self.session_id),
    "sender": self.sender.to_json(),
    "receivers": Json(recvs),
    "context": match self.context {
      Some(v) => v
      None => Json::null()
    },
  }
}

///|
pub fn AipSessionInfo::from_json(
  j : Json,
) -> AipSessionInfo raise @wire.JsonWireError {
  let receivers : Array[AipSessionAgent] = []
  let mut context : Json? = None
  match j {
    Object(fields) => {
      match fields.get("receivers") {
        Some(Array(items)) =>
          for item in items {
            receivers.push(AipSessionAgent::from_json(item))
          }
        Some(_) => raise BadType("receivers", "array")
        None => raise MissingField("receivers")
      }
      match fields.get("context") {
        Some(Null) => context = None
        Some(v) => context = Some(v)
        None => ()
      }
    }
    _ => raise BadType("session", "object")
  }
  {
    session_id: @wire.json_string_field(j, "id"),
    sender: AipSessionAgent::from_json(@wire.json_object_field(j, "sender")),
    receivers,
    context,
  }
}

///|
pub extend AipDataItem with Eq::{equal, not_equal}

///|
pub extend AipDataItem with @moonbitlang/core/debug.Debug::{to_repr}

///|
pub extend MessageArtifact with Eq::{equal, not_equal}

///|
pub extend MessageArtifact with @moonbitlang/core/debug.Debug::{to_repr}

///|
pub extend AipContentMessage with Eq::{equal, not_equal}

///|
pub extend AipContentMessage with @moonbitlang/core/debug.Debug::{to_repr}

///|
pub extend AipTask with Eq::{equal, not_equal}

///|
pub extend AipTask with @moonbitlang/core/debug.Debug::{to_repr}

///|
pub extend AipSessionAgent with Eq::{equal, not_equal}

///|
pub extend AipSessionAgent with @moonbitlang/core/debug.Debug::{to_repr}

///|
pub extend AipSessionInfo with Eq::{equal, not_equal}

///|
pub extend AipSessionInfo with @moonbitlang/core/debug.Debug::{to_repr}
