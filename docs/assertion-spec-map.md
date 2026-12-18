# GB/Z 185.3 §9 身份鉴别断言：要素 → 字段 → 实现 → 测试 对照表

> 状态：【现行 · 0.15.0】｜责任：walkzzz｜数字口径：docs/metrics.json（`node scripts/check_docs.mjs` 校验）


本表用于回答「断言的字段与编码是否对得上条文」这一质询：把 GB/Z 185.3 §9
（身份鉴别断言）所要求的**要素**逐项落到本库的**字段名、线格式、函数、拒绝原因与测试**
上。表中不臆造 §9 以下的条款编号——条文内的分条编号以标准正文为准，这里只对齐
「要素清单」与「要素之间的先后关系」。

## 1. 三段式主链路

| 阶段 | 条文要求（要素） | 实现函数 | 输入 | 输出 / 副作用 |
| --- | --- | --- | --- | --- |
| ① 过程凭证验证 | 断言签发前必须先验证主体持有有效过程凭证（CAI） | `registry/assertion.mbt` 中 `TokenRegistry::issue_assertion` 调用的 `CAIVerifier::verify(cai_ref, subject_urn)` | `cai_ref: String`、`&CAIVerifier`、`CredentialVerdict?` | 校验器返回 `None` 或主体不等于 `urn` 即抛 `CredentialDenied`，**不产生断言、不消耗 nonce**；指纹非空时写入 `@4` 的 `cred=`，`check_assertion(credential~)` 不一致返回 `CredentialMismatch` |
| ② 鉴别断言签发 | 断言须绑定主体、会话、有效期、一次性标识，并受完整性保护 | `TokenRegistry::issue_assertion` + `AuthAssertion::claims` + `AssertionSigner::sign` | 主体 URN、CAI 引用、`session_id`、`ttl`、`now` | `AuthAssertion`（含 `mac`），`RegistryEvent::Asserted` |
| ③ 会话授权衔接 | 校验断言后把会话与该主体绑定；断言不得跨会话或重放 | `TokenRegistry::authorize_session`（内部复用 `check_assertion`） | 断言、`&AssertionSigner`、`session_id`、`now` | `Bool`；`assertion_seq` 递增、nonce 记入 `used_nonces`；失败发 `RegistryEvent::AuthorizationDenied` |

`diagnose_assertion` 与 `authorize_session` 走同一条判定路径，但返回
`AssertionRejection`（**十二种**：签名 / 过期 / 未登记 / 非活跃 / 会话 / 世代 / 重放 / 签发方 / 受众 / 信任锚外签发方 / 范围越界 / 挑战不匹配），用于可观测的拒绝归因。

## 2. 断言要素对照

规范串（`AuthAssertion::claims()`）是**换行分隔的 `key=value`**，首行为类型/版本标记：

```
# 默认（未声明 iss/aud）：字节与 0.6.2 完全一致
gbz185.3/assertion@1
subject=<主体 URN>
aic=<AIC 身份码 或 ->
session=<会话 ID>
nonce=<主体 URN>#<序号>
iat=<签发时刻，秒>
exp=<失效时刻，秒>
epoch=<签发时的授权世代>
```

```
# 声明了 iss/aud：升版到 @2，两个字段进签名范围
gbz185.3/assertion@2
subject=<主体 URN>
aic=<AIC 身份码 或 ->
iss=<签发方 URN>
aud=<受众 URN>
session=<会话 ID>
nonce=<主体 URN>#<序号>
iat=<签发时刻，秒>
exp=<失效时刻，秒>
epoch=<签发时的授权世代>
result=success
```

```
# 再声明 scope/chal：升版到 @3（0.7.0），四行都进签名范围
gbz185.3/assertion@3
subject=<主体 URN>
aic=<AIC 身份码 或 ->
iss=<签发方 URN>
aud=<受众 URN>
scope=<能力标识，逗号分隔；"*" 为全量>
chal=<挑战值原文，可为空>
session=<会话 ID>
nonce=<主体 URN>#<序号>
iat=<签发时刻，秒>
exp=<失效时刻，秒>
epoch=<签发时的授权世代>
result=success
```

```
# 过程凭证校验器给出指纹：升版到 @4（0.8.0），cred= 进签名范围
gbz185.3/assertion@4
subject=<主体 URN>
aic=<AIC 身份码 或 ->
iss=<签发方 URN>
aud=<受众 URN>
scope=<能力标识，逗号分隔；"*" 为全量>
chal=<挑战值原文，可为空>
cred=<SM3(过程凭证叶证书 DER) 小写 hex>
session=<会话 ID>
nonce=<主体 URN>#<序号>
iat=<签发时刻，秒>
exp=<失效时刻，秒>
epoch=<签发时的授权世代>
result=success
```

