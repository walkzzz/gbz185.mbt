// 控制层数值边界回归（第四轮加固）：乘除饱和与累加不回绕。

///|
test "budget arithmetic saturates instead of wrapping negative" {
  let huge = @control.SloSpec::new(990, 922337203685477581L) catch {
    _ => panic()
  }
  assert_eq(huge.allowed_bad_seconds(), 9223372036854775807L)
  let spec = @control.SloSpec::new(990, 1000L) catch { _ => panic() }
  let b = @control.ErrorBudget::new(spec)
  b.tick(1000L) catch {
    _ => panic()
  }
  b.record_bad(30000000L) catch {
    _ => panic()
  }
  assert_eq(b.burn_per_mille(), 2147483647)
  assert_true(b.burn_per_mille() > 0)
  assert_eq(b.policy(), Freeze)
  // 累加饱和：超过 Int64 上限后仍保持上限，不变成负数
  let b2 = @control.ErrorBudget::new(spec)
  b2.record_bad(9223372036854775807L) catch {
    _ => panic()
  }
  b2.record_bad(1L) catch {
    _ => panic()
  }
  assert_eq(b2.bad_seconds(), 9223372036854775807L)
  b2.tick(9223372036854775807L) catch {
    _ => panic()
  }
  b2.tick(1L) catch {
    _ => panic()
  }
  assert_eq(b2.window_elapsed(), 9223372036854775807L)
  // 超大窗口下允许额计算同样不回绕，政策比较仍在证明函数前置域内
  let big = @control.ErrorBudget::new(huge)
  big.tick(922337203685477581L) catch {
    _ => panic()
  }
  big.record_bad(1L) catch {
    _ => panic()
  }
  assert_true(big.burn_per_mille() >= 0)
  assert_eq(big.remaining_seconds(), 9223372036854775806L)
  // 直接构造越界规格（公开字段）时允许额归零，不除零/不返回负预算
  let malformed : @control.SloSpec = {
    objective_per_mille: 1000,
    window_seconds: 1000L,
  }
  assert_eq(malformed.allowed_bad_seconds(), 0L)
  let over : @control.SloSpec = {
    objective_per_mille: 1200,
    window_seconds: 1000L,
  }
  assert_eq(over.allowed_bad_seconds(), 0L)
}

///|
test "retry budget direct try_retry spends tokens and refuses when empty" {
  let b = @control.RetryBudget::new(capacity=1) catch { _ => panic() }
  assert_true(b.try_retry())
  assert_true(b.exhausted())
  assert_false(b.try_retry())
  assert_eq(b.available_millis(), 0)
}
