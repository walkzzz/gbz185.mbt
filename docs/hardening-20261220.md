# 0.15.0 第三轮加固：注册身份、空发送者与队列容量

> 状态：【现行 · 0.15.0】｜责任：walkzzz｜数字口径：docs/metrics.json（`node scripts/check_docs.mjs` 校验）

本轮在第二轮数值域与协议容量之后，继续沿「注册响应可信度与无界状态」检查可判定缺陷；不改既有协议语义，仅新增 MQ 队列表容量公开面。

## 1. 薄弱项

| 编号 | 薄弱项 | 失效形态 | 落点 |
| --- | --- | --- | --- |
| H11 | `AipProtocol::handle_register_response` 直接采用响应 AIC 并置 `Active` | 畸形或空 AIC 也能激活身份；`accepted=true` 且 `aic=None` 时，若现有 AIC 为空，`is_registered()` 变为 true，后续 `dispatch` 以空 AIC 身份发信 | `aip/protocol.mbt` |
| H12 | `AipProtocol::receive` 未拒绝空 `sender_urn` | 空发送者可写入 `inbox_seq` 水位表并占用发送者槽位，返回的消息发送者为空串 | `aip/protocol.mbt` |
| H13 | `MqBroker` 只有每队列长度上限，没有队列表数量上限 | 任意收件人 URN 都可在 `queues` 映射中新建队列，队列拓扑无界增长（内存耗尽面） | `aip/mq.mbt` |
| H14 | `publish_fanout` 只预检每队列容量，未预检队列表容量 | 批次可能在部分新收件人入队后才触顶，违背「任一超限整批拒绝、零入队」的原子语义 | `aip/mq.mbt` |

## 2. 加固动作

1. **注册响应 AIC 校验（H11）**：`handle_register_response` 对响应分配或沿用的有效 AIC 调用 `@identity.aic_validate`；畸形、空串或缺失且现有为空的 AIC 一律抛 `Registry`，身份状态与 AIC 保持不变（fail-closed）。合法响应与「响应不带 AIC 但现有 AIC 合法」的既有路径不变。
2. **空发送者守卫（H12）**：`AipProtocol::receive` 在版本校验后、防重放查表前拒绝空 `sender_urn`（`Envelope("empty sender urn")`），不写入水位表。
3. **MQ 队列表上限（H13）**：`MqBroker::new(max_queues~ = 1024)` 与 `MqBroker::max_queues()`；新建队列统一走 `ensure_queue_slot`，达到上限或 `max_queues <= 0` 时 `publish` / `requeue` 抛 `Mq`，已有队列仍可继续接收消息。
4. **扇出原子预检（H14）**：`publish_fanout` 在容量预检前统计本批将新建的队列数，`queues.length() + new_queues > max_queues` 时整批拒绝，所有成员队列零入队。
5. **证据**：新增 3 例回归用例（`aip/protocol_deep_test.mbt` 2 例 + `aip/mq_test.mbt` 1 例）与变异点 M132–M135，逐点 KILLED；逐包 trace 重算核心覆盖并回写 `docs/metrics.json`。

## 3. 验证

| 门禁 | 结果 |
| --- | --- |
| `moon check --target all --warn-list +73 --deny-warn` | 四目标零警告 |
| `moon test --target native` | **504/504 全绿** |
| `moon test --target wasm` | **447/447 通过**（便携目标同源口径） |
| 新增变异点 M132–M135 | 逐点 **KILLED** |
| 变异矩阵合计 | **135/135 KILLED** |
| 核心覆盖率（逐包 trace 求和） | **3040/3047 = 99.8%**；`wire/wire` **201/201**、`aip/aip` **594/594**（`aip/mq.mbt` **100/100**） |

## 4. 兼容性与残余风险

- 合法 AIC 的注册响应行为不变（含 `aic: None` 沿用现有合法 AIC 的测试）；仅畸形/空 AIC 从「静默激活」改为 `Registry` 拒绝。
- `MqBroker::new` 仅新增带默认值的可选标签参数 `max_queues~ = 1024`，旧调用方无需修改；新增 `MqBroker::max_queues()` 观测面。需要超过 1024 个收件人队列的部署应显式调大队列上限或在外层分片。
- 死信数组仍为内存数组（持久化属上层，见 GAP-8）；本轮只约束收件人队列表拓扑，不改变死信语义。
- 仍保留的边界见 `docs/known-gaps.md`：GAP-29 的外部模糊测试尚未纳入；GAP-46 的六处「宜/可」条款仍不内置。
