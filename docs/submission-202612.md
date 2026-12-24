# gbz185.mbt 项目申报书（MoonBit 开源大赛・十二月黑客松・整改重报版）

> 状态：【现行 · 0.15.2】｜责任：walkzzz｜数字口径：docs/metrics.json（`node scripts/check_docs.mjs` 校验）


> 本版在 0.6.0 的基础上分五批整改：第一批（`bc6b8d7`、`d3a3e07`）回应许可与分发合规四项关切（§2.1–§2.4，**库代码零改动**）；第二批（**0.6.1**）回应《未通过报名初审》的驳回理由——185.3 §9 身份鉴别断言从「交付范围外」改为「已实现」，新增 `registry/assertion.mbt`（§2.5），测试 298 → 308、变异 39 → 47；第三批（**0.6.2**）把 §9 的签名从「只有注入点」补成库内真实实现——`signer/Sm2AssertionSigner` 接 `sm` 的 SM2（§2.5），并补要素/条文对照 `docs/assertion-spec-map.md`，测试 308 → 314；第四批（**0.6.3**）把 §9 结论接到 185.6 会话门禁并做时效/重放加固，测试 314 → 321（§2.5）；第五批（**0.6.4**）按标准正文核对补 `iss`/`aud` 受众绑定与断言自洽校验（规范串升 `@2`、拒绝原因 7 → 9 种），并落 `docs/standard-conformance.md` 七分部逐条对照，测试 321 → 324、变异 51 → 55；第六批（**0.7.0**）把原「明示不做」的四项做进库内——授权范围 `scope`（规范串升 `@3`）、委托链 `delegation`、挑战值 `chal` 绑定、SM3 审计哈希链，并加 `trusted_issuers` 信任锚，测试 324 → 336、变异 55 → 62；第七批（**0.7.1**）补挑战**签发侧**（`registry/challenge.mbt`）与 X.509 **实机验链**（`examples/x509_anchor`），并修复覆盖率汇总（GAP-19）；第八批（**0.7.2**）用 `async test` 把异步传输（TCP + TLS 握手回环）纳入测试，顺带修掉 `close` 丢 TLS 写缓冲的真缺陷；第九批（**0.7.3**）补 TLS 失败路径三条用例、修夹具竞态（GAP-27），测试 336 → **352**、变异 62 → **65**、覆盖率 **2439/2895 = 84.2%**，CI **11/11**，并已发布 `walkzzz/gbz185.mbt@0.7.3`。<!-- metrics:history 0.7.3 -->

**第十批（0.8.0，2026-12-11）**：初审驳回的第二条根因——`CAIVerifier` 返回布尔、结论不携带主体——改为 `verify(cai_ref, subject_urn) -> CredentialVerdict?`；断言规范串升 `gbz185.3/assertion@4` 并把凭证 SM3 指纹写进签名；会话授权须出示同指纹（不符即 `CredentialMismatch`）；`examples/x509_anchor` 与 `examples/sm2_assertion` 改为「验链 → 主体绑定 → 指纹进断言」闭环。测试 **351/351**（发布口径）<!-- metrics:history 0.8.0 -->、变异 **67/67**，已发布 `walkzzz/gbz185.mbt@0.8.0`。逐条见 §2「最新一条」。

**第十一批（0.8.1，2026-12-11）**：把 0.8.0 的 X.509 示例从「自签凭证 + 凭证入锚」升级为**真正的 CA → 叶两段链**——`examples/x509_anchor/chain.mbt` 用 `mooncrypt/asn1` 公开原语手组 TBS（`explicit(0)` 版本号 / 序列号 / 签名算法 / issuer / 有效期 / subject / SPKI），交 CA 私钥 `signature_value` 签出叶证书；`demo_run` 的锚集合只放 CA 根，凭证必须自己走通链验（`X509CredentialVerifier` 代码未改），负例覆盖签名冒用 / 非 CA 中间层 / 过期。新增 `scripts/coverage.mjs` 逐包报告求和，绕开 GAP-19 的 `conflicting trace metadata`；并修正三处口径漂移——证明义务 **29/29 全证**（GAP-16）、覆盖率补计 native-only 的 `signer`（**2305/2400 = 96.0%**）、`sm` 改为「薄包装 mooncry」（GAP-20）。测试 **356/356**、变异 **67/67**，已发布 `walkzzz/gbz185.mbt@0.8.1`。<!-- metrics:history 0.8.1 -->

## 1. 基础信息


* **项目名称**：gbz185.mbt — GB/Z 185-2026《人工智能 智能体互联》七部分协议栈的 MoonBit 实现。

* **参赛者**：蒋本雄（GitHub：walkzzz）；电话 13689047817，邮箱 745244185@qq.com。

