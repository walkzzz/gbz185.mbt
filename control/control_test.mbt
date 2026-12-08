// 控制回路层黑盒测试：控制卡审计 / 三层回路 / SLO 错误预算 / 重试预算 /
// 熔断器 / 冗余独立性 / 证据包（融合框架 §4.2 §4.6 §9.1 §9.4）

///|
fn card_full() -> @control.ControlCard {
  let c = @control.ControlCard::new("payments-api")
  c.add_objective("受理成功率 >= 99.9%（4 周窗口）")
  c.add_invariant("已受理支付不得无声丢失")
  c.add_boundary("夜间批量窗口 + 跨行链路")
  c.add_observable(
    @control.Observable::new("受理成功率", "%", 600L, "网关 SLI"),
  )
  c.add_disturbance("跨行链路抖动")
  c.add_action(@control.ControlAction::new("金丝雀回滚", reversible=true))
  c.add_stop_condition("账本不一致 → 立即回滚")
  c.add_failure_mode("重试放大导致队列年龄上升")
  c.set_envelope(
    @control.SafetyEnvelope::new(
      100, "每次发布最多 1% 流量", "release-manager",
    ),
  )
  c.set_takeover("值班 SRE + 支付值班经理")
  c.set_owner("支付平台团队")
  c.set_review_due("2027-03-01")
  c
}

///|
fn spec_990() -> @control.SloSpec {
  @control.SloSpec::new(990, 1000L) catch {
    _ => panic()
  }
}

///|
fn tick(b : @control.ErrorBudget, seconds : Int64) -> Unit {
  b.tick(seconds) catch {
    _ => panic()
  }
}

///|
fn bad(b : @control.ErrorBudget, seconds : Int64) -> Unit {
  b.record_bad(seconds) catch {
    _ => panic()
  }
}

///|
fn retry_budget(capacity : Int32, replace : Int32) -> @control.RetryBudget {
  @control.RetryBudget::new(capacity~, replace_per_mille=replace) catch {
    _ => panic()
  }
}

///|
fn breaker(
  threshold : Int32,
  min_samples : Int32,
  cooldown : Int32,
) -> @control.CircuitBreaker {
  @control.CircuitBreaker::new(
    failure_threshold=threshold,
    min_samples~,
    cooldown_ticks=cooldown,
  ) catch {
    _ => panic()
  }
}

///|
test "tier boundaries follow the three-loop design" {
  assert_eq(
    @control.ControlTier::of_window_seconds(0L),
    @control.ControlTier::Fast,
  )
  assert_eq(
    @control.ControlTier::of_window_seconds(3600L),
    @control.ControlTier::Fast,
  )
  assert_eq(
    @control.ControlTier::of_window_seconds(3601L),
    @control.ControlTier::Delivery,
  )
  assert_eq(
    @control.ControlTier::of_window_seconds(2592000L),
    @control.ControlTier::Delivery,
  )
  assert_eq(
    @control.ControlTier::of_window_seconds(2592001L),
    @control.ControlTier::Slow,
  )
  assert_eq(@control.ControlTier::Fast.as_str(), "fast")
  assert_eq(@control.ControlTier::Delivery.as_str(), "delivery")
  assert_eq(@control.ControlTier::Slow.as_str(), "slow")
}

///|
test "negative window is rejected instead of guessed" {
  try {
    let _ = @control.ControlTier::of_window_seconds(-1L)
    panic()
  } catch {
    @control.ControlError::InvalidWindow(_) => ()
    _ => panic()
  }
}

