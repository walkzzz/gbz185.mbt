# 全仓库测试系统审计与第四轮加固（2026-12-20）

> 状态：【现行 · 0.15.0】｜责任：walkzzz｜数字口径：docs/metrics.json（`node scripts/check_docs.mjs` 校验）

本轮按《测试系统理论》的 `TS = ⟨O, R, M, G, F, θ⟩` 框架审视全仓库，而不是只盯单个协议包：先补齐 L1 契约（可观察的公开接口约定）与 L2 观测（覆盖率/变异盲区、可被刷满的证据指标），再让 L3 门禁与 L4 反馈回路沉淀为回归用例与变异点。

## 1. 理论落点与状态向量

| 层 | 本仓对应物 | 本轮动作 |
| --- | --- | --- |
| L1 规范层 | 公开 API 契约、快照隔离、输入合法性 | 修复注册表/断言/委托/发布的数组别名泄漏；补公开 API 直接断言；会话空标识与 MCP 空 server fail-closed |
| L2 观测层 | 测试通过率、覆盖率、变异矩阵、证据完整度 | 修正预算数值度量的溢出回绕；让空串/重复项不能刷满证据包；新增本轮覆盖 |
| L3 决策层 | `moon check` / contract / prove / mutation / docs gates | 变异矩阵纳入 `aip/session.mbt` 与 `control/evidence.mbt`；新增 M136–M150 |
| L4 进化层 | 缺陷 → 回归用例 → 变异点 → 文档/metrics 回写 | 变异器在源文件未加载时显式 `HARNESS-ERROR`，避免把配置漂移伪装成 NOT-APPLIED |

状态向量实测：通过率 `p = 519/519`（native；便携 `461/461`），核心覆盖 `c = 3111/3118 = 99.8%`，变异 `m = 158/158 KILLED`。库形态没有线上发布流量，逃逸率 `e`、MTTR `τ` 与构建反馈时长 `t_fb` 暂无仓内数据；这属于观测边界（见 §5），不以通过率冒充。

## 2. 全仓库薄弱项（按层识别）

| 编号 | 层 | 薄弱项 | 失效形态 | 落点 |
| --- | --- | --- | --- | --- |
| F1 | L1 | 注册表内部 `AgentNode` 的 ACS 数组是可变引用 | 调用方在 `register`/`update` 后 push 能力，或在 `lookup`/`list_active`/`find_by_capability` 返回值上 push，直接改写注册表能力集，绕过审计与 `auth_epoch` | `registry/registry.mbt` |
| F2 | L1 | 断言/委托范围与发布变更清单访问器直接返回内部数组 | 改写 `scope()` / `changes()` 返回值即可篡改已签名范围或变更台账 | `registry/assertion.mbt`、`registry/delegation.mbt`、`registry/publication.mbt` |
| F3 | L1 | 会话的 `session_id` / 本端 URN / 对端 URN 允许空串 | 空标识会话被打开后仍可 `send`/`recv`，产出无法被对端校验的畸形信封 | `aip/session.mbt` |
| F4 | L1 | `ToolDescriptor` 的 MCP 绑定允许空 server | `validate()` 放行、`from_json` 接受 `"server": ""`，MCP 路由目标缺失却被当作合法描述 | `tooling/tooling.mbt` |
| F5 | L2 | 预算数值度量乘除/累加溢出 | 大额坏时间使 `burn_per_mille` 从 Int32 回绕成负数、`allowed_bad_seconds` 溢出成负预算，门禁读到反向信号 | `control/budget.mbt` |
| F6 | L2 | 证据包完整度可被空串/重复项刷满（Goodhart 风险） | `[" ", " "]` 计入两个替代方案，纯空白必填位被视为已填，`is_complete()` 失真 | `control/evidence.mbt` |
| F7 | L3 | 变异矩阵源文件清单是硬编码的 29 个文件 | 新文件（`aip/session.mbt`、`control/evidence.mbt`）加入后仍未被观测；源文件未加载时只报 NOT-APPLIED，配置漂移易被当成“已执行” | `scripts/mutation_test.mbtx` |
| F8 | L3 | 部分公开函数没有直接断言 | 审计基线中 14 个公开函数名未在测试中出现；其中 6 个核心函数本轮补齐，示例辅助函数与无公开构造器的队列方法另行登记 | `wire/constants.mbt`、`aip/protocol.mbt`、`control/retry.mbt`、`signer/sm2_signer.mbt`、`registry/publication.mbt`、`aip/mq.mbt` 等 |

