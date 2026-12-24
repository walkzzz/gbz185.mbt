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
  // 断言自带签发方（iss）但调用方未声明/声明不一致
  IssuerMismatch
  // 断言自带受众（aud）但调用方未声明/声明不一致
  AudienceMismatch
  // 断言签发方不在调用方给出的可信锚集合内（§9.2 b)1 信任链落点）
  UntrustedIssuer
  // 请求范围超出断言授予范围（§9.2 b)3）
  ScopeDenied
  // 断言绑定了挑战值，但挑战值不匹配/未提供（§9.2 a)2）
  ChallengeMismatch
  // 断言绑定的过程凭证指纹与本次出示的凭证不一致（凭证未接入签发，或凭证被换）
  CredentialMismatch
  // 断言签发时刻在未来（iat > now + skew）：还没生效的断言不得当生效用
  NotYetValid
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
  // 签发方（谁签的断言）与受众（断言给谁用）；空串表示未绑定，见 `assertion_claims`
  priv issuer : String
  priv audience : String
  // 授予的授权范围（空数组 = 未声明，不做范围校验）
  priv scope : Array[String]
  // 绑定的挑战值（空串 = 未绑定；用于 §9.2 a)2 的挑战-应答绑定）
  priv challenge : String
  // 签发该断言时通过校验的过程凭证指纹（空串 = 未绑定；非空时进签名范围）
  priv credential : String
  priv claims : String
  priv mac : String
}

