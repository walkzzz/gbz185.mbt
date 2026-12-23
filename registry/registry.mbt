// GB/Z 185.3 身份管理 ATR（Agent Token Registry）：注册/凭证/鉴权/生命周期/注销
// 生产级内存实现（sans-I/O）：凭证生命周期（有效期+续期）、容量防护、事件审计、
// 能力检索、last_seen 活跃追踪；正式 ACPs 注册服务为外部系统（互联模式经 transport-async 接入）。
// Credential verification is injected via CAIVerifier (zero mooncakes deps in the core; skills-security binds mooncred).

///|
/// 过程凭证验证结论（GB/Z 185.3 §9.2 a)1)）。
///
/// 验证通过时必须回答「这张凭证证明了谁」，而不是只回一个布尔值：
/// - `subject_urn`：凭证主体，必须与待鉴权/待签发的主体逐字相等；
/// - `issuer_urn`：凭证签发者（可空，空表示凭证未携带签发者）；
/// - `fingerprint`：凭证指纹（可空；非空时会被写入断言规范串，见 `issue_assertion`）。
///
/// Verdict of a process-credential verification: the verifier must state *whose*
/// credential it accepted (subject), who issued it, and a fingerprint of the exact
/// credential material. A bare boolean cannot be bound to an assertion.
pub(all) struct CredentialVerdict {
  priv subject_urn : String
  priv issuer_urn : String
  priv fingerprint : String
}

///|
pub fn CredentialVerdict::new(
  subject_urn~ : String,
  issuer_urn~ : String = "",
  fingerprint~ : String = "",
) -> CredentialVerdict {
  { subject_urn, issuer_urn, fingerprint, }
}

///|
pub fn CredentialVerdict::subject_urn(self : CredentialVerdict) -> String {
  self.subject_urn
}

///|
pub fn CredentialVerdict::issuer_urn(self : CredentialVerdict) -> String {
  self.issuer_urn
}

///|
pub fn CredentialVerdict::fingerprint(self : CredentialVerdict) -> String {
  self.fingerprint
}

///|
/// CAI 过程凭证校验注入点（GB/Z 185.3 鉴权 / §9.2 a)1)）。
///
/// 契约：`verify(cai_ref, subject_urn)` 只有在
/// ①`cai_ref` 是可信过程凭证、②其主体恰为 `subject_urn` 时，才返回 `Some(verdict)`；
/// 其余情况（材料不可解析、验签失败、过期、签发方不受信、主体不符）一律返回 `None`。
/// 主体比对放在校验器内，是因为「凭证 → 主体」的绑定只有校验器能判断；
/// 注册/更新/签发断言三处都只接受与本条目 URN 一致的主体，避免「任意凭证放行任意身份」。
///
/// CAI process-credential verification point. Implementations MUST check that the
/// credential attests exactly `subject_urn`; anything else is `None`.
pub(open) trait CAIVerifier {
  fn verify(Self, String, String) -> CredentialVerdict?
}

///|
pub(all) suberror RegistryError {
  UnknownAgent(String)
  AlreadyRegistered(String)
  NotActive(String)
  CredentialDenied(String)
  InvalidAic(String)
  CapacityExceeded(Int32)
  CredentialExpired(String)
}

///|
pub impl Show for RegistryError with fn output(self, logger) -> Unit {
  match self {
    UnknownAgent(urn) => logger.write_string("registry/unknown-agent: \{urn}")
    AlreadyRegistered(urn) =>
      logger.write_string("registry/already-registered: \{urn}")
    NotActive(urn) => logger.write_string("registry/not-active: \{urn}")
    CredentialDenied(urn) =>
      logger.write_string("registry/credential-denied: \{urn}")
    InvalidAic(aic) => logger.write_string("registry/invalid-aic: \{aic}")
    CapacityExceeded(n) =>
      logger.write_string("registry/capacity-exceeded: \{n}")
    CredentialExpired(urn) =>
      logger.write_string("registry/credential-expired: \{urn}")
  }
}

