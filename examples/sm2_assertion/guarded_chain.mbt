// GB/Z 185.3 §9 → 185.6 会话衔接的可运行链路：
// 过程凭证验证 → 断言签发（SM2 签名） → 会话授权结论 → aip 会话收包门禁。
// 这条链路就是"注册鉴权接口"要回答的衔接问题：断言校验的结论必须真正影响
// 会话能否收包，而不是停在注册表的一个 bool 上。

///|
/// 走完 §9 → 185.6 的完整衔接，返回
/// (断言授权是否通过, 授权后能否收包, 撤销后是否被拒)。
pub fn run_guarded_chain(
  urn : String,
  peer_urn : String,
  session_id : String,
) -> (Bool, Bool, Bool) {
  let reg = demo_registry(urn)
  let signer = demo_signer()
  try {
    // 第 1、2 段：过程凭证验证 + 断言签发
    let a = @registry.TokenRegistry::issue_assertion(
      reg,
      urn,
      "cai:demo",
      DemoCredential::{ },
      signer,
      session_id~,
      now=1000L,
      ttl=300L,
    )
    // 第 3 段：断言 → 会话授权结论
    let authorized = @registry.TokenRegistry::authorize_session(
      reg,
      a,
      signer,
      session_id,
      now=1001L,
    )
    if !authorized {
      return (false, false, false)
    }
    // 结论落地：授权到断言到期时刻（exp）
    let auth = @aip.AuthorizedSessions::new()
    auth.grant(session_id, expires_at=a.expires_at())
    // 185.6：授权后才允许收包
    let peer = @aip.AipSession::open(session_id, peer_urn, urn)
    let receiver = @aip.AipSession::open(session_id, urn, peer_urn)
    let env = peer.send(@aip.Event, Json::empty_object(), timestamp=1001L) catch {
      _ => panic()
    }
    let _ = receiver.recv_authorized(env, auth, now=1001L) catch {
      _ => panic()
    }
    let received = true
    // 撤销（主体锁定/注销时应触发）：同一会话立刻收不到包
    auth.revoke(session_id)
    let mut rejected_after_revoke = false
    try {
      let env2 = peer.send(@aip.Event, Json::empty_object(), timestamp=1002L) catch {
        _ => panic()
      }
      let _ = receiver.recv_authorized(env2, auth, now=1002L)
      panic()
    } catch {
      @aip.Authorization(_) => rejected_after_revoke = true
      _ => panic()
    }
    (true, received, rejected_after_revoke)
  } catch {
    _ => (false, false, false)
  }
}
