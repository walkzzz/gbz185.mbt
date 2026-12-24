# 迁移指南（迁入 gbz185.mbt 0.15.2）

> 状态：【现行 · 0.15.2】｜责任：walkzzz｜数字口径：docs/metrics.json（`node scripts/check_docs.mjs` 校验）


> 适用：从「手写 JSON 协议 / 自定义 RPC / 上游仓颉运行时」迁到本库的项目。

## 1. 迁移步骤

### 1.1 依赖与包选择

```bash
moon add walkzzz/gbz185.mbt@0.4.0
moon update
```

按需引入包（不要引入不需要的分部）：

| 需求 | 包 |
| --- | --- |
| 身份码校验 | `identity` |
| 注册/鉴权/生命周期 | `registry` |
| 能力描述与匹配 | `capability` |
| 发现过滤 | `discovery` |
| 信封/会话/路由/扇出 | `aip` |
| 工具描述与调用 | `tooling` |
| 错误契约与 JSON helpers | `wire` |
| TCP/TLS 传输 | `transport_async`（native-only） |

### 1.2 把自有协议映射到 wire 模型

1. 身份：把自有 ID 映射为 AIC（`aic_validate` 校验），状态写入 `IdentityStatus`；
2. 注册：实现 `CAIVerifier`（凭证校验），用 `TokenRegistry::register` 取回 AIC；
3. 能力：把技能/工具清单写入 `AgentCapabilitySet::capabilities`；
4. 发现：用 `AgentNode::from_frontmatter` 构造节点，`match_nodes` 过滤；
5. 交互：`AipProtocol::dispatch` / `receive` 替换自有收发；
6. 工具：用 `ToolDescriptor` 单源替换自有工具描述，`ToolRegistry` 记录调用。

### 1.3 传输接入

协议核心 sans-I/O。若已有 TCP 通道：

- 直接复用 `transport_async::ndjson_encode` / `ndjson_decode` 做帧编解码；
- 或自定义 Transport：`receive` 的输入就是 `AipEnvelope`，无需适配核心。

### 1.4 行为对齐检查表

| 检查项 | 期望 |
| --- | --- |
| 序号推进 | 每次 `dispatch` 严格 +1（`outbox_seq()` 可观测） |
| 防重放 | 重复/倒退序号被 `receive` 拒绝（`inbox_watermark()` 可观测） |
| 群组扇出 | 成员数 = 信封数；各成员 recipient 正确替换 |
| 消息标识 | `AipEnvelope::message_id() == "sender#seq"`，与 `AipMessage.message_id` 一致 |
| 能力匹配 | `covers(req) == (missing(req).length() == 0)` |
| 发现过滤 | `match_nodes` 与逐节点 `matches` 结果一致 |
| 排序 | `urn_list` / `peer_urns` / `names` 为 shortlex（见 §3） |

## 2. 常见坑

1. **Int64 与 JSON 数字**：信封 `seq` / `timestamp` 必须用 `Json::number(x.to_double())`；直接用 `Json(x)` 会得到字符串，JS 端 `from_json` 将拒绝。
2. **`Option[X]` 没有 `.to_json()`**：可选字段须显式 `match`（空值写 `Json::null()`）。
3. **跨包实现 trait 需要 `pub(open)`**：自定义 `CAIVerifier` / `ToolCallable` 时不要改核心包可见性。
4. **async 测试限制**：MoonBit 测试块不可调用 async 函数；`transport_async` 的 E2E 走 `cmd main` + shell 脚本。
5. **.mbti 契约**：升级后先 `moon info` 并检查 `pkg.generated.mbti` diff，再改代码。
6. **排序不是字典序**：MoonBit `String` 的 `Compare` 为 shortlex；需要严格字典序请自定义比较。

## 3. 从旧版 0.1.0 升级（0.1.0 → 0.2.0）

- 新增 API（无破坏）：`IdentityStatus::is_active`、`AgentIdentity::is_active`、
  `AgentCapabilitySet::count/covers_any/missing`、`AgentNode::matches`、
  `TokenRegistry::is_registered/urn_list`、`AipProtocol::is_registered/outbox_seq/inbox_watermark/peer_urns`、
  `AipEnvelope::message_id`、`AipSession::session_id/local_urn/remote_urn/outbox_seq`、
  `RouteTable::is_member`、`ToolRegistry::is_registered/names`。
- 行为优化（语义等价）：`find_by_capability` 需求去重 + 长度剪枝。
- 口径修正：覆盖率统一为插桩点口径（91.8%），旧「94.8%」不再引用。

## 4. 0.2.1（演示层语义修正）

- `playground` 的 `aip_make_envelope` / `aip_validate` / `aip_fanout_count` 增加取值语义：
  空 sender/recipient、`seq ≤ 0`、`timestamp < 0` 被拒绝；扇出 0 成员返回 **-2**。
- 库核心契约（`aip` 包）**未变**；仅演示层包装更严格。若下游直接复用演示层函数，需按新语义处理返回值与错误信息。

## 5. 从 0.2.x 升级（0.3.0 破坏性变更）

