// GB/Z 185.4 §7 描述发布 / §8 描述变更：发布态机 + 发布证书 + 变更流程。
//
// 0.13.9 之前这两节在 docs/standard-conformance.md 里被记为「不做（库外编排）」，
// 组委会据此认定交付范围排除了标准声明的必要行为。0.14.0 把它们收进库内，
// 0.15.0 按原文逐条补齐（此前把 §7 a) 的发布证书误当成 §7 d) 的回执）：
//   §7 a) 发布证书：request_warrant 签发 PublishWarrant（已注册信息摘要 + 发布者 + 签发方
//      + 签发时刻 + 可选公钥/证书摘要）；
//   §7 b) 身份与权限核验（verify，注入 PublisherGate）+ 已注册信息完整性核对
//      （publish 时比对证书的 registered_digest 与在途摘要）；
//   §7 c) 发布请求附加信息：PublishRequest 六类字段随 submit 存证；
//   §7 d) 发布回执（publish，产出 PublishReceipt）；§7 e) 上线生效（activate）；
//   §8 a) 变更申请必须携带第 6 章 a) 的注册信息与（如同时发布）第 7 章 c) 的信息 →
//      b) 审核（decide_change）→ c) 响应（apply_change）→ d) 新版本上线才算生效。
//
// 口径不变：仍是 sans-I/O。发布请求的传输、编辑发布时刻的外部调度由接入方驱动；
// 库保证的是「状态只能沿允许的边迁移」与「每一次迁移都落进 185.3 的审计链」，
// 后者让发布/变更流程与身份变更共用同一条可检测篡改的证据链（`AuditChain::first_tampered`）。

///|
/// 发布/变更的身份与权限注入点：返回 Err 即拒绝，原因原样带回调用方。
/// 典型实现：查 `TokenRegistry` 的账户是否 Active，再判发布者是否被授权发布该 urn。
/// Injection point for §7 b) identity/permission verification; the rejection reason is
/// propagated verbatim. Typical implementation: check `TokenRegistry` activity plus an
/// authorization table for "may publisher publish this urn".
pub(open) trait PublisherGate {
  fn admit(Self, String, String) -> Result[Unit, PublishRejection]
}

///|
/// GB/Z 185.4 §7 的发布态。迁移边见 `DescriptionPublisher` 各方法的文档。
/// Publication state machine of §7; allowed edges are documented on each method.
#derive(Eq, Debug)
pub(all) enum PublishState {
  /// a) 请求已受理，尚未核验
  Submitted
  /// b) c) 身份与描述检查通过，等待发布
  Checked
  /// d) 已产生发布回执，等待生效时刻
  Published
  /// e) 已上线，对发现可见
  Live
  /// 被同 urn 的更新版本替代
  Superseded
  /// 发布者主动撤回
  Withdrawn
  /// 核验或审核拒绝
  Rejected
}

///|
#derive(Eq, Debug)
pub(all) enum PublishAction {
  Submit
  /// §7 a) 签发发布证书
  Warrant
  Verify
  Publish
  Reject
  Activate
  Supersede
  Withdraw
}

///|
#derive(Eq, Debug)
pub(all) enum ChangeKind {
  /// 修改既有描述（新版本由 submit 承担，本动作只记流程）
  Modify
  /// 重新发布（同内容换发布点）
  Republish
  /// 撤回
  Withdraw
}

///|
#derive(Eq, Debug)
pub(all) enum ChangeState {
  Requested
  Approved
  Rejected
  Applied
}

///|
/// 发布/变更被拒的机器可判别原因（`ProtocolError` 码见底部 DESC-70xx）。
/// Machine-checkable rejection reasons (protocol codes DESC-70xx at the bottom).
#derive(Eq, Debug)
pub(all) enum PublishRejection {
  /// §7 b) 发布主体未激活（由注入的 gate 给出）
  IdentityNotActive(String)
  /// §7 b) 发布者无权发布该 urn
  NotAuthorized(String, String)
  /// §7 c) 表 1 必需属性为空
  DescriptionIncomplete(String)
  /// 同 urn 同版本已在流程中（一次发布只能有一个在途版本）
  DuplicateVersion(String, String)
  /// 同 urn 同版本已上线（重复发布不产生第二次回执）
  SameAsLiveVersion(String, String)
  /// 生效时刻早于受理时刻
  InvalidEffectiveTime(Int64, Int64)
  /// 操作携带的版本与在途版本不符
  VersionMismatch(String, String)
  /// urn 没有任何发布记录
  UnknownPublication(String)
  /// 变更申请 id 不存在
  UnknownChange(String)
  /// 当前状态不允许该动作
  InvalidTransition(PublishState, PublishAction)
  /// 未到生效时刻
  NotYetEffective(Int64)
  /// 撤回/拒绝必须给出理由
  ReasonRequired
  /// 变更尚未批准
  ChangeNotApproved(String)
  /// 变更已决策，不能重复决策
  AlreadyDecided(String)
  /// §8 a) 变更申请必须携带第 6 章 a) 的注册信息（含描述），空串等于没交
  RegistrationInfoRequired
  /// §7 a) 该 urn 要求发布证书，但发布时没有携带
  WarrantRequired
  /// §7 a) 证书与当前在途版本对不上（urn/version/已注册信息摘要任一不符）
  WarrantMismatch(String, String)
  /// §7 a) 证书不是本管理方签发（发布者真实性无法据此证明）
  WarrantIssuerMismatch(String, String)
  /// §8 d) 变更已批准，但新版本尚未上线，不能算完成
  ChangeNotEffective(String)
}