///|
pub impl ToJson for RegistryError with fn to_json(self) -> Json {
  match self {
    UnknownAgent(urn) =>
      { "part": "gbz185.3", "kind": "unknown-agent", "urn": urn }
    AlreadyRegistered(urn) =>
      { "part": "gbz185.3", "kind": "already-registered", "urn": urn }
    NotActive(urn) => { "part": "gbz185.3", "kind": "not-active", "urn": urn }
    CredentialDenied(urn) =>
      { "part": "gbz185.3", "kind": "credential-denied", "urn": urn }
    InvalidAic(aic) => { "part": "gbz185.3", "kind": "invalid-aic", "aic": aic }
    CapacityExceeded(n) =>
      { "part": "gbz185.3", "kind": "capacity-exceeded", "count": n }
    CredentialExpired(urn) =>
      { "part": "gbz185.3", "kind": "credential-expired", "urn": urn }
  }
}

///|
pub impl @wire.ProtocolError for RegistryError with fn part(_self) -> String {
  "gbz185.3"
}

///|
pub impl @wire.ProtocolError for RegistryError with fn code(self) -> String {
  match self {
    UnknownAgent(_) => "ATR-2001"
    AlreadyRegistered(_) => "ATR-2002"
    NotActive(_) => "ATR-2003"
    CredentialDenied(_) => "ATR-2004"
    InvalidAic(_) => "ATR-2005"
    CapacityExceeded(_) => "ATR-2006"
    CredentialExpired(_) => "ATR-2007"
  }
}

///|
pub impl @wire.ProtocolError for RegistryError with fn message(self) -> String {
  match self {
    UnknownAgent(urn) => "unknown agent \{urn}"
    AlreadyRegistered(urn) => "agent already registered \{urn}"
    NotActive(urn) => "agent not active \{urn}"
    CredentialDenied(urn) => "credential denied \{urn}"
    InvalidAic(aic) => "invalid AIC \{aic}"
    CapacityExceeded(n) => "registry capacity exceeded (\{n} entries)"
    CredentialExpired(urn) => "credential expired \{urn}"
  }
}

///|
pub extend RegistryError with Show::{to_string, output}

///|
pub extend RegistryError with @moonbitlang/core/json.ToJson::{to_json}

///|
pub extend RegistryError with @wire.ProtocolError::{part, code, message}

///|
/// ATR 审计事件（GB/Z 185.3 生命周期动作的机器可查记录）
/// Locked/Unlocked 携带原因代码（§8.4a：每次锁定/解锁应记录明确原因代码）；
/// Updated 为身份更新的日志记录（§7.2c，AIC 保持不变）。
#derive(Eq, Debug)
pub(all) enum RegistryEvent {
  Registered(String, String)
  Locked(String, String)
  Revoked(String)
  Unregistered(String)
  CredentialRenewed(String)
  AuthenticationDenied(String)
  Asserted(String, String)
  AuthorizationDenied(String)
  Unlocked(String, String)
  Updated(String)
}

///|
pub extend RegistryEvent with Eq::{equal, not_equal}

///|
pub extend RegistryEvent with @moonbitlang/core/debug.Debug::{to_repr}

///|
/// 注册表条目（内部）：节点快照 + 生命周期状态 + 凭证生命周期 + 活跃追踪
priv struct Entry {
  mut node : @discovery.AgentNode
  mut state : @identity.IdentityStatus
  mut cai_ref : String?
  mut expires_at : Int64?
  registered_at : Int64
  mut last_seen : Int64
  // §9 断言世代：状态/凭证变更即自增，旧断言随之失效
  mut auth_epoch : Int32
}

