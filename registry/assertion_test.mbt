// GB/Z 185.3 §9 身份鉴别断言：过程凭证验证 → 断言签发 → 会话授权衔接（黑盒测试）。
// Authentication assertion tests: credential verification, issuance, session binding,
// validity window, single-use nonce, revocation epoch.

///|
/// 拒绝一切签名的签名器：模拟断言被篡改 / 校验方密钥错配
struct Forged {}

///|
impl @registry.AssertionSigner for Forged with fn sign(_self, claims) {
  "mac:" + claims
}

///|
impl @registry.AssertionSigner for Forged with fn verify(_self, _claims, _mac) {
  false
}

///|
struct AcceptAll9 {}

///|
impl @registry.CAIVerifier for AcceptAll9 with fn verify(_self, _cai, subject) {
  Some(@registry.CredentialVerdict::new(subject_urn=subject))
}

///|
struct DenyAll9 {}

///|
impl @registry.CAIVerifier for DenyAll9 with fn verify(_self, _cai, _subject) {
  None
}

///|
/// 确定性签名器：`mac = "mac:" + 规范串`（测试用，非密码学实现）
struct PrefixSigner {}

///|
impl @registry.AssertionSigner for PrefixSigner with fn sign(_self, claims) {
  "mac:" + claims
}

///|
impl @registry.AssertionSigner for PrefixSigner with fn verify(
  _self,
  claims,
  mac,
) {
  mac == "mac:" + claims
}