///|
pub impl Show for PublishRejection with fn output(self, logger) -> Unit {
  match self {
    IdentityNotActive(urn) =>
      logger.write_string("desc/identity-not-active: \{urn}")
    NotAuthorized(p, urn) =>
      logger.write_string("desc/not-authorized: \{p} → \{urn}")
    DescriptionIncomplete(f) => logger.write_string("desc/incomplete: \{f}")
    DuplicateVersion(urn, v) =>
      logger.write_string("desc/duplicate-version: \{urn}@\{v}")
    SameAsLiveVersion(urn, v) =>
      logger.write_string("desc/same-as-live: \{urn}@\{v}")
    InvalidEffectiveTime(eff, now) =>
      logger.write_string("desc/invalid-effective-time: \{eff} < \{now}")
    VersionMismatch(urn, v) =>
      logger.write_string("desc/version-mismatch: \{urn}@\{v}")
    UnknownPublication(urn) =>
      logger.write_string("desc/unknown-publication: \{urn}")
    UnknownChange(id) => logger.write_string("desc/unknown-change: \{id}")
    InvalidTransition(state, action) =>
      logger.write_string(
        "desc/invalid-transition: \{state_text(state)} -x- \{action_text(action)}",
      )
    NotYetEffective(eff) =>
      logger.write_string("desc/not-yet-effective: \{eff}")
    ReasonRequired => logger.write_string("desc/reason-required")
    ChangeNotApproved(id) =>
      logger.write_string("desc/change-not-approved: \{id}")
    AlreadyDecided(id) => logger.write_string("desc/already-decided: \{id}")
    RegistrationInfoRequired =>
      logger.write_string("desc/registration-info-required")
    WarrantRequired => logger.write_string("desc/warrant-required")
    WarrantMismatch(expected, actual) =>
      logger.write_string("desc/warrant-mismatch: \{expected} ≠ \{actual}")
    WarrantIssuerMismatch(expected, actual) =>
      logger.write_string(
        "desc/warrant-issuer-mismatch: \{expected} ≠ \{actual}",
      )
    ChangeNotEffective(id) =>
      logger.write_string("desc/change-not-effective: \{id}")
  }
}

///|
pub impl @wire.ProtocolError for PublishRejection with fn part(_self) -> String {
  "gbz185.4"
}

///|
pub impl @wire.ProtocolError for PublishRejection with fn code(self) -> String {
  match self {
    IdentityNotActive(_) => "DESC-7001"
    NotAuthorized(_, _) => "DESC-7002"
    DescriptionIncomplete(_) => "DESC-7003"
    DuplicateVersion(_, _) => "DESC-7004"
    SameAsLiveVersion(_, _) => "DESC-7005"
    InvalidEffectiveTime(_, _) => "DESC-7006"
    VersionMismatch(_, _) => "DESC-7007"
    UnknownPublication(_) => "DESC-7008"
    UnknownChange(_) => "DESC-7009"
    InvalidTransition(_, _) => "DESC-7010"
    NotYetEffective(_) => "DESC-7011"
    ReasonRequired => "DESC-7012"
    ChangeNotApproved(_) => "DESC-7013"
    AlreadyDecided(_) => "DESC-7014"
    RegistrationInfoRequired => "DESC-7015"
    WarrantRequired => "DESC-7016"
    WarrantMismatch(_, _) => "DESC-7017"
    WarrantIssuerMismatch(_, _) => "DESC-7018"
    ChangeNotEffective(_) => "DESC-7019"
  }
}

///|
pub impl @wire.ProtocolError for PublishRejection with fn message(self) -> String {
  self.to_string()
}

///|
pub extend PublishRejection with Show::{to_string, output}

///|
/// GB/Z 185.4 §7 c) 发布请求可携带的附加信息（管理方审核时索取的全部六类）。
/// 原文是「可索取」，所以整块是可选的：但一旦给出就必须能存证、能往返、能被审核方读到，
/// 否则「索取过什么」在事后无法复算。
/// §7 c) additional information a publication request may carry (all six categories the
/// manager may ask for). The block is optional because the standard says "may request",
/// but once supplied it must be storable, round-trippable and readable by the reviewer.
#derive(Eq, Debug)
pub(all) struct PublishRequest {
  /// c)1) 发布国家和地区
  regions : Array[String]
  /// c)2) 是否为开放测试版本
  open_beta : Bool
  /// c)3) 付费要求
  paid : Bool
  /// c)4) 权限要求和说明（权限、设备、数据要求及理由）
  permissions : Array[String]
  /// c)5) 电子版权证书（编号或地址；空串表示未提供）
  copyright : String
  /// c)6) 管理方或法律法规要求的其他信息，形如 "key=value"
  extra : Array[String]
}

///|
pub fn PublishRequest::new(
  regions~ : Array[String] = [],
  open_beta~ : Bool = false,
  paid~ : Bool = false,
  permissions~ : Array[String] = [],
  copyright~ : String = "",
  extra~ : Array[String] = [],
) -> PublishRequest {
  { regions, open_beta, paid, permissions, copyright, extra, }
}

///|
pub fn PublishRequest::to_json(self : PublishRequest) -> Json {
  {
    "regions": json_string_array(self.regions),
    "openBeta": Json(self.open_beta),
    "paid": Json(self.paid),
    "permissions": json_string_array(self.permissions),
    "copyright": Json(self.copyright),
    "extra": json_string_array(self.extra),
  }
}

///|
pub fn PublishRequest::from_json(
  j : Json,
) -> PublishRequest raise @wire.JsonWireError {
  {
    regions: @wire.json_string_array(j, "regions"),
    open_beta: @wire.json_bool_field(j, "openBeta"),
    paid: @wire.json_bool_field(j, "paid"),
    permissions: @wire.json_string_array(j, "permissions"),
    copyright: @wire.json_string_field(j, "copyright"),
    extra: @wire.json_string_array(j, "extra"),
  }
}

