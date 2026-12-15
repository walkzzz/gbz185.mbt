// GB/Z 185.3 §9 加固回归：时钟偏移容忍（skew）、nonce 表过期清理、世代饱和 fail-closed。
// Hardening tests: clock-skew tolerance, nonce table purge, epoch saturation fail-closed.

///|
struct HsAccept {}

///|
impl @registry.CAIVerifier for HsAccept with fn verify(_self, _cai, subject) {
  Some(@registry.CredentialVerdict::new(subject_urn=subject))
}

///|
struct HsSigner {}

///|
impl @registry.AssertionSigner for HsSigner with fn sign(_self, claims) {
  "mac:" + claims
}

///|
impl @registry.AssertionSigner for HsSigner with fn verify(_self, claims, mac) {
  mac == "mac:" + claims
}

///|
fn hs_node(urn : String) -> @discovery.AgentNode {
  @discovery.AgentNode::from_frontmatter(
    urn,
    urn,
    NoIdentity,
    true,
    ["skill:demo"],
    [],
    [],
  )
}

///|
fn hs_registry(urn : String) -> @registry.TokenRegistry {
  let reg = @registry.TokenRegistry::new()
  let _ = @registry.TokenRegistry::register(reg, hs_node(urn), HsAccept::{ }) catch {
    _ => panic()
  }
  reg
}

///|
fn hs_issue(
  reg : @registry.TokenRegistry,
  urn : String,
  ttl~ : Int64 = 10L,
) -> @registry.AuthAssertion {
  @registry.TokenRegistry::issue_assertion(
    reg,
    urn,
    "cai:ok",
    HsAccept::{ },
    HsSigner::{ },
    session_id="sess-h",
    now=0L,
    ttl~,
  ) catch {
    _ => panic()
  }
}

///|
/// 凭证主体与断言主体不一致的校验器（模拟「拿别人的凭证换断言」）
struct HsImpostor {}

///|
impl @registry.CAIVerifier for HsImpostor with fn verify(_self, _cai, _subject) {
  Some(@registry.CredentialVerdict::new(subject_urn="urn:agent:impostor"))
}

///|
test "assertion: nonce advances per issuance so two live assertions never collide" {
  let urn = "urn:agent:nonce-seq"
  let reg = hs_registry(urn)
  let a = hs_issue(reg, urn)
  let b = hs_issue(reg, urn)
  // 同一主体连续签发：nonce 必须前进，claims（因而签名）也必须不同
  assert_true(a.nonce() != b.nonce())
  assert_true(a.claims() != b.claims())
  // 两枚都在有效期内且都未使用：先 a 后 b 都应放行。
  // 若 nonce 不前进（M42），第二枚会因 nonce 已被消耗而被判 Replayed。
  assert_true(
    @registry.TokenRegistry::authorize_session(
      reg,
      a,
      HsSigner::{ },
      "sess-h",
      now=2L,
    ),
  )
  assert_true(
    @registry.TokenRegistry::authorize_session(
      reg,
      b,
      HsSigner::{ },
      "sess-h",
      now=2L,
    ),
  )
  assert_eq(@registry.TokenRegistry::nonce_count(reg), 2)
}

///|
test "assertion: verifier answering another subject cannot mint an assertion" {
  let urn = "urn:agent:victim"
  let reg = hs_registry(urn)
  let mut denied = false
  try {
    let _ = @registry.TokenRegistry::issue_assertion(
      reg,
      urn,
      "cai:other",
      HsImpostor::{ },
      HsSigner::{ },
      session_id="sess-h",
      now=0L,
      ttl=10L,
    )
    panic()
  } catch {
    CredentialDenied(u) => {
      assert_eq(u, urn)
      denied = true
    }
    _ => panic()
  }
  assert_true(denied)
  // 拒绝必须留审计事件，且注册表不得出现可用断言（nonce 表为空）
  let mut denied_events = 0
  for e in @registry.TokenRegistry::events(reg) {
    if e is AuthenticationDenied(_) {
      denied_events += 1
    }
  }
  assert_eq(denied_events, 1)
  assert_eq(@registry.TokenRegistry::nonce_count(reg), 0)
}