* **仓库与提交**：[https://github.com/walkzzz/gbz185.mbt](https://github.com/walkzzz/gbz185.mbt)，`main` = 0.15.2（tag `v0.15.2`，含 0.8.2 的通配越权修复、0.9.0 的委托链密钥绑定、0.9.1 的变异矩阵扩容、0.9.2 的时钟缺省守卫、0.9.3 的 CI `+73` 注解修正、0.9.4 的拒绝臂补测、0.9.5–0.10.0 的文档门禁扩容（DG10–DG19）、0.14.0 的 185.4 §7/§8 态机与 0.15.0 的发布证书 / 附加信息 / 变更载荷 / 生效判据；0.8.1 发布提交为 tag `v0.8.1`，0.8.0 为 `848735e`（tag `v0.8.0`；0.7.3 为 `f81d440`；0.7.2 为 `10195f7`、0.7.1 为 `395d30e`、0.7.0 为 `43e2095`、0.6.3 为 `dfbb4c1`、0.6.2 为 `798dba0`、0.6.1 鉴别断言为 `713fc79`；许可整改链 `bc6b8d7` → `d3a3e07` → `6953483`）。

* **版本与演示**：源码 `0.15.2`（`moon.mod`，tag `v0.15.2`）；mooncakes.io 现行上架 `0.15.2`（2026-12-23，tag `v0.15.2` = 发布提交 `d000362`，`latest_version=0.15.2` / `build_status=success`）（复验用 `moon add walkzzz/gbz185.mbt@0.15.2`；含 GB/Z 185.4 §7 描述发布（发布证书、已注册信息完整性、六类附加信息）与 §8 描述变更（申请载荷、生效判据）的库内实现、通配越权、18 项审计缺陷（F-01~F-18）、委托链每跳公钥绑定、变异矩阵扩容、时钟缺省守卫、委托签发侧过期下界与 SM2 随机源加固；打包校验与服务器 200 通过，tag `v0.15.2`）；在线演示 [https://walkzzz.github.io/gbz185.mbt/](https://walkzzz.github.io/gbz185.mbt/)（同源编译产物，无后端）。

* **项目方向**：MoonBit 协议基础库 / 智能体互联国标实现；移植项目，上游为仓颉实现 `agentskills-runtime`（MIT）。

* **许可证**：本项目代码 MIT；分发产物中的 `moonbitlang/core` 编译输出按 Apache-2.0 随附正文与 NOTICE；行为准则 `CODE_OF_CONDUCT.md` 适用 CC BY 4.0。

* **项目简介**：按 GB/Z 185.1–185.7 逐分部建模，落成 13 个 MoonBit 包（含根 `arch` 包） —— 身份码、注册鉴权、能力描述与匹配、发现、信封与防重放、群组扇出、工具调用、国密套件（SM2/SM3/SM4）、统一错误契约与形式化证明函数；0.6.0 增一层受约束的控制回路增强层（SLO / 错误预算 / 重试预算 / 熔断 / 冗余独立性 / 证据包，明确标注非国标条文）。核心 sans-I/O、零第三方运行时依赖，同一份源码四目标（native /js/wasm /wasm-gc）编译，并直接产出浏览器演示页。

## 2. 对组委会关切的逐条回应

### 最新一条：2026-12-21 初审驳回（注册入口只生成示意码 → 0.15.2 接入标准身份码）

**驳回原文**：「标准身份码没有接入注册流程。注册入口固定生成示意身份码，连本项目的标准形态解析器也不能接受；申报材料未说明外部正式身份码如何接入所承诺的七部分国标协议栈。」

**驳回成立。** 0.15.0 的注册入口写死 `1.2.156.185.2.1.{序号}`，而本栈标准形态解析器 `aic_parse` 只接受 `1.2.156.3088.` 前缀；`identity_test.mbt` 里还留着「`aic_parse("1.2.156.185.2.1.42")` 必须为 `None`」的断言，`identity.mbt` 的注释直接写明「本栈内生成 AIC 使用示意段，不通过本解析」。三处证据指向同一件事：身份码只在名字上进过注册流程。第 2 句同样成立——0.15.0 没有「把外部正式码带进来」的入口。

**修法一（分配路径，0.15.2）**：码改为标准形态 `1.2.156.3088.` + 版本（1 位，恒 `1`）+ 注册服务方（≤6）+ 注册请求方（≤6）+ 本体序列号（≤9），每段字符集「1~Z」共 35 个（1-9 与 A-Z，不含 `0`）。十进制序号到 10 必含 `0`，故序号写成 **1 起点 35 进制**（第 10 个 `A`、第 35 个 `Z`、第 36 个 `11`）；生成后用 `aic_parse` 自检，不通过即退回序号并抛 `InvalidAic`。首个注册的码从 `1.2.156.185.2.1.1` 变为 `1.2.156.3088.1.1.1.1`，本栈自己解析得开。

**修法二（外部正式码接入，0.15.2）**：新增 `register_with_aic(reg, node, verifier, aic="…")`——码由 ACPs 注册服务分配，本栈只做形态校验与绑定，**不消耗本段序号、不改写调用方给出的码**；服务方/请求方段由 `TokenRegistry::new(aic_provider="34C2", aic_requester="478BDF")` 配置。附录 C 示例 `1.2.156.3088.1.1.34C2.478BDF.3GF546` 原样落表；历史示意段与尾点码一律拒收。

**两条入口同一收口**：`register` 与 `register_with_aic` 都走 `admit`——URN 唯一 → 容量 → **AIC 唯一**（同一码绑第二个 URN 直接 `InvalidAic`）→ 凭证主体（`CAIVerifier` + `verified_subject`）→ 写条目并落 `Registered` 审计事件。避免两条路径在「先验凭证还是先占号」上分叉。

**七部分如何共用这个码**：185.2 定形态（`identity.aic_parse`）；185.3 条目 `aic` 进断言规范串的 `aic=` 行（受 MAC 覆盖）；185.4 发布记录按 URN 定位、URN↔AIC 在注册表绑定；185.5 发现随节点返 `identity.aic`；185.6 注册响应按标准形态校验后才置 `Active`；185.7 会话与工具以 URN 为主体、`aic_of(urn)` 反查。

**同类缺口一并收口**：`aip/protocol.mbt` 的 `handle_register_response` 原先只过 `aic_validate`（点分即可），外部注册服务回一个历史示意段也能把身份置成 `Active`；现改为 `aic_parse`，并新增用例断言回 `1.2.156.185.2.1.42` 必须 `Registry` 拒绝、身份不进 `Active`。

**证据**：`registry/registry_aic_test.mbt` **7 例**（生成码逐段断言、35 进制边界、外部码原样接入、示意段/尾点拒收、一码一主体、外部码不占序号、自定义段与非法段失败关闭）+ `aip/protocol_deep_test.mbt` **1 例**；第六轮加固再补 10 例（序列号回滚与耗尽短路、AIC 冲突回滚、断言序列饱和、凭证缺时钟过期、控制卡/工具空白字段、空会话负到期、裸群组前缀派发）；变异 **M159–M162**（唯一性比对反转、35 进制偏移丢失、两条形态守卫移除）全部 KILLED；`identity/identity.mbt` 原注释与 `registry_test.mbt` 两处旧示意码断言同步改写。

**发布**：0.15.2（tag `v0.15.2` = 发布提交 `d000362`；已通过 `moon publish` 上架 mooncakes，`latest_version=0.15.2` / `build_status=success`）；native **538/538**、便携目标 **480/480**、变异 **174/174 KILLED**、文档门禁 DG1–DG37 全绿。边界登记 **GAP-48**（服务方/请求方段与实例段由接入方给，本栈不代向 ACPs 申请）。

### 上一条：2026-12-18 初审驳回（0.14.0 建态机 → 0.15.0 按原文补齐 §7 证书与 §8 载荷）

**驳回原文**：「项目的最终交付范围排除了所宣称协议标准中的描述发布和变更流程。docs/standard-conformance.md 将这两项明确列为『不做（库外编排）』，未承诺完成七部分协议栈的必要行为。」

**驳回成立，且这一条不是措辞问题。** 0.13.9 的 `docs/standard-conformance.md` §4 对 §7、§8 两行的状态确实写着「不做（库外编排）」——两条「应」级条款被推出交付范围，读材料的人只能得出「协议栈缺两块」的结论。

**处置第一步（0.14.0，新增文件、不改既有语义）**：新建 `registry/publication.mbt`，把 §7 a–e 做成真实态机、§8 做成三段式变更流程：

- **a) 发布请求**：`submit` 入 `Submitted`，同轮做表 1 必需属性检查与版本冲突判定；
- **b) 身份核验**：`PublisherGate::admit` 注入身份与权限策略，拒绝即 `Rejected` 并带原因码；
- **c) 描述检查**：`check_description` + `capability.canonical_description_text`（表 1 的 15 属性 + 技能 8 属性的规范串，**长度前缀编码**，避免 `["a|b"]` 与 `["a","b"]` 撞成同一摘要）；
- **d) 发布回执**：`PublishReceipt`（urn / version / digest / issuer / publisher / publishedAt / effectiveAt / auditSeq），可 JSON 往返；
- **e) 上线生效**：`activate` 到 `effective_at` 才 `Live`；**在途与上线分槽**（灰度期旧版仍可发现），换槽先落 `supersede` 审计；`withdraw` 立即清上线槽位（撤回即不可发现）；
- **§8 变更**：`request_change`（Modify / Republish / Withdraw）→ `decide_change`（拒绝须给理由、已决策不可再决策）→ `apply_change`（撤回类走真实撤回，失败则停在 `Approved`，不伪造 `Applied`）；
- **留痕**：发布与变更的每次迁移落进 185.3 的同一条 `AuditChain`，与身份变更共用 `first_tampered` 判定。

**处置第二步（0.15.0，逐字对照原文后又补五处）**：复核原文发现 0.14.x 把 §7 a)「申请发布证书」与 §7 d)「发布成功响应」当成一件事，用回执顶替了证书，另外三处条款没有载体：