///|
/// ATR 内存注册表：urn → 条目 + 审计事件 + 容量防护（字段私有，经方法访问）
pub(all) struct TokenRegistry {
  priv entries : Map[String, Entry]
  priv events : Array[RegistryEvent]
  priv mut seq : Int32
  priv max_entries : Int32
  priv aic_serial_max : Int32
  // 标准形态 AIC 的分配段（GB/Z 185.2 §5.3-5.5）：版本恒为 "1"，服务方/请求方由接入方给定
  // （正式值来自 ACPs 注册服务，见 docs/submission-202612.md「标准身份码接入」）。
  priv aic_provider : String
  priv aic_requester : String
  priv mut assertion_seq : Int32
  // 注销后的世代墓碑：按 URN 记录上次使用过的 epoch，重新注册从墓碑 +1 起算，
  // 使上一轮注册签发的断言（旧 epoch）立即失效；逐 URN 记录，避免不同主体互相牵连。
  priv epoch_tombstones : Map[String, Int32]
  priv used_nonces : Map[String, Int64]
}

///|
/// 构造：max_entries 容量防护（默认 1024，防资源耗尽）；
/// aic_serial_max 为本段 AIC 序号上限（默认 999999：1 起点 35 进制写作 6 位段，仍在 §5.6 的 9 位上限内）
pub fn TokenRegistry::new(
  max_entries~ : Int32 = 1024,
  aic_serial_max~ : Int32 = 999999,
  aic_provider~ : String = "1",
  aic_requester~ : String = "1",
) -> TokenRegistry {
  {
    entries: Map([]),
    events: [],
    seq: 0,
    max_entries,
    aic_serial_max,
    aic_provider,
    aic_requester,
    assertion_seq: 0,
    epoch_tombstones: Map([]),
    used_nonces: Map([]),
  }
}

///|
pub fn TokenRegistry::count(self : TokenRegistry) -> Int32 {
  self.entries.length()
}

///|
pub fn TokenRegistry::capacity(self : TokenRegistry) -> Int32 {
  self.max_entries
}

///|
pub fn TokenRegistry::lookup(
  self : TokenRegistry,
  urn : String,
) -> @discovery.AgentNode? {
  match self.entries.get(urn) {
    Some(e) => Some(clone_node(e.node))
    None => None
  }
}

///|
pub fn TokenRegistry::state(
  self : TokenRegistry,
  urn : String,
) -> @identity.IdentityStatus? {
  match self.entries.get(urn) {
    Some(e) => Some(e.state)
    None => None
  }
}

///|
/// 运维观测：注册时间查询（GB/Z 185.3 生命周期；OMD 巡检用）
pub fn TokenRegistry::registered_at_of(
  self : TokenRegistry,
  urn : String,
) -> Int64? {
  match self.entries.get(urn) {
    Some(e) => Some(e.registered_at)
    None => None
  }
}

///|
/// 运维观测：最后活跃时间查询（authenticate/renew 成功时更新）
pub fn TokenRegistry::last_seen_of(
  self : TokenRegistry,
  urn : String,
) -> Int64? {
  match self.entries.get(urn) {
    Some(e) => Some(e.last_seen)
    None => None
  }
}

///|
pub fn TokenRegistry::aic_of(self : TokenRegistry, urn : String) -> String? {
  match self.entries.get(urn) {
    Some(e) => Some(e.node.identity.aic)
    None => None
  }
}

///|
/// 审计事件快照（GB/Z 185.3 生命周期动作记录；clear_events 后重置）
pub fn TokenRegistry::events(self : TokenRegistry) -> Array[RegistryEvent] {
  let out : Array[RegistryEvent] = []
  for e in self.events {
    out.push(e)
  }
  out
}

///|
pub fn TokenRegistry::clear_events(self : TokenRegistry) -> Unit {
  self.events.clear()
}

