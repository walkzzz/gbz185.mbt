// GB/Z 185-2026 AIP 最小演示：智能体节点 → 会话收发 → 群组扇出 → §9 鉴别断言。
// GB/Z 185-2026 AIP minimal demo: agent node -> session -> fanout -> §9 assertion.
// 运行 / Run: moon run examples/echo_demo

///|
/// 演示用凭证校验器（生产为 CAI 过程凭证验证，如 mooncred）
struct AcceptAnyCredential {}

///|
impl @registry.CAIVerifier for AcceptAnyCredential with fn verify(_self, _cai) {
  true
}

///|
/// 演示用签名器（生产为 HMAC-SM3 / SM2；此处仅演示契约）
struct DemoSigner {}

///|
impl @registry.AssertionSigner for DemoSigner with fn sign(_self, claims) {
  "demo-mac:" + claims
}

///|
impl @registry.AssertionSigner for DemoSigner with fn verify(_self, claims, mac) {
  mac == "demo-mac:" + claims
}

///|
fn main {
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
  let assertion = @registry.TokenRegistry::issue_assertion(
    registry,
    node.urn,
    "cai:demo",
    AcceptAnyCredential::{ },
    DemoSigner::{ },
    session_id=session.session_id(),
    now=1000L,
    ttl=300L,
  ) catch {
    _ => panic()
  }
  println(
    "Assertion: subject=\{assertion.subject_urn()} session=\{assertion.session_id()} exp=\{assertion.expires_at()}",
  )
  let authorized = @registry.TokenRegistry::authorize_session(
    registry,
    assertion,
    DemoSigner::{ },
    session.session_id(),
    now=1001L,
  ) catch {
    _ => panic()
  }
  println("Authorized session: \{authorized}")
  let replay = @registry.TokenRegistry::authorize_session(
    registry,
    assertion,
    DemoSigner::{ },
    session.session_id(),
    now=1002L,
  ) catch {
    _ => panic()
  }
  println("Replay rejected: \{!replay}")

  // 形式化不变量断言（verify 包证明函数的运行时投影）
  // Formal invariant assertion (runtime projection of proven functions)
  println("Session messages: \{session.message_count()}")
}