///|
/// §7 a) 发布证书：在发布前由管理方签发，把「哪个 urn 的哪个版本、已注册信息的摘要、
/// 发布者、签发方、签发时刻、可选公钥/证书摘要」绑成一份可核对的凭据。
/// 它同时承担 §7 b) 的「检查已注册信息的完整性」：发布时把 `registered_digest`
/// 与当前在途版本的摘要比对，不一致就说明描述在注册之后被替换过，必须拒绝。
/// §7 a) publication warrant, issued before publication. It also carries §7 b) registered
/// information integrity: `registered_digest` is compared against the in-flight digest at
/// publication time, so a description swapped after registration cannot be published.
#derive(Eq, Debug)
pub(all) struct PublishWarrant {
  urn : String
  version : String
  registered_digest : String
  publisher : String
  issuer : String
  issued_at : Int64
  /// a)2) 公钥或证书摘要；空串表示未提供
  key_digest : String
}

///|
pub fn PublishWarrant::to_json(self : PublishWarrant) -> Json {
  {
    "urn": Json(self.urn),
    "version": Json(self.version),
    "registeredDigest": Json(self.registered_digest),
    "publisher": Json(self.publisher),
    "issuer": Json(self.issuer),
    "issuedAt": Json::number(self.issued_at.to_double()),
    "keyDigest": Json(self.key_digest),
  }
}

///|
pub fn PublishWarrant::from_json(
  j : Json,
) -> PublishWarrant raise @wire.JsonWireError {
  {
    urn: @wire.json_string_field(j, "urn"),
    version: @wire.json_string_field(j, "version"),
    registered_digest: @wire.json_string_field(j, "registeredDigest"),
    publisher: @wire.json_string_field(j, "publisher"),
    issuer: @wire.json_string_field(j, "issuer"),
    issued_at: @wire.json_int64_field(j, "issuedAt"),
    key_digest: @wire.json_string_field(j, "keyDigest"),
  }
}

///|
fn json_string_array(items : Array[String]) -> Json {
  let buf : Array[Json] = []
  for item in items {
    buf.push(Json(item))
  }
  Json::array(buf)
}

///|
/// §7 d) 发布回执：把「哪个 urn 的哪个版本、以什么摘要、由谁在何时发布、何时生效、
/// 落在审计链第几位」绑成一条可转发的证据。注意它**不是** §7 a) 的发布证书——
/// 证书在发布前由管理方签发（`PublishWarrant`），回执是发布成功之后的结果响应。
/// §7 d) publication receipt. It is **not** the §7 a) warrant: the warrant is issued by the
/// manager before publication, the receipt is the result response after a successful publish.
#derive(Eq, Debug)
pub(all) struct PublishReceipt {
  urn : String
  version : String
  digest : String
  issuer : String
  publisher : String
  published_at : Int64
  effective_at : Int64
  audit_seq : Int32
}

///|
pub fn PublishReceipt::to_json(self : PublishReceipt) -> Json {
  {
    "urn": Json(self.urn),
    "version": Json(self.version),
    "digest": Json(self.digest),
    "issuer": Json(self.issuer),
    "publisher": Json(self.publisher),
    "publishedAt": Json::number(self.published_at.to_double()),
    "effectiveAt": Json::number(self.effective_at.to_double()),
    "auditSeq": Json::number(self.audit_seq.to_int64().to_double()),
  }
}

///|
pub fn PublishReceipt::from_json(
  j : Json,
) -> PublishReceipt raise @wire.JsonWireError {
  {
    urn: @wire.json_string_field(j, "urn"),
    version: @wire.json_string_field(j, "version"),
    digest: @wire.json_string_field(j, "digest"),
    issuer: @wire.json_string_field(j, "issuer"),
    publisher: @wire.json_string_field(j, "publisher"),
    published_at: @wire.json_int64_field(j, "publishedAt"),
    effective_at: @wire.json_int64_field(j, "effectiveAt"),
    audit_seq: json_int32_field(j, "auditSeq"),
  }
}

///|
/// 一条发布记录（同 urn 只保留当前记录，历史在审计链里）。
/// One publication record per urn; history lives in the audit chain.
#derive(Eq, Debug)
pub(all) struct Publication {
  urn : String
  version : String
  digest : String
  publisher : String
  state : PublishState
  submitted_at : Int64
  effective_at : Int64
  published_at : Int64?
  receipt_seq : Int32
  /// §7 c) 受理时携带的附加信息（审核依据；未携带为 None）
  request : PublishRequest?
  /// §7 a) 发布时核验过的证书（自行发布路径为 None）
  warrant : PublishWarrant?
}

///|
/// 一条变更申请（§8）。
/// One change request (§8).
#derive(Eq, Debug)
pub(all) struct ChangeRequest {
  id : String
  urn : String
  base_version : String
  kind : ChangeKind
  summary : String
  requester : String
  submitted_at : Int64
  state : ChangeState
  decided_at : Int64?
  decision_reason : String
  /// §8 a) 第 6 章 a) 的注册信息（含描述本身）；空串视为未提交
  registered_info : String
  /// §8 a) 变更同时需发布时携带的第 7 章 c) 信息
  publish_request : PublishRequest?
}

///|
fn state_text(s : PublishState) -> String {
  match s {
    Submitted => "submitted"
    Checked => "checked"
    Published => "published"
    Live => "live"
    Superseded => "superseded"
    Withdrawn => "withdrawn"
    Rejected => "rejected"
  }
}

///|
fn parse_state(s : String) -> PublishState raise @wire.JsonWireError {
  match s {
    "submitted" => Submitted
    "checked" => Checked
    "published" => Published
    "live" => Live
    "superseded" => Superseded
    "withdrawn" => Withdrawn
    "rejected" => Rejected
    other => raise BadValue("state", other)
  }
}