| 要素 | 规范串字段 | 结构体字段 / 来源 | 校验点 | 违反时的拒绝原因 |
| --- | --- | --- | --- | --- |
| 断言类型与版本 | `gbz185.3/assertion@1` / `@2` / `@3` / `@4` | `claims()` 首行；`claims_version()` 返回 1 / 2 / 3 / 4 | 四形态互斥且由字段决定：无绑定 `@1`、只有 iss/aud `@2`、带 scope 或 chal `@3`、带凭证指纹 `@4`；改任一字段都会改变签名（字节口径：`@1` 同 0.6.2、`@2` 同 0.6.4、`@3` 同 0.7.3） | `BadSignature`（完整性不符） |
| 授权范围 | `scope`（仅在 `@3`） | `issue_assertion(scope=[…])` → `AuthAssertion.scope` | 请求范围必须是授予范围的子集（`scope_covers`，`"*"` 为全量；空请求不限制） | `ScopeDenied` |
| 挑战值 | `chal`（仅在 `@3`） | `issue_assertion(challenge="…")` → `AuthAssertion.challenge` | 断言自带 `chal` 时必须逐字相等；未提供即拒（fail-closed） | `ChallengeMismatch` |
| 信任锚 | 无独立字段（用 `iss`） | `check_assertion(trusted_issuers=[…])` | 给出锚集合时 `iss` 必须命中其一 | `UntrustedIssuer` |
| 主体标识 | `subject` | `AuthAssertion.subject_urn` ← `issue_assertion` 的 `urn` | 必须已 `register`；`revoke` 后条目移除，视同未登记 | `UnknownSubject` |
| 主体身份码 | `aic` | `AuthAssertion.aic` ← 注册时 `AgentNode` 的 AIC | 仅作携带与展示，不参与裁决 | —（未登记时为 `-`） |
| 签发方绑定 | `iss`（仅 `@2`） | `issue_assertion(issuer=…)` → `AuthAssertion.issuer` | 断言自带 `iss` 时，调用方必须显式传 `issuer` 且逐字相等 | `IssuerMismatch` |
| 受众绑定 | `aud`（仅 `@2`） | `issue_assertion(audience=…)` → `AuthAssertion.audience` | 断言自带 `aud` 时，调用方必须显式传 `audience` 且逐字相等（**未声明即视为不匹配**，fail-closed） | `AudienceMismatch` |
| 会话绑定 | `session` | `AuthAssertion.session_id` | 必须等于调用方传入的 `session_id` | `SessionMismatch` |
| 一次性标识 | `nonce` | `assertion_seq` 生成 `<urn>#<n>` | 命中 `used_nonces` 即拒 | `Replayed` |
| 签发时刻 | `iat` | `AuthAssertion.issued_at` | 与 `exp` 构成**双向**有效期窗口：既不得过期，也不得未生效——`iat - skew > now` 即拒（仅非零时钟下判定，0.11.0 起） | `NotYetValid`（委托侧 `DelegationNotYetValid`） |
| 失效时刻 | `exp` | `iat + ttl` | `now > exp` 即拒；签发时 `ttl <= 0` 直接拒绝，且 `iat + ttl` 落在哨兵 `0` 上（0 表示「不限时」）同样拒绝（0.12.0 起） | `Expired`；ttl 非法时 `CredentialDenied` |
| 委托失效时刻 | `exp`（每跳） | `iat + ttl`，`0` 表示不限 | 校验侧：`exp != 0` 且 `now` 缺失或 `now - skew > exp` 即拒；链长超过 `max_hops`（缺省 32）在验签之前即拒（`ChainTooLong`，0.11.0 起）；签发侧（0.10.0）：算不出正的有效期（`ttl <= 0` 或 `iat + ttl == 0`）一律按**已过期**签发（`iat - 1`），不得借哨兵 0 得到永久委托 | `DelegationExpired` |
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
| 非正 ttl | 「non-positive ttl is rejected」 | 断言侧 `ttl <= 0` → `CredentialDenied`；委托侧同向 fail-closed（0.10.0 起按已过期签发） |

## 5. 明确不在 §9 范围内（边界声明）

- **动态挑战（challenge-response）**：校验侧（断言 `chal` 绑定 + 逐字比对）与生成侧（`registry/challenge.mbt`
  的 `ChallengeBook`：`ChallengeSource` 注入随机、一次性消耗、TTL、会话绑定）均已入库（0.7.0 / 0.7.1）；
  仍不做的是**熵源实现与挑战下发信道**——接入方注入随机材料并负责传输（与 `sm` 的随机数注入同口径），
  库内不内置 CSPRNG、不实现挑战协议本身的帧格式。
- **主体认证手段**：口令 / 证书 / 生物特征等具体认证方式不在本库；本库只消费
  「过程凭证验证结果」这一输入（`CAIVerifier`）。
- **传输与信任锚**：证书链解析由生态库 `moonbitstack/mooncred`（`examples/x509_anchor` 已实机跑通自签根证书 →
  `x509::verify` 验链 → 证书 CN 当 `iss`），本库只做「`iss` 是否命中 `trusted_issuers~`」的锚判定，并按传入的
  `now` 判定有效期，不引入隐式时钟。
