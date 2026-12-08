// 控制回路层的类型化错误（工程增强层，非 GB/Z 185 条文）。
// 沿用 wire.ProtocolError 统一契约（part / code / message），错误码 CTL-100x。
// Typed errors of the control-loop layer (an engineering augmentation, not a
// GB/Z 185 clause); they follow the wire.ProtocolError contract with CTL-100x codes.

///|
/// 控制回路错误分型：构造期参数校验失败（运行期“动作被拒绝”走返回值，不抛异常）
/// Control-loop error taxonomy: constructor-time parameter validation. Runtime
/// refusals (an action not permitted) are returned as values, never raised.
pub(all) suberror ControlError {
  /// 观察窗口非法（负值或缺失）
  InvalidWindow(String)
  /// SLO 规格非法（目标不在 1..=999 千分或窗口非正）
  InvalidSlo(String)
  /// 预算记账非法（负数消耗/负向时间推进）
  InvalidBudget(String)
  /// 重试预算参数非法（容量/补充比例越界）
  InvalidRetry(String)
  /// 熔断器参数非法（阈值/最小样本/冷却刻度不自洽）
  InvalidBreaker(String)
}

///|
pub impl Show for ControlError with fn output(self, logger) -> Unit {
  match self {
    InvalidWindow(m) => logger.write_string("control/window: \{m}")
    InvalidSlo(m) => logger.write_string("control/slo: \{m}")
    InvalidBudget(m) => logger.write_string("control/budget: \{m}")
    InvalidRetry(m) => logger.write_string("control/retry: \{m}")
    InvalidBreaker(m) => logger.write_string("control/breaker: \{m}")
  }
}

///|
pub impl ToJson for ControlError with fn to_json(self) -> Json {
  match self {
    InvalidWindow(m) =>
      { "part": "gbz185.control", "kind": "window", "message": m }
    InvalidSlo(m) => { "part": "gbz185.control", "kind": "slo", "message": m }
    InvalidBudget(m) =>
      { "part": "gbz185.control", "kind": "budget", "message": m }
    InvalidRetry(m) =>
      { "part": "gbz185.control", "kind": "retry", "message": m }
    InvalidBreaker(m) =>
      { "part": "gbz185.control", "kind": "breaker", "message": m }
  }
}

///|
pub impl @wire.ProtocolError for ControlError with fn part(_self) -> String {
  "gbz185.control"
}

///|
pub impl @wire.ProtocolError for ControlError with fn code(self) -> String {
  match self {
    InvalidWindow(_) => "CTL-1001"
    InvalidSlo(_) => "CTL-1002"
    InvalidBudget(_) => "CTL-1003"
    InvalidRetry(_) => "CTL-1004"
    InvalidBreaker(_) => "CTL-1005"
  }
}

///|
pub impl @wire.ProtocolError for ControlError with fn message(self) -> String {
  match self {
    InvalidWindow(m) => "window error \{m}"
    InvalidSlo(m) => "slo error \{m}"
    InvalidBudget(m) => "budget error \{m}"
    InvalidRetry(m) => "retry error \{m}"
    InvalidBreaker(m) => "breaker error \{m}"
  }
}

///|
pub extend ControlError with Show::{to_string, output}

///|
pub extend ControlError with @moonbitlang/core/json.ToJson::{to_json}

///|
pub extend ControlError with @wire.ProtocolError::{part, code, message}
