# 对组委会关切的回应（gbz185.mbt 0.7.3，2026-12-10）

> 状态：【快照 · 0.7.3】｜责任：walkzzz｜本文数字为 0.7.3 时点实测值，不随版本回写；当前口径见 docs/metrics.json


> **2026-12-11 追加**：12 月黑客松初审驳回「过程凭证验证仍是占位、X.509 示例未把凭证接入断言签发」，
> 已在 `0.8.0` 改协议契约关闭：`CAIVerifier::verify(cai_ref, subject_urn) -> CredentialVerdict?`，
> 凭证主体必须等于被鉴权 URN，SM3 指纹进断言 `@4`（`cred=`）并由 SM2 签名覆盖。
> 证据与复验命令见 [`mvp-credential-chain.md`](mvp-credential-chain.md)。

> 范围：初审驳回 2 条 + 许可/分发提示 4 条，共 6 条。每条都给「事实 → 整改落点 → 复验命令 → 现状」。
> 版本：`walkzzz/gbz185.mbt@0.7.3`（mooncakes 已发布，`build_status=success`）；仓库 `main` 含 tag `v0.7.3`（代码提交 `f81d440`，其后为文档提交）。

## 0. 结论

- 6 条全部关闭；其中驳回的 2 条（身份鉴别断言「范围外」、注册鉴权未衔接）是**改代码**而非改措辞。
- 唯一的未完成项与关切无关：`moon prove` 尚余 9 条证明义务待 CI 转绿（GAP-16），已在台账与申报书 §8 明示。
- 全部数字可在本机一次复跑：native **352/352**、Windows **349/349**、便携 **311×3**、覆盖率 **2439/2895 = 84.2%**、变异 **65/65**、页面 **162 项**、许可 **27/27**、CI **11/11**。

## 1. 关切与处置一览

| # | 关切 | 处置 | 关键落点 | 复验 |
| - | --- | --- | --- | --- |
| 1 | `docs/playground.js` 分发 core 编译产物，未带 Apache-2.0 正文与 IDEA NOTICE（根 MIT + 依赖名表 ≠ §4(a)(d)） | 已闭环 | `LICENSES/Apache-2.0.txt`、`NOTICE`、`docs/licenses/`、产物许可头 | `node scripts/check_licensing.mjs` |
| 2 | 上游 MIT 版权文字已从根 LICENSE 移除，仅存于 proposal/CHANGELOG（提示） | 已闭环 | `THIRD_PARTY_NOTICES.md` §3 | LIC9 |
| 3 | `CODE_OF_CONDUCT.md` 未明示适用 CC BY 4.0 | 已闭环 | 该文件「归属」节 | LIC6 |
| 4 | 未找到覆盖上述缺项的另行授权 | 已闭环（不依赖授权，直接补齐缺项） | 同 1–3 | LIC1–LIC9 |
| 5a | **驳回**：把必要的身份鉴别断言流程列为交付范围外 | 已闭环（代码入库） | `registry/assertion.mbt`、`signer/`、`registry/{challenge,audit,scope}.mbt` | `moon test registry` |
| 5b | **驳回**：注册鉴权未完成「过程凭证验证 → 鉴别断言 → 会话授权」衔接 | 已闭环（代码入库） | `aip/auth.mbt`、`transport_async/mtls.mbt` | `moon test aip transport_async` |

## 2. 关切 1–4：许可与分发（库代码零改动）

**事实确认**：`docs/playground.js` 由 `moon build --target js --release playground` 生成，正文含 `_M0TPC28internal…` 等 core 符号，原文件无许可声明；当时 `THIRD_PARTY_NOTICES.md` 只有依赖名表，确不构成 §4(a)/(d) 履行。

**整改四件套**：

1. `LICENSES/Apache-2.0.txt`：11,367 B，取自工具链 `~/.moon/lib/core/LICENSE` 逐字原文。
2. 根 `NOTICE`：12,710 B = 适用范围声明 + core NOTICE 正文 11,834 B（含 IDEA 归属句与 fdlibm/v8/Go/musl/Arm/FreeBSD 改编声明）。
3. `docs/licenses/`：站点即产物分发目录，放同一组文件（Apache 正文 / NOTICE / 本项目 MIT / 第三方声明 / `notice-source.json`）；`playground.wasm` 不能内嵌注释，以此满足 §4(a)(d)。
4. 产物许可头：`docs/playground.js` 首行注入 `/*! @license gbz185.mbt */`，由 `scripts/license_banner.mjs` 幂等注入；`check_pages.mjs` 与 `pages.yml` 每次重建后各调一次。

**§4(b) 不适用**：未修改 core 任何文件，仅调用公开 API 并由官方工具链编译，无「修改文件声明」义务。

**复验**：`node scripts/check_licensing.mjs` → **27/27 PASS**（LIC2 仅提示工具链 NOTICE 版本差异，按路径覆盖判定）。线上：`/licenses/Apache-2.0.txt` 200 / 11,367 B、`/licenses/NOTICE` 200 / 12,710 B、`/playground.js` 200 且首行为许可头。

## 3. 关切 5a：身份鉴别断言从「范围外」改为「已实现」

**接受驳回**：上一版 §8 明写「185.3 §9 鉴别断言（GAP-14）」，接口只到 `authenticate(urn, cai_ref) -> Bool`，凭证验证与会话之间没有断言载体。驳回成立。

