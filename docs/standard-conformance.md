# GB/Z 185 七分部符合性对照（0.15.0）

> 状态：【现行 · 0.15.1】｜责任：walkzzz｜数字口径：docs/metrics.json（`node scripts/check_docs.mjs` 校验）


对照依据：本地 `standard/aip/` 下的 `GBZ+185.1-2026.md` … `GBZ+185.7-2026.md`（PDF 转换版，条款号与正文顺序一致；标准文本不随仓库分发，评审可对照公开版原文）。

状态口径：

- **符合**：代码有实现，且有测试/变异点覆盖，可直接引用为证据；
- **部分**：有实现但存在明示限制（多在 `docs/known-gaps.md`）；
- **不做**：明确列为交付边界（sans-I/O 或安全工程范畴）。

---

## 1. GB/Z 185.1 总体架构（概念域 / 接口）

| 条款 | 要求 | 实现 | 状态 |
| --- | --- | --- | --- |
| §6.2 智能体身份维护 | 维护身份码（185.2）与凭证（185.3） | `identity`（AIC 解析/校验）+ `registry`（账户状态机） | 符合 |
| §6.2 智能体描述维护 | 描述信息按 185.4 | `capability`（`AgentDescription`/`AgentSkill`） | 符合 |
| §6.2 智能体互联鉴权 | 按 185.3 鉴权 | `registry/assertion.mbt` + `aip/auth.mbt`（`recv_authorized`） | 符合 |
| §6.2 智能体交互 | 按 185.6 | `aip`（envelope / content / protocol / route / mq） | 符合 |
| §6.2 工具访问 | 按 185.7 | `tooling`（`ToolRegistry`/`ToolInvoke`） | 符合 |
| §6.2 身份管理 / 凭证管理 | 分配·更新·注销；发放·更新·注销 | `TokenRegistry::{register,update,lock,unlock,revoke,renew,unregister}` | 符合（凭证 = `cai_ref` 引用，不签发 X.509） |
| §6.2 智能体发现 | 按 185.5 | `discovery`（`match_nodes`/`DiscoveryFilter`） | 符合 |
| §6.2 消息分发 | 群组模式分发 | `aip/mq.mbt`（FIFO/背压/死信/扇出，扇出排除发送者） | 符合 |
| §6.3 FRAI-01…10 | 10 条参考接口 | 见 `docs/assertion-spec-map.md` §3 与本表；FRAI-03/05/08/09/10 有端到端示例 | 符合（接口为库级映射，非网络协议） |

---

## 2. GB/Z 185.2 身份码

| 条款 | 要求 | 实现 | 状态 |
| --- | --- | --- | --- |
| §5.1 标识结构 | 五段：OID / 版本 / 注册服务方 / 注册请求方 / 自定义序列号，`.` 分隔，字母不区分大小写 | `identity/aic_parse`（8 弧=本体，9 弧=含实例）；注册入口 `TokenRegistry::register` 生成该形态，`register_with_aic` 受理外部正式码 | 符合 |
| §5.2 OID | 固定前缀 `1.2.156.3088` | 同上前缀常量；附录 C 示例 `1.2.156.3088.1.1.34C2.478BDF.3GF546` 作为测试向量 | 符合 |
| §5.3 版本 | `1~Z`，35 个版本，当前为 1 | 单字符 `[1-9A-Z]` 校验 | 符合 |
| §5.4 / §5.5 | 注册服务方、注册请求方 `1~ZZZZZZ` | 每段 1–6 字符 `[1-9A-Z]` 校验（`0` 不在段字符集内）；段值由接入方按其 ACPs 注册信息给出（`aic_provider~` / `aic_requester~`） | 符合 |
| §5.6 自定义序列号 | `1~ZZZZZZZZZ`；本体序列号 + 实例序列号；本体即实例时以 `0` 标识 | 第 8 弧为本体序列号；第 9 弧为实例序列号，`0` 合法、`00` 拒绝 | 符合 |
| §6 分配与管理 | 废弃编码不重分配；一码一智能体；序列号唯一可追溯 | 一码一智能体由 `admit` 强制（同一 AIC 绑第二个 URN → `InvalidAic`）；本栈分配走单调序号（35 进制段，`aic_serial_max` 上限，耗尽即拒），外部码由 `register_with_aic` 原样接入；「废弃不重分配」属分配方（ACPs）策略，库层不代管 | 符合（分配方策略留白） |

---

## 3. GB/Z 185.3 身份管理（重点：§9 身份鉴别）

