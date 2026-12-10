# GB/Z 185.3 §9 身份鉴别断言：要素 → 字段 → 实现 → 测试 对照表

本表用于回答「断言的字段与编码是否对得上条文」这一质询：把 GB/Z 185.3 §9
（身份鉴别断言）所要求的**要素**逐项落到本库的**字段名、线格式、函数、拒绝原因与测试**
上。表中不臆造 §9 以下的条款编号——条文内的分条编号以标准正文为准，这里只对齐
「要素清单」与「要素之间的先后关系」。

## 1. 三段式主链路

| 阶段 | 条文要求（要素） | 实现函数 | 输入 | 输出 / 副作用 |
| --- | --- | --- | --- | --- |
| ① 过程凭证验证 | 断言签发前必须先验证主体持有有效过程凭证（CAI） | `registry/assertion.mbt` 中 `TokenRegistry::issue_assertion` 调用的 `CAIVerifier::verify` | `cai_ref: String`、`&CAIVerifier` | 失败即抛 `CredentialDenied`，**不产生断言、不消耗 nonce** |
| ② 鉴别断言签发 | 断言须绑定主体、会话、有效期、一次性标识，并受完整性保护 | `TokenRegistry::issue_assertion` + `AuthAssertion::claims` + `AssertionSigner::sign` | 主体 URN、CAI 引用、`session_id`、`ttl`、`now` | `AuthAssertion`（含 `mac`），`RegistryEvent::Asserted` |
| ③ 会话授权衔接 | 校验断言后把会话与该主体绑定；断言不得跨会话或重放 | `TokenRegistry::authorize_session`（内部复用 `check_assertion`） | 断言、`&AssertionSigner`、`session_id`、`now` | `Bool`；`assertion_seq` 递增、nonce 记入 `used_nonces`；失败发 `RegistryEvent::AuthorizationDenied` |

`diagnose_assertion` 与 `authorize_session` 走同一条判定路径，但返回
`AssertionRejection`（七种），用于可观测的拒绝归因。

## 2. 断言要素对照

规范串（`AuthAssertion::claims()`）是**换行分隔的 `key=value`**，首行为类型/版本标记：

```
gbz185.3/assertion@1
subject=<主体 URN>
aic=<AIC 身份码 或 ->
session=<会话 ID>
nonce=<主体 URN>#<序号>
iat=<签发时刻，秒>
exp=<失效时刻，秒>
epoch=<签发时的授权世代>
```

| 要素 | 规范串字段 | 结构体字段 / 来源 | 校验点 | 违反时的拒绝原因 |
| --- | --- | --- | --- | --- |
| 断言类型与版本 | `gbz185.3/assertion@1` | `claims()` 常量首行 | 逐字前缀比对（防跨类型混用） | `BadSignature`（完整性不符） |
| 主体标识 | `subject` | `AuthAssertion.subject_urn` ← `issue_assertion` 的 `urn` | 必须已 `register`；`revoke` 后条目移除，视同未登记 | `UnknownSubject` |
| 主体身份码 | `aic` | `AuthAssertion.aic` ← 注册时 `AgentNode` 的 AIC | 仅作携带与展示，不参与裁决 | —（未登记时为 `-`） |
| 会话绑定 | `session` | `AuthAssertion.session_id` | 必须等于调用方传入的 `session_id` | `SessionMismatch` |
| 一次性标识 | `nonce` | `assertion_seq` 生成 `<urn>#<n>` | 命中 `used_nonces` 即拒 | `Replayed` |
| 签发时刻 | `iat` | `AuthAssertion.issued_at` | 与 `exp` 构成有效期窗口 | —（窗口由 `exp` 裁决） |
| 失效时刻 | `exp` | `iat + ttl` | `now > exp` 即拒；签发时 `ttl <= 0` 直接拒绝 | `Expired`；ttl 非法时 `CredentialDenied` |
| 授权世代 | `epoch` | `AuthAssertion.auth_epoch` ← `Entry.auth_epoch` | 与当前 `Entry.auth_epoch` 不等即拒；`lock`/`unlock`/`update`/`revoke`/`renew` 递增 | `StaleEpoch` |
| 主体活性 | （由注册表状态承载） | `Entry.status` | 非 `active`（`locked` 等）即拒 | `SubjectNotActive` |
| 完整性保护 | `mac`（不在规范串内） | `AssertionSigner::sign(claims)` | 用同一 `AssertionSigner` 验签；编码或长度不符即拒 | `BadSignature` |

## 3. 完整性保护的两种实现

| 实现 | 位置 | 目标 | 说明 |
| --- | --- | --- | --- |
| `Sm2AssertionSigner` | `signer/sm2_signer.mbt` | native | **真实国密**：`mac = hex(SM2(sk, claims, ID))`，64 字节 `r‖s` → 128 字符 hex；`verify` 解 hex、校验 64 字节、再用导出公钥验签；异常一律退化为 `""` / `false` |
| 测试替身（`PrefixSigner`、`Forged`） | `registry/assertion_test.mbt` | 全目标 | 仅用于验证拒绝路径与契约形状，**不代表生产强度** |

密钥与随机数的边界：私钥托管与随机数 `k` 的生成都通过参数注入（sans-I/O）。
生产环境必须使用 KMS/HSM 托管的私钥与每次独立均匀的 `k`（复用 `k` 会泄露私钥）；
`examples/sm2_assertion` 用 `SM3("gbz185-demo-k-" + 计数)` 派生 `k` 仅为让演示可复现，
**明确不具备生产安全性**。

## 4. 测试映射

| 要素 / 风险 | 测试 |
| --- | --- |
| 三段式正例（凭证通过 → 签发 → 授权） | `registry/assertion_test.mbt`「issue then authorize session」；`examples/sm2_assertion`「issue, authorize, then reject replay」 |
| 过程凭证被拒 → 不签发 | 「credential denied blocks issuance」 |
| 有效期边界 | 「expired assertion is rejected」 |
| 会话绑定 | 「session mismatch is rejected」 |
| 重放（nonce 单次） | 「replay is rejected」；`examples/sm2_assertion` 重放同一断言 |
| 签名不符 / 编码非法 | 「forged signature is rejected」；`signer/sm2_signer_test.mbt` 非 hex、长度不符、空串 |
| 篡改规范串 | `signer/sm2_signer_test.mbt`「tampered claims fail verification」；`examples/echo_demo` 输出 `Tampered claims rejected: true` |
| 密钥错配 | `signer/sm2_signer_test.mbt`「wrong key … rejected」；`examples/sm2_assertion`「another key … BadSignature」 |
| 世代失效 | 「epoch bump invalidates old assertions」 |
| 锁定 / 注销后失效 | 「lock and revoke invalidate assertions」 |
| 未注册 / 未激活 | 「unregistered or inactive subject is rejected」 |
| 非正 ttl | 「non-positive ttl is rejected」 |

## 5. 明确不在 §9 范围内（边界声明）

- **动态挑战（challenge-response）**：本库是 sans-I/O 的断言签发/校验层，挑战的生成、
  信道与熵源由接入方注入（与 `sm` 的随机数注入同口径）；不实现挑战协议本身。
- **主体认证手段**：口令 / 证书 / 生物特征等具体认证方式不在本库；本库只消费
  「过程凭证验证结果」这一输入（`CAIVerifier`）。
- **传输与信任锚**：证书链、CA 信任锚、时钟同步由部署方提供；本库只按传入的
  `now` 判定有效期，不引入隐式时钟。