## 3. 加固动作

1. **快照隔离（F1/F2）**：`TokenRegistry` 在 `register`/`update` 存入前与 `lookup`/`list_active`/`find_by_capability` 取出时复制 `acs` 四个数组；`AuthAssertion::scope`、`DelegationLink::scope`、`DescriptionPublisher::changes` 返回拷贝。
2. **会话标识 fail-closed（F3）**：`AipSession::ensure_identifiers` 在 `send`/`recv` 前拒绝空 `session_id`/本端/对端 URN，抛 `Envelope("session identifiers must be non-empty")`。
3. **MCP 绑定校验（F4）**：`ToolDescriptor::validate` 拒绝 `McpBinding("")`；`from_json` 对空 `binding.server` 抛 `BadValue("binding.server", "")`。
4. **预算数值饱和（F5）**：`SloSpec::allowed_bad_seconds` 做溢出饱和并处理直接构造的越界规格；`ErrorBudget` 用 `mul_div_floor_cap` 计算已用时间允许额与 `burn_per_mille`（上限 Int32 max），`record_bad`/`tick` 累加在 Int64 上限饱和。
5. **证据包防刷（F6）**：`missing()` 对纯空白标量判缺失；数组项要求至少一个非空项，替代方案要求至少两个互不相同的非空项。
6. **变异矩阵与反馈修正（F7/F8）**：变异源加载纳入 `aip/session.mbt` 与 `control/evidence.mbt`；新增变异点 M136–M150；未加载源文件显式报 `HARNESS-ERROR`。补齐 `AipProtocol::self_urn`、`wire::aip_protocol_name`、`RetryBudget::try_retry`、`Sm2AssertionSigner::sign_claims/verify_claims`、`DescriptionPublisher::check_description` 的直接断言。

## 4. 验证

| 门禁 | 结果 |
| --- | --- |
| `moon check --target all --warn-list +73 --deny-warn` | 四目标零警告 |
| `moon test --target native` | **519/519 全绿** |
| `moon test --target wasm` | **461/461 通过**（便携目标同源口径） |
| 新增变异点 M136–M158 | 逐点 **KILLED** |
| 变异矩阵合计 | **158/158 KILLED** |
| 核心覆盖率（逐包 trace 求和） | **3111/3118 = 99.8%**；`aip/aip` **603/603**、`control/control` **402/402**、`registry/publication.mbt` **464/464**、`registry/assertion.mbt` **143/143**、`registry/delegation.mbt` **62/62**、`registry/audit.mbt` **23/23**、`tooling` **306/308 = 99.4%**、`registry/registry` **244/247 = 98.8%** |

## 5. 仍存边界与后续反馈项

- **`AuditChain::entries` 仍返回实时数组**：现有黑盒篡改回归用它注入篡改；任何外部改写都会被 `first_tampered` 检出（fail-visible），本轮未改签名，作为已知测试接缝保留。
- **`MqQueue::requeue_front` 无公开构造器**：只能经 `MqBroker::requeue` 间接覆盖；属于公开类型面与可构造性不一致的观测边界，后续可补白盒直测或收紧可见性。
- **公开函数直接断言**：示例包中的 7 个示例辅助函数与上述队列方法未计入核心契约；核心公开函数中本轮补齐 6 个直接断言。
- **变异矩阵仍非全文件**：当前纳入 31 个源文件（新增 `aip/session.mbt`、`control/evidence.mbt`），尚未覆盖编解码其余臂、`wire/errors.mbt`、`sm/` 常量时间与示例/传输层；见 `docs/known-gaps.md` GAP-29。
- **状态向量滞后/噪声分量**：`e`（逃逸率）、`τ`（MTTR）与 `t_fb`（构建反馈时长）尚无仓内采集，`f`（不稳定用例率）目前为 0（seed 固定），后续可在 CI 产物中记录耗时。
- **第五轮继续加固**：挑战非正 TTL、空会话授权、审计链快照与路由/委托空标识边界见 [hardening-20261220-r5.md](hardening-20261220-r5.md)。
- **理论层的结构缺失**：以库形态交付，没有线上用户与生产回滚面；L4 外环通过维护者审计、已知边界台账与 CI 门禁模拟，而不是宣称已具备生产组织治理。
