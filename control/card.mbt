// 控制卡（融合框架 §9.1）：把“要调什么”从口号变成可审计的十三个必填字段。
// 审计结论四档——Incomplete（结构缺失）/ HeuristicOnly（仅可启发）/ Verifiable（可验证：
// 有可检验假设但无稳定模型，只许条件性结论与实验）/ Quantitative（可建模，允许控制理论）。
// Control card (framework §9.1): turns "what to regulate" from a slogan into
// thirteen auditable fields. The audit yields exactly four verdicts:
// Incomplete / HeuristicOnly / Verifiable / Quantitative — only the last may
// claim control theory; Verifiable may only run conditional experiments.

///|
/// 控制卡缺陷（审计发现的问题；名称稳定，便于证据包与报告引用）
/// Control-card defect (stable names so evidence packs can cite them).
#derive(Eq, Debug)
pub(all) enum ControlDefect {
  /// 控制对象缺失
  NoObject
  /// 目标缺失
  NoObjective
  /// 硬不变量缺失（无“不可接受状态”）
  NoInvariant
  /// 可观察状态缺失
  NoObservable
  /// 观察量不可测（信号/单位/窗口/来源缺失）
  ObservableNotMeasurable(String)
  /// 测量与生效时延超过观察窗口（无法在该回路上闭环）
  ObservableTooSlow(String)
  /// 可调动作缺失
  NoAction
  /// 安全包络缺失或越界（比例不在 0..=1000 / 预算或权限为空）
  EnvelopeNotBounded
  /// 判停与回滚条件缺失
  NoStopCondition
  /// 人工接管缺失
  NoTakeover
  /// 所有者缺失
  NoOwner
  /// 声称定量控制却没有模型依据（把隐喻伪装成控制）
  ClaimWithoutEvidence
}

///|
pub extend ControlDefect with Eq::{equal, not_equal}

///|
pub extend ControlDefect with @moonbitlang/core/debug.Debug::{to_repr}

///|
/// 空白判定：纯空白声明等于没写，不能用来刷满控制卡
/// Blank test: whitespace-only declarations count as missing, not as control.
fn control_blank(s : String) -> Bool {
  for c in s {
    if c != ' ' && c != '\t' && c != '\n' && c != '\r' {
      return false
    }
  }
  true
}

///|
fn any_non_blank(items : Array[String]) -> Bool {
  for item in items {
    if !control_blank(item) {
      return true
    }
  }
  false
}

///|
fn any_named_action(actions : Array[ControlAction]) -> Bool {
  for action in actions {
    if !control_blank(action.name) {
      return true
    }
  }
  false
}

///|
/// 缺陷稳定名（证据包/报告引用口径）
/// Stable defect name (cited by evidence packs and reports).
pub fn ControlDefect::name(self : ControlDefect) -> String {
  match self {
    NoObject => "no-object"
    NoObjective => "no-objective"
    NoInvariant => "no-invariant"
    NoObservable => "no-observable"
    ObservableNotMeasurable(_) => "observable-not-measurable"
    ObservableTooSlow(_) => "observable-too-slow"
    NoAction => "no-action"
    EnvelopeNotBounded => "envelope-not-bounded"
    NoStopCondition => "no-stop-condition"
    NoTakeover => "no-takeover"
    NoOwner => "no-owner"
    ClaimWithoutEvidence => "claim-without-evidence"
  }
}

///|
/// 可观察状态：信号 + 单位 + 窗口 + 来源 + 时延（五要素缺一即不可测）
/// Observable state: signal + unit + window + source + latency.
#derive(Eq, Debug)
pub(all) struct Observable {
  signal : String
  unit : String
  window_seconds : Int64
  source : String
  latency_seconds : Int64
}

///|
pub extend Observable with Eq::{equal, not_equal}

///|
pub extend Observable with @moonbitlang/core/debug.Debug::{to_repr}

///|
pub fn Observable::new(
  signal : String,
  unit : String,
  window_seconds : Int64,
  source : String,
  latency_seconds~ : Int64 = 0L,
) -> Observable {
  { signal, unit, window_seconds, source, latency_seconds, }
}

