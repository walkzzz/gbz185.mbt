///|
/// 零状态语义：新预算既没花时间也没出错时，燃烧率是 0 而不是 1000。
/// 「按预算速度消耗」需要真的有消耗；一处都没用就报 1000 会把审计人骗过去。
test "fresh budget burns zero, not a thousand per mille" {
  let b = @control.ErrorBudget::new(spec_990())
  assert_eq(b.total_seconds(), 10L)
  assert_eq(b.bad_seconds(), 0L)
  assert_eq(b.burn_per_mille(), 0)
  // 同一形态换成零消耗：花了时间但一点错没出，仍是 0。
  tick(b, 500L)
  assert_eq(b.burn_per_mille(), 0)
  // 对照：同样的预算，只要出一秒错就不再是 0。
  bad(b, 1L)
  assert_eq(b.burn_per_mille(), 200)
}

///|
/// 允许额度被整除抹平（allowed 下取整到 0）时，零消耗报 0、有消耗报 2000。
/// 这条守的是整数除法的边缘：total=1s / window=1000s，elapsed=1s → allowed=0。
test "sub-second allowance collapses to zero without inventing a burn" {
  let spec = @control.SloSpec::new(999, 1000L) catch { _ => panic() }
  let b = @control.ErrorBudget::new(spec)
  assert_eq(b.total_seconds(), 1L)
  tick(b, 1L)
  assert_eq(b.burn_per_mille(), 0)
  // 一旦有消耗而额度还是 0，只能报 2000（超额），不能报 0 掩盖。
  bad(b, 1L)
  assert_eq(b.burn_per_mille(), 2000)
}

///|
/// 学习项：卡片必须记住「这轮学到了什么」，否则下一轮还会踩同一个坑。
test "learning entries accumulate on the card" {
  let c = @control.ControlCard::new("payments")
  assert_eq(c.learning.length(), 0)
  c.add_learning("retry storm at 3s backoff")
  c.add_learning("freeze threshold too high")
  assert_eq(c.learning.length(), 2)
  assert_eq(c.learning[0], "retry storm at 3s backoff")
  assert_eq(c.learning[1], "freeze threshold too high")
}

///|
/// 回路层级取「最短观察窗口」，不是第一个声明的窗口。
/// 声明顺序与语义无关：先写 1 天、再写 10 秒，层级必须落在 fast。
test "loop tier follows the shortest window, not declaration order" {
  let c = @control.ControlCard::new("search")
  c.add_observable(@control.Observable::new("latency", "ms", 86400L, "apm"))
  assert_eq(c.loop_tier(), Delivery)
  c.add_observable(@control.Observable::new("error rate", "%", 10L, "apm"))
  assert_eq(c.loop_tier(), Fast)
  // 再追加一个更长的窗口，层级不应被拉回 delivery。
  c.add_observable(@control.Observable::new("cost", "usd", 2592000L, "billing"))
  assert_eq(c.loop_tier(), Fast)
}