///|
test "blank card is incomplete with the expected defect list" {
  let audit = @control.ControlCard::new("").audit()
  assert_eq(audit.verdict, @control.ControlVerdict::Incomplete)
  assert_true(audit.defects.contains(@control.ControlDefect::NoObject))
  assert_true(audit.defects.contains(@control.ControlDefect::NoObjective))
  assert_true(audit.defects.contains(@control.ControlDefect::NoInvariant))
  assert_true(audit.defects.contains(@control.ControlDefect::NoObservable))
  assert_true(audit.defects.contains(@control.ControlDefect::NoAction))
  assert_true(
    audit.defects.contains(@control.ControlDefect::EnvelopeNotBounded),
  )
  assert_true(audit.defects.contains(@control.ControlDefect::NoStopCondition))
  assert_true(audit.defects.contains(@control.ControlDefect::NoTakeover))
  assert_true(audit.defects.contains(@control.ControlDefect::NoOwner))
}

///|
test "complete card without model basis is heuristic only" {
  let audit = card_full().audit()
  assert_eq(audit.verdict, @control.ControlVerdict::HeuristicOnly)
  assert_eq(audit.defects.length(), 0)
  assert_true(!card_full().allows_quantitative_control())
}

///|
test "card with model basis is quantitative" {
  let c = card_full()
  c.set_model_basis("排队论 M/M/1 + 4 周滚动错误预算")
  assert_eq(c.audit().verdict, @control.ControlVerdict::Quantitative)
  assert_true(c.allows_quantitative_control())
}

///|
test "claiming quantitative control without evidence is a defect" {
  let c = card_full()
  c.claim_quantitative()
  let audit = c.audit()
  assert_eq(audit.verdict, @control.ControlVerdict::Incomplete)
  assert_true(
    audit.defects.contains(@control.ControlDefect::ClaimWithoutEvidence),
  )
}

///|
test "card with a testable hypothesis is verifiable" {
  let c = card_full()
  c.set_hypothesis(
    "把并发从 8 调到 16 可使 P99 下降 ≥20%（AB，两周）",
  )
  let audit = c.audit()
  assert_eq(audit.verdict, @control.ControlVerdict::Verifiable)
  assert_eq(audit.defects.length(), 0)
  assert_true(!c.allows_quantitative_control())
  assert_true(c.allows_conditional_experiment())
}

///|
test "claiming quantitative control with only a hypothesis is still a defect" {
  let c = card_full()
  c.set_hypothesis("并发翻倍可降 P99")
  c.claim_quantitative()
  let audit = c.audit()
  assert_eq(audit.verdict, @control.ControlVerdict::Incomplete)
  assert_true(
    audit.defects.contains(@control.ControlDefect::ClaimWithoutEvidence),
  )
}

///|
test "verdict names are stable" {
  assert_eq(@control.ControlVerdict::Incomplete.as_str(), "incomplete")
  assert_eq(@control.ControlVerdict::HeuristicOnly.as_str(), "heuristic-only")
  assert_eq(@control.ControlVerdict::Verifiable.as_str(), "verifiable")
  assert_eq(@control.ControlVerdict::Quantitative.as_str(), "quantitative")
}

///|
test "heuristic-only card forbids experiments" {
  let c = card_full()
  assert_true(!c.allows_conditional_experiment())
  let q = card_full()
  q.set_model_basis("统计过程控制，p-chart 3σ")
  assert_true(q.allows_conditional_experiment())
}

///|
test "latency beyond the observation window downgrades to heuristic" {
  let c = card_full()
  c.set_model_basis("排队论")
  c.add_observable(
    @control.Observable::new(
      "队列年龄",
      "s",
      60L,
      "broker 指标",
      latency_seconds=120L,
    ),
  )
  let audit = c.audit()
  assert_eq(audit.verdict, @control.ControlVerdict::HeuristicOnly)
  assert_true(
    audit.defects.contains(
      @control.ControlDefect::ObservableTooSlow("队列年龄"),
    ),
  )
}

///|
test "observable without unit or source is not measurable" {
  let c = card_full()
  c.set_model_basis("统计过程控制")
  c.add_observable(@control.Observable::new("差错数", "", 300L, ""))
  let audit = c.audit()
  assert_eq(audit.verdict, @control.ControlVerdict::Incomplete)
  assert_true(
    audit.defects.contains(
      @control.ControlDefect::ObservableNotMeasurable("差错数"),
    ),
  )
}

