// GB/Z 185.3 §9 端到端测试：SM2 签名断言 → 会话授权（黑盒测试）。
// End-to-end tests: an SM2-signed assertion authorizes a session.

///|
test "sm2 assertion: issue, authorize, then reject replay" {
  let urn = "urn:agent:sm2"
  let reg = @sm2_assertion.demo_registry(urn)
  let signer = @sm2_assertion.demo_signer()
  let a = @registry.TokenRegistry::issue_assertion(
    reg,
    urn,
    "cai:ok",
    @sm2_assertion.DemoCredential::new(),
    signer,
    session_id="sess-sm2",
    now=1000L,
    ttl=300L,
  )
  // 断言 mac 是 64 字节 SM2 签名的 hex（128 字符），不是前缀拼接
  assert_eq(a.mac().length(), 128)
  assert_true(
    @registry.TokenRegistry::authorize_session(
      reg,
      a,
      signer,
      "sess-sm2",
      now=1001L,
    ),
  )
  // nonce 已被消耗：重放同一断言被拒
  assert_false(
    @registry.TokenRegistry::authorize_session(
      reg,
      a,
      signer,
      "sess-sm2",
      now=1002L,
    ),
  )
}

///|
test "sm2 assertion: another key cannot verify, diagnosed as BadSignature" {
  let urn = "urn:agent:sm2-forge"
  let reg = @sm2_assertion.demo_registry(urn)
  let signer = @sm2_assertion.demo_signer()
  let a = @registry.TokenRegistry::issue_assertion(
    reg,
    urn,
    "cai:ok",
    @sm2_assertion.DemoCredential::new(),
    signer,
    session_id="sess-forge",
    now=1000L,
  )
  let rejected = match
    @registry.TokenRegistry::diagnose_assertion(
      reg,
      a,
      @sm2_assertion.other_key_signer(),
      "sess-forge",
      now=1001L,
    ) {
    Ok(_) => false
    Err(reason) => reason is BadSignature
  }
  assert_true(rejected)
}

///|
test "sm2 assertion: tampered claims fail the signature check" {
  let (ok, mac_len) = @sm2_assertion.run_section9_demo(
    "urn:agent:sm2-run", "sess-run",
  )
  assert_true(ok)
  assert_eq(mac_len, 128)
  let signer = @sm2_assertion.demo_signer()
  let claims = "gbz185.3/assertion@1\nsubject=urn:agent:sm2-run\nsession=sess-run"
  let mac = @registry.AssertionSigner::sign(signer, claims)
  assert_true(@registry.AssertionSigner::verify(signer, claims, mac))
  assert_false(@registry.AssertionSigner::verify(signer, claims + "x", mac))
}

///|
test "guarded chain: assertion verdict gates aip recv end to end" {
  let (authorized, received, revoked) = @sm2_assertion.run_guarded_chain(
    "urn:agent:guard", "urn:agent:peer", "sess-guard",
  )
  assert_true(authorized)
  assert_true(received)
  assert_true(revoked)
}