- **§7 a) 发布证书**：新增 `PublishWarrant`（urn / version / 已注册摘要 / 发布者 / 签发方 / 签发时刻 / 公钥摘要）与 `request_warrant`；`publish` 默认要求持证（缺证 `WarrantRequired`、摘要不符 `WarrantMismatch`、签发方非本管理方 `WarrantIssuerMismatch`、非在途版本 `VersionMismatch`、已发布再签 `InvalidTransition`），证书签发落一条 `Warrant` 审计；原文允许「提供方自行发布」，故保留 `require_warrant=false` 开关，默认关掉的是「无证发布」；
- **§7 b) 已注册信息完整性**：`publish` 回比 `warrant.registered_digest` 与在途描述摘要（这就是原文要求的「证明已注册信息完整性」）；
- **§7 c) 六类附加信息**：新增 `PublishRequest`（发布国家和地区 / 是否开放测试 / 付费要求 / 权限要求与说明 / 电子版权证书 / 其他），随发布记录存证、可 JSON 往返；
- **§8 a) 变更申请载荷**：`request_change` 增必填 `registered_info`（空白 `RegistrationInfoRequired`）与可选 `publish_request`；
- **§8 d) 变更生效**：`apply_change` 要求 `Modify` 的 live 版本真换掉、`Republish` 的 live 版本仍在线，否则 `ChangeNotEffective` 停在 `Approved`。

**证据**：`registry/publication_test.mbt` **52 例**（0.14.0 的 34 例 + 0.15.0 新增 16 例 + 加固 2 例：证书键碰撞、Int32 越界）+ `capability/canonical_test.mbt` 4 例；变异 **M104–M118 / M124–M125** 全部 KILLED；`registry/publication.mbt` 覆盖 **465/465 = 100.0%**；边界登记 GAP-45（传输 / 时刻调度 / 发布授权 / 摘要算法属于编排，`PublishReceipt` 与 `PublishWarrant` 都不是第三方时间戳）与 GAP-47（表 1 自定义数据类型以字符串承载）。

**发布**：0.15.0（tag `v0.15.0`，mooncakes `@0.15.0`）；native **519/519**、便携目标 **461/461**、变异 **158/158 KILLED**、核心覆盖 **3111/3118 = 99.8%**、文档门禁 DG1–DG35（22 条）全绿。 <!-- metrics:history 0.15.0 -->
### 上一条：2026-12-14 初审驳回（0.8.2 修复 → 0.8.3 同步文档 → 0.9.0 委托链密钥绑定 → 0.9.1 变异扩容 → 0.9.2 时钟缺省守卫 → 0.9.3 CI `+73` 注解修正 → 0.9.4 拒绝臂补测 → 0.9.5–0.10.0 文档门禁扩容（DG10–DG19））

**驳回原文**：「会话授权和委托链会放行超出已授范围的全部权限。registry/scope.mbt 跳过子范围中的 `"*"`，使只有 `cap:read` 的授权也能通过全部权限校验。」

**驳回成立。** 0.8.1 的 `scope_subset` 对子集合元素写成 `if s == "*" { continue }`——把「请求全部能力」当成「无需检查」。该函数是断言校验（`check_assertion`）、会话授权（`authorize_session`）、委托链单调性（`verify_delegation_chain`）三处判定的共同底座，因此越权面覆盖整个授权链路。

**修法（fail-closed）**：通配必须双向显式——`sub` 含 `"*"` 时只有 `sup` 也含 `"*"` 才成立；`sup` 含 `"*"` 仍覆盖任意请求。`["*"] vs ["cap:read"]`、`["cap:read","*"] vs ["cap:read"]` 由 `true` 变为 `false`，`["cap:read"] vs ["*"]` 不变。回归：`registry/scope_test.mbt` 双向成对用例、`registry/scope_algebra_test.mbt` 256 组子集对 + 4096 组三元穷举，变异点 **M68** 专打「把跳过逻辑硬编码回去」。同批消解的另外 8 项缺陷（F-05~F-12）见 `test-audit-20261214.md` §11。

**发布**：代码修复于 0.8.2，文档同步版 0.8.3，委托链绑定版 0.9.0、变异扩容版 0.9.1、时钟缺省守卫版 0.9.2、CI `+73` 注解修正版 0.9.3、拒绝臂补测版 0.9.4、文档门禁扩容版 0.9.5–0.10.0、时间语义与链长上界版 0.11.0、断言哨兵守卫版 0.12.0、SM2 随机源守卫版 0.13.0、SM 边界用例补齐版 0.13.1、工具报文可选字段边界版 0.13.2、安装指令门禁与打包卫生版 0.13.3（tag `v0.13.4`；mooncakes 上架版本 0.15.2、发布字段 `build_status=success`，`latest_version=0.15.2`）；native **538/538**、变异 **174/174 KILLED**、核心覆盖 **3168/3180 = 99.6%**、CI 10 项门禁全绿；0.13.6 为 `ff5bdc0` → #141 success，代码提交 `6b0c826` → #129 success，[run 清单](https://github.com/walkzzz/gbz185.mbt/actions/workflows/ci.yml?query=branch%3Amain)）。

### 上一轮：2026-12-11 初审驳回（0.8.1 已关闭）

**驳回原文**：「MVP 的过程凭证验证仍是直接放行的占位实现。演示链中的校验器无条件返回 true，X.509 示例也没有把传入的过程凭证接入断言签发，未完成申报的『凭证验证 → 断言 → 会话授权』核心任务。」

**驳回成立，第 1 句逐字成立。** 0.7.1 引入了 `verify_chain`（mooncred 验签名 / 有效期 / 锚归属）与 `trusted_issuers` 锚判定，但 `CAIVerifier` 的实现一直没换：`impl CAIVerifier for XaAccept with fn verify(_self, _cai) { true }`，`DemoCredential` 同样是 `fn verify(_self, _cai) { true }`。链验结论只参与「锚集合里有没有它」的判断，从未成为凭证验证的返回值——**凭证验证这一环在演示链里是空的**。旧签名是：

```text
CAIVerifier::verify(cai_ref: String) -> Bool
```

**只把 `true` 改成「验链通过就 Some」也不够。** 旧签名收不到主体，布尔也带不回主体，于是 `issue_assertion(urn, cai_ref)` 的 `urn` 只能由调用方声明——任何一份可信证书都能签出任意身份的断言。X.509 示例当时是就地用常量 CN `urn:agent:root:ca` 生成自签证书、`issuer` 直接取这个常量，外部凭证没有入口。驳回第 2 句同样成立。

**0.8.0 的改法：让验证返回身份结论，而不是放行**

| 环节 | 契约 | 规则 |
| --- | --- | --- |
| 凭证验证 | `CAIVerifier::verify(cai_ref, subject_urn) -> CredentialVerdict?` | 材料可信**且**主体恰为 `subject_urn` 才返回 `Some`；结论带 subject / issuer / SM3 指纹 |
| 断言签发 | `issue_assertion(urn, ...)` | 先按本条目 URN 验证，再校验 `verdict.subject_urn() == urn`（双保险：注入宽松实现也无法为他人签发） |
| 断言内容 | 规范串 `gbz185.3/assertion@4` | `cred=` 行携带 SM3 指纹，与 iss / aud / scope / chal 一并进 SM2 签名 |
| 会话授权 | `authorize_session(... credential~ ...)` | 出示凭证指纹须与断言一致，否则 `CredentialMismatch`（fail-closed） |