///|
test "envelope outside 0..1000 per-mille is not bounded" {
  let c = card_full()
  c.set_envelope(@control.SafetyEnvelope::new(2000, "预算", "权限"))
  assert_true(!c.envelope.bounded())
  assert_true(
    c.audit().defects.contains(@control.ControlDefect::EnvelopeNotBounded),
  )
  assert_true(
    @control.SafetyEnvelope::new(1000, "预算", "").bounded() == false,
  )
  assert_true(@control.SafetyEnvelope::new(1000, "预算", "权限").bounded())
}

///|
test "loop tier comes from the shortest observation window" {
  assert_eq(card_full().loop_tier(), @control.ControlTier::Fast)
  let c = card_full()
  c.add_observable(
    @control.Observable::new("月度成本", "元", 2592000L, "账单"),
  )
  assert_eq(c.loop_tier(), @control.ControlTier::Fast)
}

///|
test "loop tier without observable raises instead of defaulting" {
  try {
    let _ = @control.ControlCard::new("x").loop_tier()
    panic()
  } catch {
    @control.ControlError::InvalidWindow(_) => ()
    _ => panic()
  }
}

///|
test "slo budget floors the allowed bad seconds" {
  let spec = spec_990()
  assert_eq(spec.allowed_bad_seconds(), 10L)
  let spec_999 = @control.SloSpec::new(999, 604800L) catch { _ => panic() }
  assert_eq(spec_999.allowed_bad_seconds(), 604L)
  let spec_1 = @control.SloSpec::new(1, 1000L) catch { _ => panic() }
  assert_eq(spec_1.allowed_bad_seconds(), 999L)
}

///|
test "burn rate drives throttle then freeze inside the window" {
  let b = @control.ErrorBudget::new(spec_990())
  assert_eq(b.total_seconds(), 10L)
  assert_eq(b.policy(), @control.BudgetAction::Proceed)
  tick(b, 500L)
  bad(b, 3L)
  assert_eq(b.burn_per_mille(), 600)
  assert_eq(b.policy(), @control.BudgetAction::Proceed)
  bad(b, 4L)
  assert_eq(b.burn_per_mille(), 1400)
  assert_eq(b.policy(), @control.BudgetAction::ThrottleRisky)
  bad(b, 5L)
  assert_eq(b.burn_per_mille(), 2400)
  assert_eq(b.policy(), @control.BudgetAction::Freeze)
  assert_eq(b.remaining_seconds(), 0L)
  assert_eq(b.bad_seconds(), 12L)
}

///|
test "consecutive overspent windows escalate to the slow loop" {
  let b = @control.ErrorBudget::new(spec_990())
  tick(b, 1000L)
  bad(b, 11L)
  assert_eq(b.policy(), @control.BudgetAction::ThrottleRisky)
  b.close_window()
  assert_eq(b.spent_windows(), 1)
  assert_eq(b.bad_seconds(), 0L)
  assert_eq(b.policy(), @control.BudgetAction::Proceed)
  tick(b, 1000L)
  bad(b, 11L)
  b.close_window()
  assert_eq(b.spent_windows(), 2)
  assert_eq(b.policy(), @control.BudgetAction::Reassess)
  tick(b, 1000L)
  bad(b, 11L)
  b.close_window()
  assert_eq(b.spent_windows(), 3)
  assert_eq(b.policy(), @control.BudgetAction::InvestInArchitecture)
}

///|
test "a window inside budget resets the overspend streak" {
  let b = @control.ErrorBudget::new(spec_990())
  tick(b, 1000L)
  bad(b, 11L)
  b.close_window()
  assert_eq(b.spent_windows(), 1)
  tick(b, 1000L)
  bad(b, 10L)
  b.close_window()
  assert_eq(b.spent_windows(), 0)
  assert_eq(b.policy(), @control.BudgetAction::Proceed)
}