///|
/// 活跃智能体目录（仅 state == Active 的节点快照；URN shortlex 确定性顺序）
pub fn TokenRegistry::list_active(
  self : TokenRegistry,
) -> Array[@discovery.AgentNode] {
  let urns : Array[String] = []
  for urn, e in self.entries {
    if e.state is Active {
      urns.push(urn)
    }
  }
  urns.sort()
  let out : Array[@discovery.AgentNode] = []
  for urn in urns {
    match self.entries.get(urn) {
      Some(e) => out.push(clone_node(e.node))
      // 防御臂（GAP-43）：同 list_active——键在收集与读取之间不会消失，None 不可达但保留。
      None => ()
    }
  }
  out
}

///|
/// 是否已注册（生命周期查询不改变状态）
pub fn TokenRegistry::is_registered(self : TokenRegistry, urn : String) -> Bool {
  self.entries.get(urn) is Some(_)
}

///|
/// 已注册 URN 清单（shortlex 确定性顺序——MoonBit String Compare 先长度后逐字符；
/// 本栈 URN 等长时即为字典序，便于诊断/展示）
/// Registered URN list (shortlex deterministic order; equal-length stack URNs are lexicographic).
pub fn TokenRegistry::urn_list(self : TokenRegistry) -> Array[String] {
  let out : Array[String] = []
  for urn, _e in self.entries {
    out.push(urn)
  }
  out.sort()
  out
}

///|
/// 能力需求去重（保持首次出现顺序）：长度剪枝的前提
fn dedup_caps(caps : ArrayView[String]) -> Array[String] {
  let out : Array[String] = []
  for cap in caps {
    if !out.contains(cap) {
      out.push(cap)
    }
  }
  out
}

///|
/// 按能力检索（GB/Z 185.4 ACS 匹配联动；仅 Active 智能体）。
/// 先去重需求（重复项不改变覆盖语义），再用「能力条目数 < 需求数」剪枝——
/// 覆盖 k 个互异需求至少需要 k 个能力条目，剪枝严格等价于原线性扫描。
/// Capability search (GB/Z 185.4 ACS matching; Active agents only). Requires are deduplicated
/// (duplicates never change coverage semantics), then entries are pruned when their capability
/// count is below the requirement count — covering k distinct requirements needs at least k entries.
pub fn TokenRegistry::find_by_capability(
  self : TokenRegistry,
  caps : ArrayView[String],
) -> Array[@discovery.AgentNode] {
  let required = dedup_caps(caps)
  let need = required.length()
  let urns : Array[String] = []
  for urn, e in self.entries {
    if e.state is Active &&
      e.node.acs.capabilities.length() >= need &&
      e.node.acs.covers(required[:]) {
      urns.push(urn)
    }
  }
  urns.sort()
  let out : Array[@discovery.AgentNode] = []
  for urn in urns {
    match self.entries.get(urn) {
      Some(e) => out.push(clone_node(e.node))
      // 防御臂（GAP-43）：urns 取自本表的键，遍历期间不修改表，因此 None 不可达；
      // 保留是为了「键消失即跳过」而不是 panic——已核实不可达，未做删除。
      None => ()
    }
  }
  out
}

///|
/// 凭证结论必须回答「这张凭证证明了谁」：主体不符或验不出结论一律否决。
/// 校验器实现宽松（例如恒返回 `Some`）时，注册表的四个入口仍不会被绕过。
fn verified_subject(
  verifier : &CAIVerifier,
  cai_ref : String,
  urn : String,
) -> Bool {
  match verifier.verify(cai_ref, urn) {
    Some(v) => v.subject_urn() == urn
    None => false
  }
}

///|
/// 凭证有效期判定：缺时钟（now <= 0）不得等价于「永不过期」；到期边界按 now > exp。
/// Expiry check: a missing clock (now <= 0) must not equal "never expires".
fn expiry_clock_rejected(now : Int64, expires_at : Int64) -> Bool {
  now <= 0L || now > expires_at
}

///|
/// 该 URN 重新注册时应使用的世代：墓碑（上次注销时的 epoch）+ 1，饱和于 Int32 上限。
/// 逐 URN 记录，因此注销别的 URN 不会改变本 URN 的世代。
fn TokenRegistry::epoch_after_unregister(
  self : TokenRegistry,
  urn : String,
) -> Int32 {
  match self.epoch_tombstones.get(urn) {
    Some(last) => if last == 2147483647 { 2147483647 } else { last + 1 }
    None => 0
  }
}