///|
/// 五要素齐全（单位/窗口/来源/时延不必“精确”，但必须声明）
/// All five elements declared (precision is not required, declaration is).
pub fn Observable::measurable(self : Observable) -> Bool {
  !control_blank(self.signal) &&
  !control_blank(self.unit) &&
  !control_blank(self.source) &&
  self.window_seconds > 0L &&
  self.latency_seconds >= 0L
}

///|
/// 可调动作：名称 + 可逆性 + 是否仅人工执行
/// Control action: name + reversibility + manual-only flag.
#derive(Eq, Debug)
pub(all) struct ControlAction {
  name : String
  reversible : Bool
  manual_only : Bool
}

///|
pub extend ControlAction with Eq::{equal, not_equal}

///|
pub extend ControlAction with @moonbitlang/core/debug.Debug::{to_repr}

///|
pub fn ControlAction::new(
  name : String,
  reversible~ : Bool = true,
  manual_only~ : Bool = false,
) -> ControlAction {
  { name, reversible, manual_only, }
}

///|
/// 安全包络：最大变更比例（千分）+ 动作预算 + 执行权限
/// Safety envelope: max change ratio (per-mille) + budget + execution permission.
#derive(Eq, Debug)
pub(all) struct SafetyEnvelope {
  max_change_ratio_per_mille : Int32
  budget : String
  permission : String
}

///|
pub extend SafetyEnvelope with Eq::{equal, not_equal}

///|
pub extend SafetyEnvelope with @moonbitlang/core/debug.Debug::{to_repr}

///|
pub fn SafetyEnvelope::new(
  max_change_ratio_per_mille : Int32,
  budget : String,
  permission : String,
) -> SafetyEnvelope {
  { max_change_ratio_per_mille, budget, permission, }
}

///|
/// 包络自洽：比例在 0..=1000，预算与权限非空（否则动作可执行但不可限界）
/// Envelope self-consistency: ratio within 0..=1000 and budget/permission present.
pub fn SafetyEnvelope::bounded(self : SafetyEnvelope) -> Bool {
  self.max_change_ratio_per_mille >= 0 &&
  self.max_change_ratio_per_mille <= 1000 &&
  !control_blank(self.budget) &&
  !control_blank(self.permission)
}

///|
/// 控制卡（§9.1 十三项字段 + 可检验假设 + 定量声明）
/// Control card (the §9.1 fields plus a quantitative claim flag).
#derive(Eq, Debug)
pub(all) struct ControlCard {
  mut target : String
  objectives : Array[String]
  invariants : Array[String]
  boundaries : Array[String]
  observables : Array[Observable]
  disturbances : Array[String]
  actions : Array[ControlAction]
  mut model_basis : String
  mut hypothesis : String
  mut envelope : SafetyEnvelope
  stop_conditions : Array[String]
  failure_modes : Array[String]
  mut takeover : String
  learning : Array[String]
  mut owner : String
  mut review_due : String
  mut quantitative_claim : Bool
}

///|
pub extend ControlCard with Eq::{equal, not_equal}

///|
pub extend ControlCard with @moonbitlang/core/debug.Debug::{to_repr}

///|
/// 空卡（字段逐个填写；空对象名一开始就是缺陷，必须显式改）
/// Blank card; an empty target is already a defect and must be set explicitly.
pub fn ControlCard::new(target : String) -> ControlCard {
  {
    target,
    objectives: [],
    invariants: [],
    boundaries: [],
    observables: [],
    disturbances: [],
    actions: [],
    model_basis: "",
    hypothesis: "",
    envelope: SafetyEnvelope::new(0, "", ""),
    stop_conditions: [],
    failure_modes: [],
    takeover: "",
    learning: [],
    owner: "",
    review_due: "",
    quantitative_claim: false,
  }
}

///|
pub fn ControlCard::add_objective(self : ControlCard, v : String) -> Unit {
  self.objectives.push(v)
}

