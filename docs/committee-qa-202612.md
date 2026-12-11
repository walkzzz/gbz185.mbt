# 立项答辩问题预判（0.6.2 口径）

> 状态：【快照 · 0.6.2】｜责任：walkzzz｜本文数字为 0.6.2 时点实测值，不随版本回写；当前口径见 docs/metrics.json


本文档是给评审/答辩用的自审清单：列出组委会最可能追问、且**能被证据击穿**的问题，逐条给出当前答复强度、支撑材料路径，以及仍未补齐的部分。凡是标 **弱** 的，说明按现有材料会在答辩现场失分，需要 0.7 轮次补齐或在答辩中主动承认。

强度口径：**强** = 有可复现命令输出与测试断言；**中** = 有实现与文档，但口径或覆盖面可被质疑；**弱** = 只有文字声明，缺实现或证据。

---

## 一、身份鉴别（GB/Z 185.3 §9）

### Q1 签名与凭证验证是谁在做？是不是只有接口、没有实现？
**0.6.2 后：强。**
- 库内提供真实国密实现 `signer/Sm2AssertionSigner`（`signer/sm2_signer.mbt`），`mac` 为 SM2 签名 64 字节 `r‖s` 的 hex（128 字符），签名 ID 默认 `1234567812345678`（GB/T 32918 推荐缺省值）。
- `sm/sm_test.mbt` 与 `signer/sm2_signer_test.mbt` 共用 GB/T 32918 公开测试向量（sk/k/msg/sig 全量写在测试里），签名与验签都跑对。
- demo 已改为真签名：`moon run examples/echo_demo --target native` 输出 `Assertion MAC: SM2 id=16B len=128` 与 `Tampered claims rejected: true`（后者是真实 SM2 验签失败，不是字符串比较）。
- 剩余边界（主动声明）：`CAIVerifier` / `AssertionSigner` 仍是 trait 注入点，这是 sans-I/O 设计的一部分；但"没实现"这个指控已不成立。

### Q2 §9 的字段和编码对得上条文吗？
**中偏强。**
- `docs/assertion-spec-map.md` 做要素级对照：断言类型版本 / 主体 / AIC / 会话 / nonce / iat / exp / epoch / 主体活性 / 完整性 → 字段 → 校验点 → 拒绝原因，共 10 个要素 12 条测试映射。
- 规范串有版本标识 `gbz185.3/assertion@1`，字段定序、`\n` 分隔、无尾随换行，签名覆盖整串。
- 风险：文档**刻意不写 §9 以下条款编号**，只对要素不对编号。若评审要求逐条引用条号，答复口径是"以要素与先后关系对齐，避免误引征求意见稿编号"。

### Q3 主链路是否强制校验？还是只有 demo 会调？
**强（0.6.3 已消解）。**
- 现状（0.6.3）：`aip.AuthorizedSessions` 承载 §9 授权结论，`AipSession::recv_authorized` 在收包前强制问授权——未授权直接 `AipError::Authorization`（AIP-6007，域 `gbz185.3`），**不推进水位、不计数**；`revoke` 后同会话立刻拒收。实测输出：`Guarded chain: authorized=true recv=true revoked_rejects=true`。
- 仍可追问的角度：`recv`（旧接口）仍不带门禁，宿主必须主动改用 `recv_authorized`；这不是"没实现"，而是"两个入口、一个带闸"。答辩时说清取舍：保持 0.6.2 及以前调用方零破坏，同时给出一条强制路径。

### Q4 nonce 表、`auth_epoch`、时钟
**中偏强（0.6.3 已消解三条中的三条，剩余仅为工程量）。**
- nonce 表：改为按断言到期记忆（`expires_at`），授权时自动 `purge_nonces`，表大小上界 = 未过期断言数；清理不放宽重放判定（过期断言仍先被 `Expired` 拒）。观测接口 `nonce_count`。
- `auth_epoch`：达 `Int32` 上限后饱和、不回绕，并以 `epoch_exhausted` + `StaleEpoch` fail-closed —— 宁可拒绝全部断言，也不让计数器回绕把旧断言"复活"。
- 时钟：`check_assertion` / `authorize_session` / `diagnose_assertion` 均有 `skew` 参数，只放宽过期判定（`now - skew > exp` 才过期）且有上界；测试覆盖 now=11/skew=5 放行、now=21/skew=5 拒绝。
- 仍未做：`iat` 的未来时间检查（当前只查 `exp`），以及"授权结果缓存"抽象（Q15）。