///|
test "assertion: permissive verifier cannot pass another subject at any entry" {
  // 校验器返回的主体不是被鉴权 URN 时，register / update / renew / authenticate
  // 四个入口都必须拒绝——不能只靠「校验器实现自觉」。
  let urn = "urn:agent:entry-guard"
  let base = hs_node(urn)
  let with_cai = {
    ..base,
    identity: { ..base.identity, cai_ref: Some("cai:entry"), },
  }
  let reg = @registry.TokenRegistry::new()
  let mut reg_denied = false
  try {
    let _ = @registry.TokenRegistry::register(reg, with_cai, HsImpostor::{ })
  } catch {
    CredentialDenied(_) => reg_denied = true
    _ => ()
  }
  assert_true(reg_denied)
  // 正常校验器仍可注册（不误伤）
  let _ = @registry.TokenRegistry::register(reg, with_cai, HsAccept::{ }) catch {
    _ => panic()
  }
  assert_false(
    @registry.TokenRegistry::authenticate(
      reg,
      urn,
      "cai:entry",
      HsImpostor::{ },
      now=0L,
    ),
  )
  assert_true(
    @registry.TokenRegistry::authenticate(
      reg,
      urn,
      "cai:entry",
      HsAccept::{ },
      now=0L,
    ),
  )
  let mut renew_denied = false
  try {
    let _ = @registry.TokenRegistry::renew(reg, urn, HsImpostor::{ }, now=0L)
  } catch {
    CredentialDenied(_) => renew_denied = true
    _ => ()
  }
  assert_true(renew_denied)
  let next = {
    ..base,
    identity: { ..base.identity, cai_ref: Some("cai:next"), },
  }
  let mut upd_denied = false
  @registry.TokenRegistry::update(reg, urn, next, HsImpostor::{ }) catch {
    CredentialDenied(_) => upd_denied = true
    _ => ()
  }
  assert_true(upd_denied)
  // 凭证绑定不可被「更新」擦除：带 cai 的条目 + 不带 cai 的节点必须拒绝。
  // 否则「带证注册 → 剥证更新 → 免证续期」可绕过 CAIVerifier。
  let mut strip_denied = false
  @registry.TokenRegistry::update(reg, urn, base, HsAccept::{ }) catch {
    CredentialDenied(_) => strip_denied = true
    _ => ()
  }
  assert_true(strip_denied)
  // 绑定确实还在：剥证失败后，宽松校验器仍无法续期（若被清空，renew 会跳过校验器）
  let mut renew_after_strip_denied = false
  try {
    let _ = @registry.TokenRegistry::renew(reg, urn, HsImpostor::{ }, now=0L)
  } catch {
    CredentialDenied(_) => renew_after_strip_denied = true
    _ => ()
  }
  assert_true(renew_after_strip_denied)
  // 策略开关：require_credential=true 时，未携带 cai_ref 的节点不得注册
  let bare_reg = @registry.TokenRegistry::new()
  let mut bare_denied = false
  try {
    let _ = @registry.TokenRegistry::register(
      bare_reg,
      base,
      HsAccept::{ },
      require_credential=true,
    )
  } catch {
    CredentialDenied(_) => bare_denied = true
    _ => ()
  }
  assert_true(bare_denied)
  // 默认（false）保持向后兼容：无凭证节点仍可注册
  let _ = @registry.TokenRegistry::register(bare_reg, base, HsAccept::{ }) catch {
    _ => panic()
  }
  assert_true(@registry.TokenRegistry::is_registered(bare_reg, urn))
}

///|
test "assertion: clock skew tolerance is applied to expiry only" {
  let urn = "urn:agent:skew"
  let reg = hs_registry(urn)
  let a = hs_issue(reg, urn)
  assert_eq(a.expires_at(), 10L)
  // 无容忍：now=11 已过期
  assert_false(
    @registry.TokenRegistry::check_assertion(reg, a, HsSigner::{ }, now=11L)
    is Ok(_),
  )
  // skew=5：now-5=6 <= 10，仍在有效窗口
  assert_true(
    @registry.TokenRegistry::check_assertion(
      reg,
      a,
      HsSigner::{ },
      now=11L,
      skew=5L,
    )
    is Ok(_),
  )
  // 容忍有上界：now-5=21 > 10 依然拒绝
  assert_true(
    @registry.TokenRegistry::check_assertion(
      reg,
      a,
      HsSigner::{ },
      now=21L,
      skew=5L,
    )
    is Err(_),
  )
  // 授权路径同样吃 skew
  assert_true(
    @registry.TokenRegistry::authorize_session(
      reg,
      a,
      HsSigner::{ },
      "sess-h",
      now=13L,
      skew=5L,
    ),
  )
}

