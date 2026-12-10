// GB/Z 185-2026 AIP 最小演示：智能体节点 → 会话收发 → 群组扇出 → §9 鉴别断言。
// GB/Z 185-2026 AIP minimal demo: agent node -> session -> fanout -> §9 assertion.
// 运行 / Run: moon run examples/echo_demo
//
// §9 的断言签名用真实 SM2（signer 包）：mac = SM2(sk, 规范串, ID) 的 hex。
// 演示私钥与 nonce 派生的注意事项见 examples/sm2_assertion。

///|
/// 演示用凭证校验器（生产为 CAI 过程凭证验证，如 mooncred）
priv struct AcceptAnyCredential {}

///|
impl @registry.CAIVerifier for AcceptAnyCredential with fn verify(_self, _cai) {
  true
}

///|
pub fn run() -> Unit {
  // GB/Z 185.5：构造智能体节点（AGENTS.md frontmatter 字段映射）
  // GB/Z 185.5: build agent node (AGENTS.md frontmatter field mapping)
  let node = @discovery.AgentNode::from_frontmatter(
    "urn:agent:walkzzz:demo",
    "Demo Agent",
    Active,
    true,
    ["skill:demo"],
    ["text"],
    ["text"],
  )
  println("Agent: \{node.urn} (ACS caps=\{node.acs.capabilities.length()})")

  // GB/Z 185.6：打开会话（sans-I/O 演示——真实传输见 transport_async 包）
  // GB/Z 185.6: open session (sans-I/O demo — real transport lives in transport_async)
  let session = @aip.AipSession::open(
    "demo-session", "urn:agent:walkzzz:demo", "urn:agent:peer",
  )
  let env = session.send(TaskRequest, ("demo payload" : Json)) catch {
    _ => panic()
  }
  println("Sent: seq=\{env.seq} -> \{env.recipient_urn}")

  // 会话内接收（对端回执：身份反转 + 独立序号空间）
  // In-session receive (peer reply: swapped identity + independent seq space)
  let reply = {
    ..env,
    sender_urn: "urn:agent:peer",
    recipient_urn: "urn:agent:walkzzz:demo",
    seq: 1L,
  }
  let msg = session.recv(reply) catch { _ => panic() }
  println("Recv: \{msg.message_id} payload=\{msg.payload.stringify()}")

  // GB/Z 185.6：群组扇出（群组信封展开为逐成员信封）
  // GB/Z 185.6: group fanout (group envelope expands per member)
  let out = @aip.fanout(env, ["urn:agent:m1", "urn:agent:m2"][:])
  println("Fanout: \{out.length()} envelopes")

  // GB/Z 185.3 §9：身份鉴别断言 —— 过程凭证验证 → 断言签发 → 会话授权衔接
  // GB/Z 185.3 §9: authentication assertion — credential verify → issue → session authorize
  let registry = @registry.TokenRegistry::new()
  let _ = @registry.TokenRegistry::register(registry, node, AcceptAnyCredential::{
  }) catch {
    _ => panic()
  }
  let signer = @sm2_assertion.demo_signer()
  let assertion = @registry.TokenRegistry::issue_assertion(
    registry,
    node.urn,
    "cai:demo",
    AcceptAnyCredential::{ },
    signer,
    session_id=session.session_id(),
    now=1000L,
    ttl=300L,
    issuer=session.local_urn(),
    audience=session.remote_urn(),
    scope=["cap:echo"],
    challenge="chal:demo-1",
  ) catch {
    _ => panic()
  }
  println(
    "Assertion: subject=\{assertion.subject_urn()} session=\{assertion.session_id()} exp=\{assertion.expires_at()}",
  )
  // 断言签名是 SM2 的 64 字节 r||s（hex 128 字符），不是前缀拼接
  println(
    "Assertion MAC: SM2 id=\{signer.signing_id().length()}B len=\{assertion.mac().length()}",
  )
  // 绑定字段（iss/aud）进规范串：版本升 @2，改任一字段都会改变签名
  println(
    "Assertion binding: v\{assertion.claims_version()} iss=\{assertion.issuer()} aud=\{assertion.audience()}",
  )
  // 范围与挑战值也进规范串：版本升 @3（GB/Z 185.3 §9.2 a)2 / b)3）
  println(
    "Assertion scope: scope=\{@registry.scope_text(assertion.scope())} chal=\{assertion.challenge()}",
  )
  // 审计哈希链（§7.2 c)）：SM3 链式摘要，任一记录被改都会在 first_tampered 暴露
  let audit = @registry.AuditChain::new()
  let _ = audit.append(
    @sm2_assertion.demo_digest(),
    "assert:\{assertion.subject_urn()}",
  )
  let _ = audit.append(
    @sm2_assertion.demo_digest(),
    "authorize:\{assertion.session_id()}",
  )
  println(
    "Audit chain: entries=\{audit.len()} head=\{audit.head()[:16]} verify=\{audit.verify(@sm2_assertion.demo_digest())}",
  )
  let authorized = @registry.TokenRegistry::authorize_session(
    registry,
    assertion,
    signer,
    session.session_id(),
    now=1001L,
    issuer=session.local_urn(),
    audience=session.remote_urn(),
    scope=["cap:echo"],
    challenge="chal:demo-1",
  ) catch {
    _ => panic()
  }
  println("Authorized session: \{authorized}")
  let replay = @registry.TokenRegistry::authorize_session(
    registry,
    assertion,
    signer,
    session.session_id(),
    now=1002L,
    issuer=session.local_urn(),
    audience=session.remote_urn(),
  ) catch {
    _ => panic()
  }
  println("Replay rejected: \{!replay}")

  // 篡改检测：改动规范串后同一 mac 必须验签失败（SM2 验签，非字符串比较）
  let tampered = assertion.claims().replace(old="exp=1300", new="exp=9300")
  println(
    "Tampered claims rejected: \{!signer.verify_claims(tampered, assertion.mac())}",
  )

  // §9 结论 → 185.6 会话门禁：授权前收不到包，授权后能收，撤销后立刻收不到
  let (chain_auth, chain_recv, chain_revoked) = @sm2_assertion.run_guarded_chain(
    "urn:agent:walkzzz:demo", "urn:agent:peer", "demo-session",
  )
  println(
    "Guarded chain: authorized=\{chain_auth} recv=\{chain_recv} revoked_rejects=\{chain_revoked}",
  )

  // 形式化不变量断言（verify 包证明函数的运行时投影）
  // Formal invariant assertion (runtime projection of proven functions)
  println("Session messages: \{session.message_count()}")
}
