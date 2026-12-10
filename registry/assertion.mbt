// GB/Z 185.3 §9 身份鉴别断言（Identity Authentication Assertion）
//
// 三段式：过程凭证验证（CAIVerifier） → 鉴别断言签发（AuthAssertion + AssertionSigner）
// → 会话授权衔接（authorize_session：主体活性 / 主体身份码 / 会话绑定 / 有效期 /
// 重放（nonce 单次）/ 断言世代（epoch，锁定·注销·更新后旧断言立即失效））。
// sans-I/O：时间、签名、随机数全部注入；核心不依赖任何第三方运行时。
//
// GB/Z 185.3 §9 authentication assertion: process-credential verification (CAIVerifier),
// assertion issuance (AuthAssertion + AssertionSigner) and session-authorization binding
// (liveness, AIC, session id, validity window, single-use nonce, revocation epoch).
// sans-I/O: clock / signer / nonce are injected, zero third-party runtime deps.

///|
/// 断言签名注入点（GB/Z 185.3 §9.2 鉴别断言完整性）。
/// 生产实现可用 HMAC-SM3 / SM2 签名；本库只约定「同一规范串 → 稳定摘要」的契约，
/// 以便核心保持零依赖、测试可注入确定性实现。
/// Signature injection point for assertions: any deterministic MAC/signature over the
/// canonical claim string. Keeps the core dependency-free and tests fully deterministic.
pub(open) trait AssertionSigner {
  fn sign(Self, String) -> String
  fn verify(Self, String, String) -> Bool
}

///|
/// 对断言失败的机器可判别原因（供调用方区分「证书问题」与「会话问题」）
#derive(Eq, Debug)
pub(all) enum AssertionRejection {
  BadSignature
  Expired
  UnknownSubject
  SubjectNotActive
  SessionMismatch
  StaleEpoch
  Replayed
}

///|
pub extend AssertionRejection with Eq::{equal, not_equal}

///|
pub extend AssertionRejection with @moonbitlang/core/debug.Debug::{to_repr}

///|
/// 鉴别断言（GB/Z 185.3 §9）：主体 + 身份码 + 会话 + 有效期 + 世代 + 签名。
/// 字段私有，经 getter 读取；`claims()` 为签名覆盖的规范串（含全部安全相关字段）。
pub(all) struct AuthAssertion {
  priv subject_urn : String
  priv aic : String
  priv session_id : String
  priv nonce : String
  priv issued_at : Int64
  priv expires_at : Int64
  priv epoch : Int32
  priv claims : String
  priv mac : String
}

///|
/// 规范串：字段顺序固定、以 `\n` 分隔，任何字段改变都会改变签名
fn assertion_claims(
  urn : String,
  aic : String,
  session_id : String,
  nonce : String,
  issued_at : Int64,
  expires_at : Int64,
  epoch : Int32,
) -> String {
  "gbz185.3/assertion@1\nsubject=\{urn}\naic=\{aic}\nsession=\{session_id}\nnonce=\{nonce}\niat=\{issued_at}\nexp=\{expires_at}\nepoch=\{epoch}"
}

///|
pub fn AuthAssertion::subject_urn(self : AuthAssertion) -> String {
  self.subject_urn
}

///|
pub fn AuthAssertion::aic(self : AuthAssertion) -> String {
  self.aic
}

///|
pub fn AuthAssertion::session_id(self : AuthAssertion) -> String {
  self.session_id
}

///|
pub fn AuthAssertion::nonce(self : AuthAssertion) -> String {
  self.nonce
}

///|
pub fn AuthAssertion::issued_at(self : AuthAssertion) -> Int64 {
  self.issued_at
}

///|
pub fn AuthAssertion::expires_at(self : AuthAssertion) -> Int64 {
  self.expires_at
}

///|
pub fn AuthAssertion::epoch(self : AuthAssertion) -> Int32 {
  self.epoch
}

///|
/// 签名覆盖的规范串（导出便于审计与跨语言对拍）
pub fn AuthAssertion::claims(self : AuthAssertion) -> String {
  self.claims
}

///|
pub fn AuthAssertion::mac(self : AuthAssertion) -> String {
  self.mac
}

///|
/// 断言是否已过期（now > expires_at；边界时刻仍有效，与凭证有效期同口径）
pub fn AuthAssertion::is_expired(
  self : AuthAssertion,
  now~ : Int64 = 0L,
) -> Bool {
  now > self.expires_at
}

///|
/// §9 三段式的第二段：过程凭证验证通过后签发鉴别断言。
///
/// 前置条件（否则 `RegistryError`）：
/// - 主体已注册且 Active（`NotActive` / `UnknownAgent`）
/// - 凭证未过期（`CredentialExpired`，并记 `AuthenticationDenied`）
/// - CAI 过程凭证校验通过（`CredentialDenied`，并记 `AuthenticationDenied`）
///
/// ttl <= 0 视为非法（断言必须有界），抛 `CredentialDenied` 并记拒绝事件。
pub fn TokenRegistry::issue_assertion(
  self : TokenRegistry,
  urn : String,
  cai_ref : String,
  verifier : &CAIVerifier,
  signer : &AssertionSigner,
  session_id~ : String,
  now~ : Int64 = 0L,
  ttl~ : Int64 = 300L,
) -> AuthAssertion raise RegistryError {
  match self.entries.get(urn) {
    Some(e) =>
      if e.state is Active {
        match e.expires_at {
          Some(exp) =>
            if now > exp {
              self.events.push(AuthenticationDenied(urn))
              raise CredentialExpired(urn)
            }
          None => ()
        }
        if !verifier.verify(cai_ref) {
          self.events.push(AuthenticationDenied(urn))
          raise CredentialDenied(urn)
        }
        if ttl <= 0L {
          self.events.push(AuthenticationDenied(urn))
          raise CredentialDenied(urn)
        }
        self.assertion_seq += 1
        let nonce = "\{urn}#\{self.assertion_seq}"
        let expires_at = now + ttl
        let epoch = e.auth_epoch
        let claims = assertion_claims(
          urn,
          e.node.identity.aic,
          session_id,
          nonce,
          now,
          expires_at,
          epoch,
        )
        let assertion = {
          subject_urn: urn,
          aic: e.node.identity.aic,
          session_id,
          nonce,
          issued_at: now,
          expires_at,
          epoch,
          claims,
          mac: signer.sign(claims),
        }
        e.last_seen = now
        self.events.push(Asserted(urn, session_id))
        assertion
      } else {
        raise NotActive(urn)
      }
    None => raise UnknownAgent(urn)
  }
}

