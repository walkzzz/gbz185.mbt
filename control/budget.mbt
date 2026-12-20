// SLO 与错误预算（融合框架 §4.6）：把“可靠性”从形容词变成“窗口内可消耗的坏时间”，
// 并让预算余额驱动预定义动作——预算充足按节奏交付，快速燃烧冻结高风险变更，
// 连续超支升级到慢回路（重估 SLO / 架构投资）。SLO 是产品—工程决策协议，不是自然定律。
// SLO and error budget (§4.6): reliability becomes bad-time consumable inside a
// window, and the balance drives predefined actions. Consecutive overspend
// escalates to the slow loop (reassess SLO / invest in architecture).

///|
/// SLO 规格：目标（千分）+ 观察窗口（秒）。目标 1000‰（零错误）被显式拒绝——
/// 无预算的 SLO 等于取消变更，不是可靠性目标。
/// SLO spec: objective in per-mille plus window. A 1000‰ objective is refused:
/// a zero-budget SLO cancels change instead of expressing reliability.
#derive(Eq, Debug)
pub(all) struct SloSpec {
  objective_per_mille : Int32
  window_seconds : Int64
}

///|
pub extend SloSpec with Eq::{equal, not_equal}

///|
pub extend SloSpec with @moonbitlang/core/debug.Debug::{to_repr}

///|
pub fn SloSpec::new(
  objective_per_mille : Int32,
  window_seconds : Int64,
) -> SloSpec raise ControlError {
  guard objective_per_mille >= 1 && objective_per_mille <= 999 else {
    raise InvalidSlo(
      "objective must be in 1..=999 per-mille, got \{objective_per_mille}",
    )
  }
  guard window_seconds > 0L else {
    raise InvalidSlo("window_seconds must be > 0, got \{window_seconds}")
  }
  { objective_per_mille, window_seconds, }
}

///|
/// 窗口内允许的坏时间（秒，向下取整：宁可少给预算，不多给）
/// Bad seconds allowed in the window (floor division: under-grant, never over-grant).
pub fn SloSpec::allowed_bad_seconds(self : SloSpec) -> Int64 {
  let factor = (1000 - self.objective_per_mille).to_int64()
  if factor <= 0L {
    0L
  } else if self.window_seconds > 9223372036854775807L / factor {
    9223372036854775807L
  } else {
    self.window_seconds * factor / 1000L
  }
}

///|
/// 非负整数乘除饱和：min(floor(a*b/d), cap)，避免 Int64 溢出回绕成负值。
/// Saturating non-negative mul-div: min(floor(a*b/d), cap), never wraps negative.
fn mul_div_floor_cap(a : Int64, b : Int64, d : Int64, cap : Int64) -> Int64 {
  if a <= 0L || b <= 0L || d <= 0L || cap <= 0L {
    return 0L
  }
  let a_div = a / d
  let a_mod = a % d
  let mut q = 0L
  let mut r = 0L
  let mut bit = 62
  while bit >= 0 {
    let mut inc = 0L
    if r > 0L && r >= d - r {
      r = r - (d - r)
      inc += 1L
    } else {
      r = r + r
    }
    if ((b >> bit) & 1L) == 1L {
      if a_mod > 0L && r >= d - a_mod {
        r = r - (d - a_mod)
        inc += 1L
      } else {
        r = r + a_mod
      }
      inc += a_div
    }
    if inc > cap || q >= (cap - inc + 1L) / 2L {
      return cap
    }
    q = q * 2L + inc
    bit -= 1
  }
  q
}

///|
/// 允许额上限与燃烧率上限（前者对齐 verify.budget_policy_rank 的前置上界）。
let budget_allowed_cap : Int64 = 4000000000000000000L

///|
let burn_rate_cap : Int64 = 2147483647L

///|
/// 预算动作（按严格程度排序；rank 越大越保守）
/// Budget actions ordered by strictness (higher rank = more conservative).
#derive(Eq, Debug)
pub(all) enum BudgetAction {
  /// 按节奏交付
  Proceed
  /// 缩小爆炸半径：高风险变更降级为灰度/关特性开关
  ThrottleRisky
  /// 冻结高风险变更，把容量投向可靠性
  Freeze
  /// 重估 SLO 是否过松/过紧（连续两个窗口超支）
  Reassess
  /// 慢回路：做架构投资而不是继续加告警（连续三个窗口超支）
  InvestInArchitecture
}

///|
pub extend BudgetAction with Eq::{equal, not_equal}

///|
pub extend BudgetAction with @moonbitlang/core/debug.Debug::{to_repr}

///|
pub fn BudgetAction::rank(self : BudgetAction) -> Int32 {
  match self {
    Proceed => 0
    ThrottleRisky => 1
    Freeze => 2
    Reassess => 3
    InvestInArchitecture => 4
  }
}

///|
pub fn BudgetAction::as_str(self : BudgetAction) -> String {
  match self {
    Proceed => "proceed"
    ThrottleRisky => "throttle-risky"
    Freeze => "freeze"
    Reassess => "reassess"
    InvestInArchitecture => "invest-in-architecture"
  }
}

///|
/// 错误预算账本：窗口内坏时间消耗 + 连续超支窗口数（慢回路证据）
/// Error-budget ledger: bad seconds consumed in the window plus the count of
/// consecutive overspent windows (the slow-loop evidence).
pub struct ErrorBudget {
  spec : SloSpec
  mut consumed_seconds : Int64
  mut elapsed_seconds : Int64
  mut windows_spent : Int32
}