///|
pub fn ControlCard::add_invariant(self : ControlCard, v : String) -> Unit {
  self.invariants.push(v)
}

///|
pub fn ControlCard::add_boundary(self : ControlCard, v : String) -> Unit {
  self.boundaries.push(v)
}

///|
pub fn ControlCard::add_observable(self : ControlCard, v : Observable) -> Unit {
  self.observables.push(v)
}

///|
pub fn ControlCard::add_disturbance(self : ControlCard, v : String) -> Unit {
  self.disturbances.push(v)
}

///|
pub fn ControlCard::add_action(self : ControlCard, v : ControlAction) -> Unit {
  self.actions.push(v)
}

///|
pub fn ControlCard::add_stop_condition(self : ControlCard, v : String) -> Unit {
  self.stop_conditions.push(v)
}

///|
pub fn ControlCard::add_failure_mode(self : ControlCard, v : String) -> Unit {
  self.failure_modes.push(v)
}

///|
pub fn ControlCard::add_learning(self : ControlCard, v : String) -> Unit {
  self.learning.push(v)
}

///|
pub fn ControlCard::set_model_basis(self : ControlCard, v : String) -> Unit {
  self.model_basis = v
}

///|
/// 可检验假设（无稳定模型时的合法替代：灰度/AB/故障注入/影子流量可验证它）
/// Testable hypothesis: the lawful substitute when no stable model exists.
pub fn ControlCard::set_hypothesis(self : ControlCard, v : String) -> Unit {
  self.hypothesis = v
}

///|
pub fn ControlCard::set_envelope(
  self : ControlCard,
  v : SafetyEnvelope,
) -> Unit {
  self.envelope = v
}

///|
pub fn ControlCard::set_takeover(self : ControlCard, v : String) -> Unit {
  self.takeover = v
}

///|
pub fn ControlCard::set_owner(self : ControlCard, v : String) -> Unit {
  self.owner = v
}

///|
pub fn ControlCard::set_review_due(self : ControlCard, v : String) -> Unit {
  self.review_due = v
}

///|
/// 声明“本卡使用定量控制”（与 model_basis 一起接受审计）
/// Declare that this card claims quantitative control (audited against model_basis).
pub fn ControlCard::claim_quantitative(self : ControlCard) -> Unit {
  self.quantitative_claim = true
}

///|
/// 最短观察窗口对应的回路层级（无观察量时显式报错）
/// Loop tier of the shortest observation window; error when there is none.
pub fn ControlCard::loop_tier(
  self : ControlCard,
) -> ControlTier raise ControlError {
  guard self.observables.length() > 0 else {
    raise InvalidWindow("control card has no observable state")
  }
  let mut min_window = self.observables[0].window_seconds
  for o in self.observables {
    if o.window_seconds < min_window {
      min_window = o.window_seconds
    }
  }
  ControlTier::of_window_seconds(min_window)
}

///|
/// 审计结论四档（融合框架内核 §3 控制增量三分类：可建模 / 可验证 / 仅可启发）
/// Four verdicts (framework core §3: modellable / verifiable / heuristic only).
#derive(Eq, Debug)
pub(all) enum ControlVerdict {
  /// 结构缺失：先补问题的本体，谈不上控制也谈不上启发式治理
  Incomplete
  /// 可观察、可执行，但既无模型依据也无可检验假设（或时延超窗）：只能启发式治理
  HeuristicOnly
  /// 有可检验假设、无可检验模型：只允许条件性结论与实验（灰度/AB/注入/影子流量）
  Verifiable
  /// 状态/动作/包络/判停/模型依据齐全：允许用控制理论做定量决策
  Quantitative
}

///|
pub extend ControlVerdict with Eq::{equal, not_equal}

///|
pub extend ControlVerdict with @moonbitlang/core/debug.Debug::{to_repr}