///|
test "slo rejects unreachable objectives and empty windows" {
  let bad_specs = [(0, 1000L), (1000, 1000L), (990, 0L)]
  for pair in bad_specs {
    let (objective, window) = pair
    try {
      let _ = @control.SloSpec::new(objective, window)
      panic()
    } catch {
      @control.ControlError::InvalidSlo(_) => ()
      _ => panic()
    }
  }
}

///|
test "retry budget spends tokens and refills proportionally" {
  let b = retry_budget(5, 100)
  assert_eq(b.available_tokens(), 5)
  assert_eq(b.available_millis(), 5000)
  for i in 0..<5 {
    assert_true(b.allow_retry(true))
    assert_eq(b.available_millis(), 5000 - (i + 1) * 1000)
  }
  assert_true(!b.allow_retry(true))
  assert_eq(b.denials(), 1)
  assert_true(b.exhausted())
  // 10 次成功 × 0.1 令牌 = 1 令牌，恰好多一次重试
  for _i in 0..<10 {
    b.on_success()
  }
  assert_eq(b.available_tokens(), 1)
  assert_true(b.allow_retry(true))
  assert_true(b.exhausted())
}

///|
test "non-idempotent requests never retry and never spend tokens" {
  let b = retry_budget(3, 100)
  assert_true(!b.allow_retry(false))
  assert_eq(b.available_millis(), 3000)
  assert_eq(b.denials(), 1)
  assert_true(b.allow_retry(true))
  assert_eq(b.available_millis(), 2000)
}

///|
test "refill never exceeds capacity" {
  let b = retry_budget(2, 1000)
  b.on_success()
  b.on_success()
  assert_eq(b.available_millis(), 2000)
  assert_eq(b.available_tokens(), 2)
}

///|
test "breaker needs minimum samples and a failure run" {
  let b = breaker(3, 5, 2)
  for _i in 0..<3 {
    b.on_failure()
  }
  assert_eq(b.state(), @control.BreakerState::Closed)
  assert_eq(b.samples(), 3)
  b.on_failure()
  assert_eq(b.state(), @control.BreakerState::Closed)
  b.on_failure()
  assert_eq(b.state(), @control.BreakerState::Open)
  assert_true(!b.allow())
  assert_eq(b.open_ticks_left(), 2)
}

///|
test "a success clears the failure run" {
  let b = breaker(3, 5, 1)
  for _i in 0..<4 {
    b.on_failure()
  }
  assert_eq(b.state(), @control.BreakerState::Closed)
  b.on_success()
  assert_eq(b.consecutive_failures(), 0)
  // 若成功未清零，连续失败数已是 4+2=6，会在第二次失败时熔断
  b.on_failure()
  b.on_failure()
  assert_eq(b.consecutive_failures(), 2)
  assert_eq(b.state(), @control.BreakerState::Closed)
  b.on_failure()
  assert_eq(b.state(), @control.BreakerState::Open)
}

///|
test "open half-open closed is a single-probe recovery" {
  let b = breaker(2, 2, 2)
  b.on_failure()
  b.on_failure()
  assert_eq(b.state(), @control.BreakerState::Open)
  b.tick()
  assert_eq(b.state(), @control.BreakerState::Open)
  b.tick()
  assert_eq(b.state(), @control.BreakerState::HalfOpen)
  assert_true(b.allow())
  assert_true(!b.allow())
  b.on_success()
  assert_eq(b.state(), @control.BreakerState::Closed)
  assert_eq(b.samples(), 0)
  assert_true(b.allow())
}

///|
test "half-open probe failure reopens the breaker" {
  let b = breaker(1, 1, 1)
  b.on_failure()
  assert_eq(b.state(), @control.BreakerState::Open)
  b.tick()
  assert_eq(b.state(), @control.BreakerState::HalfOpen)
  assert_true(b.allow())
  b.on_failure()
  assert_eq(b.state(), @control.BreakerState::Open)
  assert_true(!b.allow())
}

