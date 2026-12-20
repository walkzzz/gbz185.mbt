// 凭证指纹绑定与访问器（0.13.5）：
// 断言把「出示凭证的指纹」写进规范串（claims 版本 4），校验时出示的凭证必须同指纹；
// 同时把 aic / issued_at / epoch / scope / challenge / credential_fingerprint 六个访问器
// 与 claims_version 的 v4 分支打上断言——它们此前全部没有用例（只在签发路径内部被赋值）。

///|
struct FpVerifier {}

///|
impl @registry.CAIVerifier for FpVerifier with fn verify(_self, _cai, subject) {
  Some(
    @registry.CredentialVerdict::new(
      subject_urn=subject,
      issuer_urn="urn:agent:fp_ca",
      fingerprint="fp:abc",
    ),
  )
}

///|
struct FpSigner {}

///|
impl @registry.AssertionSigner for FpSigner with fn sign(_self, claims) {
  "mac:" + claims
}

///|
impl @registry.AssertionSigner for FpSigner with fn verify(_self, claims, mac) {
  mac == "mac:" + claims
}

///|
test "assertion embeds credential fingerprint and exposes it as claims version 4" {
  let reg = @registry.TokenRegistry::new()
  let urn = "urn:agent:fp_subject"
  let _ = @registry.TokenRegistry::register(reg, sample_node(urn), FpVerifier::{
  }) catch {
    _ => panic()
  }
  let a = @registry.TokenRegistry::issue_assertion(
    reg,
    urn,
    "cai:abc",
    FpVerifier::{ },
    FpSigner::{ },
    session_id="s-fp",
    now=100L,
    ttl=50L,
    issuer="urn:agent:fp_ca",
    audience="urn:agent:fp_aud",
    scope=["cap:read"],
    challenge="chal-1",
  ) catch {
    _ => panic()
  }
  // v4 分支：带凭证指纹时规范串版本必须是 4，且指纹可读回
  assert_eq(a.claims_version(), 4)
  assert_eq(a.credential_fingerprint(), "fp:abc")
  // 六个访问器逐个读回（此前均无调用点）
  assert_true(a.aic().length() > 0)
  assert_eq(a.issued_at(), 100L)
  assert_eq(a.epoch(), 0)
  assert_eq(a.scope(), ["cap:read"])
  // 访问器返回副本：外部改写快照不能改变断言内部范围
  let leaked_scope = a.scope()
  leaked_scope.push("cap:admin")
  assert_eq(a.scope(), ["cap:read"])
  assert_eq(a.challenge(), "chal-1")
  assert_eq(a.subject_urn(), urn)
  assert_true(a.mac().has_prefix("mac:"))
  // 正向：同指纹出示必须通过
  match
    @registry.TokenRegistry::check_assertion(
      reg,
      a,
      FpSigner::{ },
      now=120L,
      issuer="urn:agent:fp_ca",
      audience="urn:agent:fp_aud",
      challenge="chal-1",
      credential="fp:abc",
    ) {
    Ok(_) => ()
    Err(_) => panic()
  }
}

///|
test "credential mismatch is rejected when the presented credential differs" {
  let reg = @registry.TokenRegistry::new()
  let urn = "urn:agent:fp_subject2"
  let _ = @registry.TokenRegistry::register(reg, sample_node(urn), FpVerifier::{
  }) catch {
    _ => panic()
  }
  let a = @registry.TokenRegistry::issue_assertion(
    reg,
    urn,
    "cai:abc",
    FpVerifier::{ },
    FpSigner::{ },
    session_id="s-fp2",
    now=100L,
    ttl=50L,
  ) catch {
    _ => panic()
  }
  match
    @registry.TokenRegistry::check_assertion(
      reg,
      a,
      FpSigner::{ },
      now=120L,
      credential="fp:other",
    ) {
    Ok(_) => panic()
    Err(e) => assert_true(e is CredentialMismatch)
  }
}

///|
test "assertion epoch accessor returns None for unknown subject" {
  let reg = @registry.TokenRegistry::new()
  let urn = "urn:agent:fp_epoch"
  let _ = @registry.TokenRegistry::register(reg, sample_node(urn), FpVerifier::{
  }) catch {
    _ => panic()
  }
  assert_true(reg.assertion_epoch_of("urn:agent:fp_missing") is None)
  assert_eq(reg.assertion_epoch_of(urn), Some(0))
}