///|
/// 纯校验（不消耗 nonce）：签名 / 有效期 / 主体存在 / 主体 Active / 世代一致。
/// 返回 `Ok(())` 或 `Err(reason)`，供诊断与门禁断言使用。
pub fn TokenRegistry::check_assertion(
  self : TokenRegistry,
  assertion : AuthAssertion,
  signer : &AssertionSigner,
  now~ : Int64 = 0L,
  skew~ : Int64 = 0L,
) -> Result[Unit, AssertionRejection] {
  if !signer.verify(assertion.claims, assertion.mac) {
    return Err(BadSignature)
  }
  if now - skew > assertion.expires_at {
    return Err(Expired)
  }
  match self.entries.get(assertion.subject_urn) {
    None => Err(UnknownSubject)
    Some(e) =>
      if !(e.state is Active) {
        Err(SubjectNotActive)
      } else if e.auth_epoch == 2147483647 {
        Err(StaleEpoch)
      } else if e.auth_epoch != assertion.epoch {
        Err(StaleEpoch)
      } else {
        Ok(())
      }
  }
}

///|
/// §9 三段式的第三段：把断言接到具体会话上（会话授权衔接）。
///
/// 校验顺序：签名 → 有效期 → 主体活性 → 世代 → 会话绑定 → nonce 未用（重放）。
/// 全部通过才消耗 nonce（单次使用）；任何失败都记 `AuthorizationDenied`，
/// 不改变注册表主体状态（鉴别失败不等于注销）。
pub fn TokenRegistry::authorize_session(
  self : TokenRegistry,
  assertion : AuthAssertion,
  signer : &AssertionSigner,
  session_id : String,
  now~ : Int64 = 0L,
  skew~ : Int64 = 0L,
) -> Bool raise RegistryError {
  if self.entries.get(assertion.subject_urn) is None {
    raise UnknownAgent(assertion.subject_urn)
  }
  // 先按到期时刻清掉历史 nonce：表大小上界 = 「当前仍在有效期内的断言数」
  let _ = self.purge_nonces(now~)
  let verdict = match self.check_assertion(assertion, signer, now~, skew~) {
    Ok(_) =>
      if assertion.session_id != session_id {
        Err(SessionMismatch)
      } else if self.used_nonces.contains(assertion.nonce) {
        Err(Replayed)
      } else {
        Ok(())
      }
    Err(reason) => Err(reason)
  }
  match verdict {
    Ok(_) => {
      self.used_nonces[assertion.nonce] = assertion.expires_at
      true
    }
    Err(_) => {
      self.events.push(AuthorizationDenied(assertion.subject_urn))
      false
    }
  }
}

///|
/// 诊断用：断言被拒的具体原因（与 `authorize_session` 同判定顺序，但不消耗 nonce）
pub fn TokenRegistry::diagnose_assertion(
  self : TokenRegistry,
  assertion : AuthAssertion,
  signer : &AssertionSigner,
  session_id : String,
  now~ : Int64 = 0L,
  skew~ : Int64 = 0L,
) -> Result[Unit, AssertionRejection] {
  match self.check_assertion(assertion, signer, now~, skew~) {
    Ok(_) =>
      if assertion.session_id != session_id {
        Err(SessionMismatch)
      } else if self.used_nonces.contains(assertion.nonce) {
        Err(Replayed)
      } else {
        Ok(())
      }
    Err(reason) => Err(reason)
  }
}

///|
/// 断言世代（观测/审计）：主体状态变更后旧断言立即失效的计数器
pub fn TokenRegistry::assertion_epoch_of(
  self : TokenRegistry,
  urn : String,
) -> Int32? {
  match self.entries.get(urn) {
    Some(e) => Some(e.auth_epoch)
    None => None
  }
}

///|
/// 已消耗 nonce 数量（重放防护观测；测试与门禁用）
pub fn TokenRegistry::consumed_nonce_count(self : TokenRegistry) -> Int32 {
  self.used_nonces.length()
}

///|
/// 清理已过期断言的 nonce 记录（`expires_at < now` 即删）。
/// 清除是安全的：这些断言本身已因过期被 `check_assertion` 拒绝，删记录不会放宽重放判定；
/// 反之不清会单调增长，长跑进程必然泄漏。返回清除条数。
pub fn TokenRegistry::purge_nonces(
  self : TokenRegistry,
  now~ : Int64 = 0L,
) -> Int32 {
  let expired : Array[String] = []
  for nonce, expires_at in self.used_nonces {
    if expires_at < now {
      expired.push(nonce)
    }
  }
  for nonce in expired {
    let _ = self.used_nonces.remove(nonce)
  }
  expired.length()
}

///|
/// 当前 nonce 表条目数（观测/门禁用：上界由未过期断言数决定）
pub fn TokenRegistry::nonce_count(self : TokenRegistry) -> Int32 {
  self.used_nonces.length()
}
