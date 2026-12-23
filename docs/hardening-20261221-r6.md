# 0.15.1 第六轮加固：注册序列、凭证时钟与空白声明（2026-12-21）

> 状态：【现行 · 0.15.2】｜责任：walkzzz｜数字口径：docs/metrics.json（`node scripts/check_docs.mjs` 校验）

接续 0.15.1 标准身份码接线，按测试系统四层模型（L1 契约 / L2 度量 / L3 门禁 / L4 反馈）与状态向量复核后发现：分配失败会泄漏序列号、缺时钟路径在三处凭证入口口径不一、占位空白串被当成「已声明」、空会话/裸群组前缀仍可进入状态。全部按 fail-closed 收紧，不改既有协议语义。

## 1. 薄弱环节与修法

| 编号 | 薄弱环节 | 位置 | fail-closed 修法 |
| --- | --- | --- | --- |
| R6-1 | 失败注册泄漏 AIC 序列号，重复拒绝可耗尽分配区间 | `registry/registry.mbt` | `register` / `register_with_validity` 先预检 `seq >= aic_serial_max`（达上限抛 `InvalidAic("AIC serial space exhausted …")`）再递增；分配后任何拒绝经 `errdefer` 回退序号 |
| R6-2 | 断言序列号到 `Int32` 上限后回绕，复用 nonce 空间 | `registry/assertion.mbt` | `assertion_seq == 2147483647` 时记 `AuthenticationDenied` 并抛 `CredentialDenied` |
| R6-3 | 缺时钟（`now = 0`）时过期凭证在 `authenticate` / `renew` / `issue_assertion` 被当作仍有效 | `registry/registry.mbt`、`registry/assertion.mbt` | 新增 `expiry_clock_rejected(now, expires_at)`：`now <= 0` 与 `now > expires_at` 同判过期，三入口统一调用 |
| R6-4 | 控制卡 `model_basis` / `hypothesis` / `takeover` 等字段用仅空白串即可满足 | `control/card.mbt` | `control_blank` 判定空格/制表/换行/回车；`Observable::measurable`、`SafetyEnvelope::bounded`、`ControlCard::audit` 全部拒绝仅空白声明 |
| R6-5 | 工具描述符 `name` / `description` / `version` 与 MCP `server` 接受仅空白串 | `tooling/tooling.mbt`、`tooling/toolcall.mbt` | `tool_blank` 统一判空；`ToolDescriptor::validate` / `from_json` / `ToolDescription::validate_full` 拒绝仅空白字段 |
| R6-6 | `AuthorizedSessions::grant` 接受空会话标识与负到期时间 | `aip/auth.mbt` | `session_id` 为空或 `expires_at < 0L` 时直接忽略，不写入授权表 |
| R6-7 | `dispatch` 接受恰好等于群组前缀的收件人，生成无成员群组信封 | `aip/protocol.mbt` | `recipient_urn == @wire.group_urn_prefix()` 抛 `Dispatch("empty group urn")` |

## 2. 证据

- **回归测试**：`registry/registry_clock_test.mbt` 新增（凭证有效期缺时钟在认证/续期/断言三处 fail-closed）；`registry/registry_wbtest.mbt` 增补（失败注册回滚序号与区间耗尽短路、AIC 冲突回滚）；`control/control_test.mbt` 增补（空白声明不算声明）；`tooling/tooling_errors_test.mbt` 增补（空白字段/空白 server 拒绝）；`aip/auth_test.mbt` 增补（空标识与负到期不写入授权表）；`aip/protocol_deep_test.mbt` 增补（裸群组前缀派发拒绝）。
- **测试口径**：native **534/534 全绿**；便携目标（js / wasm / wasm-gc）各 **476/476**（差额 58 全部来自 native-only 包）
- **变异矩阵**：**170/170 KILLED**（新增 M163–M170：失败注册不回滚序号、分配区间耗尽预检移除、凭证缺时钟守卫移除、断言序列饱和移除、控制卡空白判据丢失、工具描述符空白判据丢失、负会话到期写入、裸群组前缀派发；同步既有模式 M30/M38/M40/M141/M142/M152）
- **核心覆盖率**：**3164/3176 = 99.6%**（逐包 trace 求和）；`registry/registry.mbt` **283/291 = 97.2%**、`registry/assertion.mbt` **146/146 = 100.0%**、`control/card.mbt` **128/128 = 100.0%**、`aip/protocol.mbt` **94/94 = 100.0%**、`tooling/tooling.mbt` **123/123 = 100.0%**
- **门禁**：`moon check --target all --warn-list +73 --deny-warn` 零警告；数字口径回写 `docs/metrics.json`

## 3. 状态向量

| 维 | 本轮前 | 本轮后 |
| --- | --- | --- |
| 通过率 `p` | 524/524 <!-- metrics:history 0.15.1 --> | 534/534 |
| 核心覆盖 `c` | 3137/3149 = 99.6% <!-- metrics:history 0.15.1 --> | 3164/3176 = 99.6% |
| 变异击杀 `m` | 162/162 <!-- metrics:history 0.15.1 --> | 170/170 |

历史数字仅在本表保留时点对照，不承担现状口径；当前值唯一来源为 [`metrics.json`](metrics.json)。