///|
fn action_text(a : PublishAction) -> String {
  match a {
    Submit => "submit"
    Warrant => "warrant"
    Verify => "verify"
    Publish => "publish"
    Reject => "reject"
    Activate => "activate"
    Supersede => "supersede"
    Withdraw => "withdraw"
  }
}

///|
fn kind_text(k : ChangeKind) -> String {
  match k {
    Modify => "modify"
    Republish => "republish"
    Withdraw => "withdraw"
  }
}

///|
fn parse_kind(s : String) -> ChangeKind raise @wire.JsonWireError {
  match s {
    "modify" => Modify
    "republish" => Republish
    "withdraw" => Withdraw
    other => raise BadValue("kind", other)
  }
}

///|
fn change_state_text(s : ChangeState) -> String {
  match s {
    Requested => "requested"
    Approved => "approved"
    Rejected => "rejected"
    Applied => "applied"
  }
}

///|
fn parse_change_state(s : String) -> ChangeState raise @wire.JsonWireError {
  match s {
    "requested" => Requested
    "approved" => Approved
    "rejected" => Rejected
    "applied" => Applied
    other => raise BadValue("changeState", other)
  }
}

///|
pub fn Publication::to_json(self : Publication) -> Json {
  let published : Json = match self.published_at {
    None => Json::null()
    Some(v) => Json::number(v.to_double())
  }
  let request : Json = match self.request {
    None => Json::null()
    Some(v) => v.to_json()
  }
  let warrant : Json = match self.warrant {
    None => Json::null()
    Some(v) => v.to_json()
  }
  {
    "urn": Json(self.urn),
    "version": Json(self.version),
    "digest": Json(self.digest),
    "publisher": Json(self.publisher),
    "state": Json(state_text(self.state)),
    "submittedAt": Json::number(self.submitted_at.to_double()),
    "effectiveAt": Json::number(self.effective_at.to_double()),
    "publishedAt": published,
    "receiptSeq": Json::number(self.receipt_seq.to_int64().to_double()),
    "publishRequest": request,
    "warrant": warrant,
  }
}

///|
pub fn Publication::from_json(
  j : Json,
) -> Publication raise @wire.JsonWireError {
  {
    urn: @wire.json_string_field(j, "urn"),
    version: @wire.json_string_field(j, "version"),
    digest: @wire.json_string_field(j, "digest"),
    publisher: @wire.json_string_field(j, "publisher"),
    state: parse_state(@wire.json_string_field(j, "state")),
    submitted_at: @wire.json_int64_field(j, "submittedAt"),
    effective_at: @wire.json_int64_field(j, "effectiveAt"),
    published_at: @wire.json_optional_int64(j, "publishedAt"),
    receipt_seq: json_int32_field(j, "receiptSeq"),
    request: match @wire.json_optional_object(j, "publishRequest") {
      None => None
      Some(v) => Some(PublishRequest::from_json(v))
    },
    warrant: match @wire.json_optional_object(j, "warrant") {
      None => None
      Some(v) => Some(PublishWarrant::from_json(v))
    },
  }
}

///|
pub fn ChangeRequest::to_json(self : ChangeRequest) -> Json {
  let decided : Json = match self.decided_at {
    None => Json::null()
    Some(v) => Json::number(v.to_double())
  }
  let publish_request : Json = match self.publish_request {
    None => Json::null()
    Some(v) => v.to_json()
  }
  {
    "id": Json(self.id),
    "urn": Json(self.urn),
    "baseVersion": Json(self.base_version),
    "kind": Json(kind_text(self.kind)),
    "summary": Json(self.summary),
    "requester": Json(self.requester),
    "submittedAt": Json::number(self.submitted_at.to_double()),
    "state": Json(change_state_text(self.state)),
    "decidedAt": decided,
    "decisionReason": Json(self.decision_reason),
    "registeredInfo": Json(self.registered_info),
    "publishRequest": publish_request,
  }
}

///|
pub fn ChangeRequest::from_json(
  j : Json,
) -> ChangeRequest raise @wire.JsonWireError {
  {
    id: @wire.json_string_field(j, "id"),
    urn: @wire.json_string_field(j, "urn"),
    base_version: @wire.json_string_field(j, "baseVersion"),
    kind: parse_kind(@wire.json_string_field(j, "kind")),
    summary: @wire.json_string_field(j, "summary"),
    requester: @wire.json_string_field(j, "requester"),
    submitted_at: @wire.json_int64_field(j, "submittedAt"),
    state: parse_change_state(@wire.json_string_field(j, "state")),
    decided_at: @wire.json_optional_int64(j, "decidedAt"),
    decision_reason: @wire.json_string_field(j, "decisionReason"),
    registered_info: @wire.json_string_field(j, "registeredInfo"),
    publish_request: match @wire.json_optional_object(j, "publishRequest") {
      None => None
      Some(v) => Some(PublishRequest::from_json(v))
    },
  }
}

///|
/// 严格 Int32 字段：先按 Int64 读整值，再做范围检查，绝不静默截断。
/// 以前的 `json_int64_field(...).to_int()` 会把 `4294967296` 读成 `0`，
/// 让审计位次/回执序号可以被畸形 JSON 悄悄改写。
/// Strict Int32 field: read as Int64 first, then range-check; never truncate silently.
/// The old `json_int64_field(...).to_int()` turned `4294967296` into `0`, letting
/// malformed JSON silently rewrite audit/receipt sequence numbers.
fn json_int32_field(j : Json, key : String) -> Int32 raise @wire.JsonWireError {
  let n = @wire.json_int64_field(j, key)
  if n < -2147483648L || n > 2147483647L {
    raise BadValue(key, n.to_string())
  }
  n.to_int()
}