### Q5 断言里为什么没有 issuer / audience？
**强（0.7.0 已消解）。**
- 规范串升到 `gbz185.3/assertion@2`：在 `aic` 之后插入 `iss=` / `aud=`，两字段进签名范围；末行 `result=success` 对应 185.3 §9.2 c)2「断言内容应包含明确的鉴别结果」。
- 校验是 fail-closed：断言自带 `iss`/`aud` 时，调用方（依赖方）必须显式传同名参数且**逐字相等**，漏传或不一致分别返回 `IssuerMismatch` / `AudienceMismatch`（拒绝原因 7 → 9 种）。不做"没声明就跳过"。
- 兼容：未声明 `iss`/`aud` 的老调用方仍生成 `@1`，字节与 0.6.2 完全一致；`claims_version()` 可区分两形态。
- 证据：`registry/assertion_hardening_test.mbt`（绑定 2 条）、`docs/assertion-spec-map.md` §2、`examples/echo_demo` 输出 `Assertion binding: v2 iss=… aud=…`；变异 M52（绑定关闭）/ M53（不升 @2）双杀。

### Q6 mooncakes 上能装到带 §9 的版本吗？
**中（取决于发布动作）。**
- 现状（2026-12-10 更新）：**`walkzzz/gbz185.mbt@0.7.3` 已发布**，`moon add walkzzz/gbz185.mbt@0.7.3` 即可拿到全部 §9 实现（`registry/assertion.mbt`、`signer/`、`aip/auth.mbt`）。0.6.1–0.7.2 未单独发布。
- 该风险已消除：默认 `moon add walkzzz/gbz185.mbt` 解析到 0.7.3；registry 返回 `latest_version=0.7.3`、`build_status=success`，可作为现场复验口径。

### Q7 "11 job 全绿"成立吗？macos 不是一直在排队？
**强（已闭环）。**
- **0.7.1 提交 `9b76f8b` 对应 run `48471432732`：11/11 success**（含 `moon coverage analyze`——这是 GAP-19 修复后 CI 首次整仓跑通覆盖率、`mutation matrix`（65/65 KILLED）、`moon prove`、4 目标 `--deny-warn`、`.mbti` 漂移），2026-12-10 实测。
- **0.7.3 提交 `c9e8879` 对应 run `48502085560`：11/11 success**（check 4 目标零警告 / native ubuntu 352、windows 349、macos 通过 / js·wasm·wasm-gc 各 311 / 变异 65/65 / coverage analyze / prove / .mbti drift 全绿）。
- **0.7.3 最终提交 `f25e581` 对应 run `48507707205`：11/11 success**（含挂起修复：并行用例 PEM 竞态 → 按用例独立文件 + 客户端握手 8s 硬超时；11 个 job 全部 ≤0.9min 完成）。
- **0.7.2 提交 `853b56b` 对应 run `48494303541`：11/11 success**（含 `moon check --deny-warn` 4 目标——首次把 `examples/tls_loopback` 纳入，`Tls::server_from_pair` 的 `alert_internal` 已用 `#warnings("-alert_internal")` 在示例包内局部压制并注明理由；`moon test --target native` 在 ubuntu / windows / macos 三平台均绿，ubuntu 上 TLS 回环真握手通过；`moon coverage analyze` 报 `Total: 165 uncovered line(s) in 14 file(s)`；`mutation matrix` 65/65 KILLED），2026-12-10 实测。
- **0.7.3 本地实测**：native **352/352**（Linux/WSL；Windows 349）、js/wasm/wasm-gc 311×3、`moon check --deny-warn --target all --warn-list +73` 零警告、`moon fmt --check` 通过；覆盖率 **2439/2895 = 84.2%**，`transport_async` 两个文件从 0/29、13/53 升到 30/33、28/53；TLS 回环实测暴露并修复 `close` 丢写缓冲（新增 `shutdown`）。
- 0.7.0 提交 `43e2095` 对应 run `48465039586`：11/11 success（ubuntu/windows/macos 三平台 native、js/wasm/wasm-gc、mutation、`.mbti` 漂移、`moon prove`、coverage）；0.6.4 提交 `afea3c4` 对应 run `48458734238`：11/11 success，其中 `moon test --target native (macos-latest)` 与 `mutation matrix`（65/65，0.7.0 起）均真实跑绿；0.6.3 提交 `c3314b9` 的 run `48455109145` 同为 11/11 success。
- 历史红点（`48325915347` macos cancelled）保留在 Actions 列表里，答辩时应主动说明"那是排队超时的旧 run，`continue-on-error` 只影响该 job 不阻断整体，且最新两次都是真实跑绿"。

