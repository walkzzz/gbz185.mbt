// 重试预算（融合框架 §五 案例根因之一：重试放大 + 幂等键未贯穿调用链）。
// 令牌桶：每次重试消耗一个令牌，每次成功按比例补充；非幂等请求**禁止**自动重试。
// Retry budget (§5 case root causes: retry amplification and idempotency keys not
// threaded through the call chain). Token bucket: a retry costs a token, a
// success refills proportionally, and non-idempotent requests may never retry.

///|
/// 重试预算：容量以“令牌”计，内部以毫令牌记账（避免浮点与整除漂移）
/// Retry budget: capacity in tokens, accounted internally in milli-tokens.
pub struct RetryBudget {
  capacity : Int32
  replace_per_mille : Int32
  mut millis : Int32
  mut denials : Int32
}

///|
/// 容量上限（毫令牌不得溢出 int32：1e6 令牌 = 1e9 毫令牌）
/// Capacity ceiling so milli-tokens cannot overflow int32.
pub const RETRY_CAPACITY_MAX : Int32 = 1000000

///|
pub fn RetryBudget::new(
  capacity~ : Int32 = 100,
  replace_per_mille~ : Int32 = 100,
) -> RetryBudget raise ControlError {
  guard capacity >= 1 && capacity <= RETRY_CAPACITY_MAX else {
    raise InvalidRetry(
      "capacity must be in 1..=\{RETRY_CAPACITY_MAX}, got \{capacity}",
    )
  }
  guard replace_per_mille >= 0 && replace_per_mille <= 1000 else {
    raise InvalidRetry(
      "replace_per_mille must be in 0..=1000, got \{replace_per_mille}",
    )
  }
  { capacity, replace_per_mille, millis: capacity * 1000, denials: 0, }
}

///|
pub fn RetryBudget::capacity(self : RetryBudget) -> Int32 {
  self.capacity
}

///|
pub fn RetryBudget::replace_per_mille(self : RetryBudget) -> Int32 {
  self.replace_per_mille
}

///|
/// 可用毫令牌（0..=capacity*1000）
/// Available milli-tokens, always within 0..=capacity*1000.
pub fn RetryBudget::available_millis(self : RetryBudget) -> Int32 {
  self.millis
}

///|
/// 可用令牌（向下取整）
/// Available whole tokens (floor).
pub fn RetryBudget::available_tokens(self : RetryBudget) -> Int32 {
  self.millis / 1000
}

///|
/// 被拒绝的重试次数（含“非幂等”与“预算耗尽”；可观察信号）
/// Denied retries (non-idempotent or exhausted budget) — an observable signal.
pub fn RetryBudget::denials(self : RetryBudget) -> Int32 {
  self.denials
}

///|
/// 预算是否已耗尽（不足一个令牌）
/// Whether the budget is exhausted (less than one token).
pub fn RetryBudget::exhausted(self : RetryBudget) -> Bool {
  self.millis < 1000
}

///|
/// 消耗一个令牌（调用方已确认幂等；不足一个令牌则拒绝且不扣款）
/// Spend one token; refuses without charging when less than a token remains.
pub fn RetryBudget::try_retry(self : RetryBudget) -> Bool {
  if self.millis >= 1000 {
    self.millis = @verify.retry_after_charge(self.millis)
    true
  } else {
    false
  }
}

///|
/// 自动重试准入：非幂等请求一律拒绝（且不消耗令牌）——重复出款/重复扣款的第一道闸
/// Automatic-retry gate: non-idempotent requests are always refused without
/// spending a token — the first gate against duplicate charges.
pub fn RetryBudget::allow_retry(self : RetryBudget, idempotent : Bool) -> Bool {
  if !idempotent {
    self.denials += 1
    false
  } else if self.try_retry() {
    true
  } else {
    self.denials += 1
    false
  }
}

///|
/// 一次成功：按比例补充令牌（封顶在容量，不产生利息）
/// One success refills proportionally, capped at capacity (no interest).
pub fn RetryBudget::on_success(self : RetryBudget) -> Unit {
  self.millis = @verify.retry_refill(
    self.millis,
    self.capacity * 1000,
    self.replace_per_mille,
  )
}
