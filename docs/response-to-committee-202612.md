# 对组委会关切的回应（gbz185.mbt 0.8.1，2026-12-11）

> 状态：【现行 · 0.8.2】｜责任：walkzzz｜数字口径：docs/metrics.json（`node scripts/check_docs.mjs` 校验）

回应对象：2026-12-11《MoonBit 开源大赛-十二月黑客松》报名初审驳回意见。全文 ≤150 行，可直接转发。

## 0. 结论

1. **驳回成立，且第一条逐字成立。** 0.7.3 的演示链里 `CAIVerifier` 实现确实是 `fn verify(_self, _cai) { true }`，凭证验证这一环是空的。
2. **0.8.0 改完并发布、0.8.1 补齐两段链后重发**：`CAIVerifier::verify(cai_ref, subject_urn) -> CredentialVerdict?`，凭证结论携带主体 / 签发者 / SM3 指纹；断言升 `gbz185.3/assertion@4` 并把指纹纳入 SM2 签名；会话授权须出示同指纹，不符即 `CredentialMismatch`（fail-closed）。
3. **可复验**：仓库 tag `v0.8.1`、mooncakes `walkzzz/gbz185.mbt@0.8.1`；`moon test --target native` **356/356**、变异 **67/67**。<!-- metrics:history 0.8.1 -->

## 1. 驳回两条的核对与处置

| # | 驳回原文 | 事实核对（0.7.3） | 0.8.0 处置 | 复验 |
| - | --- | --- | --- | --- |
| 1 | 过程凭证验证是直接放行的占位实现，校验器无条件返回 `true` | **属实**。`examples/x509_anchor` 的 `XaAccept::verify(_self, _cai) { true }`；`examples/sm2_assertion` 的 `DemoCredential` 同样恒 `true`。0.7.1 加的 `verify_chain` 只服务于 `trusted_issuers` 锚判定，从未成为凭证验证的返回值 | 校验器返回 `CredentialVerdict?`，`Some` 仅当「材料可信 **且** 主体恰为被鉴权 URN」 | `moon test --target native`（含该示例用例） |
| 2 | X.509 示例没把传入的过程凭证接入断言签发 | **属实**。示例就地用常量 CN `urn:agent:root:ca` 生成自签证书，`issuer` 直接取该常量，外部凭证没有入口 | 读入 PEM → mooncred 验链 → 取叶证书 CN 逐字比对 URN → 返回结论 → 结论的 issuer 与指纹进断言 | 同上 |

## 2. 为什么不是「把 `true` 改成 `Some`」

旧契约的形状本身不允许绑定：

```text
CAIVerifier::verify(cai_ref: String) -> Bool
```

`Bool` 不携带「这份凭证证明了谁」，于是 `issue_assertion(urn, cai_ref)` 的 `urn` 只能由调用方声明——任何一份可信证书都能签出任意身份的断言。因此 0.8.0 改的是返回值类型，而不是返回值常量。

## 3. 0.8.0 的四处契约改动

| 环节 | 契约 | 规则 |
| --- | --- | --- |
| 凭证验证 | `verify(cai_ref, subject_urn) -> CredentialVerdict?` | 结论含 subject / issuer / SM3 指纹；主体不符返回 `None` |
| 断言签发 | `issue_assertion(urn, ...)` | 先按本条目 URN 验证，再校验 `verdict.subject_urn() == urn`（双保险：注入宽松实现也无法为他人签发） |
| 断言内容 | 规范串 `gbz185.3/assertion@4` | `cred=` 行携带 SM3 指纹，与 iss / aud / scope / chal 一并进 SM2 签名 |
| 会话授权 | `authorize_session(... credential~ ...)` | 出示指纹须与断言一致，否则 `CredentialMismatch`；缺失即拒绝 |

registry 的 `register` / `update` / `renew` / `authenticate` / `issue_assertion` 五处均按本条目 URN 校验。破坏性变更的迁移步骤见 `docs/migration.md`。

## 4. 演示链现在是闭环的

`examples/x509_anchor` 是以测试驱动的示例（非 main 包，随 `moon test --target native` 执行）：

1. 生成两段链：CA 根（`cA=TRUE`）签出叶证书（`chain.mbt` 用 `mooncrypt/asn1` 手组 TBS + CA 私钥签名）；
2. 读入凭证 PEM 与根 PEM，PEM 不可解析即拒绝；mooncred 验链：签名、有效期、锚归属（锚只放 CA 根）；
3. 取叶证书 CN，要求逐字等于被鉴权 URN；
4. 返回 `CredentialVerdict`，`issuer_urn` 取自凭证签发者，不再取常量；
5. 签发断言并要求 `claims_version() == 4` 且含 `cred=`；
6. 换一份凭证的指纹去授权，必须得到 `Err(CredentialMismatch)`。