///|
test "manual reset restores closed state" {
  let b = breaker(1, 1, 5)
  b.on_failure()
  assert_eq(b.state(), @control.BreakerState::Open)
  b.reset()
  assert_eq(b.state(), @control.BreakerState::Closed)
  assert_eq(b.samples(), 0)
  assert_eq(b.consecutive_failures(), 0)
  assert_eq(b.open_ticks_left(), 0)
  assert_true(b.allow())
}

///|
test "three replicas sharing a database have effective redundancy one" {
  let replicas = [
    @control.ReplicaProfile::new("a", ["postgres-primary", "config-center"]),
    @control.ReplicaProfile::new("b", ["postgres-primary", "config-center"]),
    @control.ReplicaProfile::new("c", ["postgres-primary"]),
  ]
  assert_eq(@control.common_causes(replicas), [
    "config-center", "postgres-primary",
  ])
  assert_eq(@control.effective_redundancy(replicas), 1)
  assert_true(!@control.claim_supported(replicas, 3))
  assert_true(!@control.claim_supported(replicas, 1))
}

///|
test "independent replicas keep their redundancy" {
  let replicas = [
    @control.ReplicaProfile::new("a", ["db-a"]),
    @control.ReplicaProfile::new("b", ["db-b"]),
    @control.ReplicaProfile::new("c", ["db-c"]),
  ]
  assert_eq(@control.common_causes(replicas), [])
  assert_eq(@control.effective_redundancy(replicas), 3)
  assert_true(@control.claim_supported(replicas, 3))
  assert_true(!@control.claim_supported(replicas, 4))
}

///|
test "one replica listing the same dependency twice is not a common cause" {
  let replicas = [
    @control.ReplicaProfile::new("a", ["db", "db"]),
    @control.ReplicaProfile::new("b", ["cache"]),
  ]
  assert_eq(@control.common_causes(replicas), [])
  assert_eq(@control.effective_redundancy(replicas), 2)
}

///|
test "empty replica list has no redundancy" {
  let replicas : Array[@control.ReplicaProfile] = []
  assert_eq(@control.effective_redundancy(replicas), 0)
  assert_true(!@control.claim_supported(replicas, 1))
}

///|
fn full_pack() -> @control.EvidencePack {
  let p = @control.EvidencePack::new(
    "是否把反欺诈调用从支付主链路剥离",
  )
  p.add_alternative("保持现状")
  p.add_alternative("剥离为异步旁路")
  p.add_stakeholder("支付平台 / 风控 / 客服")
  p.add_assumption("跨行链路 P99 < 800ms")
  p.set_baseline("2026-11 四周滚动：受理成功率 99.93%")
  p.add_change("反欺诈调用增加 200ms 超时预算")
  p.add_test("乱序/重试/超时故障注入 12 例")
  p.add_release_evidence("金丝雀 1% 非高峰流量 24h")
  p.set_residual_risk("异步旁路带来最多 5s 的判定延迟")
  p.set_acceptor("支付平台技术负责人")
  p.set_review_due("2027-03-01")
  p
}

///|
test "empty evidence pack reports every missing slot" {
  let p = @control.EvidencePack::new("")
  assert_eq(p.missing(), [
    "decision", "alternatives", "stakeholders", "assumptions", "baseline", "changes",
    "tests", "release-evidence", "residual-risk", "acceptor", "review-due",
  ])
  assert_true(!p.is_complete())
  assert_eq(p.complete_per_mille(), 0)
}

///|
test "complete evidence pack is complete" {
  let p = full_pack()
  assert_eq(p.missing(), [])
  assert_true(p.is_complete())
  assert_eq(p.complete_per_mille(), 1000)
  assert_true(p.residual_risk_accepted())
}

///|
test "one alternative is not a real option set" {
  let p = @control.EvidencePack::new("选择方案")
  p.add_alternative("只做 A")
  assert_true(p.missing().contains("alternatives"))
}

///|
test "residual risk without an acceptor is not accepted" {
  let p = full_pack()
  p.set_acceptor("")
  assert_true(!p.residual_risk_accepted())
  assert_true(p.missing().contains("acceptor"))
  assert_true(!p.is_complete())
}