### 3.1 §6 / §7 / §8

| 条款 | 要求 | 实现 | 状态 |
| --- | --- | --- | --- |
| §6.1 注册与核验五步 | 发起→风险评估→证据核验→建账发码→激活 | `register` / `register_with_validity`；风险评估与证据组合由调用方注入 | 部分（`CAIVerifier` 注入点承载核验，风险评估不做） |
| §7.1 应支持注册/更新/注销 | 三流程必备 | `register` / `update` / `revoke`（+`unregister`） | 符合 |
| §7.1 宜支持锁定/解锁 | 可选 | `lock` / `unlock` | 符合 |
| §7.2 b) 更新后身份码不变 | 码稳定 | `update` 只改节点描述，URN/AIC 不变 | 符合 |
| §7.2 c) 更新须授权认证 + 日志防篡改 | 应有日志且防篡改 | `RegistryEvent` 审计流 + 0.7.0 `registry/audit.mbt` 哈希链（`mac = H(prev ‖ seq ‖ body)`，`first_tampered` 定位篡改、`head()` 可外锚）；SM3 摘要实现 `signer/Sm3EventDigest` | 符合（链内防篡改；整体重写需部署侧外锚 head，见 §8） |
| §7.3 a) 锁定后拒绝凭证发行/更新，验证视为无效 | 锁定即失效 | `lock` 后 `check_assertion` → `SubjectNotActive`；`issue_assertion` → `NotActive` | 符合 |
| §7.4 b) 注销时同时注销凭证 | 级联 | `revoke` 移除条目 → `UnknownSubject`，旧断言因 epoch/条目消失立即失效 | 符合 |
| §8.2 c) 凭证宜数字签名，算法符合国标 | SM2 等 | `signer/Sm2AssertionSigner`（SM2 签名，`r‖s` 128 hex） | 符合 |
| §8.2 d) 凭证宜有明确有效期，不长于账户 | 有效期约束 | `cai` 有效期 `expires_at` + `ttl`，跨域校验 `now > exp` 即拒 | 部分（"不长于账户"未强制校验） |

### 3.2 §9.1 通用流程（a–e）

| 步骤 | 要求 | 实现 | 状态 |
| --- | --- | --- | --- |
| a) 服务请求触发鉴别 | 依赖方按访问控制策略触发 | `AipSession::recv_authorized(env, &SessionAuthorizer, now)`；未授权抛 `AipError::Authorization`（AIP-6007），不推进水位 | 符合 |
| b) 凭证出示（过程凭证包） | 智能体生成可验证过程凭证包 | `issue_assertion(urn, cai_ref, &CAIVerifier, &AssertionSigner, …)`；过程凭证包本体由调用方（智能体侧）构造并注入 | 部分（sans-I/O：不内建凭证包格式） |
| c)1) 完整性与真实性 | 验签，未篡改且确由声明发行方签发 | SM2 验签 + **字段/claims 自洽重算**（0.7.0） | 符合 |
| c)2) 时效性 | 在有效期内 | `exp`/`iat` + `skew~` 容忍；边界时刻仍有效 | 符合 |
| c)3) 状态验证 | 已注销/锁定即无效 | 实时查 `TokenRegistry`（无缓存无旁路） | 符合 |
| c)4) 受众与范围 | 接收方匹配 + 范围与操作相符 | 受众：`iss`/`aud` 绑定，fail-closed；范围：断言 `scope` 字段（规范串 `@3`）+ `check_assertion(scope~)` 按 `scope_covers` 判定 | 符合 |
| c)5) 委托链 | 委托方→智能体授权链 | `registry/delegation.mbt`：`issue_delegation` / `verify_delegation_chain`（根匹配、连续、逐跳验签、时效、范围只能收窄） | 符合 |
| d) 断言生成 | 验证方生成含结果的断言 | `AuthAssertion`（@2 含 `result=success`、`iss`/`aud`、`aic`、`iat`、`nonce`）+ SM2 签名 | 符合 |
| e) 服务授权与会话建立 | 依赖方结合自身策略决策 | `authorize_session` 给判定；`SessionAuthorizer` 注入策略（`AuthorizedSessions` / 自定义 `DenyAll`/`AllowAll`） | 符合 |

### 3.3 §9.2 技术要求