**演示链现在的样子**（`examples/x509_anchor`，`moon run` 可复跑）：PEM 可解析 → mooncred 验链（签名 / 有效期 / 锚归属）→ 取叶证书 CN 并要求逐字等于被鉴权 URN → 返回结论 → 断言 `claims_version()==4` 且含 `cred=` → 拿另一份凭证的指纹去授权必须得到 `Err(CredentialMismatch)`。`examples/echo_demo` 实测输出：

```text
Assertion binding: v4 iss=… aud=…
Assertion credential: SM3(cai_ref)=a893f6b1…
Authorized session: true / Replay rejected: true / Tampered claims rejected: true
```

**负例（全部要求失败，失败即通过）**：同一凭证换主体 → 验不出结论、签发被拒（`CredentialDenied`）；非 PEM / 空材料 → 拒绝；过期凭证（`now` 越界）→ 拒绝；锚集合里没有该签发者 → `UntrustedIssuer`；换一份凭证用旧断言 → `CredentialMismatch`；篡改断言正文（含 `cred=` 行）→ `BadSignature`。

**链的形状**：示例是真正的 CA → 叶两段链（`examples/x509_anchor/chain.mbt`）——CA 根带 `cA=TRUE`，叶证书 TBS 由 `mooncrypt/asn1` 原语手组后交 CA 私钥签名，`subject` = 被鉴权主体；锚集合只放 CA 根，凭证必须自己走通链验。负例覆盖签名冒用、非 CA 中间层、过期三种拒绝来源。`mooncred@0.9.0` 没有「CA 签叶」便捷 API，属构造方式而非能力缺口（GAP-28 关闭）。

**复验**：`moon test --target native` **377/377**；变异 **85/85**（新增 M66 关主体绑定、M67 关断言指纹校验，均被杀死）；`node scripts/check_docs.mjs` 全绿。证据包见 [mvp-credential-chain.md](mvp-credential-chain.md)，逐条自查见 [review-checklist-202612.md](review-checklist-202612.md)。 <!-- metrics:history 0.8.2 -->



> 一页式逐条答复（≤150 行，可直接转发给组委会）：[docs/response-to-committee-202612.md](response-to-committee-202612.md)。

**定稿口径（0.8.1，2026-12-11 实测）**

- **关切 1–4（许可与分发）**：`LICENSES/Apache-2.0.txt` 正文 + `NOTICE`（含 IDEA 归属）+ 站点同级 `docs/licenses/` + JS 产物许可头四件套齐备，`node scripts/check_licensing.mjs` **27/27 PASS**（LIC2 仅提示工具链 NOTICE 版本差异）。
- **关切 5 前半（断言被列为范围外）**：185.3 §9 已进交付范围并在库内实现——`registry/assertion.mbt` 三段式（凭证验证 → 鉴别断言 → 会话授权）、`@3` 规范串、SM2 真签名、scope / 挑战绑定 / 信任锚 / 委托链 / SM3 审计哈希链，`registry/challenge.mbt` 补齐签发侧，`examples/x509_anchor` 真证书链驱动锚判定。
- **关切 5 后半（衔接缺失）**：`aip/auth.mbt` 的 `AuthorizedSessions` + `AipSession::recv_authorized` 让会话收包前强制问授权（未授权抛 `AIP-6007`，不推进水位、不计数）；`transport_async` 已有真实 TCP/TLS 收发与**失败路径**用例，衔接点不再只停在类型层。
- **数字口径（0.8.2，2026-12-14）**：native **377/377**、便携 **332×3**、覆盖率核心包 **2359/2450 = 96.3%**（`registry/assertion.mbt` **121/131（92.4% 口径见 metrics）**；逐包报告求和，整仓 `-f summary` 仍受 GAP-19 残留阻塞）、变异 **85/85 KILLED**、页面门禁 **163 项**、CI **11/11**；逐条证据见 [review-checklist-202612.md](review-checklist-202612.md) 的 1.1–1.7 / 2.1–2.6，数字唯一来源 [metrics.json](metrics.json)。 <!-- metrics:history 0.8.2 -->


**汇总**


| # | 组委会关切                                                                                            | 处置状态              | 落点                                                        | 复验                                 |
| - | ------------------------------------------------------------------------------------------------ | ----------------- | --------------------------------------------------------- | ---------------------------------- |
| 1 | `docs/playground.js` 分发 core 编译代码，未携带 Apache-2.0 正文与适用的 IDEA NOTICE 归属（根 MIT + 依赖名表 ≠ §4 (a)(d)） | 已闭环               | `LICENSES/Apache-2.0.txt`、`NOTICE`、`docs/licenses/`、产物许可头 | `node scripts/check_licensing.mjs` |
| 2 | 上游 MIT 版权文字已从根 LICENSE 移除，仅存于 `proposal.md` / `CHANGELOG.md`（本轮未据此判定遗漏，属提示）                      | 已闭环               | `THIRD_PARTY_NOTICES.md` §3                               | LIC9                               |
| 3 | `CODE_OF_CONDUCT.md` 改编来源已标明，但未明示适用 CC BY 4.0                                                    | 已闭环               | 该文件「归属」节                                                  | LIC6                               |
| 4 | 未找到覆盖上述缺项的另行授权                                                                                   | 已闭环（不依赖授权，补齐缺项本身） | §2.1–§2.3 全部落点                                            | LIC1–LIC9                          |
| 5 | **初审驳回：把必要的身份鉴别断言流程列为交付范围外；注册鉴权接口没有过程凭证验证、鉴别断言与会话授权的衔接，最终目标也未承诺补齐** | 已闭环（0.8.0 凭证结论绑定主体、指纹进 `@4`；0.6.1 三段式 → 0.7.3 失败路径全覆盖；13 个整改点逐条有命令与证据） | `registry/assertion.mbt`（§9 三段式，`@4` 规范串）、`registry/challenge.mbt`、`registry/audit.mbt`、`aip/auth.mbt`（会话门禁）、`transport_async/mtls.mbt`、`examples/tls_loopback`、`examples/x509_anchor` | `moon test --target native` **377/377**；便携 **332×3**；变异 **85/85**；自查表 1.1–1.7 / 2.1–2.6 | <!-- metrics:history 0.8.0 -->

### 2.5 身份鉴别断言（185.3 §9）：从「范围外」改为「已实现」

> 状态（0.7.3）：本条关切已关闭。下文按批次记录 0.6.1 三段式、0.6.2 真签名、0.6.3 会话门禁、0.6.4 `iss`/`aud` 绑定、0.7.0 五项「原明示不做」、0.7.1 签发侧与 X.509、0.7.2 异步传输、0.7.3 TLS 失败路径；每段都给可复跑命令。

**接受驳回理由**：上一版申报书 §8「未做」明确写着「185.3 §9 鉴别断言（GAP-14）」，注册鉴权接口只到 `authenticate(urn, cai_ref) -> Bool` ——**凭证验证与会话之间没有断言载体**，「验过凭证」这件事无法传递到「允许这条会话」的判定上。驳回成立。

**0.6.1 实现（`registry/assertion.mbt`，三段式）**：

