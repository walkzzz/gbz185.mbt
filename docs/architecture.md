# 架构设计（gbz185.mbt 0.15.2）

> 状态：【现行 · 0.15.2】｜责任：walkzzz｜数字口径：docs/metrics.json（`node scripts/check_docs.mjs` 校验）


> 范围：`walkzzz/gbz185.mbt` —— GB/Z 185-2026《人工智能 智能体互联》第 1-7 部分协议栈。
> 本文描述包边界、依赖方向、关键决策与数据流；数字口径见 [TEST_REPORT.md](TEST_REPORT.md)。

## 1. 包分层

```
            GB/Z 185 协议栈（上层调用下层，依赖单向）
 ────────────────────────────────────────────────────────────────
  185.7  tooling/         ToolDescriptor 单源模型 · ToolRegistry · 调用日志
  185.6  aip/             AipEnvelope · AipProtocol · AipSession · RouteTable · fanout
  185.5  discovery/       AgentNode · AgentNode::matches · match_nodes
  185.4  capability/      AgentCapabilitySet · covers / covers_any / missing · 描述摘要规范串
  185.3  registry/        TokenRegistry · CAIVerifier 注入 · 生命周期 · 审计 · 描述发布/变更态机（185.4 §7/§8）
  185.2  identity/        AIC 校验 · IdentityStatus · AgentIdentity
  185.1  arch.mbt（根包）  双模式 · 全局模型 · 互联角色
 ────────────────────────────────────────────────────────────────
  公共层  wire/            ProtocolError 特征 · JSON helpers · 常量
          verify/          moon prove 证明函数（Z3）
          transport_async/ TCP NDJSON · TLS 指纹钉扎（native-only 扩展）
  增强层  control/         三层回路 · 控制卡 · 错误预算 · 重试熔断 · 证据包
```

依赖方向固定：`aip → discovery → capability → identity → wire`；`registry → discovery → capability`（发布态机需要描述模型与审计链）；`tooling → wire`；`transport_async → aip + wire`；`control → verify + wire`（增强层单向，协议包不依赖 control）。**不存在反向依赖**，因此核心包可在 js / wasm / wasm-gc / native 四目标编译。

## 2. 关键设计决策

| 决策 | 说明 | 代价 / 边界 |
| --- | --- | --- |
| **sans-I/O 核心** | 协议核心不感知时钟与网络；时间戳、传输由调用方注入 | 调用方须自备时钟与 I/O |
| **wire 统一错误契约** | `ProtocolError`（part / code / message）由各包 suberror 实现 | 新增包须实现三方法 |
| **trait/闭包注入** | `CAIVerifier`（凭证校验）、`ToolCallable`（工具实现）、`PublisherGate`（发布者身份/权限）、`EventDigest`（摘要算法）均为 `pub(open)` 注入点 | 核心零 mooncakes 依赖；摘要算法与授权策略由宿主决定 |
| **Int64 数字字段显式 `Json::number`** | 避免 Int64 默认序列化为字符串造成 JS 端类型漂移 | 反序列化统一走 `json_int64_field` |
| **消息标识单源** | `AipEnvelope::message_id` 定义 `sender#seq`；接收侧 `AipMessage` 复用 | 禁止在别处拼接 ID |
| **mbti 契约入库** | `moon info` 生成 `.mbti` 并提交，CI 检查漂移 | 任何公开签名变更须同提交 |
| **MQ 分发模型** | `MqBroker` / `MqQueue` 按收件人 FIFO 队列：publish / pop / requeue / 死信；容量背压显式拒绝（默认 1024，与注册表同量级）；broker 不裁决 seq | sans-I/O 内存队列模型，真实 MQ 后端（RabbitMQ/RocketMQ 等）接入属上层；防重放裁决保持在 `AipProtocol::receive`（Z3 证明） |
| **控制回路为增强层** | `control/` 提供控制卡审计、错误预算、重试预算、熔断、冗余独立性与证据包；`card.audit` 四档（Incomplete/HeuristicOnly/Verifiable/Quantitative）决定是否允许定量控制或条件性实验 | 非 GB/Z 185 条文；不反向依赖协议包；真实执行器与组织治理属上层（见 [control-loop.md](control-loop.md)） |

## 3. 核心数据流

### 3.1 注册（185.3 客户端面）