`examples/echo_demo` 实测输出：

```text
Assertion binding: v4 iss=urn:agent:walkzzz:demo aud=urn:agent:peer
Assertion credential: SM3(cai_ref)=a893f6b176501ec7a043ff335e21556e0a3dbccb8f6d91aee519e5ead2bdebd1
Authorized session: true
Replay rejected: true
Tampered claims rejected: true
Guarded chain: authorized=true recv=true revoked_rejects=true
```

## 5. 负例（全部要求失败，失败即通过）

| 输入 | 期望结果 |
| --- | --- |
| 同一凭证、换被鉴权主体 | 验不出结论，签发被拒（`CredentialDenied` + 审计事件） |
| 非 PEM / 空字符串 | 拒绝 |
| 已过期凭证（`now` 越界） | 拒绝 |
| 锚集合里没有该签发者 | `UntrustedIssuer` |
| 换一份凭证配旧断言 | `CredentialMismatch` |
| 篡改断言正文（含 `cred=` 行） | `BadSignature` |
| 同一断言在 `[exp, exp+skew]` 内重放 | 第二次 `Replayed`（0.8.2：nonce 清理扣减 `skew`） |
| 注销后立即重注册、用上一轮签发的断言 | `StaleEpoch`（0.8.2：`epoch_floor` 抬高世代） |
| 宽松校验器在 `register` / `update` / `renew` / `authenticate` 回答别的 subject | `CredentialDenied`（0.8.2：`verified_subject` 二次比对） |
| `update` 传不带凭证的节点擦掉绑定 | `CredentialDenied`（0.8.2：绑定只能换、不能擦） |

## 6. 工程证据（2026-12-14 本机复跑，可整仓复跑）