1. **过程凭证验证**：`issue_assertion` 先查主体 Active、凭证未过期（`now > expires_at` 即 `CredentialExpired`）、`CAIVerifier.verify(cai_ref, urn)` 返回与本条目一致的 `CredentialVerdict`（否则 `CredentialDenied`），失败一律记 `AuthenticationDenied` 审计事件；凭证指纹写入 `@4` 规范串并签名，会话授权须出示同指纹。
2. **鉴别断言签发**：`AuthAssertion` 携带主体 URN、AIC、会话 ID、nonce、`iat`/`exp`、`auth_epoch` 与 MAC；签名对象是固定字段顺序的规范串 `gbz185.3/assertion@1\nsubject=…\naic=…\nsession=…\nnonce=…\niat=…\nexp=…\nepoch=…`。断言有效期必须有界：`ttl <= 0` 直接拒绝。
   **0.6.2 起库内自带真实实现**：`signer/Sm2AssertionSigner`（native-only）把 `AssertionSigner` 接到 `sm` 包的 SM2——`mac = hex(SM2(sk, claims, ID))`（64 字节 `r‖s` → 128 字符 hex），`verify` 解 hex、校验长度后用导出公钥验签，异常退化为 `""`/`false`；私钥与随机数 `k` 仍按 sans-I/O 注入。签约方不再是「只有接口没有实现」：`examples/echo_demo` 与 `examples/sm2_assertion` 都跑这条真签名路径。
3. **会话授权衔接**：`authorize_session(assertion, signer, session_id, now)` 依次校验签名 → 有效期（边界时刻有效，与凭证同口径）→ 主体仍在册且 Active → 世代一致 → 会话绑定 → nonce 未消耗，全通过才消耗 nonce（单次使用，重放记为 `Replayed`）。生命周期变更（`lock`/`unlock`/`update`/`revoke`/`renew`）推进 `auth_epoch`，**已签发的旧断言立即失效**，无需等过期。

**要素对照**：§9 的每一项要素（主体 / 身份码 / 会话 / 一次性标识 / 签发与失效时刻 / 授权世代 / 主体活性 / 完整性）到规范串字段、实现函数、拒绝原因与测试的映射见 [`docs/assertion-spec-map.md`](assertion-spec-map.md)；表内不臆造 §9 以下条款编号，只对齐要素与先后关系。

**可复现证据**：`moon run examples/echo_demo --target native` 输出 `Assertion: subject=… session=demo-session exp=1300` / `Assertion MAC: SM2 id=16B len=128` / `Authorized session: true` / `Replay rejected: true` / `Tampered claims rejected: true`；`registry/assertion_test.mbt` 10 条覆盖正例、凭证拒绝、有效期边界、会话绑定、重放、篡改签名、锁定/注销后失效、未注册/未激活、非正 ttl、凭证过期；`signer/sm2_signer_test.mbt` 3 条覆盖 SM2 签名往返、篡改与错配密钥、非法 hex/长度；`examples/sm2_assertion` 3 条覆盖端到端授权+重放拒绝+错配密钥判 `BadSignature`。

   **0.7.0：按标准正文补「受众绑定」与「断言自洽」**——对照 GB/Z 185.3 §9.2 b)3)「宜验证凭证接收方与当前依赖方匹配」与 §9.2 c)2)「断言内容应包含明确的鉴别结果」，断言规范串升到 `gbz185.3/assertion@2`：`iss`（签发方）与 `aud`（受众）进签名范围，`authorize_session`/`check_assertion`/`diagnose_assertion` 增加同名参数，断言自带绑定字段时必须由调用方显式声明且逐字相等（**未声明即拒**，fail-closed，不做"没声明就跳过"），拒绝原因由 7 种增至 9 种（`IssuerMismatch`/`AudienceMismatch`）；`@2` 末尾追加 `result=success` 承载显式鉴别结果。同时补上 §9.2 c)1) 的自洽性：`check_assertion` 现在用断言字段**重算**规范串并与签名覆盖串逐字比对，改字段不重签一律 `BadSignature`（此前只验签不比对，未签名字段理论上可被篡改）。未声明 `iss`/`aud` 的老调用方仍走 `@1`，字节与 0.6.2 完全一致。`examples/echo_demo` 实测输出 `Assertion binding: v2 iss=urn:agent:walkzzz:demo aud=urn:agent:peer`。

   **0.6.3：把结论接到 185.6 会话门禁**——驳回意见里「衔接」二字最容易追问的一点：断言校验通过之后，aip 会话到底会不会因此放行？答案是显式的：`aip.AuthorizedSessions` 承载 §9 的授权结论（可带到期时刻，`0` 表示不自动过期），`AipSession::recv_authorized` 在收包前强制问授权，未授权直接抛 `AipError::Authorization`（`AIP-6007`，错误域归 `gbz185.3`）**且不推进水位、不计数**；`revoke` 之后同一会话立刻拒收。`examples/echo_demo` 新增一行实测输出：`Guarded chain: authorized=true recv=true revoked_rejects=true`。

   同一版补了三条时效/重放加固：① `authorize_session` / `check_assertion` / `diagnose_assertion` 增加 `skew` 参数（只放宽过期判定：`now - skew > exp` 才判过期，容忍有上界）；② nonce 表由「永久记录」改为「按断言到期清理」（`purge_nonces`，授权时自动触发），表大小上界=未过期断言数，且清理不会放宽重放判定（过期断言本身仍被 `Expired` 拒）；③ `auth_epoch` 达 `Int32` 上限后饱和、不再回绕，并以 `epoch_exhausted` + `StaleEpoch` fail-closed —— 断言拒绝「静默失效」，不拒绝「明确失效」。
**0.7.0：原「明示不做」的四项改为已做**——`scope` 授权范围（`@3` 规范串 + `scope_covers` 判定，越界 `ScopeDenied`）、委托链（`issue_delegation` / `verify_delegation_chain`：根匹配、链路连续、逐跳验签、时效、范围只能收窄）、挑战值绑定（`chal` 进签名，`ChallengeMismatch` fail-closed）、审计日志防篡改（`registry/audit.mbt` SM3 哈希链，`first_tampered` 定位篡改、`head()` 可外锚）；另加 `trusted_issuers~` 信任锚，把「追溯到可信签发方」（§9.2 b)1)）落到库内判定。

**0.7.1：把「生成侧」和「X.509 实机」补上**——① `registry/challenge.mbt`：`ChallengeSource` 注入随机材料，
`ChallengeBook::issue` 产出 `chal:<hex>-<seq>`，`consume` 一次性 + TTL + 会话绑定三重校验，`purge` 回收，
`ChallengeRejection` 三值（Unknown / Expired / SessionMismatch），把 §9.2 a)2) 从「只校验」补成「两侧都在库里」；
② `examples/x509_anchor`：用 `moonbitstack/mooncred@0.9.0` 真生成 P-256 自签根证书（`moonseed::Replay` 确定性种子，
可复现）→ `x509::verify` 验链得 path=2 → 证书 CN `urn:agent:root:ca` 作为 `iss` 注入 `trusted_issuers~` 得 `Ok`，
换 `urn:agent:root:other` 得 `UntrustedIssuer`，把 §9.2 b)1) 从「锚集合」补成「真证书链驱动锚判定」；
③ `examples/echo_demo` 拆成 `echo_demo_lib`（库）+ 薄 `main` 壳，消除可执行主包在插桩构建下的重复 file id，
覆盖率汇总恢复可复跑（GAP-19）。
**仍不做的部分（明示边界，不藏）**：① X.509 的**解析与链验算法**不在库内——由生态库 `moonbitstack/mooncred@0.9.0`（Apache-2.0，附 `moonseed`/`mooncrypt`）承担，本仓只在 native-only 示例 `examples/x509_anchor` 引入并实机跑通，核心库（`aip`/`registry`/`discovery`/`signer`/`sm`）不依赖它，库内保留的是「信任锚判定 + 断言 `iss` 绑定」这一政策层；② **非确定性随机源与挑战值下发通道**不在库内——`ChallengeBook` 只吃注入的随机材料（sans-I/O），CSPRNG/HSM 与传输归接入方（与 GAP-2 mTLS 同一口径）；③ 审计链 `head()` 的定期外锚（时间戳/另一系统）属部署动作。