///|
fn node9(urn : String) -> @discovery.AgentNode {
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
fn registry9(urn : String) -> @registry.TokenRegistry {
  let reg = @registry.TokenRegistry::new()
  let _ = @registry.TokenRegistry::register(reg, node9(urn), AcceptAll9::{ }) catch {
    _ => panic()
  }
  reg
}

///|
/// 签发 → 会话授权：正例（过程凭证通过、会话一致、未过期、首次使用）
test "assertion: issue then authorize session (GB/Z 185.3 §9)" {
  let urn = "urn:agent:assert"
  let reg = registry9(urn)
  let a = @registry.TokenRegistry::issue_assertion(
    reg,
    urn,
    "cai:ok",
    AcceptAll9::{ },
    PrefixSigner::{ },
    session_id="sess-1",
    now=1000L,
    ttl=300L,
  )
  assert_eq(a.subject_urn(), urn)
  assert_eq(a.session_id(), "sess-1")
  assert_eq(a.expires_at(), 1300L)
  assert_false(a.is_expired(now=1000L))
  assert_true(a.claims().contains("subject=\{urn}"))
  assert_true(
    @registry.TokenRegistry::authorize_session(
      reg,
      a,
      PrefixSigner::{ },
      "sess-1",
      now=1001L,
    ),
  )
  assert_eq(@registry.TokenRegistry::consumed_nonce_count(reg), 1)
}

///|
/// 过程凭证验证失败 → 不签发（§9 第一段）
test "assertion: credential denied blocks issuance" {
  let urn = "urn:agent:deny"
  let reg = registry9(urn)
  let denied = try {
    let _ = @registry.TokenRegistry::issue_assertion(
      reg,
      urn,
      "cai:bad",
      DenyAll9::{ },
      PrefixSigner::{ },
      session_id="s",
      now=1L,
    )
    false
  } catch {
    CredentialDenied(_) => true
    _ => false
  }
  assert_true(denied)
  // 拒绝留下审计事件，且未产生断言
  let events = @registry.TokenRegistry::events(reg)
  let mut denied_events = 0
  for e in events {
    if e is AuthenticationDenied(_) {
      denied_events += 1
    }
  }
  assert_eq(denied_events, 1)
}

///|
/// 断言有效期：过期即拒绝授权（含边界时刻有效）
test "assertion: validity window enforced at boundary" {
  let urn = "urn:agent:ttl"
  let reg = registry9(urn)
  let a = @registry.TokenRegistry::issue_assertion(
    reg,
    urn,
    "cai",
    AcceptAll9::{ },
    PrefixSigner::{ },
    session_id="s",
    now=100L,
    ttl=50L,
  )
  assert_true(
    @registry.TokenRegistry::authorize_session(
      reg,
      a,
      PrefixSigner::{ },
      "s",
      now=150L,
    ),
  )
  let reg2 = registry9(urn)
  let b = @registry.TokenRegistry::issue_assertion(
    reg2,
    urn,
    "cai",
    AcceptAll9::{ },
    PrefixSigner::{ },
    session_id="s",
    now=100L,
    ttl=50L,
  )
  assert_false(
    @registry.TokenRegistry::authorize_session(
      reg2,
      b,
      PrefixSigner::{ },
      "s",
      now=151L,
    ),
  )
  assert_eq(
    @registry.TokenRegistry::diagnose_assertion(
      reg2,
      b,
      PrefixSigner::{ },
      "s",
      now=151L,
    ),
    Err(Expired),
  )
}

///|
/// 会话绑定：断言只能用于签发时指定的会话（§9 第三段）
test "assertion: session binding rejects other sessions" {
  let urn = "urn:agent:bind"
  let reg = registry9(urn)
  let a = @registry.TokenRegistry::issue_assertion(
    reg,
    urn,
    "cai",
    AcceptAll9::{ },
    PrefixSigner::{ },
    session_id="sess-A",
    now=1L,
  )
  assert_false(
    @registry.TokenRegistry::authorize_session(
      reg,
      a,
      PrefixSigner::{ },
      "sess-B",
      now=2L,
    ),
  )
  assert_eq(
    @registry.TokenRegistry::diagnose_assertion(
      reg,
      a,
      PrefixSigner::{ },
      "sess-B",
      now=2L,
    ),
    Err(SessionMismatch),
  )
  // 被拒的断言未被消耗，仍可用于正确会话
  assert_true(
    @registry.TokenRegistry::authorize_session(
      reg,
      a,
      PrefixSigner::{ },
      "sess-A",
      now=2L,
    ),
  )
}

///|
/// 重放防护：同一断言第二次授权被拒（单次 nonce）
test "assertion: nonce is single-use (replay rejected)" {
  let urn = "urn:agent:replay"
  let reg = registry9(urn)
  let a = @registry.TokenRegistry::issue_assertion(
    reg,
    urn,
    "cai",
    AcceptAll9::{ },
    PrefixSigner::{ },
    session_id="s",
    now=1L,
  )
  assert_true(
    @registry.TokenRegistry::authorize_session(
      reg,
      a,
      PrefixSigner::{ },
      "s",
      now=2L,
    ),
  )
  assert_false(
    @registry.TokenRegistry::authorize_session(
      reg,
      a,
      PrefixSigner::{ },
      "s",
      now=3L,
    ),
  )
  assert_eq(
    @registry.TokenRegistry::diagnose_assertion(
      reg,
      a,
      PrefixSigner::{ },
      "s",
      now=3L,
    ),
    Err(Replayed),
  )
  assert_eq(@registry.TokenRegistry::consumed_nonce_count(reg), 1)
}

///|
/// 篡改：任一字段变更都会破坏签名
test "assertion: tampered claims break signature" {
  let urn = "urn:agent:tamper"
  let reg = registry9(urn)
  let a = @registry.TokenRegistry::issue_assertion(
    reg,
    urn,
    "cai",
    AcceptAll9::{ },
    PrefixSigner::{ },
    session_id="s",
    now=1L,
  )
  assert_false(
    @registry.TokenRegistry::authorize_session(reg, a, Forged::{ }, "s", now=2L),
  )
  assert_eq(
    @registry.TokenRegistry::diagnose_assertion(
      reg,
      a,
      Forged::{ },
      "s",
      now=2L,
    ),
    Err(BadSignature),
  )
}

///|
/// 生命周期衔接：锁定 / 注销后，已签发断言立即失效（epoch 前进）
test "assertion: lock and revoke invalidate outstanding assertions" {
  let urn = "urn:agent:epoch"
  let reg = registry9(urn)
  let a = @registry.TokenRegistry::issue_assertion(
    reg,
    urn,
    "cai",
    AcceptAll9::{ },
    PrefixSigner::{ },
    session_id="s",
    now=1L,
  )
  assert_eq(@registry.TokenRegistry::assertion_epoch_of(reg, urn), Some(0))
  @registry.TokenRegistry::lock(reg, urn, reason="suspend") catch {
    _ => panic()
  }
  assert_eq(@registry.TokenRegistry::assertion_epoch_of(reg, urn), Some(1))
  assert_eq(
    @registry.TokenRegistry::diagnose_assertion(
      reg,
      a,
      PrefixSigner::{ },
      "s",
      now=2L,
    ),
    Err(SubjectNotActive),
  )
  // 解锁后主体恢复 Active，但旧断言的世代已经落后 → 仍需重新签发
  @registry.TokenRegistry::unlock(reg, urn, reason="restore") catch {
    _ => panic()
  }
  assert_eq(
    @registry.TokenRegistry::diagnose_assertion(
      reg,
      a,
      PrefixSigner::{ },
      "s",
      now=3L,
    ),
    Err(StaleEpoch),
  )
  let fresh = @registry.TokenRegistry::issue_assertion(
    reg,
    urn,
    "cai",
    AcceptAll9::{ },
    PrefixSigner::{ },
    session_id="s",
    now=4L,
  )
  assert_true(
    @registry.TokenRegistry::authorize_session(
      reg,
      fresh,
      PrefixSigner::{ },
      "s",
      now=5L,
    ),
  )
}

///|
/// 主体不存在 / 未激活：签发即拒绝（不产生断言）
test "assertion: issuance requires registered active subject" {
  let reg = @registry.TokenRegistry::new()
  let unknown = try {
    let _ = @registry.TokenRegistry::issue_assertion(
      reg,
      "urn:agent:none",
      "cai",
      AcceptAll9::{ },
      PrefixSigner::{ },
      session_id="s",
    )
    false
  } catch {
    UnknownAgent(_) => true
    _ => false
  }
  assert_true(unknown)
  let urn = "urn:agent:inactive"
  let reg2 = registry9(urn)
  @registry.TokenRegistry::revoke(reg2, urn) catch {
    _ => panic()
  }
  let inactive = try {
    let _ = @registry.TokenRegistry::issue_assertion(
      reg2,
      urn,
      "cai",
      AcceptAll9::{ },
      PrefixSigner::{ },
      session_id="s",
    )
    false
  } catch {
    NotActive(_) => true
    _ => false
  }
  assert_true(inactive)
}

///|
/// 非法 ttl（<=0）拒绝签发：断言必须有界
test "assertion: non-positive ttl rejected" {
  let urn = "urn:agent:ttl0"
  let reg = registry9(urn)
  let rejected = try {
    let _ = @registry.TokenRegistry::issue_assertion(
      reg,
      urn,
      "cai",
      AcceptAll9::{ },
      PrefixSigner::{ },
      session_id="s",
      now=1L,
      ttl=0L,
    )
    false
  } catch {
    CredentialDenied(_) => true
    _ => false
  }
  assert_true(rejected)
}

///|
/// 凭证已过期的主体不能签发断言（§7 生命周期 × §9 衔接）
test "assertion: expired credential blocks issuance" {
  let urn = "urn:agent:expcred"
  let reg = @registry.TokenRegistry::new()
  let _ = @registry.TokenRegistry::register_with_validity(
    reg,
    node9(urn),
    AcceptAll9::{ },
    now=10L,
    validity=5L,
  ) catch {
    _ => panic()
  }
  let blocked = try {
    let _ = @registry.TokenRegistry::issue_assertion(
      reg,
      urn,
      "cai",
      AcceptAll9::{ },
      PrefixSigner::{ },
      session_id="s",
      now=100L,
    )
    false
  } catch {
    CredentialExpired(_) => true
    _ => false
  }
  assert_true(blocked)
}

///|
test "assertion: is_expired 缺时钟不放行带到期时刻的断言" {
  let urn = "urn:agent:assert"
  let reg = registry9(urn)
  let a = @registry.TokenRegistry::issue_assertion(
    reg,
    urn,
    "cai:ok",
    AcceptAll9::{ },
    PrefixSigner::{ },
    session_id="sess-1",
    now=1000L,
    ttl=300L,
  )
  assert_true(a.is_expired(now=0L))
  assert_true(a.is_expired(now=-1L))
  assert_false(a.is_expired(now=1300L))
  assert_true(a.is_expired(now=1301L))
}
