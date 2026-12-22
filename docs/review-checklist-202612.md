# 立项评审自查表（v0.15.0 / 2026-12-18）

> 状态：【现行 · 0.15.1】｜责任：walkzzz｜数字口径：docs/metrics.json（`node scripts/check_docs.mjs` 校验）


> 一页式对外答复（可整段转发）：[response-to-committee-202612.md](response-to-committee-202612.md)；本表是它的展开版（逐条命令与期望输出）。

本表把四次初审驳回意见逐条拆成「整改动作 → 代码位置 → 评审可自行执行的复现命令 → 证据落点」，
目的是让评审不必读完全部文档即可判定：**驳回的每一条意见是否已经在库内闭环，而不是被移出交付范围**。

- 仓库：<https://github.com/walkzzz/gbz185.mbt>（分支 `main`，tag `v0.15.1`，mooncakes `@0.15.0`）
- 申报人：蒋本雄（GitHub `walkzzz`）
- 版本：`moon.mod` = 0.15.0；全部命令在仓库根目录执行，工具链 `moon 0.1.20261126`
- 门禁总览与逐项数字见 [TEST_REPORT.md](TEST_REPORT.md)，已知边界见 [known-gaps.md](known-gaps.md)

---

## 零、驳回意见 0（2026-12-18，两次）：185.4 §7 描述发布 / §8 描述变更被排除在交付之外

**判定标准**：§7 a–e 与 §8 必须是库内可调用、可执行的流程，有状态、有回执、有证书、有附加信息、有拒绝面、有落库留痕，且每条都有用例与变异点；不能以「库外编排」为由移出，也不能把原文条款改写成自己的理解。

| # | 整改动作 | 代码位置 | 复现命令 | 证据 |
|---|---|---|---|---|
| 0.1 | §7 a) 发布请求受理 + 表 1 必需属性检查 + 版本冲突判定入 `Submitted` | `registry/publication.mbt` `DescriptionPublisher::submit` | `moon test registry --target native` | `registry/publication_test.mbt`（正路 / 重复受理 / 过去时刻） |
| 0.2 | §7 a) **发布证书**：`request_warrant` 按在途摘要签发 `PublishWarrant`，`publish` 默认要求持证；缺证 / 摘要不符 / 签发方不符 / 非在途版本 / 已发布再签分别拒绝 | `registry/publication.mbt` `request_warrant` / `publish` | 同上 | 证书 8 例（含证书 JSON 与记录整体往返） |
| 0.3 | §7 b) **已注册信息完整性**：`publish` 回比 `warrant.registered_digest` 与在途描述摘要；身份与权限走 `PublisherGate::admit` 注入 | 同上 | 同上 | `AdmitAll` / `DenyInactive` / `DenyAuth` 三桩 + 摘要不符 1 例 |
| 0.4 | §7 c) **六类附加信息**载体（发布国家和地区 / 是否开放测试 / 付费要求 / 权限要求与说明 / 电子版权证书 / 其他） | `registry/publication.mbt` `PublishRequest` | 同上 | 附加信息存证 + JSON 往返 1 例 |
| 0.5 | §7 d) 发布回执 `PublishReceipt`（urn/version/digest/issuer/publisher/publishedAt/effectiveAt/auditSeq）：**回执 ≠ 证书**，类型与字段分开 | 同上 `publish` | 同上 | 回执往返 + `BadType` 两例 |
| 0.6 | §7 e) 上线生效：到 `effective_at` 才 `Live`；在途与上线分槽；换槽留 `supersede` 审计；撤回清上线槽位 | 同上 `activate` / `withdraw` | 同上 | 提前上线被拒、换槽留痕、撤回清槽三例 |
| 0.7 | §8 a) 变更申请载荷：必填 `registered_info`（空白 `RegistrationInfoRequired`）+ 可选 `publish_request` | 同上 `request_change` | 同上 | 缺注册信息被拒 + 发布信息读回 2 例 |
| 0.8 | §8 b/c) `decide_change`（拒绝须理由、已决策不可再决策）→ `apply_change`（撤回类走真实撤回，失败停在 `Approved`） | 同上 | 同上 | 变更全路径用例 |
| 0.9 | §8 d) 变更生效判据：`Modify` 需 live 版本真换掉、`Republish` 需原版本仍在线，否则 `ChangeNotEffective` | 同上 `apply_change` | 同上 | 2 例（含「从未上线」路径） |
| 0.10 | 拒绝面接 `wire` 契约：19 个 `PublishRejection` → `DESC-7001`..`DESC-7019`，part = `gbz185.4`，每条都有码值与人读文本 | `registry/publication.mbt` | 同上 | 码值表 + 19 种 message/code 用例 |
| 0.11 | 变异点 **M104–M118**：态机四类守卫、变更决策与理由、规范串分隔符、证书必填 / 摘要比对 / 签发方校验、变更载荷空判、`Modify` / `Republish` 生效判据 | `scripts/mutation_test.mbtx` | `moon run scripts/mutation_test.mbtx` | **170/170 KILLED** |
| 0.12 | 发布证据：tag `v0.15.1` = 发布提交 `263c8f9`；mooncakes 已上架 `0.15.1`（`latest_version=0.15.1`、`build_status=success`）；CI run `50945548102` 全绿 | — | `GET https://mooncakes.io/api/v0/modules/walkzzz/gbz185.mbt` | `latest_version=0.15.1` |