///|
/// 发布证书存储键：长度前缀编码 urn，使 `(urn, version)` 对单射
/// （`urn="a", version="b@v"` 与 `urn="a@b", version="v"` 不再落到同一个键）。
/// Length-prefixed key for `(urn, version)`: distinct pairs can no longer collide
/// (old `urn + "@" + version` mapped `("a","b@v")` and `("a@b","v")` to one slot).
fn warrant_key(urn : String, version : String) -> String {
  urn.length().to_string() + ":" + urn + version
}

///|
/// 空白判定（撤回/拒绝必须给理由：纯空白的理由等于没给）。
/// Blank test: a whitespace-only reason is no reason.
fn is_blank(s : String) -> Bool {
  for c in s {
    if c != ' ' && c != '\t' && c != '\n' && c != '\r' {
      return false
    }
  }
  true
}

///|
/// 审计正文的字段编码：同为长度前缀，避免「理由里带分隔符」把两条记录写成一条。
/// Length-prefixed audit body: a reason containing a separator must not merge two records.
fn audit_field(buf : StringBuilder, s : String) -> Unit {
  buf.write_string(s.length().to_string())
  buf.write_string(":")
  buf.write_string(s)
}

///|
fn audit_body(
  urn : String,
  version : String,
  action : PublishAction,
  state : PublishState,
  at : Int64,
  detail : String,
) -> String {
  let buf = StringBuilder()
  buf.write_string("gbz185.4/publication@1|")
  audit_field(buf, urn)
  audit_field(buf, version)
  audit_field(buf, action_text(action))
  audit_field(buf, state_text(state))
  audit_field(buf, at.to_string())
  audit_field(buf, detail)
  buf.to_string()
}

///|
/// 发布台账 + 变更流程（GB/Z 185.4 §7/§8）+ 审计链（GB/Z 185.3 §7.2 c) 同一条链）。
/// Publication ledger + change workflow (§7/§8) + audit chain (same chain as §7.2 c)).
pub(all) struct DescriptionPublisher {
  priv issuer : String
  priv require_warrant : Bool
  priv entries : Map[String, Publication]
  priv live_map : Map[String, Publication]
  priv warrants : Map[String, PublishWarrant]
  priv changes : Array[ChangeRequest]
  priv audit : AuditChain
  priv mut change_seq : Int32
  priv mut receipts : Int32
}

///|
/// `require_warrant`：管理方中介发布路径（原文 §7 的主路径）默认要求 §7 a) 的发布证书；
/// 原文同时允许「提供方自行发布」，那条路径没有管理方签发证书，可显式置 false。
/// `require_warrant` defaults to true for the manager-mediated path of §7; the
/// provider-publishes-by-itself path has no manager-issued warrant and may set it to false.
pub fn DescriptionPublisher::new(
  issuer~ : String = "urn:agent:publisher",
  require_warrant~ : Bool = true,
) -> DescriptionPublisher {
  {
    issuer,
    require_warrant,
    entries: Map([]),
    live_map: Map([]),
    warrants: Map([]),
    changes: [],
    audit: AuditChain::new(),
    change_seq: 0,
    receipts: 0,
  }
}

///|
pub fn DescriptionPublisher::issuer(self : DescriptionPublisher) -> String {
  self.issuer
}

///|
/// 当前是否要求发布证书（自行发布路径为 false）。
pub fn DescriptionPublisher::warrant_required(
  self : DescriptionPublisher,
) -> Bool {
  self.require_warrant
}

///|
/// 已签发证书查询（按 urn@version）。
pub fn DescriptionPublisher::warrant_of(
  self : DescriptionPublisher,
  urn : String,
  version : String,
) -> PublishWarrant? {
  self.warrants.get(warrant_key(urn, version))
}

///|
/// §7 c) 描述检查：表 1 里「发布即对外可见」的五个属性不得为空。
/// 结构化校验（类型、表 2 技能必需项）由 `AgentDescription::from_json` 在解析时完成，
/// 这里只拦「解析得出来、但发出去等于没写」的空值。
pub fn check_description(
  desc : @capability.AgentDescription,
) -> Result[Unit, PublishRejection] {
  let required : Array[(String, String)] = [
    ("agentId", desc.agent_id),
    ("name", desc.name),
    ("version", desc.version),
    ("description", desc.description),
    ("provider", desc.provider),
  ]
  for pair in required {
    let (field, value) = pair
    if is_blank(value) {
      return Err(DescriptionIncomplete(field))
    }
  }
  Ok(())
}

///|
pub fn DescriptionPublisher::entry(
  self : DescriptionPublisher,
  urn : String,
) -> Publication? {
  self.entries.get(urn)
}

///|
/// 对发现可见的版本（只有 Live 才算上线；Superseded/Withdrawn/Rejected 一律不可见）。
/// 取上线槽位而不是在途槽位：新版本在途期间，对外可见的仍是旧版本。
/// The discoverable version (only Live is online). Reads the live slot, so while a new
/// version is in flight the old one is still what the world sees.
pub fn DescriptionPublisher::live(
  self : DescriptionPublisher,
  urn : String,
) -> Publication? {
  self.live_map.get(urn)
}

///|
pub fn DescriptionPublisher::changes(
  self : DescriptionPublisher,
) -> Array[ChangeRequest] {
  self.changes[:].to_owned()
}

///|
pub fn DescriptionPublisher::change(
  self : DescriptionPublisher,
  id : String,
) -> ChangeRequest? {
  for c in self.changes {
    if c.id == id {
      return Some(c)
    }
  }
  None
}

///|
pub fn DescriptionPublisher::audit_head(self : DescriptionPublisher) -> String {
  self.audit.head()
}