**0.7.2：把「异步传输路径没有测试」这条补上**——① 覆盖率报告里 `transport_async/mtls.mbt` 曾 0/29、`transport.mbt` 13/53，原因是这些行全在 `async fn` 内、旧测试块不能 await；新工具链支持 `async test`，于是补 TCP 回环（`transport_e2e_test.mbt`，3 条）与 **TLS 真握手回环**（`examples/tls_loopback`，3 条：握手 + NDJSON 往返 + 对端证书 SHA-256 指纹）。

② 顺带修了一个真缺陷：`TlsTcpChannel::close` 是硬关闭，最后一帧还在 TLS 写缓冲里就会被丢掉、对端永久阻塞——回环测试把它复现出来，新增 `TlsTcpChannel::shutdown` 先发 close_notify 再释放。③ 结果：`mtls.mbt` 23/33、`transport.mbt` 28/53，全仓 **2428/2891 = 84.0%**（排除 `playground` 后 92.1%，旧口径还要排除 `transport_async`，现在不需要了）。Windows 因 schannel 只收 PKCS#12，握手用例用 `#cfg` 限定在非 Windows（CI 的 ubuntu/macos 覆盖）。<!-- metrics:history 0.7.2 -->
**0.7.3：把 TLS 的失败路径也压进测试**——0.7.2 只证明「能连上」，对端不守约时靠推理；本版补 3 条错误注入用例：

① 对端不是 TLS（纯 TCP 回 `HTTP/1.1 400` 后关）→ 客户端握手失败收敛为 `ConnectionClosed`（全平台，Windows 也跑）；
② 对端握手后不发 `close_notify` 直接关 → `recv_env` 收敛为 `None` 或 `ConnectionClosed`，之后 `send_env` 必须报错、`shutdown`/`close` 不得把错误抛给调用方；
③ 对端收帧却不读就硬关 → 客户端先写成功，再收敛为「对端已断」，不挂住、不读伪帧。

结果：`mtls.mbt` **23/33 → 30/33**；Linux native **356/356**、便携 **311×3**、变异 **67/67**、CI **11/11**；<!-- metrics:history 0.7.2 -->覆盖率核心包 **2305/2400 = 96.0%**（0.7.3 整仓口径 84.2% 因 GAP-19 不再可单命令复跑，仅作历史）。
期间还修掉一个测试夹具竞态：并行用例共用同一对 PEM 文件会让对端握手失败而客户端无超时等待（CI 上表现为 job 挂住），改为按用例 tag 生成独立文件 + 客户端握手 8s 硬超时（GAP-27 已关闭）。逐条自查见 [review-checklist-202612.md](review-checklist-202612.md)。
**承诺**：185.3 §9 已进入交付范围（不再是「范围外」）。challenge-response 的**结构**（发行 / 一次性消耗 / 限时 / 会话绑定）与 **X.509 锚判定接线**均已在 0.7.1 落地并有测试；仍不承诺在库内实现密码学随机源与证书解析。

### 2.1 分发合规：Apache-2.0 §4 (a) 正文与 §4 (d) NOTICE


* **事实确认（接受关切）**：`docs/playground.js`（427 KB）由 `moon build --target js --release playground` 生成，正文含 `_M0TPC28internal7strconv9FloatInfo` 等 core 符号，原文件无任何许可声明；`THIRD_PARTY_NOTICES.md` 当时只有一张依赖名表，确实不构成 §4 (a)/(d) 的履行。

* **整改（四件套 + 一条链）**：

1. `LICENSES/Apache-2.0.txt`：11,367 B，取自工具链 `~/.moon/lib/core/LICENSE` 的逐字原文，未改写。

2. 根 `NOTICE`：12,710 B = 适用范围声明 + `moonbitlang/core` NOTICE 正文 11,834 B（含 `This product includes software developed at International Digital Economy Academy (https://www.idea.edu.cn/).` 及 fdlibm/v8/Go/musl/Arm/FreeBSD 改编声明与各自许可证全文），逐字保留。

3. `docs/licenses/`：站点即产物分发目录，放同一组文件（Apache 正文 / NOTICE / 本项目 MIT / 第三方声明 / `notice-source.json`），使接收者拿到 JS 的同级即可拿到正文与归属；`playground.wasm` 无法内嵌注释，以此方式满足 §4 (a)/(d)。

4. 产物许可头：`docs/playground.js` 首部注入 `/*! @license gbz185.mbt */`（声明含 core 编译输出、Apache-2.0、正文与 NOTICE 路径），由 `scripts/license_banner.mjs` 幂等注入 ——`check_pages.mjs` 在每次 `copyFileSync` 后调用，`pages.yml` 在复制到 `_site/` 后再调用一次，重建不丢头。

* **§4 (b) 不适用声明**：未修改 `moonbitlang/core` 任何文件，仅调用其公开 API 并由官方工具链编译，故无「修改文件声明」义务。

* **复验**：`node scripts/check_licensing.mjs`（LIC1/LIC2/LIC4/LIC5）＋线上核实：`https://walkzzz.github.io/gbz185.mbt/licenses/Apache-2.0.txt` 200 / 11,367 B / 含 END OF TERMS；`.../licenses/NOTICE` 200 / 12,710 B / 含 IDEA 行；`.../playground.js` 200 且首行为许可头。

### 2.2 上游 MIT 署名与许可全文


* **事实确认**：提交 `f564db7` 为让 GitHub 识别标准 MIT，把上游版权行移出根 `LICENSE`，此后上游 MIT 仅以一句话形式散落在 `docs/proposal.md` 第 52 行，缺少许可全文 —— 不满足 MIT「在所有副本或实质性部分中保留版权声明与许可声明」。

* **整改**：`THIRD_PARTY_NOTICES.md` §3 新增专节，含上游项目名与链接、`Copyright (c) Huawei, Inc. and its affiliates.`、MIT 许可全文（代码块逐字）、以及自有部分（`Copyright (c) 2026 蒋本雄 (walkzzz)`）与上游部分的许可关系。根 `LICENSE` 保持标准 MIT 文本不动（避免破坏 GitHub 许可识别）。

* **复验**：LIC9 断言该版权行在 `THIRD_PARTY_NOTICES.md` 中有权威落点；LIC3 断言 MIT 全文（`Permission is hereby granted, free of charge`）在位。

### 2.3 行为准则的 CC BY 4.0 明示


* **整改**：`CODE_OF_CONDUCT.md` 归属节补充 ——Contributor Covenant 2.1 原文以 CC BY 4.0 发布，**本改编文本同样以 CC BY 4.0 授权**（附许可链接），未附加非商业 / `NoDerivatives` / `ShareAlike` 限制；并声明该许可仅覆盖本文件，不改变代码与文档的 MIT。

* **复验**：LIC6 断言 `CC BY 4.0` 字样存在。

### 2.4 关于「另行授权」

不主张任何另行授权。四条关切的处置方式是**把缺项本身补齐**（正文、NOTICE、产物许可头、上游 MIT 全文、CoC 许可声明），并把「补齐」变成每次 CI 复验的断言，而非一次性声明。

## 3. 合规保障机制（防止回退）