**结论（0）**：§7/§8 两节从「不做」变成库内实现——证书、已注册信息完整性、六类附加信息、态机、回执、变更载荷与生效判据齐备，`registry/publication_test.mbt` **52 例** + 规范串 4 例，M104–M118 十五个变异点守护，该文件覆盖率 **464/464 = 100.0%**；仍留在库外的只有编排（传输、时刻调度、发布授权与摘要算法注入），登记为 GAP-45，属既有 sans-I/O 边界，不再写成「不做」。

---

## 一、驳回意见 1（2026-12-14）：`"*"` 越权，全量请求无需授权

**判定标准**：`scope_subset(sub, sup)` 在 `sub` 含 `"*"`、`sup` 不含 `"*"` 时必须为 false；断言、会话、委托三处必须共用同一判据。

| # | 整改动作 | 代码位置 | 复现命令 | 证据 |
|---|---|---|---|---|
| 1.1 | 子集合 `"*"` 不再跳过，改为 fail-closed（通配双向显式） | `registry/scope.mbt` `scope_subset` | `moon test registry --target native` | `registry/scope_test.mbt`（父方向 / 子方向 / 混合三组） |
| 1.2 | 代数穷举：256 组子集对 + 4096 组三元（自反 / 传递 / 通配支配 / 授予单调） | `registry/scope.mbt` | 同上 | `registry/scope_algebra_test.mbt` |
| 1.3 | 三处判定的越权负例（断言 / 会话 / 委托） | `registry/assertion.mbt`、`registry/delegation.mbt`、`aip/auth.mbt` | `moon test registry aip --target native` | `assertion_scope_test.mbt`、`delegation_test.mbt` |
| 1.4 | 变异点 **M68**：把「跳过子集合 `"*"`」写回去必须被杀死 | `scripts/mutation_test.mbtx` | `moon run scripts/mutation_test.mbtx` | **170/170 KILLED** |
| 1.5 | 发布证据：tag `v0.15.1` = 发布提交 `263c8f9`（0.8.2 为修复首发）、mooncakes 已上架 `0.15.1`（`build_status=success`） | — | `GET https://mooncakes.io/api/v0/modules/walkzzz/gbz185.mbt` | `latest_version=0.15.1` |

**结论（1）**：越权入口已封死；判据只有一个实现点（三处共用），不存在「一处修、两处漏」的残留。

---

## 二、驳回意见 2（2026-12-11）：把必要的身份鉴别断言流程列为交付范围外

**判定标准**：断言流程必须是库内可调用的实现，有结构、有签名、有判定、有失败诊断，且能被执行证据复现。

| # | 整改动作 | 代码位置 | 复现命令 | 证据 |
|---|---|---|---|---|
| 2.1 | 身份鉴别断言结构入库（subject/aic/session_id/nonce/issued_at/expires_at/epoch/iss/aud/scope/challenge/claims@2/mac） | `registry/assertion.mbt` | `moon test registry --target native`（`assertion*_test.mbt` 共 4 个文件） | `docs/standard-conformance.md`（185.3 §9 逐字段对照） |
| 2.2 | 真国密签名（不是占位 MAC）：SM2 签名 + SM3 摘要，随机源可注入 | `registry/assertion.mbt`、`sm/`、`examples/sm2_assertion/` | `moon test examples/sm2_assertion --target native` | 4 条用例：签发→授权→重放拒绝、异钥 `BadSignature`、篡改 claims 失败、门禁链端到端 |
| 2.3 | 断言判定（校验即判定，含失败原因枚举） | `registry/assertion.mbt` `TokenRegistry::check_assertion` | `moon test registry --target native` | `registry/assertion_hardening_test.mbt`、`assertion_selfcheck_wbtest.mbt` |
| 2.4 | 「三段式」：凭证验证 → 鉴别断言 → 会话授权 显式拆段 | `registry/assertion.mbt`、`aip/auth.mbt` | `moon test registry aip --target native` | `docs/standard-conformance.md` 三段式映射 |
| 2.5 | 0.7.0 把原「明示不做」的四项做进库：scope 收敛、挑战绑定、信任锚、委托链、审计 SM3 哈希链 | `registry/scope.mbt`、`registry/challenge.mbt`、`registry/delegation.mbt`、`registry/audit.mbt` | `moon test registry --target native` | 变异点 M52–M55 全部 KILLED（见 4.5） |
| 2.6 | 0.7.1 挑战**签发侧**（服务端一次性 nonce、过期、绑 session） | `registry/challenge.mbt` | `moon test registry --target native` | `registry/challenge_test.mbt` |
| 2.7 | X.509/过程凭证（示例）：`examples/x509_anchor` 用 `moonbitstack/mooncred` 对 `cai_ref`（PEM）做真实链验 + 叶证书 CN 主体绑定（`verify(cai_ref, subject_urn)` 返回主体/签发者/SM3 指纹，指纹进断言 `@4`） | `examples/x509_anchor/`、`examples/echo_demo_lib/`、`examples/sm2_assertion/` | `moon test examples/x509_anchor --target native`、`moon test examples/sm2_assertion --target native` | `anchor_test.mbt` 与 demo 输出；依赖 `moonbitstack/mooncred@0.9.0` |