| 条款 | 要求 | 实现 | 状态 |
| --- | --- | --- | --- |
| a)1) 按依赖方要求选择凭证并生成过程凭证包 | 应 | 生成属**凭证签发方（CA/PKI）角色**：拆分后的产物即「过程凭证包」，库在依赖方侧按包验收（主体 / 签发者 / SM3 指纹 / 有效期），并以 `verified_subject` 二次比对 | 符合（角色分工） |
| a)2) 宜含动态信息（随机数/时间戳/挑战值）并签名 | 宜 | nonce（`urn#seq`）+ `iat` + 0.7.0 `chal` 挑战值，均进规范串签名；`check_assertion(challenge~)` 逐字比对，未提供即拒 | 符合（挑战值生成/下发仍由接入方注入） |
| a)3) 宜风险自适应出示 | 宜 | 未内置：风险分级模型标准未给字段，出示策略由部署侧按业务定（GAP-46） | 未内置（宜） |
| b)1) 应能验签并追溯到可信发行方根证书（信任链） | 应 | 验签 + `trusted_issuers~` 信任锚集合（断言 `iss` 必须命中，否则 `UntrustedIssuer`）；X.509 证书链本身交给生态库（`moonbitstack/mooncred` 的 `x509.verify` 对 Roots 校验）在部署层解析，再把命中的 `iss` 注入本库 | 符合（信任锚层为库内实现；证书解析在部署层） |
| b)2) 宜检查凭证状态；无法实时核验时按预设策略 | 宜 | 实时状态检查；无"离线策略"分支 | 符合（实时路径） |
| b)3) 宜验受众匹配 + 授权范围与意图一致 | 宜 | 受众：`aud` 严格相等；范围：`scope_covers(授予, 请求)`，越界返回 `ScopeDenied` | 符合 |
| b)4) 宜验委托链 | 宜 | `verify_delegation_chain` 返回有效范围或 `DelegationRejection`（六种原因） | 符合 |
| c)1) 断言应防篡改、防伪造（自身签名） | 应 | SM2 签名 + 自洽重算；篡改任一字段 → `BadSignature` | 符合 |
| c)2) 断言内容应含明确鉴别结果，可含身份码/属性摘要/时间戳/唯一标识 | 应 | `result=success`（@2）、`subject`/`aic`、`iat`、`nonce` 唯一标识 | 符合 |
| c)3) 宜按风险调整验证严格度 | 宜 | 未内置：严格度由 `CAIVerifier` 实现方按风险决定，库只给出结论三元（主体 / 签发者 / 指纹）（GAP-46） | 未内置（宜） |
| c)4) 可含安全策略建议 | 可 | 未内置：建议内容的载体标准未定义，`CredentialVerdict` 仅承载可判定的三项（GAP-46） | 未内置（可） |

> `@1`（不带 `iss`/`aud`）保留为历史形态，字节与 0.6.2 完全一致；`@2` 为推荐形态，
> 含 `iss`/`aud`/`result`。两者互斥，由是否声明绑定字段决定。

---

## 4. GB/Z 185.4 智能体描述

0.15.0 起按原文 §5–§8 逐条重排。此前把 §7 a) 的「发布证书」与 §7 d) 的「发布成功响应」
当成同一件事（用 `PublishReceipt` 顶替证书），属于改写条款而不是实现条款；本轮补上证书对象
`PublishWarrant`、§7 c) 的附加信息 `PublishRequest`、§8 a) 的申请载荷与 §8 d) 的生效判据。

