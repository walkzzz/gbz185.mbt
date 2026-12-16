# MVP 闭环：过程凭证 → 鉴别断言 → 会话授权（2026-12-11）

> 状态：【现行 · 0.13.8】｜责任：walkzzz｜数字口径：docs/metrics.json（`node scripts/check_docs.mjs` 校验）


> 对应 12 月黑客松初审驳回：「MVP 的过程凭证验证仍是直接放行的占位实现；演示链中的校验器无条件返回 true；
> X.509 示例也没有把传入的过程凭证接入断言签发」。
> 本页只写改了什么、怎么复验、还差什么。命令均在仓库根目录执行。

## 1. 根因（不是返回值写错，而是接口形状让绑定不可能发生）

旧契约是 `CAIVerifier::verify(cai_ref) -> Bool`：

- 布尔值只回答「这份材料看起来能不能过」，不回答「它证明了谁」；
- 于是 `issue_assertion(urn, cai_ref, ...)` 的主体 `urn` 完全来自调用方，
  与 `cai_ref` 之间没有任何可校验的关系；
- 示例里 `XaAccept::verify(_) -> true` 只是把这个结构缺陷写在了明面上：
  即便换成真验链，**主体仍可随意声明**（仓库原有测试就是拿 CN 为
  `urn:agent:walkzzz:demo` 的证书去签发 `urn:agent:sm2` 的断言，且能通过）。

## 2. 改动（协议契约 + 签发侧 + 授权侧）

| 位置 | 改动 | 作用 |
| --- | --- | --- |
| `registry/registry.mbt` | `CAIVerifier::verify(cai_ref, subject_urn) -> CredentialVerdict?`；新增 `CredentialVerdict{subject_urn, issuer_urn, fingerprint}` | 验证必须给出身份；主体不符一律 `None` |
| `registry/registry.mbt` | `register/update/renew/authenticate` 全部改为传本条目 URN | 凭证不能给别的身份放行 |
| `registry/assertion.mbt` | `issue_assertion` 要求 `verdict.subject_urn() == urn`（校验器之外再加一道） | 主体绑定不依赖单一实现 |
| `registry/assertion.mbt` | 凭证指纹进规范串 `gbz185.3/assertion@4`（`cred=` 行），已签名 | 断言钉在**那一份**凭证上 |
| `registry/assertion.mbt` | `check_assertion/authorize_session/diagnose_assertion` 新增 `credential~`，不一致返回 `CredentialMismatch`（fail-closed） | 换凭证不能复用断言 |
| `examples/x509_anchor/anchor.mbt` | `X509CredentialVerifier`：mooncred 验链 → 叶证书 CN == 主体 → 返回主体/签发者/SM3 指纹；`demo_run` 的 `iss` 取自凭证 issuer，不再硬编码 | X.509 示例真正把凭证接进签发 |
| `examples/{sm2_assertion,echo_demo_lib}` | 校验器同口径；演示输出打印凭证指纹 | 演示链不再有布尔放行 |

`sig` 仍是 `signer/Sm2AssertionSigner` 的 SM2 签名；`cred=` 由该 SM2 签名覆盖，改指纹即 `BadSignature`。

## 3. 可复验证据

```bash
moon test --target native                 # 356/356
moon run examples/echo_demo --target native
```

演示输出（2026-12-11 本机）：

```
Assertion: subject=urn:agent:walkzzz:demo session=demo-session exp=1300
Assertion MAC: SM2 id=16B len=128
Assertion binding: v4 iss=urn:agent:walkzzz:demo aud=urn:agent:peer
Assertion credential: SM3(cai_ref)=a893f6b176501ec7a043ff335e21556e0a3dbccb8f6d91aee519e5ead2bdebd1
Assertion scope: scope=cap:echo chal=chal:demo-1
Authorized session: true
Replay rejected: true
Tampered claims rejected: true
Guarded chain: authorized=true recv=true revoked_rejects=true
```

负例（`moon test --target native` 内的黑盒断言）：

| 场景 | 期望 | 用例 |
| --- | --- | --- |
| 凭证 CN 是别人，签发该主体断言 | `CredentialDenied` | `examples/sm2_assertion`：`credential for another subject cannot issue an assertion` |
| 同一凭证换主体鉴权 | `verify` 返回 `None` | `examples/x509_anchor`：`credential must attest exactly the subject` |
| 凭证过期 / 非 PEM / 锚外 | `None` | `examples/x509_anchor`：`demo_run` |
| 换一份凭证去用旧断言 | `CredentialMismatch` | `examples/x509_anchor`：`demo_run` |
| 篡改 `cred=` 行 | `BadSignature` | `registry/assertion_selfcheck_wbtest.mbt`（规范串重算） |

变异（`moon run scripts/mutation_test.mbtx`，本轮只跑新增/受影响三点）：

```
M10: KILLED — ATR authentication short-circuited
M66: KILLED — credential subject binding removed at issuance (assertion for another identity)
M67: KILLED — assertion credential fingerprint check removed (swapped credential accepted)
=== mutation summary === killed=1 survived=0 run=1 total=67
baseline restored: tests green
```

## 4. 仍然差的（主动列出）

- **GAP-28（0.8.1 关闭）**：X.509 示例是**两段链**（`examples/x509_anchor/chain.mbt`）。`ca_root_der` 自签并带 BasicConstraints `cA=TRUE`；`issued_der` 用 `mooncrypt/asn1` 公开原语手组 TBS（`explicit(0)` 版本号 / 序列号 / 签名算法 / issuer / 有效期 / subject / SPKI），再由 CA 私钥 `signature_value` 签出叶证书，叶的 `subject` = 被鉴权主体。`demo_run` 的锚集合**只放 CA 根**，凭证必须自己走通链验；`X509CredentialVerifier` 代码未改。负例三条由 `chain_test.mbt` 断言：签名冒用（issuer 名对、密钥错）、非 CA 中间层（缺 `cA=TRUE`）、过期。`moonbitstack/mooncred@0.9.0` 仍无「CA 签私钥签发叶」便捷 API——这是构造方式，不是能力缺口。
- **GAP-20**：`sm/` 薄包装 `cc06b/mooncry`（标量乘在上游），未做常量时间/掩码，私钥不落地（调用方注入 `sk` 与随机源），生产需 KMS/HSM。
- 演示中的 P-256 私钥来自 `moonseed::Replay` 固定种子，仅为可复现，不可用于生产。

## 5. 与驳回意见的逐条对应

| 驳回原文 | 现状 |
| --- | --- |
| 过程凭证验证仍是直接放行的占位实现 | 删除 `verify -> true`；`X509CredentialVerifier` / `DemoCredential` 均做真验链（mooncred） |
| 演示链中的校验器无条件返回 true | 契约改为返回 `CredentialVerdict?`，主体不符即 `None`；注册/更新/续期/鉴权/签发五处均按本条目 URN 校验 |
| X.509 示例没有把传入的过程凭证接入断言签发 | `issue_assertion` 用凭证主体做 subject、用凭证 issuer 做 `iss`、把 SM3 指纹写进 `@4` 规范串并签名；`check_assertion` 要求出示同指纹 |