///|
/// 节点快照隔离：AgentNode 的 ACS 数组是可变引用；注册表内部保存与对外返回都做
/// 数组拷贝，避免调用方在注册/更新后改写能力集而绕过审计与世代推进。
/// Snapshot isolation: clone the mutable ACS arrays on store and on read so callers
/// cannot mutate a registered agent's capabilities without an audited update.
fn clone_node(node : @discovery.AgentNode) -> @discovery.AgentNode {
  {
    ..node,
    acs: {
      capabilities: node.acs.capabilities[:].to_owned(),
      default_input_types: node.acs.default_input_types[:].to_owned(),
      default_output_types: node.acs.default_output_types[:].to_owned(),
      constraints: node.acs.constraints[:].to_owned(),
    },
  }
}

///|
/// 序号 → AIC 段的位数（GB/Z 185.2 §5.3-5.6「1~Z」共 35 个可用字符：1-9 与 A-Z，不含 0）。
///
/// 这是把「分配序号」写成标准形态的关键一步：十进制序号到 10 就含 '0'，而 '0' 不在段的
/// 合法字符集里，直接照搬只能落进示意段——0.15.0 及以前正是这样（生成的码连本栈的
/// `aic_parse` 都不接受）。改用 1 起点的 35 进制后，第 10 个序号写作 "A"，第 35 个写作 "Z"，
/// 第 36 个写作 "11"。
fn aic_serial_arc(seq : Int32) -> String {
  // 逐字面量列 35 个单字符串：避免依赖 Char 的插值/转换 API，生成值可直接断言
  let digits : Array[String] = [
    "1", "2", "3", "4", "5", "6", "7", "8", "9", "A", "B", "C", "D", "E", "F", "G",
    "H", "I", "J", "K", "L", "M", "N", "O", "P", "Q", "R", "S", "T", "U", "V", "W",
    "X", "Y", "Z",
  ]
  if seq <= 0 {
    return ""
  }
  let parts : Array[String] = []
  let mut n = seq
  while n > 0 {
    parts.push(digits[(n - 1) % 35])
    n = (n - 1) / 35
  }
  let mut out = ""
  for i = parts.length() - 1; i >= 0; i = i - 1 {
    out = out + parts[i]
  }
  out
}

///|
/// 生成标准形态 AIC：`1.2.156.3088.`（§5.2 固定）+ 版本 `1` + 服务方 + 请求方 + 本体序列号。
/// Generate an AIC in standard form (GB/Z 185.2 §5.2-5.6) for the next allocation serial.
fn TokenRegistry::mint_aic(self : TokenRegistry, serial : Int32) -> String {
  "1.2.156.3088.1.\{self.aic_provider}.\{self.aic_requester}.\{aic_serial_arc(serial)}"
}