### Q8 测试数 314 和 286 差 28，为什么？
**中。**
- 差额来自 native-only 包：`transport_async` 7 + `sm` 15 + `signer` 3 + `examples/sm2_assertion` 4 = 29。native 336 / 便携 306。口径写进 `docs/TEST_REPORT.md` 矩阵与 `README.md` 质量门禁表。
- 风险：评审可能认为"native-only 就是没做到跨目标"。答复：SM2 与异步传输依赖 native 原语/宿主时钟，属平台能力而非实现偷懒；核心协议栈（wire/registry/aip/185.4–185.7）四目标全绿。

### Q9 覆盖率为什么给两个数？
**中。**
- 核心口径 1915/1979 = 96.8%（0.6.1 全量复算，排除 `sm`/`transport_async`/`playground`/`examples`）；0.6.2 只报单文件：`signer/sm2_signer.mbt` 41/48 = 85.4%、`registry/assertion.mbt` 67/76 = 88.2%。
- 为什么不全仓重算：`examples/echo_demo` 作为 executable 在插桩构建下产生重复 file id，`moon coverage report` 报 `conflicting trace metadata`；分步插桩会丢包数据。已登记 GAP-19，并在申报书里明确"不重报合计数"，不挑好看的数报。

### Q10 29 条义务只证了 20 条？
**中。**
- `moon prove`（Why3 + Z3）CI 绿只说明已写的 20 条通过，不代表 29 条全覆盖；GAP-16 列出 9 条待证（多为跨版本/回滚与并发时序，不适合当前建模粒度）。

### Q11 185.5/6/7 有没有第三方互操作？
**中。**
- 全部为自测口径，无外部实现对接（同标准无公开第三方实现）。答辩时应承认，并把价值落在"可执行的形式化约束 + 可复现门禁"而不是"互操作认证"。

### Q12 是移植还是原创？
**中。**
- 代码为原创实现，参考的是标准文本与公开测试向量，未搬运他仓代码；LIC2 全文与 NOTICE 已随仓库落盘，`check_licensing` 27/27 通过。
- 已知差异：LIC2 正文 11834 B vs 工具链内置 7992 B，属版本/排版差异，非条款增删。

---

## 三、0.6.2 新引入的问题（评委会顺着新代码问）

### Q13 SM2 是自己实现的吗？有没有侧信道防护？私钥怎么保管？
**中（算法层强、安全工程弱，已登记 GAP-20）。**
- `sm/` 是纯 MoonBit 自实现 SM2/SM3，无第三方密码库依赖；**未做常量时间实现、未做侧信道防护、未过国密认证**。
- demo 私钥就是 GB/T 32918 的公开测试向量，注释里明示"不具生产安全性"；`Sm2AssertionSigner::new` 允许注入随机源，生产场景需宿主提供 CSPRNG。
- 答辩口径：算法正确性以标准测试向量对齐，安全性边界写在 `docs/known-gaps.md`，不宣称可用于生产密钥。

