// 控制回路层错误契约测试：CTL-100x 错误码 / wire.ProtocolError 统一契约 / 构造期校验

///|
test "control error taxonomy carries stable codes and the wire contract" {
  let errors : Array[@control.ControlError] = [
    @control.ControlError::InvalidWindow("w"),
    @control.ControlError::InvalidSlo("s"),
    @control.ControlError::InvalidBudget("b"),
    @control.ControlError::InvalidRetry("r"),
    @control.ControlError::InvalidBreaker("c"),
  ]
  let codes : Array[String] = []
  for e in errors {
    codes.push(e.code())
    assert_eq(e.part(), "gbz185.control")
    assert_true(e.message().length() > 0)
    assert_true(e.to_string().length() > 0)
    assert_true(e.to_json().stringify().contains(e.part()))
  }
  assert_eq(codes, ["CTL-1001", "CTL-1002", "CTL-1003", "CTL-1004", "CTL-1005"])
}

///|
test "invalid retry budget parameters raise InvalidRetry" {
  let cases = [(0, 100), (1000001, 100), (10, -1), (10, 1001)]
  for pair in cases {
    let (capacity, replace) = pair
    try {
      let _ = @control.RetryBudget::new(capacity~, replace_per_mille=replace)
      panic()
    } catch {
      @control.ControlError::InvalidRetry(_) => ()
      _ => panic()
    }
  }
}

///|
test "invalid breaker parameters raise InvalidBreaker" {
  try {
    let _ = @control.CircuitBreaker::new(failure_threshold=0)
    panic()
  } catch {
    @control.ControlError::InvalidBreaker(_) => ()
    _ => panic()
  }
  try {
    let _ = @control.CircuitBreaker::new(failure_threshold=5, min_samples=4)
    panic()
  } catch {
    @control.ControlError::InvalidBreaker(_) => ()
    _ => panic()
  }
  try {
    let _ = @control.CircuitBreaker::new(cooldown_ticks=0)
    panic()
  } catch {
    @control.ControlError::InvalidBreaker(_) => ()
    _ => panic()
  }
}

///|
test "negative budget bookkeeping raises InvalidBudget" {
  let spec = @control.SloSpec::new(990, 1000L) catch { _ => panic() }
  let b = @control.ErrorBudget::new(spec)
  try {
    b.record_bad(-1L)
    panic()
  } catch {
    @control.ControlError::InvalidBudget(_) => ()
    _ => panic()
  }
  try {
    b.tick(-1L)
    panic()
  } catch {
    @control.ControlError::InvalidBudget(_) => ()
    _ => panic()
  }
  assert_eq(b.bad_seconds(), 0L)
  assert_eq(b.window_elapsed(), 0L)
}
