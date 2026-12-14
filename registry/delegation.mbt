///|
/// GB/Z 185.3 §9.2 b)3)/b)4)：授权范围可收窄、可委托；委托链上每一跳可验证。
/// 链路：root → A → B → subject，每跳签名覆盖 (delegator, delegatee, scope, iat, exp)，
/// 后一跳的 scope 必须是前一跳 scope 的子集（只能收窄不能放大）。

///|
/// 委托链校验失败原因（与断言拒绝原因分开，便于调用方定位）。
#derive(Eq, Debug)
pub(all) enum DelegationRejection {
  /// 某跳签名或覆盖串自洽校验失败
  DelegationBadSignature
  /// 某跳已过期
  DelegationExpired
  /// 链路不连续：第 i 跳的 delegator 不等于第 i-1 跳的 delegatee
  BrokenChain
  /// 首跳 delegator 不等于声明的 root
  RootMismatch
  /// 末跳 delegatee 不等于声明的主体
  SubjectMismatch
  /// 跳间范围放大（后一跳 scope 不是前一跳子集）
  ScopeEscalation
}

///|
/// 一跳委托。
pub(all) struct DelegationLink {
  priv delegator : String
  priv delegatee : String
  priv scope : Array[String]
  priv issued_at : Int64
  priv expires_at : Int64
  priv claims : String
  priv mac : String
}

///|
fn delegation_claims(
  delegator : String,
  delegatee : String,
  scope : Array[String],
  issued_at : Int64,
  expires_at : Int64,
) -> String {
  "gbz185.3/delegation@1\ndelegator=\{delegator}\ndelegatee=\{delegatee}\nscope=\{scope_text(scope)}\niat=\{issued_at}\nexp=\{expires_at}"
}

///|
/// 签发一跳委托（ttl 为秒，调用方给 now）。
pub fn issue_delegation(
  delegator : String,
  delegatee : String,
  scope : Array[String],
  signer : &AssertionSigner,
  now~ : Int64,
  ttl~ : Int64 = 300L,
) -> DelegationLink {
  let expires_at = now + ttl
  let claims = delegation_claims(delegator, delegatee, scope, now, expires_at)
  {
    delegator,
    delegatee,
    scope,
    issued_at: now,
    expires_at,
    claims,
    mac: signer.sign(claims),
  }
}

///|
pub fn DelegationLink::delegator(self : DelegationLink) -> String {
  self.delegator
}

///|
pub fn DelegationLink::delegatee(self : DelegationLink) -> String {
  self.delegatee
}

///|
pub fn DelegationLink::scope(self : DelegationLink) -> Array[String] {
  self.scope
}

///|
pub fn DelegationLink::expires_at(self : DelegationLink) -> Int64 {
  self.expires_at
}

///|
pub fn DelegationLink::claims(self : DelegationLink) -> String {
  self.claims
}

///|
pub fn DelegationLink::mac(self : DelegationLink) -> String {
  self.mac
}

///|
/// 单跳自校验：覆盖串重算一致 + 验签 + 未过期。
fn check_link(
  link : DelegationLink,
  signer : &AssertionSigner,
  now : Int64,
  skew : Int64,
) -> Result[Unit, DelegationRejection] {
  let recomputed = delegation_claims(
    link.delegator,
    link.delegatee,
    link.scope,
    link.issued_at,
    link.expires_at,
  )
  if recomputed != link.claims {
    return Err(DelegationBadSignature)
  }
  if !signer.verify(link.claims, link.mac) {
    return Err(DelegationBadSignature)
  }
  if now - skew > link.expires_at {
    return Err(DelegationExpired)
  }
  Ok(())
}

///|
/// 校验整条链，成功时返回有效范围（末跳 scope，已逐跳收窄过）。
/// `root_scope~` 非空时代表「调用方认定的根自身授权范围」，首跳必须是它的子集——
/// 用于挡住「自封根」：库不知道 root 真实持有什么，调用方不传则只做链路内部一致性校验。
pub fn verify_delegation_chain(
  root : String,
  subject : String,
  links : Array[DelegationLink],
  signer : &AssertionSigner,
  now~ : Int64 = 0L,
  skew~ : Int64 = 0L,
  root_scope~ : Array[String] = [],
) -> Result[Array[String], DelegationRejection] {
  if links.length() == 0 {
    return if root == subject { Ok([]) } else { Err(BrokenChain) }
  }
  let mut expected = root
  let mut effective : Array[String] = []
  let mut first = true
  for link in links {
    if first {
      if link.delegator != root {
        return Err(RootMismatch)
      }
    } else if link.delegator != expected {
      return Err(BrokenChain)
    }
    match check_link(link, signer, now, skew) {
      Ok(_) => ()
      Err(e) => return Err(e)
    }
    if first && root_scope.length() > 0 && !scope_subset(link.scope, root_scope) {
      return Err(ScopeEscalation)
    }
    if !first && !scope_subset(link.scope, effective) {
      return Err(ScopeEscalation)
    }
    effective = link.scope
    expected = link.delegatee
    first = false
  }
  if expected != subject {
    return Err(SubjectMismatch)
  }
  Ok(effective)
}