///|
pub fn DescriptionPublisher::audit_entries(
  self : DescriptionPublisher,
) -> Array[AuditEntry] {
  self.audit.entries()
}

///|
/// 审计链整链复算（发布/变更同样的篡改判据）。
/// Recompute the whole chain (same tamper criterion as identity changes).
pub fn DescriptionPublisher::audit_intact(
  self : DescriptionPublisher,
  digest : &EventDigest,
) -> Bool {
  self.audit.verify(digest)
}

///|
pub fn DescriptionPublisher::receipt_count(
  self : DescriptionPublisher,
) -> Int32 {
  self.receipts
}

///|
/// §7 a) 发布请求：受理一个版本，进入 `Submitted`。
/// 拒绝：描述必需属性为空 / 生效时刻早于受理时刻 / 同 urn 同版本已在途或已上线。
/// 设计取舍：一次只允许一个在途版本（第二个版本要等前一个 Live 或被撤回/拒绝），
/// 否则「先 approve 谁」会变成隐式的、没人审过的优先级。
/// §7 a) accept a publication request into `Submitted`. One in-flight version per urn:
/// otherwise "which one gets approved first" becomes an unreviewed implicit priority.
pub fn DescriptionPublisher::submit(
  self : DescriptionPublisher,
  digest : &EventDigest,
  desc~ : @capability.AgentDescription,
  publisher~ : String,
  now~ : Int64,
  effective_at~ : Int64,
  request~ : PublishRequest? = None,
) -> Result[Unit, PublishRejection] {
  match check_description(desc) {
    Err(e) => return Err(e)
    Ok(_) => ()
  }
  if effective_at < now {
    return Err(InvalidEffectiveTime(effective_at, now))
  }
  let urn = desc.agent_id
  let version = desc.version
  // 上线槽位与在途槽位分开：新版本在途时，旧版本必须继续对外可见（灰度/回滚的前提）。
  // Live slot and in-flight slot are separate: while a new version is in flight the old one
  // must stay discoverable — that is what makes grey release and rollback possible at all.
  match self.live_map.get(urn) {
    Some(live) =>
      if live.version == version {
        return Err(SameAsLiveVersion(urn, version))
      }
    None => ()
  }
  match self.entries.get(urn) {
    Some(prev) =>
      match prev.state {
        Submitted | Checked | Published =>
          return Err(DuplicateVersion(urn, prev.version))
        _ =>
          if prev.version == version {
            return Err(DuplicateVersion(urn, version))
          }
      }
    None => ()
  }
  let canonical = @capability.canonical_description_text(desc)
  let entry = {
    urn,
    version,
    digest: digest.digest(canonical),
    publisher,
    state: Submitted,
    submitted_at: now,
    effective_at,
    published_at: None,
    receipt_seq: -1,
    request,
    warrant: None,
  }
  self.entries[urn] = entry
  let detail = match request {
    None => publisher
    Some(r) =>
      publisher +
      "|req=" +
      r.regions.length().to_string() +
      "/" +
      r.permissions.length().to_string() +
      "/" +
      r.extra.length().to_string()
  }
  let _ = self.audit.append(
    digest,
    audit_body(urn, version, Submit, Submitted, now, detail),
  )
  Ok(())
}

///|
/// §7 a) 发布证书签发：把「已注册信息的摘要」与发布者、签发方、签发时刻绑成一份凭据。
/// 只能在受理之后、发布之前签发（在途状态 `Submitted`/`Checked`），否则证书会指向一个
/// 还没被受理或被替换过的版本。
/// §7 a) issue the publication warrant. Only for an in-flight record (`Submitted`/`Checked`):
/// otherwise the warrant would point at a version that was never accepted or was replaced.
pub fn DescriptionPublisher::request_warrant(
  self : DescriptionPublisher,
  digest : &EventDigest,
  urn~ : String,
  version~ : String,
  publisher~ : String,
  now~ : Int64,
  key_digest~ : String = "",
) -> Result[PublishWarrant, PublishRejection] {
  let current = match self.entries.get(urn) {
    None => return Err(UnknownPublication(urn))
    Some(p) => p
  }
  if current.version != version {
    return Err(VersionMismatch(urn, current.version))
  }
  match current.state {
    Submitted | Checked => ()
    s => return Err(InvalidTransition(s, Warrant))
  }
  if current.publisher != publisher {
    return Err(NotAuthorized(publisher, urn))
  }
  if is_blank(self.issuer) {
    return Err(IdentityNotActive(urn))
  }
  let warrant : PublishWarrant = {
    urn,
    version,
    registered_digest: current.digest,
    publisher,
    issuer: self.issuer,
    issued_at: now,
    key_digest,
  }
  self.warrants[warrant_key(urn, version)] = warrant
  let _ = self.audit.append(
    digest,
    audit_body(urn, version, Warrant, Submitted, now, current.digest),
  )
  Ok(warrant)
}

///|
/// §7 b) c) 核验：注入的 gate 判定「谁可以发布这个 urn」，通过则进入 `Checked`。
/// gate 拒绝时记录 Reject 事件并落到 `Rejected`——被拒也要留痕，否则「谁被挡在外面」无法追溯。
/// §7 b) verification via the injected gate; a rejection is still audited and lands in
/// `Rejected`, so "who was turned away" stays traceable.
pub fn DescriptionPublisher::verify(
  self : DescriptionPublisher,
  digest : &EventDigest,
  gate : &PublisherGate,
  urn~ : String,
  version~ : String,
  now~ : Int64,
) -> Result[Unit, PublishRejection] {
  let mut current = match self.entries.get(urn) {
    None => return Err(UnknownPublication(urn))
    Some(p) => p
  }
  if current.version != version {
    return Err(VersionMismatch(urn, current.version))
  }
  match current.state {
    Submitted => ()
    s => return Err(InvalidTransition(s, Verify))
  }
  match gate.admit(urn, current.publisher) {
    Err(e) => {
      current = { ..current, state: Rejected, }
      self.entries[urn] = current
      let _ = self.audit.append(
        digest,
        audit_body(urn, version, Reject, Rejected, now, e.to_string()),
      )
      Err(e)
    }
    Ok(_) => {
      current = { ..current, state: Checked, }
      self.entries[urn] = current
      let _ = self.audit.append(
        digest,
        audit_body(urn, version, Verify, Checked, now, current.publisher),
      )
      Ok(())
    }
  }
}

