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
  /// 调用方没有给出该跳 delegator 的可信密钥（每跳公钥绑定失败）
  UnknownDelegator
  /// 某跳签发时刻在未来（`iat > now + skew`）：还没生效的委托不得当生效用
  DelegationNotYetValid
  /// 链路跳数超过调用方的上限（缺省 32）：无上限的链是 DoS 面，不是能力
  ChainTooLong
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
  // 与断言规范串同口径：delegator/delegatee 里的换行不能伪造后续字段；
  // scope_text 自身负责逗号/换行转义。普通值逐字不变，保持历史字节兼容。
  // Same escaping rule as assertion claims: newlines in delegator/delegatee cannot forge
  // following fields; scope_text escapes its own commas/newlines. Normal values stay byte-identical.
  "gbz185.3/delegation@1\ndelegator=\{claim_escape(delegator)}\ndelegatee=\{claim_escape(delegatee)}\nscope=\{scope_text(scope)}\niat=\{issued_at}\nexp=\{expires_at}"
}

///|
/// 签发一跳委托（ttl 为秒，调用方给 now）。
///
/// **签发侧必须有界**：`expires_at == 0` 在校验侧表示「永不过期」，于是任何能算出 0 的
/// 组合都会得到一张永久委托。`ttl <= 0` 本身非法；`now + ttl` 恰好落在 0 上（如 `now=0, ttl=0`
/// 或 `now=5, ttl=-5`）同样是退化输入。两种情况一律按「已过期」签发（`now - 1`），
/// 与断言签发侧的 `ttl <= 0 → CredentialDenied` 同向：缺省值不得等于放行。
pub fn issue_delegation(
  delegator : String,
  delegatee : String,
  scope : Array[String],
  signer : &AssertionSigner,
  now~ : Int64,
  ttl~ : Int64 = 300L,
) -> DelegationLink {
  let expires_at = if ttl <= 0L {
    now - 1L
  } else {
    let candidate = now + ttl
    if candidate == 0L {
      now - 1L
    } else {
      candidate
    }
  }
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
  self.scope[:].to_owned()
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
/// 每跳密钥环：按 delegator 的 URN 选出「该主体自己的」验签器。
///
/// 为什么需要它：只传一个 `AssertionSigner` 时，同一把密钥能验完整条链，
/// 于是「这一跳到底是谁签的」在库内无法判定——任何持有该密钥的一方都能替任意主体
/// 签发委托。实现方按 URN 取对应主体的公钥/密钥，返回：
/// - `Some(true)` 该跳签名有效；
/// - `Some(false)` 签名无效；
/// - `None` 没有该主体可用的密钥（判 `UnknownDelegator`，fail-closed）。
/// Per-delegator key ring: resolves the signing key by the hop's delegator URN, so the
/// library can tell *who* signed each hop. `None` means "no trusted key for this
/// delegator" and is rejected (fail-closed).
pub(open) trait DelegationKeyRing {
  fn verify_hop(Self, String, String, String) -> Bool?
}

///|
/// 单跳自洽与时效（不含验签）：覆盖串重算一致 + 未过期。
fn check_link_body(
  link : DelegationLink,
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
  // 时钟缺省不得等于「永不过期」：带有效期的委托必须由调用方给出非零时钟。
  if link.expires_at != 0L && now <= 0L {
    return Err(DelegationExpired)
  }
  if now - skew > link.expires_at {
    return Err(DelegationExpired)
  }
  // 未来签发：某跳的 iat 晚于「现在 + skew」= 这一跳还没生效。与断言侧同向 fail-closed，
  // 且只在调用方给出非零时钟时判定（无时钟的「不限时」委托已由已知边界登记，见 known-gaps）。
  if now > 0L && link.issued_at - skew > now {
    return Err(DelegationNotYetValid)
  }
  Ok(())
}

///|
/// 单跳自校验：自洽 + 时效 + 用传入的单一验签器验签（兼容路径）。
fn check_link(
  link : DelegationLink,
  signer : &AssertionSigner,
  now : Int64,
  skew : Int64,
) -> Result[Unit, DelegationRejection] {
  match check_link_body(link, now, skew) {
    Err(e) => Err(e)
    Ok(_) =>
      if signer.verify(link.claims, link.mac) {
        Ok(())
      } else {
        Err(DelegationBadSignature)
      }
  }
}

///|
/// 链路骨架：连续性、根/主体匹配、通配与收窄判定；每跳的验签交给 `verify`。
fn walk_chain(
  root : String,
  subject : String,
  links : Array[DelegationLink],
  verify : (DelegationLink) -> Result[Unit, DelegationRejection],
  root_scope : Array[String],
  max_hops : Int32,
) -> Result[Array[String], DelegationRejection] {
  if root == "" || subject == "" {
    return Err(BrokenChain)
  }
  if links.length() == 0 {
    return if root == subject { Ok([]) } else { Err(BrokenChain) }
  }
  // 跳数上限：库不替调用方决定策略，但必须给一个缺省上界——否则「链越长越慢」就是
  // 一个不需要任何权限的 DoS 面（每跳都要验签 + 重算覆盖串）。
  if links.length() > max_hops {
    return Err(ChainTooLong)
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
    match verify(link) {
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

///|
/// 校验整条链，成功时返回有效范围（末跳 scope，已逐跳收窄过）。
/// `root_scope~` 非空时代表「调用方认定的根自身授权范围」，首跳必须是它的子集——
/// 用于挡住「自封根」：库不知道 root 真实持有什么，调用方不传则只做链路内部一致性校验。
///
/// 本函数用**同一个**验签器验所有跳，只保证「签名对这把钥匙有效」；
/// 要判定每跳确实是该 delegator 自己签的，用 `verify_delegation_chain_bound`。
pub fn verify_delegation_chain(
  root : String,
  subject : String,
  links : Array[DelegationLink],
  signer : &AssertionSigner,
  now~ : Int64 = 0L,
  skew~ : Int64 = 0L,
  root_scope~ : Array[String] = [],
  max_hops~ : Int32 = 32,
) -> Result[Array[String], DelegationRejection] {
  walk_chain(
    root,
    subject,
    links,
    fn(link) { check_link(link, signer, now, skew) },
    root_scope,
    max_hops,
  )
}

///|
/// 校验整条链，**每跳按 delegator 绑定的密钥验签**（推荐路径）。
///
/// 与 `verify_delegation_chain` 的差别只有一个：验签器不再由调用方统一给一把，
/// 而是逐跳问密钥环「这个 delegator 的密钥是什么」。密钥环不认识的主体直接
/// `UnknownDelegator`——不会退化成「用别人的钥匙也算过」。
pub fn verify_delegation_chain_bound(
  root : String,
  subject : String,
  links : Array[DelegationLink],
  keys : &DelegationKeyRing,
  now~ : Int64 = 0L,
  skew~ : Int64 = 0L,
  root_scope~ : Array[String] = [],
  max_hops~ : Int32 = 32,
) -> Result[Array[String], DelegationRejection] {
  walk_chain(
    root,
    subject,
    links,
    fn(link) {
      match check_link_body(link, now, skew) {
        Err(e) => Err(e)
        Ok(_) =>
          match keys.verify_hop(link.delegator, link.claims, link.mac) {
            None => Err(UnknownDelegator)
            Some(true) => Ok(())
            Some(false) => Err(DelegationBadSignature)
          }
      }
    },
    root_scope,
    max_hops,
  )
}
