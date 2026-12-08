// 三层回路（理论：秒—分钟快回路 / 天—周交付回路 / 季度—年慢回路）。
// 本包只做“信号归属哪一层回路”的类型化：由观察窗口长度判定，不推断组织结构，
// 也不把启发式治理伪装成控制回路（融合框架 §一 第一项主张）。
// Three control loops (fast: seconds–minutes; delivery: days–weeks; slow:
// quarters–years). This package only types which loop a signal belongs to, from
// its observation window; it neither infers organisational structure nor
// disguises heuristic governance as a control loop.

///|
/// 回路层级：快（秒—分钟）/ 交付（天—周）/ 慢（季度—年）
/// Loop tier: fast (seconds–minutes) / delivery (days–weeks) / slow (quarters–years).
#derive(Eq, Debug)
pub(all) enum ControlTier {
  Fast
  Delivery
  Slow
}

///|
pub extend ControlTier with Eq::{equal, not_equal}

///|
pub extend ControlTier with @moonbitlang/core/debug.Debug::{to_repr}

///|
/// 稳定字符串形态（wire 与文档口径一致）
/// Stable string form (shared by wire values and documentation).
pub fn ControlTier::as_str(self : ControlTier) -> String {
  match self {
    Fast => "fast"
    Delivery => "delivery"
    Slow => "slow"
  }
}

///|
/// 快回路上界：1 小时（构建/测试/限流/降级/回滚的决策尺度）
/// Fast-loop upper bound: 1 hour.
pub const FAST_TIER_MAX_SECONDS : Int64 = 3600L

///|
/// 交付回路上界：30 天（评审/灰度/SLO/错误预算的决策尺度）
/// Delivery-loop upper bound: 30 days.
pub const DELIVERY_TIER_MAX_SECONDS : Int64 = 2592000L

///|
/// 按观察窗口判定回路层级（窗口 ≤1h → 快；≤30d → 交付；更长 → 慢）
///
/// 窗口为负是调用方缺陷：显式报错而非猜测——层级错配会让快回路动作
/// 拿到慢回路的证据（融合框架 §一“三层回路共享同一条可追溯证据链”）。
/// Classify a loop tier by observation window: <=1h fast, <=30d delivery,
/// longer slow. A negative window is a caller defect and is reported, not guessed.
pub fn ControlTier::of_window_seconds(
  window_seconds : Int64,
) -> ControlTier raise ControlError {
  guard window_seconds >= 0L else {
    raise InvalidWindow("window_seconds must be >= 0, got \{window_seconds}")
  }
  if window_seconds <= FAST_TIER_MAX_SECONDS {
    Fast
  } else if window_seconds <= DELIVERY_TIER_MAX_SECONDS {
    Delivery
  } else {
    Slow
  }
}