`AipProtocol::register_request` → 外部注册中心 → `AipProtocol::handle_register_response`
→ 身份置为 `Active` 并写入 AIC（`is_registered()` 由 `IdentityStatus::is_active` 投影）。

### 3.2 发现（185.5 客户端面）

`AipProtocol::discover_request` → `DiscoverResponse` → `handle_discover_response`
（跳过自身与不可发现节点；同 URN 内容变化才计数）→ `peer_urns()` 给出稳定清单。

### 3.3 交互（185.6）

`dispatch`：`is_registered` 门槛 → 群组 URN 直通 / 单播须已发现 → `verify.next_seq` 推进序号 → 信封。
`receive`：版本 / 收件人 / 自环 / `verify.inbox_advance` 防重放 → `AipMessage`（`message_id` 取 `env.message_id()`）。
`fanout`：成员列表展开为逐成员信封，各对端序号空间独立。

### 3.4 能力与发现匹配（185.4 / 185.5）

`AgentCapabilitySet::covers` 为全量覆盖；`covers_any` 为任一匹配；`missing` 返回缺失项（保持顺序、去重）。
`AgentNode::matches` 是发现过滤的原子判定（可见性 + 覆盖），`match_nodes` 逐节点复用，保证单点/批量语义一致。

### 3.5 MQ 分发（185.6 互联面）

`MqBroker::publish`（按 `recipient_urn` 寻址入队）→ 每收件人 FIFO 队列 → `pop_next`（投递点：信封移交调用方，sans-I/O 无隐式 ack）→ `AipProtocol::receive`（防重放裁决不变，Z3 证明）。
群组：`publish_fanout` = 成员按 URN 去重 → `fanout`（§8.3 排除发送者）→ 容量原子预检（任一成员队列满则整批拒绝、零入队）→ 逐成员入队。
投递语义钉扎：at-least-once 位于 broker→consumer 一跳（pop 后调用方持有信封）；毒消息（`receive` 拒绝：stale seq / 版本 / 自环）由调用方显式 `dead_letter`（记原因），broker 从不自动重投——毒消息不循环；瞬态失败走显式 `requeue`（插入队首，保持按发送者 seq 序），重试预算由调用方管。队列容量防护使用证明函数 `verify.mq_publish_within_capacity`（与 `register_within_capacity` 同构）。

## 4. 排序语义（重要）

MoonBit 的 `Compare for String` 是 **shortlex（先长度、后逐字符）**。因此：

- `TokenRegistry::urn_list`、`AipProtocol::peer_urns`、`ToolRegistry::names` 返回 **shortlex 确定性顺序**；
- 本栈 URN 等长时等价于字典序；
- 若下游需要严格字典序，请自行 `sort_by` 逐字符比较，不要假设 `sort()` 是字典序。

## 5. 不变量

- `AipProtocol::invariant`：`outbox_seq >= 0` 且自身 URN 具有 `urn:agent:` 前缀。
- 防重放：同一发送者的序号严格递增（Z3 证明 `next_seq` / `inbox_advance`，并被真实调用）。
- 注册容量：`register` 在 `count >= max_entries` 时拒绝（`verify.register_within_capacity`）。
- 能力检索剪枝：候选能力条目数 < 去重需求数时必然不覆盖（严格等价优化，见 [performance.md](performance.md)）。
- 错误预算：`remaining ∈ [0, total]`（`verify.budget_remaining`）；政策随消耗单调不放松（`budget_policy_monotone`）。
- 重试预算：毫令牌恒在 `[0, capacity×1000]`；非幂等请求不消耗令牌（`allow_retry`）。
- 冗余：存在共同原因时有效冗余度为 1（`verify.redundancy_effective`）。

## 6. 包边界与不做的部分

- `aip` 只做「群组地址扇出」协议语义，组内编排属上层应用。
- `tooling` 只提供单源描述与调用流程；具体工具实现由 `ToolCallable` / 闭包注入。
- `transport_async` 为扩展包，`supported_targets = "native"`；核心不依赖它。
- 不含协议端点服务、编码侧 UI、国密套件（0.5.0 候选，见 [known-gaps.md](known-gaps.md)）。
- MQ 分发（0.5.0）提供 sans-I/O 队列模型（§3.5）；真实 MQ 后端接入属上层职责。
- `control`（0.6.0）只提供判据与证据结构：不执行限流/回滚，不做组织治理与因果推断（[control-loop.md](control-loop.md) §9）。