**结论（2）**：断言不再位于交付范围外——结构、签名算法、判定、失败原因、挑战签发、信任锚均在库内，每条都有可复现命令。

---

## 三、驳回意见 3（补充核对）：注册鉴权「凭证验证 → 断言 → 会话授权」衔接

**判定标准**：三个环节必须在同一调用路径上串起来，且**未授权/断言不通过时不得推进会话状态**。

| # | 衔接点 | 代码位置 | 复现命令 | 证据 |
|---|---|---|---|---|
| 3.1 | 凭证（过程凭证）→ 断言：`issue_assertion` / `check_assertion` 消费凭证并产出判定 | `registry/assertion.mbt` | `moon test registry --target native` | `assertion_test.mbt` 过期/epoch/重放分支 |
| 3.2 | 判定 → 会话授权：`TokenRegistry::authorize_session` 产出授权结论 | `registry/assertion.mbt` | `moon test examples/sm2_assertion --target native` | `examples/sm2_assertion/` 可执行演示 |
| 3.3 | 会话门禁：`AuthorizedSessions::grant/revoke/is_granted/purge` + `SessionAuthorizer` trait | `aip/auth.mbt` | `moon test aip --target native`（`auth_test.mbt` 3 条） | 未授权返回 `AipError::Authorization`，**不推进水位、不计数** |
| 3.4 | 门禁接管接收：`AipSession::recv_authorized` 先问授权再走 `recv` 全量校验 | `aip/auth.mbt:105` | `moon test examples/sm2_assertion --target native` | 用例 `guarded chain: assertion verdict gates aip recv end to end` |
| 3.5 | 衔接点有传输层落脚：mTLS 通道 + 异步传输真实收发 | `transport_async/mtls.mbt`、`transport_async/transport.mbt`、`examples/tls_loopback/` | `moon test transport_async examples/tls_loopback --target native` | 0.7.2 TCP/TLS 回环；0.7.3 新增 4 条 TLS 错误路径（见 4.4） |
| 3.6 | 回绕/收尾正确性缺陷已修：`close` 不再丢 TLS 写缓冲 | `transport_async/mtls.mbt` `TlsTcpChannel::shutdown` | `moon test examples/tls_loopback --target native` | GAP-26 已关闭 |

**结论（3）**：三环节在 `aip/auth.mbt` 与 `registry/assertion.mbt` 上闭环，有端到端用例与可执行演示，不再只是接口签名。

---

## 四、质量门禁（评审可逐条复核，期望输出已写明）