///|
/// 结论稳定名（报告与证据包引用口径）
/// Stable verdict name (cited by reports and evidence packs).
pub fn ControlVerdict::as_str(self : ControlVerdict) -> String {
  match self {
    Incomplete => "incomplete"
    HeuristicOnly => "heuristic-only"
    Verifiable => "verifiable"
    Quantitative => "quantitative"
  }
}

///|
/// 审计结果：缺陷清单 + 结论（两者同源，避免“结论一套、清单另一套”）
/// Audit result: defect list plus verdict, computed from the same pass.
#derive(Eq, Debug)
pub(all) struct CardAudit {
  verdict : ControlVerdict
  defects : Array[ControlDefect]
}

///|
pub extend CardAudit with Eq::{equal, not_equal}

///|
pub extend CardAudit with @moonbitlang/core/debug.Debug::{to_repr}

///|
/// 审计：结构缺失 → Incomplete；时延超窗 → HeuristicOnly；无模型依据时按“有无可检验假设”降档
/// Audit: missing structure → Incomplete; latency beyond the window →
/// HeuristicOnly; no model basis → Verifiable if a testable hypothesis exists,
/// else HeuristicOnly (or Incomplete when quantitative control was falsely claimed).
pub fn ControlCard::audit(self : ControlCard) -> CardAudit {
  let defects : Array[ControlDefect] = []
  let target_ok = !control_blank(self.target)
  let objectives_ok = any_non_blank(self.objectives)
  let invariants_ok = any_non_blank(self.invariants)
  let actions_ok = any_named_action(self.actions)
  let stops_ok = any_non_blank(self.stop_conditions)
  let takeover_ok = !control_blank(self.takeover)
  let owner_ok = !control_blank(self.owner)
  let envelope_ok = self.envelope.bounded()
  if !target_ok {
    defects.push(NoObject)
  }
  if !objectives_ok {
    defects.push(NoObjective)
  }
  if !invariants_ok {
    defects.push(NoInvariant)
  }
  if self.observables.length() == 0 {
    defects.push(NoObservable)
  }
  let mut observable_ok = self.observables.length() > 0
  for o in self.observables {
    if !o.measurable() {
      defects.push(ObservableNotMeasurable(o.signal))
      observable_ok = false
    }
  }
  if !actions_ok {
    defects.push(NoAction)
  }
  if !envelope_ok {
    defects.push(EnvelopeNotBounded)
  }
  if !stops_ok {
    defects.push(NoStopCondition)
  }
  if !takeover_ok {
    defects.push(NoTakeover)
  }
  if !owner_ok {
    defects.push(NoOwner)
  }
  let mut too_slow = false
  for o in self.observables {
    if o.latency_seconds > o.window_seconds {
      defects.push(ObservableTooSlow(o.signal))
      too_slow = true
    }
  }
  let structural = !target_ok ||
    !objectives_ok ||
    !invariants_ok ||
    !observable_ok ||
    !actions_ok ||
    !envelope_ok ||
    !stops_ok ||
    !takeover_ok ||
    !owner_ok
  let verdict = if structural {
    Incomplete
  } else if too_slow {
    HeuristicOnly
  } else if control_blank(self.model_basis) {
    if self.quantitative_claim {
      defects.push(ClaimWithoutEvidence)
      Incomplete
    } else if !control_blank(self.hypothesis) {
      Verifiable
    } else {
      HeuristicOnly
    }
  } else {
    Quantitative
  }
  { verdict, defects, }
}

///|
/// 是否允许用定量控制（唯一合法入口：审计结论为 Quantitative）
/// Whether quantitative control may be claimed (only when the audit says so).
pub fn ControlCard::allows_quantitative_control(self : ControlCard) -> Bool {
  self.audit().verdict == Quantitative
}

///|
/// 是否允许做条件性实验（灰度/AB/故障注入/影子流量）：Verifiable 或 Quantitative
/// Whether conditional experiments are allowed (canary / A-B / injection / shadow):
/// Verifiable or Quantitative only.
pub fn ControlCard::allows_conditional_experiment(self : ControlCard) -> Bool {
  let v = self.audit().verdict
  v == Verifiable || v == Quantitative
}