- `ToolDescriptor` 增 `version` / `output_schema` 字段；wire JSON 增 `toolVersion` / `toolOutputParam` 必需键，`validate` 收紧为表 1 六属性（旧描述 JSON 需补两键）。
- `RegistryEvent` 变体签名：`Locked(String)` → `Locked(String, String)`（加原因代码）；变体数 6 → 8。
- `RouteTable::fanout` 结果**排除发送者**（185.6 §8.3）；0.2.x 行为（发送者在群时收自己一份）属语义缺失。
- 其余为加法式：185.2 `aic_parse` / 185.4 `AgentDescription` / 185.3 更新解锁 / 185.6 内容平面 / 185.7 表 2-6 / 185.5 `DiscoveryFilter`。

## 6. 0.3.0 → 0.4.0（加法 + 语义收紧）

- 加法 API（无破坏）：`AipProtocol::dispatch` / `AipSession::send` 可选 `timestamp~`；`TokenRegistry::new` 可选 `aic_serial_max~`（默认 999999）；wire `json_object_field_strict` / `json_optional_object`。
- 语义收紧（下游若曾依赖旧宽松行为需适配）：
  - 信封 `from_json` 拒绝 `seq < 1`；
  - `AipSession::recv` 拒绝协议版本不匹配的信封；
  - 185.7 / 185.6 标准字段非对象即 `BadType`（原先部分槽位宽松接受）；
  - AIC 序列空间耗尽改抛 `InvalidAic`（原先截断后重复分配）；
  - `list_active` / `find_by_capability` 输出 URN shortlex 确定性排序（原先按内部 Map 顺序）。

## 7. 回滚策略

0.4.0 不存在删除或改名（0.3.0 破坏性变更见 §5）；如需回滚：0.4.x 钉回 0.3.0 即得（纯加法无逆向适配），跨过 0.3.0 回 0.2.x 时按 §5 逆向适配。`playground` 与 `docs/` 不参与库 API，不影响下游编译。

## 8. 从 0.4.x 升级到 0.5.0（加法 + 1 处破坏性）

- 加法 API（无破坏）：`MqBroker` / `MqQueue` / `DeadLetterEntry`（`aip/mq.mbt`）：`MqBroker::new(max_queue_length~)` / `publish` / `front` / `pop_next` / `requeue` / `dead_letter` / `publish_fanout` / `queue_urns` / `pending_count` / `total_pending` / `dead_letter_count` / `dead_letters`；`verify.mq_publish_within_capacity`。
- **破坏性**：`AipError` 新增 `Mq(String)` 变体（code `AIP-6006`）——对 `AipError` 做穷尽 `match` 的下游编译失败，需补 `Mq` 分支；`catch { _ => }` 通配捕获不受影响。
- `AipProtocol` / `RouteTable` / `AipEnvelope` / wire JSON 契约不变；`.mbti` diff 限于 aip 包新增与 `AipError` 变体。
- 回滚：0.5.x 钉回 0.4.1 即得（MQ 为独立新文件，既有 API 无语义变化）。

## 9. 从 0.5.x 升级到 0.6.0（纯加法新包）

- 新包 `control/`（**工程增强层，非 GB/Z 185 条文**）：`ControlTier` / `ControlCard` / `Observable` / `ControlAction` / `SafetyEnvelope` / `CardAudit` / `SloSpec` / `ErrorBudget` / `BudgetAction` / `RetryBudget` / `CircuitBreaker` / `BreakerState` / `ReplicaProfile` / `EvidencePack` / `ControlError`；均需显式 `@control` 导入。
- `verify` 追加 8 个函数（`budget_remaining` / `budget_policy_rank` / `budget_policy_monotone` / `retry_after_charge` / `retry_refill` / `breaker_trips` / `breaker_permits` / `redundancy_effective`）——纯加法。
- 既有 11 包 API 与 wire 契约**零变更**；`control → verify + wire` 单向依赖，`aip` / `tooling` 不反向依赖，接入与否由使用方决定。
- 回滚：0.6.x 钉回 0.5.0 即得（新包与既有 API 无耦合）。

## 10. 从 0.6.x 升级到 0.7.3（纯加法，未发布）

- 新增公开 API（不改变既有签名语义）：`registry/assertion.mbt`（`issue_assertion` / `check_assertion` / `authorize_session`）、`registry/challenge.mbt`（挑战签发与绑定）、`aip/auth.mbt`（会话门禁 `AuthorizedSessions` / `recv_authorized`）、`signer/`（SM2 断言签名）、`transport_async/mtls.mbt` 的 `TlsTcpChannel::shutdown`；
- 行为收紧（fail-closed）：断言校验新增 `iss`/`aud` 绑定与 claims 自洽重算、时效窗口与 nonce 清理、epoch 饱和即拒；`close` 仍为硬关闭，`shutdown` 负责刷 `close_notify`——依赖「`close` 优雅收尾」的调用方需改调 `shutdown`；
- 0.6.x 的公开 API 未被删除或改签名，旧代码可直接编译；若使用自定义断言签名器，需实现新增的 `Signer` 扩展方法（类型化错误，缺省不通过）；
- 依赖：`moonbitlang/async@0.22.9`（async 传输与 TLS 示例）。
