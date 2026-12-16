# 立项评审自查表（v0.13.7 / 2026-12-16）

> 状态：【现行 · 0.13.7】｜责任：walkzzz｜数字口径：docs/metrics.json（`node scripts/check_docs.mjs` 校验）


> 一页式对外答复（≤150 行）：[response-to-committee-202612.md](response-to-committee-202612.md)；本表是它的展开版（逐条命令与期望输出）。

本表把初审驳回意见逐条拆成「整改动作 → 代码位置 → 评审可自行执行的复现命令 → 证据落点」，
目的是让评审不必读完全部文档即可判定：**驳回的每一条意见是否已经在库内闭环，而不是被移出交付范围**。

- 仓库：<https://github.com/walkzzz/gbz185.mbt>（分支 `main`，tag `v0.13.7`，mooncakes `@0.13.7`）
- 申报人：蒋本雄（GitHub `walkzzz`）
- 版本：`moon.mod` = 0.13.7；全部命令在仓库根目录执行，工具链 `moon 0.1.20261126`
- 门禁总览与逐项数字见 [TEST_REPORT.md](TEST_REPORT.md)，已知边界见 [known-gaps.md](known-gaps.md)

---

## 零、驳回意见 0（2026-12-14）：`"*"` 越权，全量请求无需授权

**判定标准**：`scope_subset(sub, sup)` 在 `sub` 含 `"*"`、`sup` 不含 `"*"` 时必须为 false；断言、会话、委托三处必须共用同一判据。

| # | 整改动作 | 代码位置 | 复现命令 | 证据 |
|---|---|---|---|---|
| 0.1 | 子集合 `"*"` 不再跳过，改为 fail-closed（通配双向显式） | `registry/scope.mbt` `scope_subset` | `moon test registry --target native` | `registry/scope_test.mbt`（父方向 / 子方向 / 混合三组） |
| 0.2 | 代数穷举：256 组子集对 + 4096 组三元（自反 / 传递 / 通配支配 / 授予单调） | `registry/scope.mbt` | 同上 | `registry/scope_algebra_test.mbt` |
| 0.3 | 三处判定的越权负例（断言 / 会话 / 委托） | `registry/assertion.mbt`、`registry/delegation.mbt`、`aip/auth.mbt` | `moon test registry aip --target native` | `assertion_scope_test.mbt`、`delegation_test.mbt` |
| 0.4 | 变异点 **M68**：把「跳过子集合 `"*"`」写回去必须被杀死 | `scripts/mutation_test.mbtx` | `moon run scripts/mutation_test.mbtx` | **103/103 KILLED** |
| 0.5 | 发布证据：tag `v0.13.7`、mooncakes `@0.13.7`（`build_status=success`） | — | `GET https://mooncakes.io/api/v0/modules/walkzzz/gbz185.mbt` | `latest_version=0.13.7` |

**结论（0）**：越权入口已封死；判据只有一个实现点（三处共用），不存在「一处修、两处漏」的残留。

---

## 一、驳回意见 1：把必要的身份鉴别断言流程列为交付范围外

**判定标准**：断言流程必须是库内可调用的实现，有结构、有签名、有判定、有失败诊断，且能被执行证据复现。

| # | 整改动作 | 代码位置 | 复现命令 | 证据 |
|---|---|---|---|---|
| 1.1 | 身份鉴别断言结构入库（subject/aic/session_id/nonce/issued_at/expires_at/epoch/iss/aud/scope/challenge/claims@2/mac） | `registry/assertion.mbt` | `moon test registry --target native`（`assertion*_test.mbt` 共 4 个文件） | `docs/standard-conformance.md`（185.3 §9 逐字段对照） |
| 1.2 | 真国密签名（不是占位 MAC）：SM2 签名 + SM3 摘要，随机源可注入 | `registry/assertion.mbt`、`sm/`、`examples/sm2_assertion/` | `moon test examples/sm2_assertion --target native` | 4 条用例：签发→授权→重放拒绝、异钥 `BadSignature`、篡改 claims 失败、门禁链端到端 |
| 1.3 | 断言判定（校验即判定，含失败原因枚举） | `registry/assertion.mbt` `TokenRegistry::check_assertion` | `moon test registry --target native` | `registry/assertion_hardening_test.mbt`、`assertion_selfcheck_wbtest.mbt` |
| 1.4 | 0.6.1「三段式」：凭证验证 → 鉴别断言 → 会话授权 显式拆段 | `registry/assertion.mbt`、`aip/auth.mbt` | `moon test registry aip --target native` | `docs/standard-conformance.md` 三段式映射 |
| 1.5 | 0.7.0 把原「明示不做」的四项做进库：scope 收敛、挑战绑定、信任锚、委托链、审计 SM3 哈希链 | `registry/scope.mbt`、`registry/challenge.mbt`、`registry/delegation.mbt`、`registry/audit.mbt` | `moon test registry --target native`（`scope` / `challenge` / `delegation` / `audit` 各有独立测试文件） | 变异点 M52–M55 全部 KILLED（见 3.5） |
| 1.6 | 0.7.1 挑战**签发侧**（服务端一次性 nonce、过期、绑 session） | `registry/challenge.mbt` | `moon test registry --target native` | `registry/challenge_test.mbt` |
| 1.7 | X.509/过程凭证（示例）：`examples/x509_anchor` 使用 moonbitstack/mooncred 对 `cai_ref`（PEM）做真实链验 + 叶证书 CN 主体绑定（`verify(cai_ref, subject_urn)` 返回主体/签发者/SM3 指纹，指纹进断言 `@4`），并区分“断言 `iss`/`trusted_issuers` 锚”语义（详见示例说明） | `examples/x509_anchor/`、`examples/echo_demo_lib/`、`examples/sm2_assertion/` | `moon test examples/x509_anchor --target native`、`moon test examples/sm2_assertion --target native`、`moon run examples/echo_demo --target native` | `anchor_test.mbt` 与 demo 输出；依赖 `moonbitstack/mooncred@0.9.0` |