### Q14 为什么 `echo_demo` 和 `signer` 被限成 native-only？
**中。**
- 原因：SM2 需要真随机源注入与 64 位整数运算，异步传输需要宿主时钟；`signer`、`examples/echo_demo`、`examples/sm2_assertion` 均标 `supported_targets = "native"`。
- 副作用：裸 `moon run examples/echo_demo` 会报目标不支持，必须带 `--target native`；文档（README/AGENTS/acceptance/proposal/复现命令）已统一加 `--target native`，但评审手敲裸命令仍会撞错，需在答辩时提示一句。

### Q15 断言是一次性的，那多副本/重试场景怎么办？
**中。**
- nonce 单次消耗 + `SessionMismatch` 绑定会话，意味着同一断言不能跨会话复用；重试要么重新 `issue_assertion`，要么宿主缓存授权结果。当前未提供"授权结果缓存"抽象，属 GAP-14 延伸项。

---

## 四、按性价比排序的补强清单

1. **发布 0.6.3 到 mooncakes**（一次性动作，直接消掉 Q6 的风险；不发布就以 tag `v0.6.3` / commit pin 为准）。
2. ~~`aip` 加会话授权门禁~~ —— 0.6.3 已做：`AipSession::recv_authorized` + `AuthorizedSessions` + `AipError::Authorization`，M48/M49 两个变异点锁死该分支。
3. ~~nonce 清理 + epoch 饱和 + skew~~ —— 0.6.3 已做：`purge_nonces` / `epoch_exhausted` / `skew`，M50/M51 锁死。
4. ~~规范串 `@2` 加 iss/aud~~ —— 0.6.4 已做：`@2` 含 `iss`/`aud`/`result=success`，M52–M55 锁死。
5. ~~授权范围 / 委托链 / 挑战绑定 / 审计防篡改~~ —— 0.7.0 已做：详见第五节 Q9。
6. **覆盖率统一口径**（解决 GAP-19 的 executable trace 冲突，或改为按包分别报并写清方法）。
---

## 五、Q9：为什么原先"明示不做"的四项现在做了

**先答"为什么当初不做"**：这四项当初落在两处——`docs/known-gaps.md` 的 GAP-21（审计防篡改）、GAP-22（授权范围与委托链），以及 §2.5 边界段（挑战值生成、X.509 证书链）。不做有具体理由，不是回避：审计只有进程内事件数组、没有摘要原语挂在 `registry`（`sm` 是 native-only，挂进去会毁掉可移植性）；scope 与委托链要动断言规范串，而 0.6.2/0.6.3 正在逐条对齐 185.3 §9 的字段，贸然加字段会让已推的 `@1` 字节与测试一起翻；X.509 与挑战生成则确实是 sans-I/O 边界外的 I/O 与随机源。

**"为什么现在做了"**：0.7.0 把三条技术阻塞逐个拆开，四项都能在库内落地而不破坏既有契约：

| 原"不做"项 | 阻塞点 | 0.7.0 的解法 |
| --- | --- | --- |
| 审计防篡改（§7.2 c)） | `registry` 跨 target，不能直接用 native-only 的 SM3 | 摘要以 `EventDigest` trait 注入；`AuditChain` 在 `registry`（可移植），SM3 实现在 `signer/Sm3EventDigest`（native）。链式 `mac = H(prev ‖ seq ‖ body)`，`first_tampered` 定位篡改，`head()` 供外锚 |
| 授权范围（§9.1 c)4)、§9.2 b)3)） | 动规范串会破坏 `@1`/`@2` 字节 | 加**第三形态** `@3`：无绑定仍 `@1`、只带 iss/aud 仍 `@2`（字节均不变）、带 scope/chal 才 `@3`；`scope_covers` 做集合覆盖判定 |
| 委托链（§9.1 c)5)、§9.2 b)4)） | 需要逐跳签名与范围代数 | `registry/delegation.mbt`：`issue_delegation` + `verify_delegation_chain`（根匹配 / 连续 / 逐跳验签与自洽 / 时效 / 范围只能收窄），失败给六种可判别原因 |
| 挑战值（§9.2 a)2)） | 挑战生成属 I/O 与随机源 | 拆成两半但**两侧都入库**：校验侧 `chal` 进签名 + `ChallengeMismatch`（0.7.0）；生成侧 `registry/challenge.mbt` 的 `ChallengeBook`（0.7.1）——随机材料由 `ChallengeSource` 注入、`issue` 产出 `chal:<hex>-<seq>`、`consume` 一次性 + TTL + 会话绑定、`purge` 回收；只有随机源与下发通道留接入方 |
| X.509 信任链（§9.2 b)1)） | 证书链解析是数百行 DER/ASN.1 | 拆成两半：**信任锚入库**（`trusted_issuers~`，未命中即 `UntrustedIssuer`），**解析交生态库**——`examples/x509_anchor`（0.7.1）用 `moonbitstack/mooncred` 真生成 P-256 自签根证书、`x509::verify` 验链，再把证书 CN 当 `iss` 注入锚集合，正反两条都实测（`Ok` / `Err(UntrustedIssuer)`） |

