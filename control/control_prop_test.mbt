// 控制回路层属性测试（quickcheck；seed 固定可复现）：
// 预算政策单调 / 重试令牌守恒 / 熔断隔离 / 共同原因坍缩

///|
fn budget_with(
  spec : @control.SloSpec,
  elapsed : Int64,
  bad : Int64,
) -> @control.ErrorBudget {
  let b = @control.ErrorBudget::new(spec)
  try {
    b.tick(elapsed)
    b.record_bad(bad)
  } catch {
    _ => panic()
  }
  b
}

///|
test "property: consuming more never yields a looser budget action" {
  @quickcheck.check(fn(seed : Int32) -> Bool {
    let x = (seed >> 8) & 255
    let y = seed & 255
    let mut lo = x
    let mut hi = y
    if lo > hi {
      let t = lo
      lo = hi
      hi = t
    }
    let spec = @control.SloSpec::new(990, 1000L) catch { _ => panic() }
    let low = budget_with(spec, 500L, lo.to_int64())
    let high = budget_with(spec, 500L, hi.to_int64())
    low.policy().rank() <= high.policy().rank()
  })
}

///|
test "property: retry tokens stay inside the bucket" {
  @quickcheck.check(fn(seed : Int32) -> Bool {
    let a = seed
    let b = seed * 31
    let budget = @control.RetryBudget::new(capacity=4, replace_per_mille=250) catch {
      _ => panic()
    }
    let mut i = 0
    while i < 16 {
      let idem = ((a >> i) & 1) == 0
      let _ = budget.allow_retry(idem)
      if ((b >> i) & 1) == 0 {
        budget.on_success()
      }
      i += 1
    }
    budget.available_millis() >= 0 &&
    budget.available_millis() <= budget.capacity() * 1000 &&
    budget.available_tokens() <= budget.capacity() &&
    budget.denials() >= 0
  })
}

///|
test "property: an open breaker never permits a call" {
  @quickcheck.check(fn(n : Int32) -> Bool {
    let b = @control.CircuitBreaker::new(
      failure_threshold=1,
      min_samples=1,
      cooldown_ticks=100,
    ) catch {
      _ => panic()
    }
    b.on_failure()
    let mut ok = b.state() == @control.BreakerState::Open
    let tries = (n & 7) + 1
    for _i in 0..<tries {
      ok = ok && !b.allow()
    }
    ok
  })
}

///|
test "property: any shared dependency collapses effective redundancy to one" {
  @quickcheck.check(fn(n : Int32) -> Bool {
    let copies = (n & 7) + 2
    let replicas : Array[@control.ReplicaProfile] = []
    for i in 0..<copies {
      replicas.push(@control.ReplicaProfile::new("r\{i}", ["shared-db"]))
    }
    @control.effective_redundancy(replicas) == 1 &&
    !@control.claim_supported(replicas, copies)
  })
}

///|
test "property: independent replicas keep the claimed copy count" {
  @quickcheck.check(fn(n : Int32) -> Bool {
    let copies = (n & 7) + 2
    let replicas : Array[@control.ReplicaProfile] = []
    for i in 0..<copies {
      replicas.push(@control.ReplicaProfile::new("r\{i}", ["db-\{i}"]))
    }
    @control.effective_redundancy(replicas) == copies &&
    @control.claim_supported(replicas, copies)
  })
}