**结论（1）**：断言不再位于交付范围外 —— 结构、签名算法、判定、失败原因、挑战签发、信任锚均在库内，且每条都有可复现命令。

---

## 二、驳回意见 2：注册鉴权接口未完成「过程凭证验证 → 鉴别断言 → 会话授权」衔接

**判定标准**：三个环节必须在同一调用路径上串起来，且**未授权/断言不通过时不得推进会话状态**。

| # | 衔接点 | 代码位置 | 复现命令 | 证据 |
|---|---|---|---|---|
| 2.1 | 凭证（过程凭证）→ 断言：`issue_assertion` / `check_assertion` 消费凭证并产出判定 | `registry/assertion.mbt`（`issue_assertion` / `check_assertion`） | `moon test registry --target native` | `assertion_test.mbt` 过期/epoch/重放分支 |
| 2.2 | 判定 → 会话授权：`TokenRegistry::authorize_session` 产出授权结论 | `registry/assertion.mbt`（`authorize_session`） | `moon test examples/sm2_assertion --target native` | `examples/sm2_assertion/` 可执行演示 |
| 2.3 | 会话门禁：`AuthorizedSessions::grant/revoke/is_granted/purge` + `SessionAuthorizer` trait | `aip/auth.mbt` | `moon test aip --target native`（`auth_test.mbt` 3 条） | 未授权返回 `AipError::Authorization`，**不推进水位、不计数**（`aip/auth.mbt:105` 文档注释与实现一致） |
| 2.4 | 门禁接管接收：`AipSession::recv_authorized` 先问授权再走 `recv` 全量校验 | `aip/auth.mbt:105` | `moon test examples/sm2_assertion --target native`（4 条，含 guarded chain） | 用例 `guarded chain: assertion verdict gates aip recv end to end` |
| 2.5 | 衔接点有传输层落脚：mTLS 通道 + 异步传输真实收发 | `transport_async/mtls.mbt`、`transport_async/transport.mbt`、`examples/tls_loopback/` | `moon test transport_async examples/tls_loopback --target native` | 0.7.2 TCP/TLS 回环；0.7.3 新增 4 条 TLS 错误路径（见 3.4） |
| 2.6 | 回绕/收尾正确性缺陷已修：`close` 不再丢 TLS 写缓冲 | `transport_async/mtls.mbt` `TlsTcpChannel::shutdown` | `moon test examples/tls_loopback --target native` | GAP-26 已关闭；`close` 保留硬关闭语义并在 doc 注明适用场景 |

**结论（2）**：三环节在 `aip/auth.mbt:105` 与 `registry/assertion.mbt` 上闭环，存在端到端用例与可执行演示，不再只是接口签名。

---

## 三、质量门禁（评审可逐条复核，期望输出已写明）