///|
test "assertion: nonce table purges expired entries without weakening replay guard" {
  let urn = "urn:agent:purge"
  let reg = hs_registry(urn)
  assert_eq(@registry.TokenRegistry::nonce_count(reg), 0)
  let a = hs_issue(reg, urn)
  assert_true(
    @registry.TokenRegistry::authorize_session(
      reg,
      a,
      HsSigner::{ },
      "sess-h",
      now=2L,
    ),
  )
  assert_eq(@registry.TokenRegistry::nonce_count(reg), 1)
  // 容忍窗口内的重放：skew 只应放宽过期判定，不得把已消耗的 nonce 提前清掉
  assert_false(
    @registry.TokenRegistry::authorize_session(
      reg,
      a,
      HsSigner::{ },
      "sess-h",
      now=11L,
      skew=5L,
    ),
  )
  assert_eq(@registry.TokenRegistry::nonce_count(reg), 1)
  // 未到期前清理不掉（重放保护仍在）
  assert_eq(@registry.TokenRegistry::purge_nonces(reg, now=0L), 0)
  assert_eq(@registry.TokenRegistry::nonce_count(reg), 1)
  assert_false(
    @registry.TokenRegistry::authorize_session(
      reg,
      a,
      HsSigner::{ },
      "sess-h",
      now=0L,
    ),
  )
  // 过期后清理：条目释放，但过期断言本身仍被 Expired 拒绝（不是 Replayed）
  assert_eq(@registry.TokenRegistry::purge_nonces(reg, now=11L), 1)
  assert_eq(@registry.TokenRegistry::nonce_count(reg), 0)
  assert_eq(
    @registry.TokenRegistry::diagnose_assertion(
      reg,
      a,
      HsSigner::{ },
      "sess-h",
      now=11L,
    ),
    Err(Expired),
  )
  // 授权时的自动清理：第二枚断言的授权会把第一枚的过期 nonce 带走
  let b = hs_issue(reg, urn, ttl=90L)
  assert_true(
    @registry.TokenRegistry::authorize_session(
      reg,
      b,
      HsSigner::{ },
      "sess-h",
      now=11L,
    ),
  )
  assert_eq(@registry.TokenRegistry::nonce_count(reg), 1)
  let c = @registry.TokenRegistry::issue_assertion(
    reg,
    urn,
    "cai:ok",
    HsAccept::{ },
    HsSigner::{ },
    session_id="sess-h",
    now=100L,
    ttl=10L,
  )
  assert_true(
    @registry.TokenRegistry::authorize_session(
      reg,
      c,
      HsSigner::{ },
      "sess-h",
      now=100L,
    ),
  )
  assert_eq(@registry.TokenRegistry::nonce_count(reg), 1)
}

///|
test "assertion: epoch saturation is observable and never wraps" {
  let urn = "urn:agent:epoch"
  let reg = hs_registry(urn)
  assert_false(@registry.TokenRegistry::epoch_exhausted(reg, urn))
  assert_eq(@registry.TokenRegistry::assertion_epoch_of(reg, urn), Some(0))
  let _ = @registry.TokenRegistry::lock(reg, urn) catch { _ => panic() }
  assert_eq(@registry.TokenRegistry::assertion_epoch_of(reg, urn), Some(1))
  assert_false(@registry.TokenRegistry::epoch_exhausted(reg, urn))
  assert_false(
    @registry.TokenRegistry::epoch_exhausted(reg, "urn:agent:absent"),
  )
  // 注销后重新注册（同一 URN）：上一轮注册签发的断言不得复活
  let urn_r = "urn:agent:re-register"
  let reg_r = hs_registry(urn_r)
  let old = hs_issue(reg_r, urn_r)
  let _ = @registry.TokenRegistry::unregister(reg_r, urn_r) catch {
    _ => panic()
  }
  let _ = @registry.TokenRegistry::register(reg_r, hs_node(urn_r), HsAccept::{ }) catch {
    _ => panic()
  }
  assert_false(
    @registry.TokenRegistry::authorize_session(
      reg_r,
      old,
      HsSigner::{ },
      "sess-h",
      now=1L,
    ),
  )
  assert_eq(
    @registry.TokenRegistry::diagnose_assertion(
      reg_r,
      old,
      HsSigner::{ },
      "sess-h",
      now=1L,
    ),
    Err(StaleEpoch),
  )
}