| 条款 | 原文要求（要点） | 实现 | 状态 |
| --- | --- | --- | --- |
| §5 表 1（15 属性） | 必需 9 项：agentId/name/version/description/provider/capabilities/defaultInputTypes/defaultOutputTypes/skills | `capability.AgentDescription::from_json` 对必需项做缺失即错；可选项接受 `null` | 符合 |
| §5 表 1 自定义数据类型（capabilities / accessMethod / servingArea / authentication） | 原文类型为「自定义数据类型」 | 以字符串（数组）承载其 JSON 文本，承载约定见本节注 1 | 符合（承载约定） |
| §5 表 1 c) 缺省访问方法 = accessMethod 第 1 元素 | 应 | `default_access_method()`；空数组 → `None` | 符合 |
| §5 表 2（8 属性） | 必需 6 项：skillId/skillName/skillDescription/tags/inputTypes/outputTypes | `AgentSkill::from_json` 严格校验，`examples`/`dependencies` 可选 | 符合 |
| §6 a) 注册请求 | **宜**含注册对象（程序包/实例）、描述（符合第 5 章）、其他信息 | `DescriptionPublisher::submit` + `check_description` 覆盖描述与版本冲突；注册对象类型（程序包/实例）未建模 | 部分（a)1) 未内置） |
| §6 b) 身份验证 | **应**验证提供方身份真实性，**宜**验证智能体身份，两路二选一 | `PublisherGate` 注入点承担判定；两路（委托验证方/自行验证）未在库内区分，由注入方选择 | 部分（两路未区分） |
| §6 c) 检查与风险评估 | **应**检查注册信息，**宜**评估风险 | 检查在库内（表 1/表 2 必需项 + 版本冲突）；风险类别与判别留调用方（GAP-46） | 部分（风险侧未内置） |
| §6 d) 结果响应 | 成功 / 失败 / 异常三路，失败宜附原因 | `PublishRejection` 19 个机器可判别原因（DESC-7001…7019） | 符合 |
| §7 a) 发布证书 | **宜**申请证书；证书**应**能证明已注册信息完整性及发布者真实性；**宜**含公钥或摘要 | `request_warrant` 签发 `PublishWarrant`（urn/version/registeredDigest/publisher/issuer/issuedAt/keyDigest），只能对在途版本签发 | 符合 |
| §7 b) 身份核验 + 已注册信息完整性、实时性 | **应** | `verify` 走 `PublisherGate`；`publish` 比对证书 `registeredDigest` 与在途摘要，不符即 `WarrantMismatch` | 符合 |
| §7 c) 发布请求附加信息 | **可**索取六类：发布国家地区 / 开放测试 / 付费 / 权限说明 / 电子版权证书 / 其他 | `PublishRequest` 六字段随 `submit` 存证，可 JSON 往返，`Publication.request` 可读回 | 符合 |
| §7 d) 审核请求与响应 | 通过 / 不通过 / 异常三路 | `publish` → `PublishReceipt`，拒绝走 `PublishRejection`；回执与证书是两个对象 | 符合 |
| §7 e) 上线生效与发现 | **应**实施上线生效，生效后支持发现 | `activate` 到 `effective_at` 才进 live 槽位，旧版 `Superseded` 留痕；发现侧由 `live()` 暴露 | 符合 |
| §8 a) 变更申请载荷 | **应**含第 6 章 a) 的信息；同时需发布的**应**含第 7 章 c) 的信息 | `ChangeRequest.registeredInfo` + `publishRequest`；空白注册信息 → `RegistrationInfoRequired` | 符合 |
| §8 b) 审核变更请求 | **应** | `decide_change`（拒绝须给理由，已决策不可再决策） | 符合 |
| §8 c) 返回变更结果 | 成功 / 失败 / 异常三路 | `ChangeState` 四态 + `apply_change` 的拒绝码 | 符合 |
| §8 d) 新版本发现服务 | **宜** | `apply_change` 要求 live 已是新版本（Modify）或原版本仍在线（Republish），否则 `ChangeNotEffective` | 符合 |
| §8 e) 提供方检查变更（可选） | 可 | `change(id)` / `changes()` | 符合 |

注 1（自定义数据类型承载约定）：原文把 `capabilities`、`accessMethod`、`servingArea`、
`authentication` 定义为「自定义数据类型」，其余为字符串或字符串数组。本库在 sans-I/O、
零第三方依赖的约束下，用字符串（数组）承载这些自定义类型的 JSON 文本，语义由调用方约定；
同族实现（agentskills-runtime 把 `capabilities` 存为 JSON 文本、`skills` 存为 JSON 字符串）
采用同一约定。表 1 的必填约束、缺省访问方法取值规则、描述规范串摘要均按原文执行。

> 发布证书与发布回执的分工：证书（§7 a)）在发布前签发、用于证明「已注册信息未被替换 +
> 发布者真实」，回执（§7 d)）在发布成功后产出、用于证明「这一刻确实发布了这个摘要」。
> 两者都进同一条 `AuditChain`，`first_tampered` 一处判定覆盖两类留痕。
> 描述摘要的规范串由 `capability.canonical_description_text` 产出：字段长度前缀编码
> （避免 `["a|b"]` 与 `["a","b"]` 撞成同一摘要），声明顺序即语义。

---

## 5. GB/Z 185.5 智能体发现

