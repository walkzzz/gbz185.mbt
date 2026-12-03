# GB/Z 185.6 AIP 交互协议示例（doctest）

本文件代码块标记 `nocheck`：当前工具链（moon 0.1.20261126 / 1.0-rc）的
`moon check` 与 `moon test` 均不执行 `.mbt.md` 代码块（2026-12-03 实测：
植入类型错误不报错、翻围栏后测试数不变），示例与 aip 包单元测试保持同步；
工具链支持 doctest 后将围栏改回 `moonbit` 纳入门禁。

## 构造智能体节点与注册请求

```moonbit nocheck
let node = @discovery.AgentNode::from_frontmatter(
  "urn:agent:walkzzz:demo",
  "Demo Agent",
  @identity.Active,
  true,
  ["skill:demo"],
  ["text"],
  ["text"],
)
let req = @aip.AipProtocol::register_request(@aip.AipProtocol::new(node))
assert_true(req.node.identity.identity_status is @identity.Active)
```

## 会话内收发（GB/Z 185.6 防重放契约）

```moonbit nocheck
let session = @aip.AipSession::open(
  "urn:agent:a",
  "urn:agent:a",
  "urn:agent:b",
)
let env = session.send(@aip.Event, ("hello" : Json)) catch { _ => panic() }
assert_eq(env.seq, 1L)
let back = @aip.AipEnvelope::from_json(env.to_json()) catch { _ => panic() }
assert_eq(back, env)
```
