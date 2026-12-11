// GB/Z 185.3 §9 端到端测试：过程凭证 → SM2 签名断言 → 会话授权（黑盒测试）。
// End-to-end tests: a process credential gates an SM2-signed assertion that authorizes a session.

///|
test "sm2 assertion: issue, authorize, then reject replay" {
  let urn = "urn:agent:sm2"
  let reg = @sm2_assertion.demo_registry(urn)
  let signer = @sm2_assertion.demo_signer()
  let cred = @sm2_assertion.DemoCredential::for_subject(urn)
  let pem = @sm2_assertion.demo_ca_pem(urn)
  let a = @registry.TokenRegistry::issue_assertion(
    reg,
    urn,
    pem,
    cred,
    signer,
    session_id="sess-sm2",
    now=1000L,
    ttl=300L,
  )
  assert_eq(a.mac().length(), 128)
  // 凭证指纹已进断言（@4），会话授权必须出示同一份凭证
  assert_eq(a.claims_version(), 4)
  assert_true(a.claims().contains("cred=" + a.credential_fingerprint()))
  assert_true(
    @registry.TokenRegistry::authorize_session(
      reg,
      a,
      signer,
      "sess-sm2",
      now=1001L,
      credential=a.credential_fingerprint(),
    ),
  )
  assert_false(
    @registry.TokenRegistry::authorize_session(
      reg,
      a,
      signer,
      "sess-sm2",
      now=1002L,
      credential=a.credential_fingerprint(),
    ),
  )
}

///|
test "sm2 assertion: credential for another subject cannot issue an assertion" {
  // 凭证 CN 是别人 → 校验器不给结论 → 签发侧拒绝（凭证与主体绑定）
  let urn = "urn:agent:sm2-binding"
  let reg = @sm2_assertion.demo_registry(urn)
  let signer = @sm2_assertion.demo_signer()
  let foreign = @sm2_assertion.DemoCredential::for_subject(
    "urn:agent:someone-else",
  )
  let pem = @sm2_assertion.demo_ca_pem("urn:agent:someone-else")
  let denied = try {
    let _ = @registry.TokenRegistry::issue_assertion(
      reg,
      urn,
      pem,
      foreign,
      signer,
      session_id="sess-binding",
      now=1000L,
    )
    false
  } catch {
    CredentialDenied(_) => true
    _ => false
  }
  assert_true(denied)
}

///|
test "sm2 assertion: another key cannot verify, diagnosed as BadSignature" {
  let urn = "urn:agent:sm2-forge"
  let reg = @sm2_assertion.demo_registry(urn)
  let signer = @sm2_assertion.demo_signer()
  let cred = @sm2_assertion.DemoCredential::for_subject(urn)
  let pem = @sm2_assertion.demo_ca_pem(urn)
  let a = @registry.TokenRegistry::issue_assertion(
    reg,
    urn,
    pem,
    cred,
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
      credential=a.credential_fingerprint(),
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