| # | 命令 | 期望 |
|---|---|---|
| 3.1 | `moon check --deny-warn --target all --warn-list +73` | 零警告（`--warn-list +73` 启用 `alert_internal`） |
| 3.2 | `moon test --target native` | **433/433 passed** |
| 3.3 | `moon test --target js` / `wasm` / `wasm-gc` | 各 **379/379 passed** |
| 3.4 | `moon test examples/tls_loopback --target native` | **6 条**：正常往返、连不上、非法地址、对端非 TLS、对端握手后关闭、对端不读就硬关 |
| 3.5 | `moon run scripts/mutation_test.mbtx` | **103/103 KILLED**，`survived = 0`，基线自动还原 |
| 3.6 | `moon coverage clean && moon test --target native --enable-coverage && moon coverage report -f full_summary <显式 trace>` | 核心包 **2456/2463 = 99.7%**（`node scripts/coverage.mjs` 逐包求和，含 `sm`/`signer`；整仓 `-f summary` 仍被 `conflicting trace metadata for registry$assertion` 阻塞，见 GAP-19） |
| 3.7 | `node scripts/check_pages.mjs` | `PASS · 162 checks` |
| 3.8 | `node scripts/check_licensing.mjs` | **27/27**（LIC2 仅版本差异提示） |
| 3.9 | `moon fmt --check` | 无差异 |
| 3.10 | CI：`.github/workflows/ci.yml` 10 项常规门禁 | 0.13.7 提交 `eb37791`（CI #143）；0.13.6 提交 `ff5bdc0`（CI #141）→ [run 清单](https://github.com/walkzzz/gbz185.mbt/actions/workflows/ci.yml?query=branch%3Amain) **success**（10 绿 + macOS 按需 job skipped；0.9.2 的 check job 因 `+73` 未对齐曾红，见审计 §15） |

覆盖率分项（Linux，`mtls`/`tls_loopback` 为 0.7.3 变化点）：

| 文件 | 覆盖 | 说明 |
|---|---|---|
| `transport_async/mtls.mbt` | **30/33** | 未覆盖 3 行，caret 标注的实码行为证书读取异常 / 证书为 `None` 两条防御臂（见 4.1） |
| `transport_async/transport.mbt` | 28/53 | 剩余为同进程内的错误注入臂 |
| `examples/tls_loopback/tls_loopback.mbt` | 23/29 | 未覆盖 6 行，caret 标注 5 处均为夹具构造失败的 `panic()` 臂（见 4.2） |

---

## 四、已知边界（主动列出，未做/不可做都在这里）

1. **`mtls.mbt` 未覆盖 3 行（caret 标注 2 行）**：`peer_cert_fingerprint` 的证书读取异常（`:68`）与证书为 `None`（`:72`），均属配置错误的防御臂；`read` 失败臂原计划靠内核 RST 命中，实测对端「握手后不读就硬关」在 Linux 上收敛为干净 EOF（FIN），RST 不可稳定构造，故按不可构造记录。
2. **`tls_loopback.mbt` 未覆盖 6 行（caret 标注 5 处）**均为夹具构造失败时的 `panic()`（随机源、证书签发、PEM 写出、监听解析），测试夹具故意不构造失败。
3. **Windows 无 TLS 服务端**：`moonbitlang/async/tls` 在 Windows 走 schannel，服务端只接受 PKCS#12 容器；本仓不落盘私钥容器，故握手类用例以 `#cfg(not(platform="windows"))` 排除，Windows 只跑错误路径（GAP-2）。
4. **形式化证明**：`verify/` 29 个函数 / 29 条义务已全部机器证明（CI prove job：`29 goals proved` / `1 of 1 packages proved`，run 48768279906，2026-12-11）。
5. **侧信道/密钥托管**：`sm/` 是 `cc06b/mooncry` 的薄包装（标量乘在上游 `bigint` 位循环），非常量时间、无掩码防护、未过国密认证（GAP-20，属上游边界）。
6. **发布**：`mooncakes` 上最新已发布版本为 **`0.13.7`**（2026-12-16，含通配越权、14 项审计缺陷（F-05~F-18）、委托链每跳公钥绑定、变异矩阵扩容、时钟缺省守卫、CI `+73` 注解修正与拒绝臂补测（0.9.4）、文档门禁扩容 DG10–DG19（0.9.5–0.9.9）、委托签发侧过期下界（0.10.0，F-14）；0.9.9 为上一版）。复验：`moon add walkzzz/gbz185.mbt@0.13.7` 或 `GET https://mooncakes.io/api/v0/modules/walkzzz/gbz185.mbt` 看 `latest_version`（实测 0.13.2 / build_status=success，上一版为 0.13.1）。

---

## 五、评审 5 分钟路径

```bash
moon check --deny-warn --target all --warn-list +73   # 3.1 零警告
moon test --target native                             # 3.2 433/433
moon test examples/sm2_assertion --target native      # 二、1.2/2.4 驳回意见闭环
```

三条命令全绿，即可认为驳回的两条意见已在库内闭环；其余数字（覆盖率/变异/许可/页面）按第三节逐条复核。
