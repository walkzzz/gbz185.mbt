// GB/Z 185.4 §7 描述发布 / §8 描述变更：发布态机 + 变更流程。
//
// 0.13.9 之前这两节在 docs/standard-conformance.md 里被记为「不做（库外编排）」，
// 组委会据此认定交付范围排除了标准声明的必要行为。本文件把它们收进库内：
//   §7 a) 发布请求（submit）→ b) 身份与权限核验（verify，注入 PublisherGate）
//      → c) 描述合规检查（与 a/b 同步做）→ d) 发布回执（publish，产出 PublishReceipt）
//      → e) 上线生效（activate：到达 effective_at 才对发现可见，旧版本自动 Superseded）；
//   §8 变更：申请（request_change）→ 审核（decide_change）→ 响应（apply_change）。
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
  }
}

///|
pub impl @wire.ProtocolError for PublishRejection with fn message(self) -> String {
  self.to_string()
}

///|
pub extend PublishRejection with Show::{to_string, output}

///|
/// §7 d) 发布回执（标准里的「证书」）：把「哪个 urn 的哪个版本、以什么摘要、
/// 由谁在何时发布、何时生效、落在审计链第几位」绑成一条可转发的证据。
/// §7 d) publication receipt: binds urn, version, digest, publisher, publish/effective
/// time and the audit-chain position into one forwardable piece of evidence.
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
    audit_seq: @wire.json_int64_field(j, "auditSeq").to_int(),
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
    receipt_seq: @wire.json_int64_field(j, "receiptSeq").to_int(),
  }
}

///|
pub fn ChangeRequest::to_json(self : ChangeRequest) -> Json {
  let decided : Json = match self.decided_at {
    None => Json::null()
    Some(v) => Json::number(v.to_double())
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
  }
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
pub struct DescriptionPublisher {
  priv issuer : String
  priv entries : Map[String, Publication]
  priv live_map : Map[String, Publication]
  priv changes : Array[ChangeRequest]
  priv audit : AuditChain
  priv mut change_seq : Int32
  priv mut receipts : Int32
}

///|
pub fn DescriptionPublisher::new(
  issuer~ : String = "urn:agent:publisher",
) -> DescriptionPublisher {
  {
    issuer,
    entries: Map([]),
    live_map: Map([]),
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
  self.changes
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
  }
  self.entries[urn] = entry
  let _ = self.audit.append(
    digest,
    audit_body(urn, version, Submit, Submitted, now, publisher),
  )
  Ok(())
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
/// §7 d) issue the receipt: `Checked` → `Published`.
pub fn DescriptionPublisher::publish(
  self : DescriptionPublisher,
  digest : &EventDigest,
  urn~ : String,
  version~ : String,
  now~ : Int64,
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
) -> Result[String, PublishRejection] {
  let current = match self.entries.get(urn) {
    None => return Err(UnknownPublication(urn))
    Some(p) => p
  }
  if is_blank(summary) {
    return Err(ReasonRequired)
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
/// §8 apply: `Approved` → `Applied`; a `Withdraw` change also withdraws the publication,
/// and stays `Approved` if that withdrawal fails.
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
    Modify | Republish => ()
  }
  self.changes[idx] = { ..current, state: Applied, }
  let _ = self.audit.append(
    digest,
    audit_body(current.urn, current.base_version, Activate, Live, now, id),
  )
  Ok(())
}