///|
test "assertion: iss/aud binding upgrades claims to @2 and is enforced fail-closed" {
  let urn = "urn:agent:bind"
  let reg = hs_registry(urn)
  let iss = "urn:tool:issuer"
  let aud = "urn:agent:aud"
  let a = @registry.TokenRegistry::issue_assertion(
    reg,
    urn,
    "cai:ok",
    HsAccept::{ },
    HsSigner::{ },
    session_id="sess-b",
    now=0L,
    ttl=10L,
    issuer=iss,
    audience=aud,
  )
  assert_eq(a.claims_version(), 2)
  assert_true(a.claims().has_prefix("gbz185.3/assertion@2"))
  assert_true(a.claims().contains("iss=\{iss}"))
  assert_true(a.claims().contains("aud=\{aud}"))
  // GB/Z 185.3 §9.2 c)2：断言内容含明确的鉴别结果，且结果进签名范围
  assert_true(a.claims().has_suffix("result=success"))
  assert_eq(a.issuer(), iss)
  assert_eq(a.audience(), aud)
  // 匹配即放行
  assert_true(
    @registry.TokenRegistry::authorize_session(
      reg,
      a,
      HsSigner::{ },
      "sess-b",
      now=1L,
      issuer=iss,
      audience=aud,
    ),
  )
  // 受众不符 / 未声明受众：一律拒绝（fail-closed，不做"未声明就跳过"）
  let b = @registry.TokenRegistry::issue_assertion(
    reg,
    urn,
    "cai:ok",
    HsAccept::{ },
    HsSigner::{ },
    session_id="sess-b",
    now=0L,
    ttl=10L,
    issuer=iss,
    audience=aud,
  ) catch {
    _ => panic()
  }
  assert_eq(
    @registry.TokenRegistry::diagnose_assertion(
      reg,
      b,
      HsSigner::{ },
      "sess-b",
      now=1L,
      issuer=iss,
      audience="urn:agent:other",
    ),
    Err(AudienceMismatch),
  )
  assert_eq(
    @registry.TokenRegistry::diagnose_assertion(
      reg,
      b,
      HsSigner::{ },
      "sess-b",
      now=1L,
      issuer=iss,
    ),
    Err(AudienceMismatch),
  )
  // 签发方不符
  assert_eq(
    @registry.TokenRegistry::diagnose_assertion(
      reg,
      b,
      HsSigner::{ },
      "sess-b",
      now=1L,
      issuer="urn:tool:other",
      audience=aud,
    ),
    Err(IssuerMismatch),
  )
  // 授权路径同判：不匹配不消耗 nonce，也不放行
  assert_false(
    @registry.TokenRegistry::authorize_session(
      reg,
      b,
      HsSigner::{ },
      "sess-b",
      now=1L,
      issuer=iss,
      audience="urn:agent:other",
    ),
  )
}

///|
test "assertion: unbound assertions keep byte-identical @1 claims" {
  let urn = "urn:agent:legacy"
  let reg = hs_registry(urn)
  let a = hs_issue(reg, urn)
  assert_eq(a.claims_version(), 1)
  assert_true(a.claims().has_prefix("gbz185.3/assertion@1"))
  assert_false(a.claims().contains("iss="))
  assert_false(a.claims().contains("aud="))
  assert_eq(a.issuer(), "")
  assert_eq(a.audience(), "")
  // 老口径调用方（不传 issuer/audience）照旧可用
  assert_true(
    @registry.TokenRegistry::authorize_session(
      reg,
      a,
      HsSigner::{ },
      "sess-h",
      now=2L,
    ),
  )
}

///|
/// 无时钟（`now` 取默认 0）不得等于「永不过期」：带有效期的断言在没有时钟时一律判 `Expired`，
/// 给出时钟后同一断言照常通过。
test "assertion: missing clock never means no expiry" {
  let urn = "urn:agent:no-clock"
  let reg = hs_registry(urn)
  let a = hs_issue(reg, urn, ttl=10L)
  assert_eq(
    @registry.TokenRegistry::check_assertion(reg, a, HsSigner::{ }),
    Err(Expired),
  )
  assert_false(
    @registry.TokenRegistry::authorize_session(reg, a, HsSigner::{ }, "sess-h"),
  )
  assert_eq(
    @registry.TokenRegistry::check_assertion(reg, a, HsSigner::{ }, now=2L),
    Ok(()),
  )
  assert_true(
    @registry.TokenRegistry::authorize_session(
      reg,
      a,
      HsSigner::{ },
      "sess-h",
      now=2L,
    ),
  )
}

///|
test "assertion: 未注册主体判 UnknownSubject（不是放行）" {
  let urn = "urn:agent:h-unknown-subject"
  let reg = hs_registry(urn)
  let a = hs_issue(reg, urn, ttl=90L)
  let _ = @registry.TokenRegistry::unregister(reg, urn) catch { _ => panic() }
  let r = @registry.TokenRegistry::check_assertion(
    reg,
    a,
    HsSigner::{ },
    now=2L,
  )
  assert_true(r is Err(UnknownSubject))
}