| 条款 | 要求 | 实现 | 状态 |
| --- | --- | --- | --- |
| §6.1 a)2) 发现条件含自然语言描述，可组合名称/身份码 | 宜 | `DiscoveryFilter{description,name,aic}`：描述/名称为子串，AIC 精确 | 符合 |
| §6.1 b)1) 结果集 0~N，1 条目=1 智能体 | 应 | `match_nodes` 返回 `Array[AgentNode]` | 符合 |
| §6.1 b)2) 条目至少含名称等可符合性检查信息 | 应 | `AgentNode.display_name` + `acs` + `endpoint` | 符合 |
| §6.1 b)3) 仅返回配置为允许发现的智能体 | 宜 | `discoverable` 过滤（默认 `require_discoverable=true`） | 符合 |
| §6.1 b)4) 遵循可用性要求（付费/特定用户群） | 宜 | 可判定的部分由 `discoverable` 与 `DiscoveryFilter` 承载；付费/用户群属性不在表 1 与 ADP 模型中（GAP-46） | 未内置（宜） |
| §6.2 基于预置信息（含 `.well-known`） | 可 | 库内为内存节点表；`.well-known` 抓取属 I/O，由传输层/部署侧承担（GAP-46） | 未内置（可，I/O 边界） |

---

## 6. GB/Z 185.6 智能体交互

| 条款 | 要求 | 实现 | 状态 |
| --- | --- | --- | --- |
| §5 应支持点对点；宜支持群组/混合 | 应/宜 | `aip/protocol`（点对点）+ `route`/`mq`（群组分发）+ 混合由调用方组合 | 符合 |
| §7.3 表 2 数据：type/metadata/payload | 均必须 | `AipDataItem`（`type` 字符串 MIME；`metadata`/`payload` 严格对象） | 符合 |
| §7.4 表 3 消息：senderRole/senderId/sessionId/taskId/id/artifact/final/chunkIndex/lastChunk/dataItems | 必须项齐全 | `AipContentMessage` 全字段，wire key 逐字对齐；`artifact` 枚举 `work_communication`/`work_result` | 符合 |
| §7.5 表 4 任务：id/sessionId/state/stateChangedAt/messages/artifacts | 必须 3 项 | `AipTask`；`state` 为字符串（标准未定枚举，故不收紧） | 符合 |
| §7.6 表 5 会话：id/sender/receivers/context | 必须 3 项 | `AipSessionInfo` + `AipSessionAgent`（aic/accessAddress/interactionMode） | 符合 |
| §7.2 关系 1 会话由请求智能体管理 | 应 | `AipSession` 本地/远端角色 + `session_id`；会话创建设计里由请求方发起 | 符合 |
| §7.2 关系 3 消息可带任务标识 | 可 | `task_id : String?` | 符合 |
| §8.1 双向鉴别后才能交互 | 应 | `recv_authorized` 门禁（0.6.3）+ 断言链路（0.6.1/0.6.2） | 符合 |
| §8.3 分发模块发给除发送者外所有成员 | 应 | `fanout` 排除发送者（变异 M23 守卫） | 符合 |

> 信封（`sender_urn`/`recipient_urn`/`seq`/`timestamp`/`kind`）是本库的传输层约定，
> 185.6 只规定内容元素，不规定信封；文档已注明。

---

## 7. GB/Z 185.7 智能体工具调用

| 条款 | 要求 | 实现 | 状态 |
| --- | --- | --- | --- |
| §5.1 工具列表获取（请求→同步） | 应 | `ToolRequest`（`requestType` 1/2）+ `ToolSync`（`syncType`/`toolSyncList`） | 符合 |
| §5.2 工具列表更新 | 应 | `ToolUpdate`（`syncType=2` + `toolUpdateList` 四字段子集） | 符合 |
| §5.3 工具调用（调用→结果） | 应 | `ToolInvoke`（`sessionId`/`toolInvokeList`）+ `ToolResult`（`toolResultList` 含状态码） | 符合 |
| §6.1 表 1 六属性 | 均必须 | `ToolDescription`；`validate_full` 强制六属性完备（`toolId`…`toolOutputParam`） | 符合（codec 容忍缺参以便表 4 子集复用，完备性由 `validate_full` 判定） |
| §6.2 表 2 请求：requestType 必须 | 应 | `json_int64_field` + 1/2 枚举；非 1/2 → `BadValue` | 符合 |
| §6.3 表 3 同步：syncType 必须、toolSyncList 必须 | 应 | 缺 `toolSyncList` → `MissingField` | 符合 |
| §6.4 表 4 更新：syncType 此处应为 2 | 应 | `ToolSyncType::UpdateList` 显式构造，wire 值 2 | 符合 |
| §6.4 表 5/6 调用与结果：sessionId 必须 | 应 | `json_string_field("sessionId")` | 符合 |
| 时间戳「字符串或整型」（GB/T 7408） | 可 | `timestamp : Json?`（两种形态都接受，不解析语义） | 符合（不校验日期语义） |

