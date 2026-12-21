// GB/Z 185.2 身份管理：AIC（Agent Identity Code）编码结构/唯一标识/CAI 凭证/identity_status
// GB/Z 185.2 Identity management: AIC (Agent Identity Code) encoding structure, unique id, CAI credential, identity_status

///|
#derive(Eq, Debug)
pub(all) enum IdentityStatus {
  NoIdentity
  Active
  Locked
  Revoked
}

///|
pub fn IdentityStatus::to_wire(self : IdentityStatus) -> String {
  match self {
    NoIdentity => "none"
    Active => "active"
    Locked => "locked"
    Revoked => "revoked"
  }
}

///|
pub fn IdentityStatus::from_wire(s : String) -> IdentityStatus? {
  match s {
    "none" => Some(NoIdentity)
    "active" => Some(Active)
    "locked" => Some(Locked)
    "revoked" => Some(Revoked)
    _ => None
  }
}

///|
/// 身份状态是否可用（仅 Active 允许交互；其余状态一律拒绝）
/// Whether the identity is usable (only Active allows interaction).
pub fn IdentityStatus::is_active(self : IdentityStatus) -> Bool {
  self is Active
}

///|
#derive(Eq, Debug)
pub(all) struct AgentIdentity {
  aic : String
  identity_status : IdentityStatus
  cai_ref : String?
  registered_at : Int64?
}

///|
/// AIC 身份码编码结构校验（GB/Z 185.2 §5.1）：点分字段，每位标识符为 0~9 或 A~Z（字母大小写不区分）、
/// ≥2 段、每段非空、中间不留空格。逐字符状态机实现（不依赖 split 边界行为；语义对应 verify 包可证明形式）。
/// AIC structural validation (GB/Z 185.2 §5.1): dot-separated arcs of 0~9 or A~Z (case-insensitive), >= 2 arcs, each non-empty; char-by-char state machine mirroring the provable form in the verify package.
pub fn aic_validate(oid : String) -> Bool {
  let mut segments = 1
  let mut in_seg = false
  for c in oid {
    if c == '.' {
      if !in_seg {
        return false
      }
      segments += 1
      in_seg = false
    } else if (c >= '0' && c <= '9') ||
      (c >= 'a' && c <= 'z') ||
      (c >= 'A' && c <= 'Z') {
      in_seg = true
    } else {
      return false
    }
  }
  in_seg && segments >= 2
}

///|
/// AIC 历史示意段前缀（`1.2.156.185.2.`）：0.15.1 起注册不再生成该段，正式分配由 ACPs
/// 注册服务给出标准形态码（`1.2.156.3088.*`，见 `aic_parse`）。保留本函数只为识别外部/
/// 历史夹具里的示意码，不应在新代码里用于分配判定。
/// Legacy illustrative AIC segment (`1.2.156.185.2.`); registration no longer mints it.
pub fn aic_has_stack_prefix(oid : String) -> Bool {
  oid.has_prefix("1.2.156.185.2.")
}

///|
/// AIC 标准形态组件（GB/Z 185.2 §5.1-5.6）：版本 / 注册服务方 / 注册请求方 /
/// 本体序列号 / 实例序列号。前缀 `1.2.156.3088.`（§5.2 固定）之后 8 段 = 仅本体序列号，
/// 9 段 = 含实例序列号（"0" 为注册对象是本体本身的特定标识，§5.6c）。
/// AIC standard-form components (GB/Z 185.2 §5.1-5.6): version / service provider /
/// registration requester / ontology serial / instance serial. After the fixed prefix
/// `1.2.156.3088.` (per §5.2): 8 arcs = ontology serial only; 9 arcs = with instance
/// serial ("0" marks the agent ontology itself, per §5.6c).
#derive(Eq, Debug)
pub(all) struct AicComponents {
  version : String
  service_provider : String
  registration_requester : String
  ontology_serial : String
  instance_serial : String?
}

///|
fn is_1z(c : Char) -> Bool {
  (c >= '1' && c <= '9') || (c >= 'a' && c <= 'z') || (c >= 'A' && c <= 'Z')
}

///|
/// 1~Z 段校验：字符集 + 长度上限（§5.3-5.6 各段标识范围）
fn arc_1z(s : String, max_len : Int32) -> Bool {
  if s.length() > max_len {
    return false
  }
  for c in s {
    if !is_1z(c) {
      return false
    }
  }
  true
}