///|
test "control vocabulary is exhaustive and stable" {
  let actions : Array[@control.BudgetAction] = [
    @control.BudgetAction::Proceed,
    @control.BudgetAction::ThrottleRisky,
    @control.BudgetAction::Freeze,
    @control.BudgetAction::Reassess,
    @control.BudgetAction::InvestInArchitecture,
  ]
  let ranks : Array[Int32] = []
  let names : Array[String] = []
  for a in actions {
    ranks.push(a.rank())
    names.push(a.as_str())
  }
  assert_eq(ranks, [0, 1, 2, 3, 4])
  assert_eq(names, [
    "proceed", "throttle-risky", "freeze", "reassess", "invest-in-architecture",
  ])
  assert_eq(@control.BreakerState::Closed.as_str(), "closed")
  assert_eq(@control.BreakerState::Open.as_str(), "open")
  assert_eq(@control.BreakerState::HalfOpen.as_str(), "half-open")
  let defects : Array[@control.ControlDefect] = [
    @control.ControlDefect::NoObject,
    @control.ControlDefect::NoObjective,
    @control.ControlDefect::NoInvariant,
    @control.ControlDefect::NoObservable,
    @control.ControlDefect::ObservableNotMeasurable("x"),
    @control.ControlDefect::ObservableTooSlow("x"),
    @control.ControlDefect::NoAction,
    @control.ControlDefect::EnvelopeNotBounded,
    @control.ControlDefect::NoStopCondition,
    @control.ControlDefect::NoTakeover,
    @control.ControlDefect::NoOwner,
    @control.ControlDefect::ClaimWithoutEvidence,
  ]
  let defect_names : Array[String] = []
  for d in defects {
    defect_names.push(d.name())
  }
  assert_eq(defect_names, [
    "no-object", "no-objective", "no-invariant", "no-observable", "observable-not-measurable",
    "observable-too-slow", "no-action", "envelope-not-bounded", "no-stop-condition",
    "no-takeover", "no-owner", "claim-without-evidence",
  ])
}

///|
test "observable with non-positive window or negative latency is not measurable" {
  assert_true(!@control.Observable::new("x", "%", 0L, "s").measurable())
  assert_true(
    !@control.Observable::new("x", "%", 1L, "s", latency_seconds=-1L).measurable(),
  )
  assert_true(@control.Observable::new("x", "%", 1L, "s").measurable())
}

///|
test "zero-budget slo cannot claim a burn ratio" {
  let spec = @control.SloSpec::new(999, 1L) catch { _ => panic() }
  assert_eq(spec.allowed_bad_seconds(), 0L)
  let b = @control.ErrorBudget::new(spec)
  assert_eq(b.spec().objective_per_mille, 999)
  tick(b, 1L)
  assert_eq(b.policy(), @control.BudgetAction::Proceed)
  bad(b, 1L)
  assert_eq(b.burn_per_mille(), 2000)
  assert_eq(b.remaining_seconds(), 0L)
}

///|
test "small elapsed fraction floors the allowance to zero" {
  let b = @control.ErrorBudget::new(spec_990())
  tick(b, 10L)
  bad(b, 1L)
  assert_eq(b.burn_per_mille(), 2000)
  assert_eq(b.policy(), @control.BudgetAction::Freeze)
}

///|
test "retry budget exposes its configuration" {
  let b = retry_budget(4, 250)
  assert_eq(b.capacity(), 4)
  assert_eq(b.replace_per_mille(), 250)
}

///|
test "calls arriving on an open breaker are ignored" {
  let b = breaker(1, 1, 1)
  b.on_failure()
  assert_eq(b.state(), @control.BreakerState::Open)
  b.on_success()
  assert_eq(b.state(), @control.BreakerState::Open)
  b.on_failure()
  assert_eq(b.state(), @control.BreakerState::Open)
  b.reset()
  b.tick()
  assert_eq(b.state(), @control.BreakerState::Closed)
}