///|
/// 注册收口：URN 唯一 → 容量 → AIC 唯一 → 凭证主体 → 写入条目与审计事件。
/// 自动分配与外部正式码共用这一段，避免两条入口在「先验凭证还是先占号」上分叉。
fn TokenRegistry::admit(
  self : TokenRegistry,
  node : @discovery.AgentNode,
  aic : String,
  verifier : &CAIVerifier,
  now : Int64,
  validity : Int64,
  require_credential : Bool,
) -> Unit raise RegistryError {
  if self.entries.get(node.urn) is Some(_) {
    raise AlreadyRegistered(node.urn)
  }
  if self.entries.length() >= self.max_entries {
    raise CapacityExceeded(self.entries.length())
  }
  // 185.2 §5：AIC 是唯一标识——同一个码不得绑到第二个 URN。外部码由别的系统分配，
  // 重复提交是真实可能（同一份正式码发给两个主体），不拦就等于让断言里的「谁」失效。
  for urn, entry in self.entries {
    if entry.node.identity.aic == aic {
      raise InvalidAic("AIC already bound to \{urn}: \{aic}")
    }
  }
  match node.identity.cai_ref {
    Some(cai) =>
      if !verified_subject(verifier, cai, node.urn) {
        raise CredentialDenied(node.urn)
      }
    None => if require_credential { raise CredentialDenied(node.urn) }
  }
  let expires = if validity > 0L { Some(now + validity) } else { None }
  let registered_node = {
    ..node,
    identity: {
      ..node.identity,
      aic,
      identity_status: Active,
      registered_at: Some(now),
    },
  }
  self.entries[node.urn] = {
    node: clone_node(registered_node),
    state: Active,
    cai_ref: node.identity.cai_ref,
    expires_at: expires,
    registered_at: now,
    last_seen: now,
    auth_epoch: self.epoch_after_unregister(node.urn),
  }
  self.events.push(Registered(node.urn, aic))
}

///|
/// 以外部正式 AIC 注册（GB/Z 185.2 §5）：码由 ACPs 注册服务分配，本栈只做形态校验与绑定。
/// 与 `register` 的差别是「不分配」——不消耗本段序号，也不改写调用方给出的码；因此接入方
/// 可以完全跳过本栈的分配逻辑，把正式码原样带进来。
/// Register a node under an externally issued standard-form AIC (no local allocation).
pub fn TokenRegistry::register_with_aic(
  self : TokenRegistry,
  node : @discovery.AgentNode,
  verifier : &CAIVerifier,
  aic~ : String,
  now~ : Int64 = 0L,
  validity~ : Int64 = 0L,
  require_credential~ : Bool = false,
) -> Unit raise RegistryError {
  match @identity.aic_parse(aic) {
    Some(_) => ()
    None => raise InvalidAic(aic)
  }
  self.admit(node, aic, verifier, now, validity, require_credential)
}

///|
/// 注册（GB/Z 185.3）：分配 AIC（clamp 序号防护，verify 包已证明）→ 状态 Active。
/// node.identity.cai_ref 存在时先过 CAIVerifier，且凭证主体必须为该 URN；
/// `require_credential=true` 时「未携带凭证」直接拒绝（把无凭证注册关掉）。
pub fn TokenRegistry::register(
  self : TokenRegistry,
  node : @discovery.AgentNode,
  verifier : &CAIVerifier,
  require_credential~ : Bool = false,
) -> String raise RegistryError {
  self.register_with_validity(
    node,
    verifier,
    now=0L,
    validity=0L,
    require_credential~,
  )
}

///|
/// 带有效期注册：expires_at = now + validity（validity <= 0 表示永不过期）
pub fn TokenRegistry::register_with_validity(
  self : TokenRegistry,
  node : @discovery.AgentNode,
  verifier : &CAIVerifier,
  now~ : Int64 = 0L,
  validity~ : Int64 = 0L,
  require_credential~ : Bool = false,
) -> String raise RegistryError {
  if self.entries.get(node.urn) is Some(_) {
    raise AlreadyRegistered(node.urn)
  }
  if self.entries.length() >= self.max_entries {
    raise CapacityExceeded(self.entries.length())
  }
  match node.identity.cai_ref {
    Some(cai) =>
      if !verified_subject(verifier, cai, node.urn) {
        raise CredentialDenied(node.urn)
      }
    None => if require_credential { raise CredentialDenied(node.urn) }
  }
  // AIC 序号空间 [1, aic_serial_max]：先判耗尽再取号；任何失败都退回序号，
  // 不能因为重复注册/凭证拒绝/容量拒绝而白耗序号（否则恶意重复请求可耗尽分配段）。
  if self.seq >= self.aic_serial_max {
    raise InvalidAic("AIC serial space exhausted (max \{self.aic_serial_max})")
  }
  self.seq += 1
  let guarded = @verify.clamp_i64(
    self.seq.to_int64(),
    1L,
    self.aic_serial_max.to_int64(),
  )
  let aic = self.mint_aic(guarded.to_int())
  // 生成码必须能被本栈的标准形态解析器接受（GB/Z 185.2 §5）：接入方给的服务方/请求方段
  // 若含 '.' 或 '0' 等非法字符，这里失败关闭并退回刚取的序号——不把「本栈自己解析不了的
  // 标识」写进注册表（0.15.0 及以前生成的示意段就是这个毛病，见 GAP-48）。
  // 该臂在默认段下不可达、在自定义段下可达，因此不是纯防御臂。
  match @identity.aic_parse(aic) {
    Some(_) => ()
    None => {
      self.seq -= 1
      raise InvalidAic(aic)
    }
  }
  errdefer {
    self.seq = self.seq - 1
  }
  self.admit(node, aic, verifier, now, validity, require_credential)
  aic
}

