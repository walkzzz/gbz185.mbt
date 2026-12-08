// 熔断器（融合框架 §4.2/§4.6）：依赖失败时的受控退化，而不是“报错重试到队列爆炸”。
// Closed →（达到最小样本且连续失败达阈值）→ Open →（冷却刻度耗尽）→ HalfOpen
// →（单探测成功）Closed /（探测失败）Open。最小样本门槛防“小样本误判”。
// Circuit breaker (§4.2/§4.6): controlled degradation on dependency failure rather
// than retrying until the queue explodes. Closed → Open (min samples + failure
// threshold) → HalfOpen (cooldown) → Closed on a successful probe, else Open.

///|
/// 熔断器状态
/// Breaker state.
#derive(Eq, Debug)
pub(all) enum BreakerState {
  /// 正常放行
  Closed
  /// 全部拒绝（依赖视为不可用）
  Open
  /// 只放行一个探测请求
  HalfOpen
}

///|
pub extend BreakerState with Eq::{equal, not_equal}

///|
pub extend BreakerState with @moonbitlang/core/debug.Debug::{to_repr}

///|
pub fn BreakerState::as_str(self : BreakerState) -> String {
  match self {
    Closed => "closed"
    Open => "open"
    HalfOpen => "half-open"
  }
}

///|
/// 熔断器：失败阈值 + 最小样本 + 冷却刻度（sans-I/O：tick 由调用方注入时钟推进）
/// Breaker: failure threshold + minimum samples + cooldown ticks (sans-I/O:
/// ticks are injected by the caller).
pub struct CircuitBreaker {
  failure_threshold : Int32
  min_samples : Int32
  cooldown_ticks : Int32
  mut state : BreakerState
  mut samples : Int32
  mut failures : Int32
  mut open_ticks_left : Int32
  mut probe_in_flight : Bool
}

///|
pub fn CircuitBreaker::new(
  failure_threshold~ : Int32 = 5,
  min_samples~ : Int32 = 10,
  cooldown_ticks~ : Int32 = 3,
) -> CircuitBreaker raise ControlError {
  guard failure_threshold >= 1 else {
    raise InvalidBreaker(
      "failure_threshold must be >= 1, got \{failure_threshold}",
    )
  }
  guard min_samples >= failure_threshold else {
    raise InvalidBreaker(
      "min_samples (\{min_samples}) must be >= failure_threshold (\{failure_threshold})",
    )
  }
  guard cooldown_ticks >= 1 else {
    raise InvalidBreaker("cooldown_ticks must be >= 1, got \{cooldown_ticks}")
  }
  {
    failure_threshold,
    min_samples,
    cooldown_ticks,
    state: Closed,
    samples: 0,
    failures: 0,
    open_ticks_left: 0,
    probe_in_flight: false,
  }
}

///|
pub fn CircuitBreaker::state(self : CircuitBreaker) -> BreakerState {
  self.state
}

///|
pub fn CircuitBreaker::samples(self : CircuitBreaker) -> Int32 {
  self.samples
}

///|
pub fn CircuitBreaker::consecutive_failures(self : CircuitBreaker) -> Int32 {
  self.failures
}

///|
pub fn CircuitBreaker::open_ticks_left(self : CircuitBreaker) -> Int32 {
  self.open_ticks_left
}

///|
/// 获取一次调用许可：Closed 放行；Open 一律拒绝；HalfOpen 仅放行单个探测
/// Acquire one call permit: Closed allows, Open always refuses, HalfOpen allows
/// exactly one probe.
pub fn CircuitBreaker::allow(self : CircuitBreaker) -> Bool {
  match self.state {
    Closed => true
    Open => @verify.breaker_permits(true, false)
    HalfOpen =>
      if @verify.breaker_permits(false, self.probe_in_flight) {
        self.probe_in_flight = true
        true
      } else {
        false
      }
  }
}

///|
/// 一次成功：Closed 计数并清零连续失败；HalfOpen 恢复闭合；Open 不应有调用（忽略）
/// One success: Closed counts and clears the failure run; HalfOpen closes; Open is
/// not supposed to receive calls and is ignored.
pub fn CircuitBreaker::on_success(self : CircuitBreaker) -> Unit {
  match self.state {
    Closed => {
      self.samples += 1
      self.failures = 0
    }
    HalfOpen => {
      self.state = Closed
      self.samples = 0
      self.failures = 0
      self.probe_in_flight = false
    }
    Open => ()
  }
}

///|
/// 一次失败：Closed 累计并判定熔断；HalfOpen 立即重新熔断；Open 忽略
/// One failure: Closed accumulates and may trip; HalfOpen re-opens immediately;
/// Open is ignored.
pub fn CircuitBreaker::on_failure(self : CircuitBreaker) -> Unit {
  match self.state {
    Closed => {
      self.samples += 1
      self.failures += 1
      if @verify.breaker_trips(
          self.failures,
          self.samples,
          self.failure_threshold,
          self.min_samples,
        ) {
        self.state = Open
        self.open_ticks_left = self.cooldown_ticks
        self.probe_in_flight = false
      }
    }
    HalfOpen => {
      self.state = Open
      self.open_ticks_left = self.cooldown_ticks
      self.probe_in_flight = false
    }
    Open => ()
  }
}

///|
/// 推进一个冷却刻度：耗尽后进入 HalfOpen（探测权交还调用方）
/// Advance one cooldown tick; when exhausted the breaker becomes HalfOpen.
pub fn CircuitBreaker::tick(self : CircuitBreaker) -> Unit {
  match self.state {
    Open => {
      if self.open_ticks_left > 0 {
        self.open_ticks_left -= 1
      }
      if self.open_ticks_left <= 0 {
        self.state = HalfOpen
        self.probe_in_flight = false
      }
    }
    _ => ()
  }
}

///|
/// 人工接管后复位（融合框架 §9.1“人工接管”字段的执行面）
/// Manual reset after human takeover (the execution side of the §9.1 field).
pub fn CircuitBreaker::reset(self : CircuitBreaker) -> Unit {
  self.state = Closed
  self.samples = 0
  self.failures = 0
  self.open_ticks_left = 0
  self.probe_in_flight = false
}