///|
test "authorize_session: 未注册主体直接拒（UnknownAgent，不退化为静默 false）" {
  let urn = "urn:agent:h-gone"
  let reg = hs_registry(urn)
  let a = hs_issue(reg, urn, ttl=90L)
  let _ = @registry.TokenRegistry::unregister(reg, urn) catch { _ => panic() }
  let raised = try {
    let _ = @registry.TokenRegistry::authorize_session(
      reg,
      a,
      HsSigner::{ },
      "sess-h",
      now=2L,
    )
    false
  } catch {
    UnknownAgent(_) => true
    _ => false
  }
  assert_true(raised)
}

///|
test "diagnose: 有效断言返回 Ok 且不消耗 nonce，随后仍可正式授权" {
  let urn = "urn:agent:h-diag"
  let reg = hs_registry(urn)
  let a = hs_issue(reg, urn, ttl=90L)
  let d1 = @registry.TokenRegistry::diagnose_assertion(
    reg,
    a,
    HsSigner::{ },
    "sess-h",
    now=2L,
  )
  assert_true(d1 is Ok(_))
  assert_eq(@registry.TokenRegistry::nonce_count(reg), 0)
  let d2 = @registry.TokenRegistry::diagnose_assertion(
    reg,
    a,
    HsSigner::{ },
    "sess-h",
    now=2L,
  )
  assert_true(d2 is Ok(_))
  assert_true(
    @registry.TokenRegistry::authorize_session(
      reg,
      a,
      HsSigner::{ },
      "sess-h",
      now=2L,
    ),
  )
}

///|
/// 未来签发（0.11.0）：`iat` 晚于「现在 + skew」的断言是**还没生效**的断言。
/// 不判这一条，等于允许「把 iat 往后拨」来延长实际可用窗口。
test "assertion: iat 在未来判 NotYetValid，给足 skew 才放行" {
  let reg = hs_registry("urn:agent:future")
  let a = @registry.TokenRegistry::issue_assertion(
    reg,
    "urn:agent:future",
    "cai:ok",
    HsAccept::{ },
    HsSigner::{ },
    session_id="sess-h",
    now=1000L,
    ttl=300L,
  ) catch {
    _ => panic()
  }
  // 现在只有 100，断言却在 1000 签发 → 还没生效
  assert_true(
    @registry.TokenRegistry::check_assertion(reg, a, HsSigner::{ }, now=100L)
    is Err(NotYetValid),
  )
  // 时钟容忍足够（skew=900）时，1000-900=100 <= 100 放行
  assert_true(
    @registry.TokenRegistry::check_assertion(
      reg,
      a,
      HsSigner::{ },
      now=100L,
      skew=900L,
    )
    is Ok(_),
  )
  // 到达签发时刻即生效
  assert_true(
    @registry.TokenRegistry::check_assertion(reg, a, HsSigner::{ }, now=1000L)
    is Ok(_),
  )
}

///|
/// 签发侧同样不得把有效期落在哨兵 0 上：校验侧把 `expires_at == 0` 读作「不限时」，
/// 而「无时钟即拒」那条守卫在 `expires_at == 0` 时整段跳过——两个缺口会叠在一起。
/// `now + ttl` 恰好落在 0 上（如 `now=-300, ttl=300`）就必须拒绝，不能签出一张
/// 不设上限的断言。委托签发侧在 0.10.0 已补同型守卫，这里补齐断言侧。
test "assertion: 签发侧拒绝落在哨兵 0 上的有效期（与委托侧同型）" {
  let urn = "urn:agent:sentinel-zero"
  let reg = hs_registry(urn)
  let mut denied = false
  try {
    let _ = @registry.TokenRegistry::issue_assertion(
      reg,
      urn,
      "cai:ok",
      HsAccept::{ },
      HsSigner::{ },
      session_id="sess-h",
      now=-300L,
      ttl=300L,
    )
    panic()
  } catch {
    CredentialDenied(u) => {
      assert_eq(u, urn)
      denied = true
    }
    _ => panic()
  }
  assert_true(denied)
  // 否定臂：恰好落在 1 上（不撞哨兵）必须照常签发，且有效期确实是 1 而不是 0。
  let ok = @registry.TokenRegistry::issue_assertion(
    reg,
    urn,
    "cai:ok",
    HsAccept::{ },
    HsSigner::{ },
    session_id="sess-h",
    now=-299L,
    ttl=300L,
  )
  assert_eq(@registry.AuthAssertion::expires_at(ok), 1L)
  // 该断言在正时钟下立即过期：说明它没有退化成「不限时」。
  assert_eq(
    @registry.TokenRegistry::check_assertion(reg, ok, HsSigner::{ }, now=2L),
    Err(Expired),
  )
}