`scripts/check_licensing.mjs`，**LIC1–LIC9 / 27 条判据**，已接入 CI `check` job 与 Pages 部署前校验：


| 判据        | 内容                                                                                                                                       |
| --------- | ---------------------------------------------------------------------------------------------------------------------------------------- |
| LIC1      | Apache-2.0 正文存在且完整（含 `END OF TERMS AND CONDITIONS`，>10 KB）                                                                               |
| LIC2      | NOTICE 与 `docs/licenses/notice-source.json` 记录的 sha256 一致（正文 + 全文双校验，防静默改动）；且当前工具链 `~/.moon/lib/core/NOTICE` 提到的**每个改编文件路径**都已收入本 NOTICE |
| LIC3      | `THIRD_PARTY_NOTICES.md` 含 §4 (a)/§4 (d) 落点映射、组件表、上游 MIT 全文                                                                              |
| LIC4      | `docs/licenses/` 四件套与根文件**字节一致**（防止只改一处的半更新）                                                                                             |
| LIC5      | 产物首部许可头在位，且指向 `./licenses/Apache-2.0.txt` 与 `./licenses/NOTICE`                                                                          |
| LIC6–LIC9 | CoC 明示 CC BY 4.0；首页可见归属；`moon.mod` 与 `LICENSE` 自洽；上游版权行有权威落点                                                                             |

> 边界：LIC2 
>
> **不承诺**
>
> 「与工具链副本逐字相同」—— 工具链升级会让逐字比对必然变红；它承诺的是「不漏任何改编文件路径」。该判据已用临时 
>
> `HOME`
>
>  注入 
>
> `newpkg/newfile.mbt`
>
>  反证：缺则 26/27 FAIL。首次 CI 运行正是因逐字比对在 runner 的新工具链上变红，遂改为路径覆盖判定（
>
> `d3a3e07`
>
> ）。

## 4. 工程证据（可复跑）


| 门禁     | 结果                                                                                     | 命令                                    |
| ------ | -------------------------------------------------------------------------------------- | ------------------------------------- |
| 四目标零警告 | 通过                                                                                     | `moon check --target all --warn-list +73 --deny-warn` |
| 测试     | native **538/538**；js/wasm/wasm-gc 各 **480/480**（差 58，全部来自 native-only 包：`transport_async`、`sm`、`signer` 与 `examples/*`） | `moon test --target <t>`              |
| 覆盖率    | 核心包 **3168/3180 = 99.6%**（逐包报告求和，2026-12-24，538 例插桩；新增 `registry/publication.mbt` 未覆盖行 0）；`registry/assertion.mbt` **147/147（100.0%）**。整仓 `-f summary` 仍被 GAP-19 的 `conflicting trace metadata` 阻塞，故不报整仓数 | `moon coverage report -f full_summary <trace 列表>` |
| 变异矩阵   | **174/174 KILLED**（174 个变异点覆盖 wire/identity/aip/registry/capability/discovery/tooling/control/sm 九类判定；0.15.2 第六轮加固含失败注册回滚序号与区间耗尽预检、AIC 冲突回滚、断言序列饱和、凭证缺时钟过期、控制卡/工具空白判据、空会话负到期、裸群组前缀派发 M163–M170；0.15.0 第五轮加固含挑战非正 TTL、空会话授权、审计链快照、路由/委托空标识 M151–M158；0.15.0 第四轮测试系统加固含快照隔离、会话空标识、MCP 空 server、证据包空值/重复项、预算数值饱和与变异器源文件守卫 M136–M150；0.15.0 第三轮加固含注册响应 AIC 校验、接收空发送者 URN、MQ 队列表容量与扇出原子预检 M132–M135；0.8.2 起含通配越权 M68、剥证续期 M69、自封根 M70；0.9.0 含缺钥降级 M71、每跳绑定塌缩 M72；0.9.1 含 wire 严格性、会话授权门禁与工具表约束 M73–M82；0.14.0 含描述发布态机与变更流程 M104–M112；0.15.0 含发布证书、已注册摘要、变更载荷与生效判据守卫 M113–M118；加固轮含规范串转义、wire 三分型、Int32 范围、证书键与挑战熵下限 M119–M126） | `moon run scripts/mutation_test.mbtx` |
| 形式化验证  | `verify/` 29 个函数 / 29 条义务，**全部**已机器证明（`29 goals proved` / `1 of 1 packages proved`，run 48768279906） | `moon prove`                          |
| 页面门禁   | **163 项 PASS**（结构 / 窄屏 / 钩子 / 12 导出 / AIP・URN・MCP 语义 / 产物许可头）                          | `node scripts/check_pages.mjs`        |
| 许可与分发  | **27 条判据 PASS**                                                                        | `node scripts/check_licensing.mjs`    |