///|
pub fn ErrorBudget::new(spec : SloSpec) -> ErrorBudget {
  { spec, consumed_seconds: 0L, elapsed_seconds: 0L, windows_spent: 0, }
}

///|
pub fn ErrorBudget::spec(self : ErrorBudget) -> SloSpec {
  self.spec
}

///|
/// 窗口总预算（秒）
/// Total budget of the window (seconds).
pub fn ErrorBudget::total_seconds(self : ErrorBudget) -> Int64 {
  self.spec.allowed_bad_seconds()
}

///|
/// 当前已用时间内允许的坏时间（饱和于证明函数前置上界 4e18）。
/// Allowed bad time inside elapsed time (saturated at 4e18, the proof precondition cap).
fn ErrorBudget::elapsed_allowed(self : ErrorBudget) -> Int64 {
  mul_div_floor_cap(
    self.total_seconds(),
    self.elapsed_seconds,
    self.spec.window_seconds,
    budget_allowed_cap,
  )
}

///|
/// 剩余预算（钳制在 0；超支后仍保留“超支多少”的消耗记录，剩余不取负）
/// Remaining budget, clamped at 0; overspend is still visible in consumption.
pub fn ErrorBudget::remaining_seconds(self : ErrorBudget) -> Int64 {
  @verify.budget_remaining(self.total_seconds(), self.consumed_seconds)
}

///|
pub fn ErrorBudget::bad_seconds(self : ErrorBudget) -> Int64 {
  self.consumed_seconds
}

///|
pub fn ErrorBudget::window_elapsed(self : ErrorBudget) -> Int64 {
  self.elapsed_seconds
}

///|
pub fn ErrorBudget::spent_windows(self : ErrorBudget) -> Int32 {
  self.windows_spent
}

///|
/// 记一笔坏时间（成功请求不记账；秒为粒度，调用方四舍五入到“坏时间”口径）
/// Record bad seconds; successful requests are not charged.
pub fn ErrorBudget::record_bad(
  self : ErrorBudget,
  seconds : Int64,
) -> Unit raise ControlError {
  guard seconds >= 0L else {
    raise InvalidBudget("bad seconds must be >= 0, got \{seconds}")
  }
  if self.consumed_seconds > 9223372036854775807L - seconds {
    self.consumed_seconds = 9223372036854775807L
  } else {
    self.consumed_seconds += seconds
  }
}

///|
/// 推进观察窗口已用时间（sans-I/O：时钟由调用方注入）
/// Advance elapsed window time (sans-I/O: the clock is injected by the caller).
pub fn ErrorBudget::tick(
  self : ErrorBudget,
  seconds : Int64,
) -> Unit raise ControlError {
  guard seconds >= 0L else {
    raise InvalidBudget("elapsed seconds must be >= 0, got \{seconds}")
  }
  if self.elapsed_seconds > 9223372036854775807L - seconds {
    self.elapsed_seconds = 9223372036854775807L
  } else {
    self.elapsed_seconds += seconds
  }
}

///|
/// 燃烧率（千分）：1000 = 恰好按预算速度消耗；>1000 = 超前消耗
/// Burn rate in per-mille: 1000 = exactly on budget, >1000 = burning ahead.
pub fn ErrorBudget::burn_per_mille(self : ErrorBudget) -> Int32 {
  let total = self.total_seconds()
  if self.elapsed_seconds <= 0L || total <= 0L {
    if self.consumed_seconds > 0L && total <= 0L {
      2000
    } else {
      0
    }
  } else {
    let allowed = self.elapsed_allowed()
    if allowed <= 0L {
      if self.consumed_seconds > 0L {
        2000
      } else {
        0
      }
    } else {
      mul_div_floor_cap(self.consumed_seconds, 1000L, allowed, burn_rate_cap).to_int()
    }
  }
}

///|
/// 预算政策：窗口内按燃烧率给动作；窗口边界累计的连续超支升级到慢回路
///
/// 升级门槛（连续 2 窗 → Reassess，连续 3 窗 → InvestInArchitecture）是
/// 本栈的工程判据：单窗口证据不足以否定一个 SLO（融合框架 §六“证据门槛”）。
/// Policy from the burn rate inside the window; consecutive overspent windows
/// escalate to the slow loop (2 → Reassess, 3 → InvestInArchitecture).
pub fn ErrorBudget::policy(self : ErrorBudget) -> BudgetAction {
  if self.windows_spent >= 3 {
    InvestInArchitecture
  } else if self.windows_spent == 2 {
    Reassess
  } else if self.elapsed_seconds <= 0L {
    Proceed
  } else {
    let allowed = self.elapsed_allowed()
    match @verify.budget_policy_rank(self.consumed_seconds, allowed) {
      3 => Freeze
      2 => ThrottleRisky
      _ => Proceed
    }
  }
}

///|
/// 关闭窗口：超支则累计连续超支窗口，未超支则清零；账本回到新窗口
/// Close the window: an overspent window extends the streak, otherwise the
/// streak resets; the ledger starts a fresh window.
pub fn ErrorBudget::close_window(self : ErrorBudget) -> Unit {
  if self.consumed_seconds > self.total_seconds() {
    self.windows_spent += 1
  } else {
    self.windows_spent = 0
  }
  self.consumed_seconds = 0L
  self.elapsed_seconds = 0L
}