///|
/// AIC 标准形态解析（GB/Z 185.2 §5）：前缀 `1.2.156.3088.`（§5.2 固定）+
/// 版本（1~Z，1 位）+ 注册服务方（1~ZZZZZZ）+ 注册请求方（1~ZZZZZZ）+
/// 本体序列号（1~ZZZZZZZZZ）+（可选）实例序列号（1~ZZZZZZZZZ 或特定字符 "0"，§5.6c）。
/// 附录 C 官方示例：`1.2.156.3088.1.1.34C2.478BDF.3GF546`。
/// 0.15.1 起 `TokenRegistry::register` 生成的码即本形态；`register_with_aic` 原样接入外部正式码，
/// 两条入口都以本解析为守卫（历史示意段只作为不可受理的旧夹具保留在拒绝用例里）。
/// Parse an AIC in standard form (GB/Z 185.2 §5).
pub fn aic_parse(oid : String) -> AicComponents? {
  let prefix = "1.2.156.3088."
  if !oid.has_prefix(prefix) {
    return None
  }
  // 前缀之后的段：显式拒绝尾点，再 split + 显式空段拒绝（首/连续 '.' 产生空段）。
  // 尾点单独判是因为 split 对尾部空段的处理依实现而定：不判定就不能保证「不得以 '.' 结尾」。
  let rest = oid[prefix.length():]
  if rest.has_suffix(".") {
    return None
  }
  let segs : Array[String] = []
  for part in rest.split(".") {
    segs.push(part.to_owned())
  }
  for s in segs {
    if s == "" {
      return None
    }
  }
  if segs.length() != 4 && segs.length() != 5 {
    return None
  }
  let version = segs[0]
  let service_provider = segs[1]
  let registration_requester = segs[2]
  let ontology_serial = segs[3]
  let instance_serial : String? = if segs.length() == 5 {
    Some(segs[4])
  } else {
    None
  }
  // 段非空性由上方分段逻辑保证；"0" 为实例序列号的特定字符（§5.6c），不占 1~Z 标识空间
  let instance_ok = match instance_serial {
    Some(s) => s == "0" || arc_1z(s, 9)
    None => true
  }
  if version.length() != 1 ||
    !arc_1z(version, 1) ||
    !arc_1z(service_provider, 6) ||
    !arc_1z(registration_requester, 6) ||
    !arc_1z(ontology_serial, 9) ||
    !instance_ok {
    return None
  }
  Some({
    version,
    service_provider,
    registration_requester,
    ontology_serial,
    instance_serial,
  })
}

///|
pub extend AicComponents with Eq::{equal, not_equal}

///|
pub extend AicComponents with @moonbitlang/core/debug.Debug::{to_repr}

///|
/// 身份是否可用于交互（状态投影；仅 Active 为真）
/// Whether the identity can be used for interaction (status projection; true only for Active).
pub fn AgentIdentity::is_active(self : AgentIdentity) -> Bool {
  self.identity_status.is_active()
}

///|
pub fn AgentIdentity::to_json(self : AgentIdentity) -> Json {
  let cai_ref_json = match self.cai_ref {
    Some(c) => Json::string(c)
    None => Json::null()
  }
  let registered_at_json = match self.registered_at {
    Some(t) => Json::number(t.to_double())
    None => Json::null()
  }
  {
    "aic": Json(self.aic),
    "identity_status": Json(self.identity_status.to_wire()),
    "cai_ref": cai_ref_json,
    "registered_at": registered_at_json,
  }
}

///|
pub fn AgentIdentity::from_json(
  j : Json,
) -> AgentIdentity raise @wire.JsonWireError {
  let aic = @wire.json_string_field(j, "aic")
  let status_wire = @wire.json_string_field(j, "identity_status")
  guard IdentityStatus::from_wire(status_wire) is Some(status) else {
    raise BadValue("identity_status", status_wire)
  }
  let cai_ref = @wire.json_optional_string(j, "cai_ref")
  let registered_at = @wire.json_optional_int64(j, "registered_at")
  { aic, identity_status: status, cai_ref, registered_at, }
}

///|
pub extend IdentityStatus with Eq::{equal, not_equal}

///|
pub extend IdentityStatus with @moonbitlang/core/debug.Debug::{to_repr}

///|
pub extend AgentIdentity with Eq::{equal, not_equal}

///|
pub extend AgentIdentity with @moonbitlang/core/debug.Debug::{to_repr}
