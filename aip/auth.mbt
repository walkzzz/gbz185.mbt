// GB/Z 185.3 §9 → 185.6 会话衔接：把「断言校验通过」变成「会话可收包」。
//
// 0.6.1 之前，`authorize_session` 只是注册表上的一个函数，主链路（aip 会话）并不消费它的
// 结论；本文件补上这一段：调用方在 `authorize_session` 返回 true 后 `grant(session_id)`，
// 之后 `AipSession::recv_authorized` 才允许收包，`revoke` 立即失效。
//
// GB/Z 185.3 §9 → 185.6 session binding: turning a verified assertion into an authorized
// session. `authorize_session` returns a verdict; `AuthorizedSessions` records it (with an
// optional expiry), and `AipSession::recv_authorized` refuses to receive without it.

///|
/// 会话授权判定注入点：给定会话标识与当前时刻，返回该会话是否已被授权。
/// 实现可以接 §9 断言校验结果（`AuthorizedSessions`），也可以接外部策略引擎。
/// Session authorization injection point: whether a session may receive right now.
pub(open) trait SessionAuthorizer {
  fn authorize(Self, String, Int64) -> Bool
}

///|
/// 已授权会话集合（§9 会话授权结论的落地载体）。
///
/// 语义：
/// - `grant` 记录会话授权，可带到期时刻（`0` 表示不自动过期）；
/// - `revoke` 立即撤销（主体锁定/注销/凭证轮换时应调用）；
/// - `purge` 清掉已到期条目，表大小上界 = 未到期授权数。
///
/// 本类型不接受断言，只接受断言校验的结论 —— 校验本身仍由 `registry` 负责。
pub(all) struct AuthorizedSessions {
  priv granted : Map[String, Int64]
}

///|
pub fn AuthorizedSessions::new() -> AuthorizedSessions {
  { granted: Map([]), }
}

///|
/// 授予会话授权；`expires_at` 为 0 表示不自动过期（仍可被 `revoke` 撤销）
pub fn AuthorizedSessions::grant(
  self : AuthorizedSessions,
  session_id : String,
  expires_at~ : Int64 = 0L,
) -> Unit {
  if session_id == "" || expires_at < 0L {
    return
  }
  self.granted[session_id] = expires_at
}

///|
/// 撤销会话授权（幂等）
pub fn AuthorizedSessions::revoke(
  self : AuthorizedSessions,
  session_id : String,
) -> Unit {
  let _ = self.granted.remove(session_id)
}

///|
/// 判定会话当前是否被授权（到期即视为未授权；`expires_at == 0` 不过期）
pub fn AuthorizedSessions::is_granted(
  self : AuthorizedSessions,
  session_id : String,
  now~ : Int64 = 0L,
) -> Bool {
  if session_id == "" {
    return false
  }
  match self.granted.get(session_id) {
    None => false
    Some(expires_at) =>
      if expires_at == 0L {
        true
      } else if now <= 0L {
        // 无时钟不放行「带到期时刻」的授权：忘记传 now 是配置错误，不是永久有效。
        false
      } else {
        now <= expires_at
      }
  }
}

///|
/// 清理已到期授权，返回清理条数
pub fn AuthorizedSessions::purge(
  self : AuthorizedSessions,
  now~ : Int64 = 0L,
) -> Int32 {
  let expired : Array[String] = []
  for session_id, expires_at in self.granted {
    if expires_at != 0L && expires_at < now {
      expired.push(session_id)
    }
  }
  for session_id in expired {
    let _ = self.granted.remove(session_id)
  }
  expired.length()
}

///|
/// 当前授权条目数（观测/门禁）
pub fn AuthorizedSessions::count(self : AuthorizedSessions) -> Int32 {
  self.granted.length()
}

///|
pub impl SessionAuthorizer for AuthorizedSessions with fn authorize(
  self,
  session_id,
  now,
) -> Bool {
  self.is_granted(session_id, now~)
}

///|
/// 带授权门禁的会话接收：先问授权，再走 `recv` 的全部校验。
/// 未授权直接 `AipError::Authorization`，不推进水位、不计数。
pub fn AipSession::recv_authorized(
  self : AipSession,
  env : AipEnvelope,
  authorizer : &SessionAuthorizer,
  now~ : Int64 = 0L,
) -> AipMessage raise AipError {
  if !authorizer.authorize(self.session_id, now) {
    raise Authorization("session \{self.session_id} is not authorized")
  }
  self.recv(env)
}
