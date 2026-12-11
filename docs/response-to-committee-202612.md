# 对组委会关切的回应（gbz185.mbt 0.8.0，2026-12-11）

> 状态：【现行 · 0.8.0】｜责任：walkzzz｜数字口径：docs/metrics.json（`node scripts/check_docs.mjs` 校验）

回应对象：2026-12-11《MoonBit 开源大赛-十二月黑客松》报名初审驳回意见。全文 ≤150 行，可直接转发。

## 0. 结论

1. **驳回成立，且第一条逐字成立。** 0.7.3 的演示链里 `CAIVerifier` 实现确实是 `fn verify(_self, _cai) { true }`，凭证验证这一环是空的。
2. **0.8.0 已改完并发布**：`CAIVerifier::verify(cai_ref, subject_urn) -> CredentialVerdict?`，凭证结论携带主体 / 签发者 / SM3 指纹；断言升 `gbz185.3/assertion@4` 并把指纹纳入 SM2 签名；会话授权须出示同指纹，不符即 `CredentialMismatch`（fail-closed）。
3. **可复验**：仓库 `848735e`（tag `v0.8.0`）、mooncakes `walkzzz/gbz185.mbt@0.8.0`；`moon test --target native` **351/351**、变异 **67/67**。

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

1. 读入凭证 PEM 与根 PEM，PEM 不可解析即拒绝；
2. mooncred 验链：签名、有效期、锚归属；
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

## 6. 工程证据（2026-12-11 实测，可整仓复跑）

| 门禁 | 结果 | 命令 |
| --- | --- | --- |
| 四目标零警告 | 通过 | `moon check --deny-warn --target all` |
| 测试 | native **351/351**；js / wasm / wasm-gc 各 **311/311** | `moon test --target <t>` |
| 覆盖率 | 核心包 **2261/2349 = 96.3%**；`registry/assertion.mbt` **117/130 = 90.0%** | `moon coverage report -f full_summary <trace>` |
| 变异矩阵 | **67/67 KILLED**（新增 M66 主体绑定、M67 断言指纹） | `moon run scripts/mutation_test.mbtx` |
| 许可与分发 | **27/27 PASS** | `node scripts/check_licensing.mjs` |
| 页面门禁 | **163 项 PASS** | `node scripts/check_pages.mjs` |
| 文档治理 | DG1–DG8 全绿 | `node scripts/check_docs.mjs` |
| CI | 11 job 全绿（`f950a48`，run 48768279906） | GitHub Actions |

## 7. 主动登记的边界（不掩饰）

- **GAP-28**：`moonbitstack/mooncred@0.9.0` 只提供 `x509::self_signed`，没有 CA 签发叶证书的 API，因此示例是「单证书钉扎 + 链验 + 主体绑定」，不是两段链。链验、主体绑定、指纹绑定三项能力不受影响；接入真实两段链只需替换 `cai_ref` / `roots_pem`，校验器代码不变。
- **GAP-19**：整仓 `moon coverage report -f summary` 报 `conflicting trace metadata`，故只报核心包显式 trace 口径。
- **GAP-20**：SM2 实现无常量时间防护，属上游算法实现边界。
- **GAP-16**：`verify/` 29 条义务已机器证明 20 条，其余待 CI 环境。

## 8. 复审入口

- 仓库：<https://github.com/walkzzz/gbz185.mbt>，`main` = `848735e`，tag `v0.8.0`。
- 发布：`moon add walkzzz/gbz185.mbt@0.8.0`（2026-12-11 发布，打包校验与服务器 200 通过）。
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
moon test --target native                       # 期望 351/351
moon test --target native                       # 含 x509_anchor / sm2_assertion 的凭证链用例
moon run examples/echo_demo --target native     # 期望打印 SM3(cai_ref)=a893f6b1…
node scripts/check_licensing.mjs                # 期望 27/27
```

如仍有不满足之处，请指出具体条目，我按条整改并在同一仓库留痕。