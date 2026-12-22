// registry 世代墓碑的饱和语义（白盒，0.13.4）：
// 墓碑是本 URN 上次注销时的 epoch，重新注册从墓碑 +1 起算；
// 到达 Int32 上限后必须停在原地（fail-closed：epoch_exhausted 恒真），
// 不能回绕——回绕会让上一轮注销前签发的断言重新有效。

///|
struct WbAccept {}

///|
impl CAIVerifier for WbAccept with fn verify(_self, _cai, subject) {
  Some(CredentialVerdict::new(subject_urn=subject))
}

///|
struct WbSigner {}

///|
impl AssertionSigner for WbSigner with fn sign(_self, claims) {
  "mac:" + claims
}

///|
impl AssertionSigner for WbSigner with fn verify(_self, claims, mac) {
  mac == "mac:" + claims
}

///|
fn wb_node(urn : String) -> @discovery.AgentNode {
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
fn wb_epoch(reg : TokenRegistry, urn : String) -> Int32 {
  match reg.entries.get(urn) {
    Some(e) => e.auth_epoch
    None => -1
  }
}

///|
test "epoch tombstone saturates at int32 max instead of wrapping" {
  let reg = TokenRegistry::new()
  let urn = "urn:agent:wb_sat"
  let _ = reg.register(wb_node(urn), WbAccept::{ }) catch { _ => panic() }
  reg.epoch_tombstones[urn] = 2147483647
  let _ = reg.entries.remove(urn)
  let _ = reg.register(wb_node(urn), WbAccept::{ }) catch { _ => panic() }
  // 饱和：停在上限，且对外可见为「世代耗尽」
  assert_eq(wb_epoch(reg, urn), 2147483647)
  assert_true(reg.epoch_exhausted(urn))
}

///|
test "epoch tombstone below the ceiling advances by one" {
  let reg = TokenRegistry::new()
  let urn = "urn:agent:wb_step"
  let _ = reg.register(wb_node(urn), WbAccept::{ }) catch { _ => panic() }
  reg.epoch_tombstones[urn] = 7
  let _ = reg.entries.remove(urn)
  let _ = reg.register(wb_node(urn), WbAccept::{ }) catch { _ => panic() }
  assert_eq(wb_epoch(reg, urn), 8)
  assert_false(reg.epoch_exhausted(urn))
}

///|
test "epoch tombstone is per urn and does not leak across subjects" {
  let reg = TokenRegistry::new()
  let a = "urn:agent:wb_a"
  let b = "urn:agent:wb_b"
  let _ = reg.register(wb_node(a), WbAccept::{ }) catch { _ => panic() }
  let _ = reg.unregister(a) catch { _ => panic() }
  let _ = reg.register(wb_node(b), WbAccept::{ }) catch { _ => panic() }
  // b 的世代不受 a 的注销影响（墓碑逐 URN 记录）
  assert_eq(wb_epoch(reg, b), 0)
}

///|
test "saturated epoch rejects any assertion as stale" {
  let reg = TokenRegistry::new()
  let urn = "urn:agent:wb_stale"
  let _ = reg.register(wb_node(urn), WbAccept::{ }) catch { _ => panic() }
  reg.epoch_tombstones[urn] = 2147483647
  let _ = reg.entries.remove(urn)
  let _ = reg.register(wb_node(urn), WbAccept::{ }) catch { _ => panic() }
  assert_true(reg.epoch_exhausted(urn))
  // 饱和世代上签出的断言一律 StaleEpoch（fail-closed），而不是「世代相等就放行」
  let signer = WbSigner::{ }
  let a = reg.issue_assertion(
    urn,
    "cai:abc",
    WbAccept::{ },
    signer,
    session_id="s-sat",
    now=100L,
    ttl=50L,
  ) catch {
    _ => panic()
  }
  match reg.check_assertion(a, signer, now=120L) {
    Ok(_) => panic()
    Err(e) => assert_true(e is StaleEpoch)
  }
}

///|
/// 委托链体校验的「重算串不一致」臂（0.13.5）：只改 claims、mac 保持原样，
/// 必须在验签之前就被 check_link_body 拒成 DelegationBadSignature，
/// 不能因为 mac 仍然对得上旧 claims 而放行。
struct WbRing {}

///|
impl DelegationKeyRing for WbRing with fn verify_hop(
  _self,
  delegator,
  claims,
  mac,
) {
  if delegator == "urn:agent:wb_root" {
    Some(AssertionSigner::verify(WbSigner::{ }, claims, mac))
  } else {
    None
  }
}

///|
test "delegation: claims 被篡改的一跳在链校验里按坏签名拒绝" {
  let link = issue_delegation(
    "urn:agent:wb_root",
    "urn:agent:wb_leaf",
    ["cap:read"],
    WbSigner::{ },
    now=10L,
    ttl=100L,
  )
  let tampered : DelegationLink = {
    delegator: link.delegator,
    delegatee: link.delegatee,
    scope: link.scope,
    issued_at: link.issued_at,
    expires_at: link.expires_at,
    claims: link.claims + "x",
    mac: link.mac,
  }
  assert_eq(
    verify_delegation_chain_bound(
      "urn:agent:wb_root",
      "urn:agent:wb_leaf",
      [tampered],
      WbRing::{ },
      now=20L,
    ),
    Err(DelegationBadSignature),
  )
  // 正向对照：同一跳未篡改时通过，证明拒绝点确实在 claims 一致性上
  assert_eq(
    verify_delegation_chain_bound(
      "urn:agent:wb_root",
      "urn:agent:wb_leaf",
      [link],
      WbRing::{ },
      now=20L,
    ),
    Ok(["cap:read"]),
  )
}

///|
test "failed registration returns serials and exhaustion stops advancing seq" {
  let reg = TokenRegistry::new(max_entries=4, aic_serial_max=2)
  let a = reg.register(wb_node("urn:agent:wb_seq_a"), WbAccept::{ }) catch {
    _ => panic()
  }
  assert_eq(reg.seq, 1)
  assert_true(a.has_suffix(".1"))
  // 重复注册失败不得消耗序号
  try {
    let _ = reg.register(wb_node("urn:agent:wb_seq_a"), WbAccept::{ })
    panic()
  } catch {
    AlreadyRegistered(_) => ()
    _ => panic()
  }
  assert_eq(reg.seq, 1)
  // 凭证拒绝失败不得消耗序号（require_credential but no cai_ref）
  try {
    let _ = reg.register_with_validity(
      wb_node("urn:agent:wb_seq_cred"),
      WbAccept::{ },
      now=1L,
      validity=10L,
      require_credential=true,
    )
    panic()
  } catch {
    CredentialDenied(_) => ()
    _ => panic()
  }
  assert_eq(reg.seq, 1)
  // 下一个成功注册拿到第二个号
  let b = reg.register(wb_node("urn:agent:wb_seq_b"), WbAccept::{ }) catch {
    _ => panic()
  }
  assert_true(b.has_suffix(".2"))
  assert_eq(reg.seq, 2)
  // 序号耗尽时失败不推进 seq，且报的是耗尽而不是 AIC 冲突
  let mut exhausted = false
  try {
    let _ = reg.register(wb_node("urn:agent:wb_seq_c"), WbAccept::{ })
    panic()
  } catch {
    InvalidAic(msg) => exhausted = msg.contains("serial space exhausted")
    _ => panic()
  }
  assert_true(exhausted)
  assert_eq(reg.seq, 2)
}

///|
test "assertion sequence saturates and rejects instead of wrapping" {
  let reg = TokenRegistry::new()
  let urn = "urn:agent:wb_seq"
  let _ = reg.register(wb_node(urn), WbAccept::{ }) catch { _ => panic() }
  reg.assertion_seq = 2147483647
  let mut rejected = false
  try {
    let _ = reg.issue_assertion(
      urn,
      "cai:seq",
      WbAccept::{ },
      WbSigner::{ },
      session_id="s-seq",
      now=100L,
      ttl=10L,
    )
    panic()
  } catch {
    CredentialDenied(_) => rejected = true
    _ => panic()
  }
  assert_true(rejected)
}

///|
test "serial rolls back when admit rejects an AIC collision" {
  let reg = TokenRegistry::new(max_entries=4, aic_serial_max=2)
  let ext_urn = "urn:agent:wb_collide_ext"
  reg.register_with_aic(
    wb_node(ext_urn),
    WbAccept::{ },
    aic="1.2.156.3088.1.1.1.1",
  ) catch {
    _ => panic()
  }
  // 自动分配撞上外部码：admit 拒绝后必须退回序号
  try {
    let _ = reg.register(wb_node("urn:agent:wb_collide_new"), WbAccept::{ })
    panic()
  } catch {
    InvalidAic(msg) => assert_true(msg.contains("already bound"))
    _ => panic()
  }
  assert_eq(reg.seq, 0)
  // 外部条目注销后，同一序号可再次分配且不跳号
  reg.unregister(ext_urn) catch {
    _ => panic()
  }
  let aic = reg.register(wb_node("urn:agent:wb_collide_new"), WbAccept::{ }) catch {
    _ => panic()
  }
  assert_true(aic.has_suffix(".1"))
}