///|
/// §7 d) 发布回执：`Checked` → `Published`，产出回执（含摘要、发布者、生效时刻、审计位次）。
/// §7 a)/b) 的证书在这里核验：`require_warrant` 为真时必须携带本管理方签发的证书，
/// 且证书里的已注册摘要必须等于当前在途版本的摘要——描述在注册后被替换过就发布不出去。
/// §7 d) issue the receipt. §7 a)/b) warrant verification happens here: when the publisher
/// requires one, the warrant must be issued by this manager and its registered digest must
/// equal the in-flight digest, so a description swapped after registration cannot ship.
pub fn DescriptionPublisher::publish(
  self : DescriptionPublisher,
  digest : &EventDigest,
  urn~ : String,
  version~ : String,
  now~ : Int64,
  warrant~ : PublishWarrant? = None,
) -> Result[PublishReceipt, PublishRejection] {
  let current = match self.entries.get(urn) {
    None => return Err(UnknownPublication(urn))
    Some(p) => p
  }
  if current.version != version {
    return Err(VersionMismatch(urn, current.version))
  }
  match current.state {
    Checked => ()
    s => return Err(InvalidTransition(s, Publish))
  }
  let checked_warrant : PublishWarrant? = match warrant {
    None =>
      if self.require_warrant {
        return Err(WarrantRequired)
      } else {
        None
      }
    Some(w) => {
      if w.urn != urn || w.version != version {
        return Err(
          WarrantMismatch(urn + "@" + version, w.urn + "@" + w.version),
        )
      }
      if w.registered_digest != current.digest {
        return Err(WarrantMismatch(current.digest, w.registered_digest))
      }
      if w.issuer != self.issuer {
        return Err(WarrantIssuerMismatch(self.issuer, w.issuer))
      }
      if w.publisher != current.publisher {
        return Err(NotAuthorized(w.publisher, urn))
      }
      Some(w)
    }
  }
  let appended = self.audit.append(
    digest,
    audit_body(urn, version, Publish, Published, now, current.digest),
  )
  let receipt = {
    urn,
    version,
    digest: current.digest,
    issuer: self.issuer,
    publisher: current.publisher,
    published_at: now,
    effective_at: current.effective_at,
    audit_seq: appended.seq,
  }
  self.entries[urn] = {
    ..current,
    state: Published,
    published_at: Some(now),
    receipt_seq: appended.seq,
    warrant: checked_warrant,
  }
  self.receipts = self.receipts + 1
  Ok(receipt)
}

///|
/// §7 e) 上线生效：`Published` 且已到生效时刻 → `Live`，同 urn 的旧 Live 自动 `Superseded`。
/// 未到点返回 `NotYetEffective`（不回滚已发布的回执——回执一旦签发就是事实）。
/// §7 e) activate at the effective instant; the previous Live version becomes `Superseded`.
/// Before that instant `NotYetEffective` is returned and the already-issued receipt stands.
pub fn DescriptionPublisher::activate(
  self : DescriptionPublisher,
  digest : &EventDigest,
  urn~ : String,
  now~ : Int64,
) -> Result[Unit, PublishRejection] {
  let current = match self.entries.get(urn) {
    None => return Err(UnknownPublication(urn))
    Some(p) => p
  }
  match current.state {
    Published => ()
    s => return Err(InvalidTransition(s, Activate))
  }
  if now < current.effective_at {
    return Err(NotYetEffective(current.effective_at))
  }
  if self.issuer.length() == 0 {
    // issuer 只用于回执签名主体；为空时拒绝上线，避免回执里的「谁发布」是空串
    return Err(IdentityNotActive(urn))
  }
  // 旧 Live 退位：先记 Supersede 再换槽位，顺序反了就会出现「新版已上线、旧版没留痕」。
  // The old Live steps down first (audited), then the slot swaps; otherwise a version could
  // go live with no record of which version it displaced.
  match self.live_map.get(urn) {
    Some(old) =>
      if old.version != current.version {
        let _ = self.audit.append(
          digest,
          audit_body(
            urn,
            old.version,
            Supersede,
            Superseded,
            now,
            current.version,
          ),
        )
      }
    None => ()
  }
  let _ = self.audit.append(
    digest,
    audit_body(urn, current.version, Activate, Live, now, current.digest),
  )
  let live = { ..current, state: Live, }
  self.entries[urn] = live
  self.live_map[urn] = live
  Ok(())
}

///|
/// 撤回：`Published`/`Live` → `Withdrawn`（撤回必须给理由）。
/// Withdraw from `Published`/`Live`; a reason is mandatory.
pub fn DescriptionPublisher::withdraw(
  self : DescriptionPublisher,
  digest : &EventDigest,
  urn~ : String,
  now~ : Int64,
  reason~ : String,
) -> Result[Unit, PublishRejection] {
  let current = match self.entries.get(urn) {
    None => return Err(UnknownPublication(urn))
    Some(p) => p
  }
  match current.state {
    Published | Live => ()
    s => return Err(InvalidTransition(s, Withdraw))
  }
  if is_blank(reason) {
    return Err(ReasonRequired)
  }
  self.entries[urn] = { ..current, state: Withdrawn, }
  // 上线槽位一并清空：撤回后必须立刻不可发现，不能等到下一次发布才生效。
  // Clearing the live slot makes withdrawal effective for discovery immediately.
  let _ = self.live_map.remove(urn)
  let _ = self.audit.append(
    digest,
    audit_body(urn, current.version, Withdraw, Withdrawn, now, reason),
  )
  Ok(())
}