| 门禁 | 结果 | 命令 |
| --- | --- | --- |
| 四目标零警告 | 通过 | `moon check --deny-warn --target all` |
| 测试 | native **373/373**；js / wasm / wasm-gc 各 **328/328** | `moon test --target <t>` |
| 覆盖率 | 核心包 **2337/2427 = 96.3%**；`registry/assertion.mbt` **120/130 = 92.3%** | `node scripts/coverage.mjs`（逐包求和） |
| 形式化证明 | **29 条义务 / 29 函数全证**（`29 goals proved` / `1 of 1 packages proved`） | `moon prove`（CI job 149925537246） |
| CI | **11 job 全绿**（0.8.2 修复提交 `be8cdfe`，run [49301916914](https://github.com/walkzzz/gbz185.mbt/actions/runs/49301916914)）；0.8.1 发布提交 `2d92196` 对应 run [48782562414](https://github.com/walkzzz/gbz185.mbt/actions/runs/48782562414) | GitHub Actions |
| 许可与分发 | **27/27 PASS** | `node scripts/check_licensing.mjs` |
| 页面门禁 | **163 项 PASS** | `node scripts/check_pages.mjs` |
| 文档治理 | DG1–DG8 全绿 | `node scripts/check_docs.mjs` |
| CI | 11 job 全绿（0.8.1 发布提交 `2d92196`，run [48782562414](https://github.com/walkzzz/gbz185.mbt/actions/runs/48782562414)） | GitHub Actions |

> 0.8.2 已于 2026-12-14 发布到 mooncakes（`moon add walkzzz/gbz185.mbt@0.8.2`，目录 API `latest_version=0.8.2`，`created_at=2026-12-14T21:52:47+08:00`）；上表 CI 一行仍是 0.8.1 的结论，0.8.2 的 CI 由本次推送触发。

## 7. 主动登记的边界（不掩饰）

- **GAP-28（已关闭）**：两段链已落地——`examples/x509_anchor/chain.mbt` 用 `mooncrypt/asn1` 公开原语手组 TBS（含 `explicit(0)` 版本号、有效期、SPKI），由 CA 私钥 `signature_value` 签出叶证书；CA 根带 `cA=TRUE`，叶的 `issuer` = CA、`subject` = 被鉴权主体。`demo_run` 的锚集合**只放 CA 根**，凭证必须自己走通链。负例：签名冒用、非 CA 中间层、过期均被拒。`mooncred@0.9.0` 仍无「CA 签叶」便捷 API——这是构造方式，不是能力缺口。
- **GAP-19（已绕开）**：`moon coverage report -f summary` 合并多份 trace 时报 `conflicting trace metadata`（上游元数据判定不一致，串行同样复现）。`scripts/coverage.mjs` 改为逐包报告后求和并去重副本，核心口径 2337/2427 = 96.3% 一键可复算；残留仅 `echo_demo` / `echo_demo_lib` / `playground` 三包单包报告不可读（演示与交互页，不在核心口径）。
- **GAP-20**：`sm/` 是 `cc06b/mooncry` 的薄包装，SM2 标量乘在上游 `bigint` 位循环里，非常量时间、未过国密认证；本仓 `sm/sm2.mbt` 仅约 130 行转接，属上游实现边界，不承诺常量时间。
- **GAP-16（已关闭）**：`verify/` 29 条义务**全部**已机器证明。CI prove job（run 48768279906 / job 149925537246）报 `Succeeded: 29 goals proved`、`1 of 1 packages proved`；此前「20 条已证、9 条待 CI」是 0.6.0 旧口径，属数字漂移而非能力缺口。
- **GAP-30（策略，不明示默认）**：`register` 只在节点携带 `cai_ref` 时调用 `CAIVerifier`；要求「注册必须有过程凭证」的部署需在入口拒绝无凭证节点。0.8.2 起 `update` 不允许把已登记绑定擦空。
- **GAP-31（委托链信任耦合）**：`AssertionSigner` 同时含 `sign` / `verify`，校验方必须能验每一跳；库不判定「根是否真持有该范围」，跨信任域需在注入侧锚定各 delegator 公钥。
- **GAP-32（世代下限）**：`epoch_floor` 是注册表级单值，饱和于 `2147483647` 后新注册条目无法鉴权——方向是 fail-closed，会锁死后续注册但不放行。
- **GAP-33（整值性）**：`json_int64_field` 对 JSON 小数静默截断（`1.9 → 1`），只保证类型级拒绝，未加整值判定。

## 8. 复审入口

- 仓库：<https://github.com/walkzzz/gbz185.mbt>，`main` = 0.8.2 安全修复提交（tag `v0.8.2`，含通配越权与 8 项审计缺陷的修复）；0.8.1 为发布提交（tag `v0.8.1`），0.8.0 为 `848735e`（tag `v0.8.0`）。
- 发布：`moon add walkzzz/gbz185.mbt@0.8.2`（2026-12-14 发布，打包校验与 `--dry-run` 通过、服务器 200；目录 API 实测 `latest_version=0.8.2`、`build_status=queued`、`created_at=2026-12-14T21:52:47.555179+08:00`）。0.8.1 的制品同样可用，但**不含**本轮的 8 项修复。
- 材料：申报书 `docs/submission-202612.md` §2「最新一条」；证据包 `docs/mvp-credential-chain.md`；命令与期望输出 `docs/review-checklist-202612.md`。
- 在线演示：<https://walkzzz.github.io/gbz185.mbt/>（同源编译产物，无后端）。

## 9. 前四项关切（许可与分发）现状

| # | 关切 | 现状 | 复验 |
| - | --- | --- | --- |
| 1 | 分发 core 编译代码未带 Apache-2.0 正文与 IDEA NOTICE | 已闭环：`LICENSES/Apache-2.0.txt`、`NOTICE`、`docs/licenses/`、产物许可头 | LIC1–LIC5 |
| 2 | 上游 MIT 版权文字仅存于 proposal / CHANGELOG | 已闭环：`THIRD_PARTY_NOTICES.md` 为权威落点 | LIC9 |
| 3 | `CODE_OF_CONDUCT.md` 未明示 CC BY 4.0 | 已闭环：归属节明示 | LIC6 |
| 4 | 未找到覆盖缺项的另行授权 | 不依赖授权，缺项本身已补齐并纳入 CI | LIC1–LIC9 |

## 10. 评审 5 分钟路径

```bash
git clone https://github.com/walkzzz/gbz185.mbt && cd gbz185.mbt
moon test --target native -p examples/x509_anchor   # 两段链：CA 签叶、锚只放根、三条负例
moon test --target native                       # 期望 373/373
moon run examples/echo_demo --target native     # 期望打印 SM3(cai_ref)=a893f6b1…
node scripts/check_licensing.mjs                # 期望 27/27
```

如仍有不满足之处，请指出具体条目，我按条整改并在同一仓库留痕。