| # | 命令 | 期望 |
|---|---|---|
| 4.1 | `moon check --deny-warn --target all --warn-list +73` | 零警告（`--warn-list +73` 启用 `unnecessary_annotation`） |
| 4.2 | `moon test --target native` | **534/534 passed** |
| 4.3 | `moon test --target js` / `wasm` / `wasm-gc` | 各 **476/476 passed** |
| 4.4 | `moon test examples/tls_loopback --target native` | **6 条**：正常往返、连不上、非法地址、对端非 TLS、对端握手后关闭、对端不读就硬关 |
| 4.5 | `moon run scripts/mutation_test.mbtx` | **170/170 KILLED**，`survived = 0`，基线自动还原 |
| 4.6 | `node scripts/coverage.mjs` | 核心包 **3164/3176 = 99.6%**（逐包求和，含 `sm`/`signer`；整仓 `-f summary` 仍被 `conflicting trace metadata for registry$assertion` 阻塞，见 GAP-19）；`registry/publication.mbt` **464/464 = 100.0%** |
| 4.7 | `node scripts/check_pages.mjs` | `PASS · 163 checks` |
| 4.8 | `node scripts/check_licensing.mjs` | **27/27**（LIC2 仅版本差异提示） |
| 4.9 | `node scripts/check_docs.mjs` | DG1–DG22，22 条全绿 |
| 4.10 | `moon fmt --check` | 无差异 |
| 4.11 | CI：`.github/workflows/ci.yml` 常规门禁 | 本次提交 `902adff` → [CI run 50242054057](https://github.com/walkzzz/gbz185.mbt/actions/runs/50242054057)：check 四目标（含 `+73`）、`.mbti` contract、prove、coverage、mutation matrix、native ubuntu·windows、便携 js·wasm·wasm-gc；macOS 按需 job 未触发（设计如此，见 §5） |
| 4.12 | 制品探针：已发布版本在独立模块可用 | `moon add walkzzz/gbz185.mbt@0.15.1` 后跑 [artifact-probe.md](artifact-probe.md) 的 `cmd/main`：输出 `canonical: stable=true sensitive=true`、`gate denies: urn:agent:probe`、`no warrant: rejected`、`warrant: … digest=d213`、`receipt: … audit_seq=3`、`live: true … audit=5`、`change payload: rejected`、`apply before new version: not effective`、`change: chg:0 state=applied live_version=1.0.1`、`after withdraw live: false`（2026-12-18 实测） |

---

## 五、已知边界（主动列出，未做/不可做都在这里）

1. **描述发布的编排在库外（GAP-45）**：传输、发布时刻调度、发布授权与摘要算法由接入方注入；`PublishReceipt` 与 `PublishWarrant` 都是库内证据（摘要 + 发布者/签发方 + 时刻 + 审计位次），不是第三方时间戳。
2. **六处「宜 / 可」级条款未内置（GAP-46）**：185.2 a)3) 风险自适应出示、c)3) 按风险调整严格度、c)4) 安全策略建议；185.5 §6.1 b)4) 可用性过滤、§6.2 `.well-known` 抓取；以及 a)1) 凭证包生成（属签发方角色）。逐行标注在 `docs/standard-conformance.md`，全仓「应」级条款已无「不做」。
3. **表 1 自定义数据类型以字符串承载（GAP-47）**：`capabilities` / `accessMethod` / `servingArea` / `authentication` 存其 JSON 文本，语义由调用方约定；状态写作「符合（承载约定）」，不写无条件「符合」。
4. **`mtls.mbt` 未覆盖 3 行**：`peer_cert_fingerprint` 的证书读取异常与证书为 `None`，属配置错误的防御臂；`read` 失败臂因 RST 不可稳定构造，按不可构造记录。
5. **`tls_loopback.mbt` 未覆盖 6 行**：均为夹具构造失败时的 `panic()`，测试夹具故意不构造失败。
6. **Windows 无 TLS 服务端**：`moonbitlang/async/tls` 在 Windows 走 schannel，服务端只接受 PKCS#12；握手类用例以 `#cfg` 排除，Windows 只跑错误路径（GAP-2）。
7. **形式化证明**：`verify/` 29 个函数 / 29 条义务已全部机器证明（CI prove job：`29 goals proved` / `1 of 1 packages proved`）。
8. **侧信道/密钥托管**：`sm/` 是 `cc06b/mooncry` 的薄包装，非常量时间、无掩码防护、未过国密认证（GAP-20）。
9. **发布**：`mooncakes` 上最新已发布版本为 **`0.15.1`**（2026-12-21，tag `v0.15.1` = `263c8f9`，`latest_version=0.15.1` / `build_status=success`）。复验二选一：`moon add walkzzz/gbz185.mbt@0.15.1`，或 `GET https://mooncakes.io/api/v0/modules/walkzzz/gbz185.mbt` 读 `latest_version` 与 `build_status`。本轮只增不改：`PublishRequest` / `PublishWarrant` / `request_warrant` 为新增，`publish`、`request_change` 只加了带缺省值的可选/必填参数，`require_warrant=false` 保留「提供方自行发布」原路径。
10. **标准原文不随仓库分发**：`standard/` 为本地对照用 PDF/MD（`.gitignore` 已排除），文档只引用条款号与条款内容，评审可对照公开版原文核验。

---

## 六、评审 5 分钟路径

```bash
moon check --deny-warn --target all --warn-list +73   # 4.1 零警告
moon test --target native                             # 4.2 534/534
moon test --target native -p registry                 # 零、一 两节驳回意见闭环（发布 52 例 + 通配越权）
moon test examples/sm2_assertion --target native      # 二、三 两节闭环（断言 → 会话门禁端到端）
```

四条命令全绿，即可认为四次驳回的意见都已在库内闭环；其余数字（覆盖率/变异/许可/页面/文档治理）按第四节逐条复核。