///|
/// §8 变更申请：针对当前记录提出 Modify / Republish / Withdraw，进入 `Requested`。
/// §8 change request against the current record.
pub fn DescriptionPublisher::request_change(
  self : DescriptionPublisher,
  digest : &EventDigest,
  urn~ : String,
  kind~ : ChangeKind,
  summary~ : String,
  requester~ : String,
  now~ : Int64,
  registered_info~ : String,
  publish_request~ : PublishRequest? = None,
) -> Result[String, PublishRejection] {
  let current = match self.entries.get(urn) {
    None => return Err(UnknownPublication(urn))
    Some(p) => p
  }
  if is_blank(summary) {
    return Err(ReasonRequired)
  }
  // §8 a) 变更申请「应包含第 6 章 a) 要求的信息」——没有注册信息就没有可审的对象。
  if is_blank(registered_info) {
    return Err(RegistrationInfoRequired)
  }
  let id = "chg:" + self.change_seq.to_string()
  self.change_seq = self.change_seq + 1
  self.changes.push({
    id,
    urn,
    base_version: current.version,
    kind,
    summary,
    requester,
    submitted_at: now,
    state: Requested,
    decided_at: None,
    decision_reason: "",
    registered_info,
    publish_request,
  })
  let _ = self.audit.append(
    digest,
    audit_body(
      urn,
      current.version,
      Submit,
      Submitted,
      now,
      id + "/" + requester,
    ),
  )
  Ok(id)
}

///|
fn find_change(publisher : DescriptionPublisher, id : String) -> Int32? {
  let mut i = 0
  for c in publisher.changes {
    if c.id == id {
      return Some(i)
    }
    i = i + 1
  }
  None
}

///|
/// §8 审核：`Requested` → `Approved`/`Rejected`；拒绝必须给理由，已决策不可再决策。
/// §8 review: `Requested` → `Approved`/`Rejected`; rejection needs a reason; no re-deciding.
pub fn DescriptionPublisher::decide_change(
  self : DescriptionPublisher,
  digest : &EventDigest,
  id~ : String,
  approve~ : Bool,
  now~ : Int64,
  reason~ : String = "",
) -> Result[Unit, PublishRejection] {
  let idx = match find_change(self, id) {
    None => return Err(UnknownChange(id))
    Some(i) => i
  }
  let current = self.changes[idx]
  match current.state {
    Requested => ()
    _ => return Err(AlreadyDecided(id))
  }
  if !approve && is_blank(reason) {
    return Err(ReasonRequired)
  }
  self.changes[idx] = {
    ..current,
    state: if approve {
      Approved
    } else {
      Rejected
    },
    decided_at: Some(now),
    decision_reason: reason,
  }
  let _ = self.audit.append(
    digest,
    audit_body(
      current.urn,
      current.base_version,
      if approve {
        Verify
      } else {
        Reject
      },
      if approve {
        Checked
      } else {
        Rejected
      },
      now,
      id,
    ),
  )
  Ok(())
}

///|
/// §8 响应：`Approved` → `Applied`；`Withdraw` 类同时把发布的描述撤回（撤回失败则不变更状态）。
/// §8 d) 要求变更成功后「对新版本提供发现服务」，所以 Modify 只有在 live 槽位已经换成
/// 新版本时才算生效；Republish 只有在原版本仍在线时才算生效。否则停在 `Approved`，
/// 由调用方先走完 submit→verify→publish→activate，再回来收尾——不接受「审核通过等于已生效」。
/// §8 apply. §8 d) requires discovery of the new version, so a `Modify` only takes effect once
/// the live slot holds a different version; otherwise it stays `Approved` and the caller must
/// run submit→verify→publish→activate first. "Approved" is not "in effect".
pub fn DescriptionPublisher::apply_change(
  self : DescriptionPublisher,
  digest : &EventDigest,
  id~ : String,
  now~ : Int64,
) -> Result[Unit, PublishRejection] {
  let idx = match find_change(self, id) {
    None => return Err(UnknownChange(id))
    Some(i) => i
  }
  let current = self.changes[idx]
  match current.state {
    Approved => ()
    _ => return Err(ChangeNotApproved(id))
  }
  match current.kind {
    Withdraw =>
      match
        self.withdraw(digest, urn=current.urn, now~, reason=current.summary) {
        Err(e) => return Err(e)
        Ok(_) => ()
      }
    Modify =>
      match self.live_map.get(current.urn) {
        Some(live) =>
          if live.version == current.base_version {
            return Err(ChangeNotEffective(id))
          }
        None => return Err(ChangeNotEffective(id))
      }
    Republish =>
      // 原版本仍在线：在线的必须正是本次重发布的 base_version。只看 live 槽位非空，
      // 会让「新版本已上线、旧版本已退位」之后的 v1 Republish 也算生效（与原文不符）。
      match self.live_map.get(current.urn) {
        Some(live) =>
          if live.version != current.base_version {
            return Err(ChangeNotEffective(id))
          }
        None => return Err(ChangeNotEffective(id))
      }
  }
  self.changes[idx] = { ..current, state: Applied, }
  let _ = self.audit.append(
    digest,
    audit_body(current.urn, current.base_version, Activate, Live, now, id),
  )
  Ok(())
}