**上游与生态核查（回答"是不是重复造轮子"）**：

- 上游 `agentskills-runtime`（`E:\fordeveco\forMoonbit\agentskills-runtime`，HEAD `9b7409b3 v0.0.31`）是 **Cangjie** 工程，不是 MoonBit 实现；它把安全能力做成库级构件——`libs/jinguissl_core`（`crypto/x509/x509.cj`、`crypto/sm3/sm3.cj`）、`libs/jwt4cj`、`libs/fountain/f_jwt`、`src/security/permission_service.cj`，业务层只做策略与编排。这与 gbz185 的"库 + 注入点"定位一致，**它没有 GB/Z 185 的身份层**，所以 §9 的 scope/委托/断言语义无直接可抄实现，只能参照其"原语下沉、策略上移"的分层。
- MoonBit 生态（`moon search` + **实机 `moon add` 验证**，2026-12-10）：`moonbitstack/mooncred@0.9.0`（Apache-2.0，拉取成功、依赖 `moonjson/moonseed/moonbase/moondate`）覆盖 JWT/JWK/**X.509**；其 `x509` 子包实测入口为 `pub fn verify(chain : ArrayView[Bytes], roots : Roots, now~ : Int64, host? : String, policy~ : Policy)`（返回已验路径 `Array[Cert]`，失败抛 `Refused`，含 candidate-issuer 选择与 budget 约束）+ `pub fn parse(der) -> Cert` + `roots::mozilla()` 自带 Mozilla CA 锚；`2d5rrr333/toolsfx-moonbit`（国密 SM2/SM3/SM4 国标向量）、`wbgxiaosu/smcrypto`（SM4-GCM / HMAC-SM3 / PBKDF2）、`cc06b/mooncry`（本仓 `sm` 已基于它）。结论：**X.509 不必自研**，交 mooncred 在部署层解析即可；**scope/委托/审计链生态里没有对应实现**，属国标语义，必须库内自建。
- 依赖取舍（0.7.0 → 0.7.1 的立场变化，答辩请按新口径说）：本仓已依赖 `cc06b/mooncry` 与 `moonbitlang/async`，"零依赖"从来不是理由。0.7.0 的判断是「`mooncred` 会把 DER/ASN.1 与 `registry` 的可移植面耦合，而库只需要锚命中结论」，所以只做锚、不做解析。0.7.1 把这个判断**用实验证伪了一半**：风险不在"引入依赖"，而在"引入到哪一层"——于是把 `mooncred`/`moonseed`/`mooncrypt` 只挂到 **native-only 示例** `examples/x509_anchor`，核心库（`aip`/`registry`/`discovery`/`signer`/`sm`）依赖面不变、跨 target 干净度不变；换来的是 §9.2 b)1) 从"锚集合可注入"升级为"真证书链跑通并驱动锚判定"。代价是多拉 7 个包、native CI 时间上浮，已在 `known-gaps.md` GAP-24 记录。

**证据（0.7.1 重测）**：`moon test --target native` **343/343**、js/wasm/wasm-gc 各 **311/311**、变异 **65/65 KILLED**（新增 M56–M62）、`moon check --deny-warn --target all --warn-list +73` 零警告、`check_pages` 162 PASS、`check_licensing` 27/27、`moon fmt --check` 通过；`examples/echo_demo` 实测断言升 `v3`、`Audit chain: entries=2 head=… verify=true`。
