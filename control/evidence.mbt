// 最小证据包（融合框架 §9.4）：高风险决策留下可查找、可关联、可审计的一组事实。
// 证据包不是厚文档，而是“谁在什么假设下、凭什么证据、接受多少残余风险、何时复审”。
// Minimum evidence pack (§9.4): a high-risk decision leaves a findable, linkable,
// auditable set of facts — not a thick document, but who accepted which residual
// risk, on which evidence and assumptions, with a review date.

///|
/// 证据包（11 个必填位；缺项按固定顺序报告，便于报告与看板对齐）
/// Evidence pack with 11 required slots; missing slots are reported in a fixed order.
#derive(Eq, Debug)
pub(all) struct EvidencePack {
  mut decision : String
  alternatives : Array[String]
  stakeholders : Array[String]
  assumptions : Array[String]
  mut baseline : String
  changes : Array[String]
  tests : Array[String]
  release_evidence : Array[String]
  mut residual_risk : String
  mut acceptor : String
  mut review_due : String
}

///|
pub extend EvidencePack with Eq::{equal, not_equal}

///|
pub extend EvidencePack with @moonbitlang/core/debug.Debug::{to_repr}

///|
/// 以“决策问题”开包；其余字段逐个补齐
/// Open a pack with the decision question; fill the remaining slots explicitly.
pub fn EvidencePack::new(decision : String) -> EvidencePack {
  {
    decision,
    alternatives: [],
    stakeholders: [],
    assumptions: [],
    baseline: "",
    changes: [],
    tests: [],
    release_evidence: [],
    residual_risk: "",
    acceptor: "",
    review_due: "",
  }
}

///|
pub fn EvidencePack::add_alternative(self : EvidencePack, v : String) -> Unit {
  self.alternatives.push(v)
}

///|
pub fn EvidencePack::add_stakeholder(self : EvidencePack, v : String) -> Unit {
  self.stakeholders.push(v)
}

///|
pub fn EvidencePack::add_assumption(self : EvidencePack, v : String) -> Unit {
  self.assumptions.push(v)
}

///|
pub fn EvidencePack::add_change(self : EvidencePack, v : String) -> Unit {
  self.changes.push(v)
}

///|
pub fn EvidencePack::add_test(self : EvidencePack, v : String) -> Unit {
  self.tests.push(v)
}

///|
pub fn EvidencePack::add_release_evidence(
  self : EvidencePack,
  v : String,
) -> Unit {
  self.release_evidence.push(v)
}

///|
pub fn EvidencePack::set_baseline(self : EvidencePack, v : String) -> Unit {
  self.baseline = v
}

///|
pub fn EvidencePack::set_residual_risk(self : EvidencePack, v : String) -> Unit {
  self.residual_risk = v
}

///|
pub fn EvidencePack::set_acceptor(self : EvidencePack, v : String) -> Unit {
  self.acceptor = v
}

///|
pub fn EvidencePack::set_review_due(self : EvidencePack, v : String) -> Unit {
  self.review_due = v
}

///|
/// 必需位总数（缺项比例的分母；改字段必须同步本常量）
/// Number of required slots (denominator for completeness).
pub const EVIDENCE_SLOTS : Int32 = 11

///|
/// 缺失位清单（固定顺序；替代方案要求 ≥2，含“保持现状/不建设”）
/// Missing slots in fixed order; alternatives require at least two real options
/// including "do nothing / keep the status quo".
pub fn EvidencePack::missing(self : EvidencePack) -> Array[String] {
  let out : Array[String] = []
  if self.decision == "" {
    out.push("decision")
  }
  if self.alternatives.length() < 2 {
    out.push("alternatives")
  }
  if self.stakeholders.length() == 0 {
    out.push("stakeholders")
  }
  if self.assumptions.length() == 0 {
    out.push("assumptions")
  }
  if self.baseline == "" {
    out.push("baseline")
  }
  if self.changes.length() == 0 {
    out.push("changes")
  }
  if self.tests.length() == 0 {
    out.push("tests")
  }
  if self.release_evidence.length() == 0 {
    out.push("release-evidence")
  }
  if self.residual_risk == "" {
    out.push("residual-risk")
  }
  if self.acceptor == "" {
    out.push("acceptor")
  }
  if self.review_due == "" {
    out.push("review-due")
  }
  out
}

///|
/// 证据包是否完整（缺一项即不完整——不完整不得作为放行依据）
/// Whether the pack is complete; an incomplete pack may not justify a release.
pub fn EvidencePack::is_complete(self : EvidencePack) -> Bool {
  self.missing().length() == 0
}

///|
/// 完整度（千分）：可观察信号，但不得替代 `is_complete` 的放行判定
/// Completeness in per-mille: an observable signal, never a release gate.
pub fn EvidencePack::complete_per_mille(self : EvidencePack) -> Int32 {
  (EVIDENCE_SLOTS - self.missing().length()) * 1000 / EVIDENCE_SLOTS
}

///|
/// 残余风险是否已被有权者接受（两项同时非空）
/// Whether the residual risk has an accepting authority (both slots present).
pub fn EvidencePack::residual_risk_accepted(self : EvidencePack) -> Bool {
  self.residual_risk != "" && self.acceptor != ""
}