---

## 8. 差距汇总（对外口径）

| 编号 | 差距 | 影响 | 处置 |
| --- | --- | --- | --- |
| GAP-20 | 侧信道与密钥托管：`sm/` 薄包装 `cc06b/mooncry`（SM2 标量乘在上游 `bigint` 位循环），非常量时间、未过国密认证；库不保存私钥 | 生产密钥安全 | 明示边界，生产需 KMS/HSM + CSPRNG |
| GAP-21 | ~~审计日志非防篡改~~ | 185.3 §7.2 c) | **0.7.0 关闭**：`registry/audit.mbt` SM3 哈希链 + `first_tampered` 定位 + `head()` 外锚点 |
| GAP-22 | ~~授权范围与委托链未建模~~ | 185.3 §9.1 c)4)/c)5)、§9.2 b)3)/b)4) | **0.7.0 关闭**：断言 `scope`（`@3`）+ `scope_covers`；`registry/delegation.mbt` 逐跳验签、范围单调收窄 |
| — | ~~动态挑战只做校验侧、生成侧留给接入方~~ | 185.3 §9.2 a)2) | **0.7.1 双侧入库**：校验侧 `chal` 绑定 + `ChallengeMismatch`（0.7.0）；生成侧 `registry/challenge.mbt`（`ChallengeSource` 注入随机、`ChallengeBook::issue/consume/purge`，一次性 + 限时 + 会话绑定，三种拒绝原因）；随机性与传输仍归接入方（sans-I/O） |
| — | ~~传输安全层（185.2 互联模式 TLS）只有类型、没有可执行证据~~ | 185.2 | **0.7.2 已关闭**：`async test` 驱动 `TlsTcpChannel` 做真实 TLS 回环（自签 P-256 证书 PEM → 握手 → NDJSON 往返 → 对端证书 SHA-256 指纹），并复现/修复 `close` 丢弃写缓冲的缺陷（新增 `shutdown`）；Windows 因 schannel 只接受 PKCS#12，握手用例限定非 Windows |
| — | ~~TLS 只有正向路径有证据，对端不守约（非 TLS 对端 / 不发 close_notify / 收帧不读）靠推理~~ | 185.2 互联模式的失败可观测性 | **0.7.3 已关闭**：`examples/tls_loopback` 增 3 条错误注入用例（握手失败、握手后硬关、收帧不读就硬关），断言收敛为 `ConnectionClosed` / `None` 且不挂住、不读伪帧；`transport_async/mtls.mbt` 覆盖 23/33 → 30/33（当前覆盖率口径见 [TEST_REPORT.md](TEST_REPORT.md) §2） |
| GAP-45 | 描述发布的编排边界：传输、发布时刻调度、发布授权与摘要算法由接入方注入；`PublishReceipt` 是库内证据（摘要 + 发布者 + 时刻 + 审计位次），不是第三方时间戳 | 185.4 §7 d) 的外部可验证性 | 0.14.0 登记：态机、变更流程、回执与审计留痕入库；需要外部锚定时由部署侧对 `audit_head()` 签署或送 TSA |
| GAP-46 | 六处「宜 / 可」级条款未内置：185.2 a)3) 风险自适应出示、c)3) 按风险调整严格度、c)4) 安全策略建议；185.5 §6.1 b)4) 可用性（付费/用户群）过滤、§6.2 `.well-known` 抓取；以及 185.2 a)1) 的凭证包生成（属签发方角色） | 非必要行为，缺模型或属 I/O | 0.14.0 登记：逐行在 §2/§5 标注「未内置（宜/可）」并给替代路径；全仓「应」级条款已无「不做」 |
| — | ~~X.509 证书链未实机验证~~ | 185.3 §9.2 b)1) | **0.7.1 实机跑通**：`examples/x509_anchor` 用 `moonbitstack/mooncred@0.9.0` 真生成 P-256 自签根证书（`moonseed::Replay` 确定性种子）→ `x509::verify` 验链 → 证书 CN（`urn:agent:root:ca`）作为 `iss` 注入 `trusted_issuers~` 放行、`urn:agent:root:other` 复现 `UntrustedIssuer`；解析仍在生态库，库内只做信任锚判定 |

## 9. 复现

```bash
moon test --target native          # 全部测试
moon test --target js              # 便携目标（同样应全绿）
moon run examples/echo_demo --target native   # §9 断言 → 会话门禁端到端
```