///|
/// 规范串：字段顺序固定、以 `\n` 分隔，任何字段改变都会改变签名。
///
/// 两个版本（**同一断言只会落在其中一个**）：
/// - `gbz185.3/assertion@1`：未声明 `iss`/`aud` 时的历史格式，字节与 0.6.2 完全一致；
/// - `gbz185.3/assertion@2`：只声明 `iss`/`aud` 时追加两行（位于 `aic` 之后），
///   字节与 0.6.4 完全一致；
/// - `gbz185.3/assertion@3`：再声明 `scope`/`chal` 时使用（顺序：iss、aud、scope、chal），
///   `scope` 为逗号分隔、`chal` 为挑战值原文；末行仍为 `result=success`
///   （GB/Z 185.3 §9.2 c)2「断言内容应包含明确的鉴别结果」）。
/// - `gbz185.3/assertion@4`：凭证校验器给出了凭证指纹时使用，在 `chal` 之后追加 `cred=`
///   ｜该行把断言钉在**签发时通过校验的那份过程凭证**上：换一份凭证（即使主体相同）
///   也无法复用该断言，`check_assertion(credential~)` 逐字比对（fail-closed）。
///   本库只签发成功断言，失败以 `AssertionRejection` +
///   `AuthenticationDenied`/`AuthorizationDenied` 事件表达。
fn assertion_claims(
  urn : String,
  aic : String,
  session_id : String,
  nonce : String,
  issued_at : Int64,
  expires_at : Int64,
  epoch : Int32,
  issuer : String,
  audience : String,
  scope : Array[String],
  challenge : String,
  credential : String,
) -> String {
  // 每个自由文本字段都转义后再进规范串：字段内的换行/回车不能伪造下一行
  // `key=value`，否则两个不同的字段元组可以产出同一份签名覆盖串。
  // Escape every free-text field: a newline/CR inside a value must not forge the next
  // `key=value` line, or two distinct field tuples could share one signed claim string.
  let e_urn = claim_escape(urn)
  let e_aic = claim_escape(aic)
  let e_session = claim_escape(session_id)
  let e_nonce = claim_escape(nonce)
  let e_issuer = claim_escape(issuer)
  let e_audience = claim_escape(audience)
  let e_challenge = claim_escape(challenge)
  let e_credential = claim_escape(credential)
  let tail = "session=\{e_session}\nnonce=\{e_nonce}\niat=\{issued_at}\nexp=\{expires_at}\nepoch=\{epoch}"
  if credential != "" {
    "gbz185.3/assertion@4\nsubject=\{e_urn}\naic=\{e_aic}\niss=\{e_issuer}\naud=\{e_audience}\nscope=\{scope_text(scope)}\nchal=\{e_challenge}\ncred=\{e_credential}\n\{tail}\nresult=success"
  } else if issuer == "" &&
    audience == "" &&
    scope.length() == 0 &&
    challenge == "" {
    "gbz185.3/assertion@1\nsubject=\{e_urn}\naic=\{e_aic}\n\{tail}"
  } else if scope.length() == 0 && challenge == "" {
    "gbz185.3/assertion@2\nsubject=\{e_urn}\naic=\{e_aic}\niss=\{e_issuer}\naud=\{e_audience}\n\{tail}\nresult=success"
  } else {
    "gbz185.3/assertion@3\nsubject=\{e_urn}\naic=\{e_aic}\niss=\{e_issuer}\naud=\{e_audience}\nscope=\{scope_text(scope)}\nchal=\{e_challenge}\n\{tail}\nresult=success"
  }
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
/// 断言签发方（`iss`；空串表示未绑定）
pub fn AuthAssertion::issuer(self : AuthAssertion) -> String {
  self.issuer
}

///|
/// 断言受众（`aud`；空串表示未绑定）
pub fn AuthAssertion::audience(self : AuthAssertion) -> String {
  self.audience
}

///|
/// 授予范围（空数组表示未声明；声明后由 `check_assertion` 的 `scope~` 做覆盖判定）
pub fn AuthAssertion::scope(self : AuthAssertion) -> Array[String] {
  self.scope[:].to_owned()
}

///|
/// 绑定的挑战值（空串表示未绑定）
pub fn AuthAssertion::challenge(self : AuthAssertion) -> String {
  self.challenge
}

///|
/// 绑定的过程凭证指纹（空串表示未绑定）
pub fn AuthAssertion::credential_fingerprint(self : AuthAssertion) -> String {
  self.credential
}

///|
/// 规范串版本（`1` = 无绑定；`2` = 仅 iss/aud；`3` = 含 scope/chal；`4` = 含凭证指纹）
pub fn AuthAssertion::claims_version(self : AuthAssertion) -> Int32 {
  if self.credential != "" {
    4
  } else if self.issuer == "" &&
    self.audience == "" &&
    self.scope.length() == 0 &&
    self.challenge == "" {
    1
  } else if self.scope.length() == 0 && self.challenge == "" {
    2
  } else {
    3
  }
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
/// 断言是否已过期（now > expires_at；边界时刻仍有效，与凭证有效期同口径）。
/// 缺时钟（now <= 0）不放行带到期时刻的断言：忘记传 now 是配置错误，不是「未过期」，
/// 与 `check_assertion` 的缺时钟守卫同向。
/// Whether the assertion is expired; a missing clock (now <= 0) counts as expired
/// for assertions that carry an expiry, matching `check_assertion`.
pub fn AuthAssertion::is_expired(
  self : AuthAssertion,
  now~ : Int64 = 0L,
) -> Bool {
  if self.expires_at != 0L && now <= 0L {
    return true
  }
  now > self.expires_at
}

///|
/// §9 三段式的第二段：过程凭证验证通过后签发鉴别断言。
///
/// 前置条件（否则 `RegistryError`）：
/// - 主体已注册且 Active（`NotActive` / `UnknownAgent`）
/// - 凭证未过期（`CredentialExpired`，并记 `AuthenticationDenied`）
/// - CAI 过程凭证校验通过**且凭证主体为该 URN**（`CredentialDenied`，并记
///   `AuthenticationDenied`）：校验器返回的主体与 `urn` 不一致，视同校验失败；
/// - 校验器给出凭证指纹时，指纹进规范串（`@4`），断言与这份凭证绑定。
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
  issuer~ : String = "",
  audience~ : String = "",
  scope~ : Array[String] = [],
  challenge~ : String = "",
) -> AuthAssertion raise RegistryError {
  match self.entries.get(urn) {
    Some(e) =>
      if e.state is Active {
        match e.expires_at {
          Some(exp) =>
            if expiry_clock_rejected(now, exp) {
              self.events.push(AuthenticationDenied(urn))
              raise CredentialExpired(urn)
            }
          None => ()
        }
        let verdict = match verifier.verify(cai_ref, urn) {
          Some(v) => v
          None => {
            self.events.push(AuthenticationDenied(urn))
            raise CredentialDenied(urn)
          }
        }
        // 双保险：即使校验器实现宽松，签发侧仍要求「凭证主体 == 断言主体」
        if verdict.subject_urn() != urn {
          self.events.push(AuthenticationDenied(urn))
          raise CredentialDenied(urn)
        }
        if ttl <= 0L {
          self.events.push(AuthenticationDenied(urn))
          raise CredentialDenied(urn)
        }
        // 「0 是哨兵」这条判据在签发侧也要有守卫，与委托签发侧（0.10.0）同型：
        // 校验侧把 `expires_at == 0` 当「不限时」，于是 `now + ttl` 恰好落在 0 上
        // 就等于签出一张不设上限的断言——而且「无时钟即拒」那条守卫偏偏在
        // `expires_at == 0` 时被整段跳过，两个缺口会叠在一起。算不出正的有效期
        // 一律按拒绝处理（fail-closed），不按「已过期签发」降级：断言侧 ttl 非法本就拒绝。
        let expires_at = now + ttl
        if expires_at == 0L {
          self.events.push(AuthenticationDenied(urn))
          raise CredentialDenied(urn)
        }
        if self.assertion_seq == 2147483647 {
          self.events.push(AuthenticationDenied(urn))
          raise CredentialDenied(urn)
        }
        self.assertion_seq += 1
        let nonce = "\{urn}#\{self.assertion_seq}"
        let epoch = e.auth_epoch
        let claims = assertion_claims(
          urn,
          e.node.identity.aic,
          session_id,
          nonce,
          now,
          expires_at,
          epoch,
          issuer,
          audience,
          scope,
          challenge,
          verdict.fingerprint(),
        )
        let assertion = {
          subject_urn: urn,
          aic: e.node.identity.aic,
          session_id,
          nonce,
          issued_at: now,
          expires_at,
          epoch,
          issuer,
          audience,
          scope,
          challenge,
          credential: verdict.fingerprint(),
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
  issuer~ : String = "",
  audience~ : String = "",
  scope~ : Array[String] = [],
  challenge~ : String = "",
  credential~ : String = "",
  trusted_issuers~ : Array[String] = [],
) -> Result[Unit, AssertionRejection] {
  // 自洽性（185.3 §9.2 c)1 防篡改）：鉴定字段重算的规范串必须与签名覆盖串逐字一致，
  // 否则「字段被改、claims 未变」仍能验签通过（未签名字段等于可伪造）。
  let canonical = assertion_claims(
    assertion.subject_urn,
    assertion.aic,
    assertion.session_id,
    assertion.nonce,
    assertion.issued_at,
    assertion.expires_at,
    assertion.epoch,
    assertion.issuer,
    assertion.audience,
    assertion.scope,
    assertion.challenge,
    assertion.credential,
  )
  if canonical != assertion.claims {
    return Err(BadSignature)
  }
  if !signer.verify(assertion.claims, assertion.mac) {
    return Err(BadSignature)
  }
  // 绑定校验（fail-closed）：断言自带 iss/aud 时必须由调用方显式声明并严格相等
  if assertion.issuer != "" && assertion.issuer != issuer {
    return Err(IssuerMismatch)
  }
  if assertion.audience != "" && assertion.audience != audience {
    return Err(AudienceMismatch)
  }
  // 凭证绑定（§9.2 a)1）：断言绑定了凭证指纹时，本次出示的凭证必须同指纹
  if assertion.credential != "" && assertion.credential != credential {
    return Err(CredentialMismatch)
  }
  // 信任锚（§9.2 b)1）：给出可信签发方集合时，断言 iss 必须命中其一（fail-closed）
  if trusted_issuers.length() > 0 {
    let mut anchored = false
    for t in trusted_issuers {
      if t == assertion.issuer {
        anchored = true
        break
      }
    }
    if !anchored {
      return Err(UntrustedIssuer)
    }
  }
  // 挑战-应答绑定（§9.2 a)2）：断言自带 chal 时必须逐字相等
  if assertion.challenge != "" && assertion.challenge != challenge {
    return Err(ChallengeMismatch)
  }
  // 授权范围（§9.2 b)3）：请求范围必须被授予范围覆盖
  if !scope_covers(assertion.scope, scope) {
    return Err(ScopeDenied)
  }
  // 时钟缺省（`now` 未传，取默认 0）不得等价于「永不过期」：带有效期的断言必须由
  // 调用方给出非零时钟，否则拒绝——忘记传时钟是配置错误，不是放行理由。
  if assertion.expires_at != 0L && now <= 0L {
    return Err(Expired)
  }
  if now - skew > assertion.expires_at {
    return Err(Expired)
  }
  // 未来签发（`iat` 晚于「现在 + skew」）：签的是**还没生效**的断言。不判它，
  // 等于承认「把 iat 往后拨」可以延长实际可用窗口（过期由 exp 管，但 exp 也可以跟着往后拨）。
  // 只在调用方给出非零时钟时判定——无时钟路径已由上一条守卫整段拒绝。
  if now > 0L && assertion.issued_at - skew > now {
    return Err(NotYetValid)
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
/// 校验顺序：签名 → 有效期 → 主体活性 → 世代 → 会话绑定 → 凭证指纹 → nonce 未用（重放）。
/// 全部通过才消耗 nonce（单次使用）；任何失败都记 `AuthorizationDenied`，
/// 不改变注册表主体状态（鉴别失败不等于注销）。
pub fn TokenRegistry::authorize_session(
  self : TokenRegistry,
  assertion : AuthAssertion,
  signer : &AssertionSigner,
  session_id : String,
  now~ : Int64 = 0L,
  skew~ : Int64 = 0L,
  issuer~ : String = "",
  audience~ : String = "",
  scope~ : Array[String] = [],
  challenge~ : String = "",
  credential~ : String = "",
  trusted_issuers~ : Array[String] = [],
) -> Bool raise RegistryError {
  if self.entries.get(assertion.subject_urn) is None {
    raise UnknownAgent(assertion.subject_urn)
  }
  // 先按到期时刻清掉历史 nonce：表大小上界 = 「当前仍在有效期内的断言数」。
  // 清理必须扣掉本次调用的时钟容忍：断言在 [exp, exp+skew] 内仍可通过校验，
  // 若按 now 清理，已用 nonce 会在容忍窗口内被删掉，同一断言可被无限重放。
  let _ = self.purge_nonces(now~, skew~)
  let verdict = match
    self.check_assertion(
      assertion,
      signer,
      now~,
      skew~,
      issuer~,
      audience~,
      scope~,
      challenge~,
      credential~,
      trusted_issuers~,
    ) {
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
  issuer~ : String = "",
  audience~ : String = "",
  scope~ : Array[String] = [],
  challenge~ : String = "",
  credential~ : String = "",
  trusted_issuers~ : Array[String] = [],
) -> Result[Unit, AssertionRejection] {
  match
    self.check_assertion(
      assertion,
      signer,
      now~,
      skew~,
      issuer~,
      audience~,
      scope~,
      challenge~,
      credential~,
      trusted_issuers~,
    ) {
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
/// 清理已过期断言的 nonce 记录（`expires_at < now - skew` 即删）。
/// 清除是安全的：这些断言即使按最宽松的时钟容忍也被 `check_assertion` 判过期，
/// 删记录不会放宽重放判定；反之不清会单调增长，长跑进程必然泄漏。返回清除条数。
///
/// 注意 `skew` 必须与校验时的容忍一致（`authorize_session` 已自动传入）；
/// 调用方若手工清理，应传自己会接受的最大容忍值，否则会在容忍窗口内留下重放口子。
pub fn TokenRegistry::purge_nonces(
  self : TokenRegistry,
  now~ : Int64 = 0L,
  skew~ : Int64 = 0L,
) -> Int32 {
  let cutoff = now - skew
  let expired : Array[String] = []
  for nonce, expires_at in self.used_nonces {
    if expires_at < cutoff {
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