///|
/// 锁定（GB/Z 185.3 §7.3）：Active → Locked；记录原因代码（§8.4a 应记录，缺省 "unspecified"）
pub fn TokenRegistry::lock(
  self : TokenRegistry,
  urn : String,
  reason~ : String = "unspecified",
) -> Unit raise RegistryError {
  match self.entries.get(urn) {
    Some(e) =>
      if e.state is Active {
        e.state = Locked
        e.bump_epoch()
        self.events.push(Locked(urn, reason))
      } else {
        raise NotActive(urn)
      }
    None => raise UnknownAgent(urn)
  }
}

///|
/// 解锁（GB/Z 185.3 §7.1b/§7.3）：Locked → Active；记录原因代码（§8.4a）
pub fn TokenRegistry::unlock(
  self : TokenRegistry,
  urn : String,
  reason~ : String = "unspecified",
) -> Unit raise RegistryError {
  match self.entries.get(urn) {
    Some(e) =>
      if e.state is Locked {
        e.state = Active
        e.bump_epoch()
        self.events.push(Unlocked(urn, reason))
      } else {
        raise NotActive(urn)
      }
    None => raise UnknownAgent(urn)
  }
}

///|
/// 身份更新（GB/Z 185.3 §7.2）：更新节点快照，AIC 保持不变（§7.2b）；
/// 新节点携带 CAI 时先过 CAIVerifier（§7.2c 授权认证），并生成 Updated 日志记录。
/// 仅 Active 条目可更新（§7.3a：锁定期间拒绝与该账户相关的更新请求）。
pub fn TokenRegistry::update(
  self : TokenRegistry,
  urn : String,
  node : @discovery.AgentNode,
  verifier : &CAIVerifier,
) -> Unit raise RegistryError {
  match self.entries.get(urn) {
    Some(e) =>
      if e.state is Active {
        // 凭证绑定不可经更新「擦除」：已有绑定而新节点未携带凭证时拒绝。
        // 否则「带证注册 → 剥证更新 → 免证续期/鉴权」可直接绕过 CAIVerifier。
        if e.cai_ref is Some(_) && node.identity.cai_ref is None {
          self.events.push(AuthenticationDenied(urn))
          raise CredentialDenied(urn)
        }
        match node.identity.cai_ref {
          Some(cai) =>
            if !verified_subject(verifier, cai, urn) {
              raise CredentialDenied(urn)
            }
          None => ()
        }
        let aic = e.node.identity.aic
        e.node = clone_node({
          ..node,
          urn,
          identity: {
            ..node.identity,
            aic,
            identity_status: Active,
            registered_at: Some(e.registered_at),
          },
        })
        e.cai_ref = node.identity.cai_ref
        e.bump_epoch()
        self.events.push(Updated(urn))
      } else {
        raise NotActive(urn)
      }
    None => raise UnknownAgent(urn)
  }
}

