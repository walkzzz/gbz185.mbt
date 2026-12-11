// 黑盒测试：只经由 examples/x509_anchor 的公开 API，验证「验链 → 主体绑定 → 断言绑定」。

///|
test "x509_anchor: chain verifies under its anchor and expires afterwards" {
  let cn = "urn:agent:root:ca"
  let pem = @x509_anchor.ca_pem(cn)
  assert_true(pem.length() > 200)
  assert_eq(@x509_anchor.verify_chain_pem(pem, pem) is Ok(_), true)
  assert_eq(
    @x509_anchor.verify_chain_pem(pem, pem, now=2100000000L) is Err(_),
    true,
  )
}

///|
test "x509_anchor: credential must attest exactly the subject being authenticated" {
  let urn = "urn:agent:xa:1"
  let cred = @x509_anchor.ca_pem(urn)
  // 锚集合同时含 CA 根与凭证本身：链验通过，剩下的唯一变量就是主体绑定
  let anchors = @x509_anchor.ca_pem("urn:agent:root:ca") + "\n" + cred
  let verifier = @x509_anchor.X509CredentialVerifier::new(anchors)
  assert_eq(@registry.CAIVerifier::verify(verifier, cred, urn) is Some(_), true)
  assert_eq(
    @registry.CAIVerifier::verify(verifier, cred, "urn:agent:other") is None,
    true,
  )
  assert_eq(
    @registry.CAIVerifier::verify(verifier, "not-a-pem", urn) is None,
    true,
  )
  // 凭证指纹可独立复算：断言的 @4 `cred=` 就是它
  assert_eq(@x509_anchor.credential_fingerprint(cred) is Some(_), true)
  assert_eq(@x509_anchor.credential_subject(cred), Some(urn))
}

///|
test "x509_anchor: demo_run shows cred verify + cred-bound assertion + iss anchor" {
  let (path_len, ok, denied, cred_ok) = @x509_anchor.demo_run()
  assert_eq(path_len, 2)
  assert_true(cred_ok)
  assert_true(ok)
  assert_true(denied)
}