CI `ci.yml` **10 项常规门禁全绿 + macOS 按需抽查**（当时最新 run [49755328367](https://github.com/walkzzz/gbz185.mbt/actions/runs/49755328367)，提交 `b11ab56`：10 success + `macos-14` skipped；Pages 部署 run [49755325269](https://github.com/walkzzz/gbz185.mbt/actions/runs/49755325269) 3/3。0.8.1 发布提交 `2d92196` 对应 run [48782562414](https://github.com/walkzzz/gbz185.mbt/actions/runs/48782562414) 同为 10 success + 1 skipped——旧文写「11/11」是把按需 job 计入了阻断矩阵；Pages 部署 run [48782560892](https://github.com/walkzzz/gbz185.mbt/actions/runs/48782560892) 3/3。0.8.0 后 `f950a48` 对应 run [48768279906](https://github.com/walkzzz/gbz185.mbt/actions/runs/48768279906)（同为 10 success + 1 skipped）；此前两次 push 因工作流 YAML 裸冒号与 LIC4 镜像被文档抬头破坏而失败，已在 `dc53cd1` / `675c6e3` 修复）：0.7.3 提交 [`f25e581`](https://github.com/walkzzz/gbz185.mbt/commit/f25e581) 对应 run [48507707205](https://github.com/walkzzz/gbz185.mbt/actions/runs/48507707205)、文档收尾 `f81d440` 对应 run [48508914427](https://github.com/walkzzz/gbz185.mbt/actions/runs/48508914427)（均 11/11 success，含挂起修复后 11 个 job 全部 ≤0.9 min 完成）；0.7.2 为 [10195f7](https://github.com/walkzzz/gbz185.mbt/commit/10195f7) / run [48495066124](https://github.com/walkzzz/gbz185.mbt/actions/runs/48495066124)；0.7.0 提交 [43e2095](https://github.com/walkzzz/gbz185.mbt/commit/43e2095) 对应 run [48465039586](https://github.com/walkzzz/gbz185.mbt/actions/runs/48465039586)（11/11 success，含 ubuntu/windows/**macos** 三平台 native、js/wasm/wasm-gc、`mutation` 硬门禁 55/55、`.mbti` 漂移检查、`moon prove`；0.6.3 为 [c3314b9](https://github.com/walkzzz/gbz185.mbt/commit/c3314b9) / run [48455109145](https://github.com/walkzzz/gbz185.mbt/actions/runs/48455109145)，0.6.2 为 run [48449433988](https://github.com/walkzzz/gbz185.mbt/actions/runs/48449433988)，0.6.1 为 run [48325834850](https://github.com/walkzzz/gbz185.mbt/actions/runs/48325834850)，0.6.0 为 run [48273475203](https://github.com/walkzzz/gbz185.mbt/actions/runs/48273475203)）。 <!-- metrics:history 0.8.1 -->性能（native release）：`dispatch_pipeline` 113.76 ns、`registry_lookup` 70.75 ns、信封往返 1.96 µs、能力检索（1000×8）103.63 µs。

## 5. 国标七部分 → 代码映射

逐条（含 应 / 宜 分级与差距）对照见 [docs/standard-conformance.md](standard-conformance.md)：185.1 FRAI-01~10、185.2 §5–§6、185.3 §6–§9.2、185.4 表 1–2、185.5 §6、185.6 §7–§8、185.7 表 1–6。


| 分册         | 包                                                | 关键 API / 机制                                               |
| ---------- | ------------------------------------------------ | --------------------------------------------------------- |
| 185.1 总体   | `arch`                                           | 分层单向依赖、`ProtocolError(part/code/message)` 统一契约            |
| 185.2 身份码  | `identity`                                       | `aic_parse`（标准形态：前缀 + 版本 + 服务方 + 请求方 + 本体/实例序列）/ `aic_validate`（宽松点分）；`registry.aic_serial_arc` 把序号写成 1~Z 35 进制段 |
| 185.3 注册鉴权 | `registry`                                       | 标准形态 AIC 分配（`register`）**或外部正式码原样接入（`register_with_aic`）**，同一 `admit` 收口（URN/AIC 唯一 + 凭证主体）、有效期与续期、容量防护、审计事件、长度剪枝检索、**§9 鉴别断言**（`issue_assertion` → `authorize_session`，epoch/nonce/签名） |
| 185.4 能力描述 | `capability`                                     | `covers` / `covers_any` / `missing` / `count`，剪枝与覆盖判定等价   |
| 185.5 发现   | `discovery`                                      | 可见性 + 能力双过滤，单节点原子判定与批量检索同源                                |
| 185.6 信封分发 | `aip`                                            | 信封编解码、单调序号防重放、独立序号空间会话、`MqBroker` FIFO + 背压不静默丢消息         |
| 185.7 工具调用 | `tooling`                                        | `ToolDescriptor` 单源模型、`ToolRegistry` 调用日志、MCP 视图、表 1–6 格式 |
| 公共层        | `wire` `verify` `sm` `transport_async` `signer` `control` | 严格 JSON 三分型、29 条证明义务、国密 KAT、SM2 断言签名（`signer/Sm2AssertionSigner`）、TLS 指纹钉扎、控制卡四档审计              |

## 6. 移植与本次变更


* **上游**：`agentskills-runtime`（仓颉），[https://gitcode.com/UCToo/agentskills-runtime](https://gitcode.com/UCToo/agentskills-runtime)，MIT，`Copyright (c) Huawei, Inc. and its affiliates.`；仅取协议要素，**不移植**调度 /skills 体系 / 端点服务。

* **修改**：MoonBit 原生包结构；改 sans-I/O（时间戳 / 传输 /`CAIVerifier` 注入）；错误改为 `ProtocolError` 类型化契约（错误码稳定，含 `CTL-1001`\~`CTL-1005`）；Int64 字段显式 `Json::number`；新增上游没有的形式化验证、变异矩阵、覆盖率管线、页面门禁、`.mbti` 漂移检查、控制回路四档判据。

* **0.8.0 提交**：`4791a8b`（凭证结论绑定主体：`CAIVerifier` 改返回 `CredentialVerdict?`、registry 五处按本条目 URN 校验、断言升 `@4` 并带 `cred=` 指纹、`credential~` fail-closed、三个示例改为闭环、变异补 M66/M67）、`848735e`（文档治理：`metrics.json` 单一事实源、`docs/doc-governance.md`、`docs/README.md` 索引、`check_docs.mjs` 8 条文档门禁入 CI）。
* **许可整改提交**：`bc6b8d7`（许可整改主体，`check_pages` 161→162）、`d3a3e07`（NOTICE 改用上游 core main 190 行 + `notice-source.json`，LIC2 改判定）、`c40500c`（申报书 + README 索引）。**未改动**任何 `*.mbt`、版本号与已发布产物行为。

## 7. 复现


```
git clone https://github.com/walkzzz/gbz185.mbt.git && cd gbz185.mbt

moon run examples/echo\_demo --target native   # 30 秒：identity → capability → aip → 扇出 → §9 SM2 真签名断言 → 会话授权

moon test -p walkzzz/gbz185.mbt/signer --target native            # SM2 签名器 3 条（往返 / 篡改 / 错配密钥 / 非法 hex）
moon test -p walkzzz/gbz185.mbt/examples/sm2_assertion --target native  # §9 端到端 3 条

node scripts/check\_licensing.mjs            # 27 条许可判据（本次整改）

node scripts/license\_banner.mjs --check docs/playground.js

node scripts/check\_pages.mjs                # 163 项（会重建 docs/playground.js）

moon check --target all --warn-list +73 --deny-warn && moon test --target native

bash scripts/local\_ci.sh                    # 全套（含变异矩阵，慢）
```

## 8. 计划与边界


* **计划**（0.15.2 已发布，以下是剩余项）：`transport_async` `.mbti` 缺口跟踪（GAP-7；0.8.0 证明义务 29 条已全部机器证明）；1.0 前完成跨版本升级 / 回滚实证与一轮外部互操作一致性测试（当前全部为自测口径）。 这两项与 `transport_async` 的 `.mbti` 缺口（GAP-7）已写成带时间盒与验收判据的三条里程碑（T0 = 立项通过日），见 `docs/roadmap.md`「立项后三个月里程碑」。

* **未做**：SM2/SM3 的常量时间实现与侧信道防护、国密认证（GAP-20，纯算法正确性以 GB/T 32918 向量对齐，生产需 KMS/HSM + CSPRNG）；mTLS 双向证书（以证书 SHA-256 指纹钉扎等效，GAP-2）；185.1 描述管理侧的组织内流程（GAP-17 同域；185.4 §6–§8 的注册/发布/变更已入库，见 §2 最新一条）；X.509 证书链解析算法（0.7.1 已补 `registry/challenge.mbt` 挑战签发侧；0.8.1 起 `examples/x509_anchor` 生成并验证 CA → 叶两段链；仍不做的是通用解析库与随机源，见 §2.5）；控制层组织侧（GAP-17）。

* **不承诺**：99.6% 覆盖率不是正确性证明；`moon prove` 全部通过只说明已写的 29 条义务成立，不说明协议实现无缺陷。

## 9. AI 使用说明

架构、实现、测试补全与文档撰写使用 AI 辅助（MoonBit 官方助手 + 通用大模型）；标准条文核对（七部分 237 条）、工具链事实确认、门禁与验收结论由人工拍板；验收以实测门禁为准（逐条对照见 `acceptance.md`）。未提交任何未经授权的私有 / 闭源 / 商业代码或来源不明内容。

> 附件：
>
> `README.md`
>
> 、
>
> `architecture.md`
>
> 、
>
> `acceptance.md`
>
> 、
>
> `GATE_REPORT.md`
>
> 、
>
> `TEST_REPORT.md`
>
> 、
>
> `performance.md`
>
> 、
>
> `known-gaps.md`
>
> （GAP-1…27）、
>
> `licensing-review.md`
>
> 、
>
> `../THIRD_PARTY_NOTICES.md`
>
> 。

> 逐条自查（驳回意见 → 整改动作 → 代码位置 → 复现命令 → 证据）见 `review-checklist-202612.md`。