///|
pub fn TokenRegistry::revoke(
  self : TokenRegistry,
  urn : String,
) -> Unit raise RegistryError {
  match self.entries.get(urn) {
    Some(e) => {
      e.state = Revoked
      e.bump_epoch()
      self.events.push(Revoked(urn))
    }
    None => raise UnknownAgent(urn)
  }
}

///|
pub fn TokenRegistry::unregister(
  self : TokenRegistry,
  urn : String,
) -> Unit raise RegistryError {
  let last_epoch = match self.entries.get(urn) {
    Some(e) => e.auth_epoch
    None => raise UnknownAgent(urn)
  }
  // 记录墓碑：同一 URN 重新注册时从 last_epoch + 1 起算，上一轮签发的断言因此失效。
  // 只写本 URN 的墓碑，不抬高其他主体的世代。
  self.epoch_tombstones[urn] = last_epoch
  let _ = self.entries.remove(urn)
  self.events.push(Unregistered(urn))
}

///|
/// 凭证续期（GB/Z 185.3 生命周期）：expires_at = now + validity（须 Active 且凭证未过期）
pub fn TokenRegistry::renew(
  self : TokenRegistry,
  urn : String,
  verifier : &CAIVerifier,
  now~ : Int64 = 0L,
  validity~ : Int64 = 90L * 24L * 3600L,
) -> Int64 raise RegistryError {
  match self.entries.get(urn) {
    Some(e) =>
      if e.state is Active {
        match e.cai_ref {
          Some(cai) =>
            if !verified_subject(verifier, cai, urn) {
              self.events.push(AuthenticationDenied(urn))
              raise CredentialDenied(urn)
            }
          None => ()
        }
        match e.expires_at {
          Some(exp) =>
            if expiry_clock_rejected(now, exp) {
              self.events.push(AuthenticationDenied(urn))
              raise CredentialExpired(urn)
            }
          None => ()
        }
        let new_exp = now + validity
        e.expires_at = Some(new_exp)
        e.last_seen = now
        e.bump_epoch()
        self.events.push(CredentialRenewed(urn))
        new_exp
      } else {
        raise NotActive(urn)
      }
    None => raise UnknownAgent(urn)
  }
}

///|
/// 鉴权（GB/Z 185.3）：agent 须 Active、凭证未过期（now 参数 sans-I/O 注入）、CAI 校验通过；
/// 成功时更新 last_seen。denied 记入审计事件。
pub fn TokenRegistry::authenticate(
  self : TokenRegistry,
  urn : String,
  cai_ref : String,
  verifier : &CAIVerifier,
  now~ : Int64 = 0L,
) -> Bool raise RegistryError {
  match self.entries.get(urn) {
    Some(e) =>
      if e.state is Active {
        match e.expires_at {
          Some(exp) =>
            if expiry_clock_rejected(now, exp) {
              self.events.push(AuthenticationDenied(urn))
              return false
            }
          None => ()
        }
        let verdict = verified_subject(verifier, cai_ref, urn)
        if verdict {
          e.last_seen = now
        } else {
          self.events.push(AuthenticationDenied(urn))
        }
        verdict
      } else {
        raise NotActive(urn)
      }
    None => raise UnknownAgent(urn)
  }
}

///|
/// 世代推进（fail-closed）：达到 Int32 上限后饱和，不再回绕。
/// 饱和之后 `check_assertion` 一律按 `StaleEpoch` 拒绝（见 `epoch_exhausted`），
/// 避免"计数器回绕导致旧断言重新有效"这一类静默失效。
fn Entry::bump_epoch(self : Entry) -> Unit {
  if self.auth_epoch < 2147483647 {
    self.auth_epoch += 1
  }
}

///|
/// 断言世代是否已饱和（饱和后 fail-closed：任何断言都不再被接受）
pub fn TokenRegistry::epoch_exhausted(
  self : TokenRegistry,
  urn : String,
) -> Bool {
  match self.entries.get(urn) {
    Some(e) => e.auth_epoch == 2147483647
    None => false
  }
}