- **三段式**（0.6.1，`registry/assertion.mbt`）：`issue_assertion`（查 Active / 凭证未过期 / `CAIVerifier` 通过，失败记审计）→ `AuthAssertion`（subject / AIC / session / nonce / iat / exp / epoch / iss / aud / scope / chal / MAC）→ `authorize_session`（签名 → 时效 → 在册 Active → 世代 → 会话绑定 → nonce 未用；通过才消耗 nonce）。
- **真国密**（0.6.2，`signer/Sm2AssertionSigner`）：`mac = hex(SM2(sk, claims, ID))`，64 B `r‖s` → 128 字符 hex，`verify` 解 hex 后验签；私钥与随机数按 sans-I/O 注入。`examples/sm2_assertion` 跑这条真路径。
- **标准正文对齐**（0.6.4 / 0.7.0）：规范串 `gbz185.3/assertion@1 → @2 → @3`；`iss`/`aud` 进签名（未显式声明即拒，fail-closed），拒绝原因 7 → 9 种；`check_assertion` 用断言字段**重算**规范串比对，改字段不重签一律 `BadSignature`。
- **原「明示不做」五项入库**（0.7.0）：`scope` 收敛（`ScopeDenied`）、委托链（`verify_delegation_chain`，逐跳验签、范围只能收窄）、挑战值 `chal` 绑定（`ChallengeMismatch`）、审计 SM3 哈希链（`first_tampered` 定位篡改）、`trusted_issuers` 信任锚。
- **签发侧与实机验链**（0.7.1）：`registry/challenge.mbt` 产出 `chal:<hex>-<seq>`，一次性 + TTL + 会话绑定；`examples/x509_anchor` 用 `mooncred` 真生成 P-256 根证书 → 验链 path=2 → CN 作 `iss` 注入锚判定得 `Ok`，换名得 `UntrustedIssuer`。

## 4. 关切 5b：「凭证 → 断言 → 会话」衔接

- **门禁**（0.6.3，`aip/auth.mbt`）：`AuthorizedSessions` 承载 §9 授权结论；`AipSession::recv_authorized` 收包前强制问授权，未授权抛 `AipError::Authorization`（`AIP-6007`，错误域 `gbz185.3`）**且不推进水位、不计数**；`revoke` 后同会话立即拒收。
- **时效与重放加固**：`skew` 只放宽过期判定；nonce 表按断言到期清理（表上限 = 未过期断言数）；`auth_epoch` 饱和不回绕，`StaleEpoch` fail-closed——拒绝「明确失效」，不拒绝「静默失效」。
- **传输层落脚**（0.7.2）：`async test` 驱动 TCP 回环与 **TLS 真握手回环**（`examples/tls_loopback`）；顺带修真缺陷——`close` 是硬关闭，末帧会丢在 TLS 写缓冲，新增 `TlsTcpChannel::shutdown` 先发 `close_notify`。
- **失败路径**（0.7.3）：对端非 TLS → `ConnectionClosed`（全平台含 Windows）；对端握手后直接关 → `recv_env` 收敛 `None`/`ConnectionClosed`，其后 `send_env` 必报错、`shutdown`/`close` 不外抛；对端收帧不读就硬关 → 先写成功再收敛，不挂住、不读伪帧。`mtls.mbt` 覆盖 **30/33**。
- **顺带修 CI 挂住**：6 条用例并行共用同一对 PEM 会读到半写文件，服务端握手失败而客户端无超时等待；改为按用例 tag 独立文件 + 握手 8s 硬超时（GAP-27 已关闭）。

## 5. 工程证据

| 维度 | 实测（2026-12-10） | 命令 |
| --- | --- | --- |
| 编译 | 四目标 `--deny-warn --warn-list +73` 零警告 | `moon check --deny-warn --target all` |
| 测试 | native 352/352；Windows 349/349；js/wasm/wasm-gc 311×3 | `moon test --target native` 等 |
| 覆盖率 | 2439/2895 = 84.2%；排除 `playground` 92.4% | `moon test --enable-coverage` + `moon coverage report -f summary` |
| 变异 | 65/65 KILLED，survived=0，baseline restored，已入 CI 硬门禁 | `moon run scripts/mutation_test.mbtx` |
| 许可 / 页面 | 27/27 PASS；162 项 PASS | `node scripts/check_licensing.mjs` / `check_pages.mjs` |
| CI | 11 job 全绿（最近 run `48531409326`） | GitHub Actions |

## 6. 未做与不承诺（主动列出）

- **不做**：SM2/SM3 常量时间与侧信道防护（GAP-20，算法正确性对齐 GB/T 32918 向量，生产需 KMS/HSM + CSPRNG）；mTLS 双向客户端证书（以对端证书 SHA-256 指纹钉扎等效，GAP-2）；185.1 描述管理侧流程（GAP-13）；X.509 通用解析库（本仓只做锚判定，解析由生态库 `mooncred` 承担）；控制层组织侧（GAP-17）。
- **未完成**：`moon prove` 9 条证明义务待 CI 转绿（GAP-16）；跨版本并存升级与外部互操作一致性测试留到 1.0 前（当前为自测口径）。
- **不承诺**：84.2% 覆盖率与 65/65 变异不是正确性证明，只说明现有断言能杀掉这些变异。

## 7. 评审 5 分钟路径

```bash
moon test --target native                              # 352/352
moon run examples/echo_demo --target native            # 断言 → 门禁 → 重放/篡改拒绝
moon test examples/tls_loopback --target native        # TLS 正向 + 3 条失败路径
node scripts/check_licensing.mjs && node scripts/check_pages.mjs
```

逐条对照（驳回点 1.1–1.7 / 2.1–2.6，含命令与期望输出）：[`docs/review-checklist-202612.md`](review-checklist-202612.md)。