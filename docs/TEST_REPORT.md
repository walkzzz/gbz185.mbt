# GB/Z 185 协议栈测试报告

> 状态：【现行 · 0.15.2】｜责任：walkzzz｜数字口径：docs/metrics.json（`node scripts/check_docs.mjs` 校验）


> 日期：2026-12-14 · 负责人：walkzzz · 范围：walkzzz/gbz185.mbt（GB/Z 185.1-185.7 全栈，13 包）
> 工具：`moon check --target all --warn-list +73 --deny-warn` / `moon test --target {native,js,wasm,wasm-gc}` / `moon coverage report` / `moon bench` / `scripts/mutation_test.mbtx` / `node scripts/check_pages.mjs`

## 1. 测试矩阵

| 手段 | 文件 | 用例数 |
| --- | --- | --- |
| 黑盒契约（wire/aip/tooling 域） | `wire/wire_test.mbt`、`aip/aip_test.mbt`、`tooling/tooling_test.mbt` | 20 |
| 白盒边界 | `aip/aip_wbtest.mbt`、`arch_wbtest.mbt` | 8 |
| 包域单测（identity/capability/discovery/registry） | 各 `_test.mbt` | 16 |
| 新增能力（0.2.0） | `identity_extra_test`、`capability_extra_test`、`discovery_extra_test`、`registry_extra_test`、`tooling_extra_test`、`aip_extra_test` | 22 |
| 错误契约与编解码 | `wire_errors_test`、`aip_errors_codec_test`、`registry_errors_test`、`tooling_errors_test` | 12 |
| 证明函数可执行投影 | `verify/verify_cover_test.mbt` | 7 |
| Fake Transport | `aip/fake.mbt` + `fake_test.mbt` | 2 |
| 属性测试（quickcheck，seed 2026-2034） | `aip/aip_prop_test.mbt`、`aip/aip_extra_prop_test.mbt` | 9 |
| 小模型 mock 数据消费 | `discovery/mock_test.mbt`、`aip/mock_test.mbt` | 5 |
| ATR 深度实现 | `registry/registry_test.mbt` | 5 |
| 工具调用深度实现 | `tooling/tooling_test.mbt` | 6 |
| 标准符合性完善（0.3.0，185.2 字符集修正 + `aic_parse` 标准形态解析） | `identity/identity_test.mbt` 增补 | 13（累计口径，门禁后核正） |
| 标准符合性完善（0.3.0，185.4 表 1/表 2：AgentDescription/AgentSkill 全属性模型 + 严格 wire codec） | `capability/capability_desc_test.mbt` 新增 + wire `json_string_array` | 8 |
| 标准符合性完善（0.3.0，185.3 §7.2/§7.3/§8.4a：身份更新（AIC 不变）/解锁/锁定解锁原因代码） | `registry/registry_update_test.mbt` 新增 | 5 |
| 标准符合性完善（0.3.0，185.6 §8.3 扇出排除发送者 + 表 2-5 内容平面模型） | `aip/route_test.mbt` 增补 + `aip/content_test.mbt` 新增 | 7 |
| 标准符合性完善（0.3.0，185.7 表 1：ToolDescriptor += toolVersion/toolOutputParam，表 2-6 工具调用消息格式） | tooling 测试更新 + `tooling/toolcall_test.mbt` 新增 | 10 |
| 标准符合性完善（0.3.0，185.5 §6.1a2) 发现条件多维化（自然语言描述/名称/身份码可选维度） | `discovery/discovery_filter_test.mbt` 新增 + AgentNode += description | 6 |
| 0.3.0 覆盖率回填（新模块错误分支：toolcall/content/wire helpers/tooling/registry/identity/discovery/capability） | `tooling/toolcall_errors_test.mbt` + `aip/content_errors_test.mbt` 新增 + 6 处测试文件增补 | 20 |
| 全面修复（0.4.0，wire 严格性：`json_int64_field` 三分型 + `json_object_field_strict`/`json_optional_object`） | `wire/wire_errors_test.mbt` 增补 | 4 |
| 全面修复（0.4.0，aip 接收面加固：`AipSession::recv` 版本校验 + 信封 seq≥1 + `dispatch`/`send` `timestamp~` 注入） | `aip/session_test.mbt`、`aip/aip_errors_codec_test.mbt` 增补 | 5 |
| 全面修复（0.4.0，registry 输出确定性排序 + AIC 序列空间耗尽防护；route URN 前缀单源） | `registry/registry_test.mbt`、`aip/route_test.mbt` 增补 | 4 |
| 全面修复（0.4.0，185.7 schema/metadata 严格对象校验联动） | `tooling/tooling_errors_test.mbt`、`tooling/toolcall_errors_test.mbt`、`aip/content_errors_test.mbt` 增补 | 4 |
| 覆盖率回填（0.4.0，协议状态机深度测试 + helpers 非对象根拒绝 + tooling/descriptor/route/identity/discovery/capability 错误分支） | `aip/protocol_deep_test.mbt` 新增 + 8 处测试文件增补 | 15 |
| MQ 分发模型（0.5.0，185.6 互联面：`MqBroker` 按收件人 FIFO / 容量背压 / 死信 / 扇出原子入队 + `verify.mq_publish_within_capacity` 容量防护） | `aip/mq_test.mbt`、`aip/mq_prop_test.mbt` 新增 + `verify/verify_cover_test.mbt` 增补 | 14 |
| 国密 sm 包（0.5.0，SM2/SM3/SM4：GB 国标 KAT + GCM/CBC 往返/篡改/形状边界 + `SmError` 错误契约） | `sm/sm_test.mbt` 新增 | 15 |
| 控制回路增强层（0.6.0，控制卡四档审计 / 三层回路 / 错误预算 / 重试 / 熔断 / 冗余 / 证据包） | `control/control_test.mbt` 新增 | 42 |
| 控制回路属性测试（0.6.0，quickcheck） | `control/control_prop_test.mbt` 新增 | 5 |
| 控制回路错误契约（0.6.0，`CTL-1001`~`CTL-1005`） | `control/control_errors_test.mbt` 新增 | 4 |
| 第四档证明投影（0.6.0，8 函数可执行投影） | `verify/verify_cover_test.mbt` 增补 | 1 |
| 身份鉴别断言（0.6.1，185.3 §9 三段式：签发 / 检查 / 会话授权 / 重放 / epoch） | `registry/assertion_test.mbt` 新增 | 10 |
| 示例/演示包 | `examples/echo_demo`、`playground` 测试 | 12 |
| §9 SM2 真签名（0.6.2：签名往返 / 篡改 / 错配密钥 / 非法 hex 与长度） | `signer/sm2_signer_test.mbt` 新增 | 3 |
| §9 端到端（0.6.2：SM2 签发→授权→重放拒绝 / 错配密钥判 BadSignature / 篡改拒绝） | `examples/sm2_assertion/sm2_assertion_test.mbt` 新增 | 3 |
| §9 → 185.6 会话门禁（0.6.3：授权前拒收 / 授权后放行 / 撤销与到期失效 / 外部策略注入） | `aip/auth_test.mbt` 新增 | 3 |
| §9 时效与重放加固（0.6.3：skew 容忍、nonce 过期清理、epoch 饱和观测） | `registry/assertion_hardening_test.mbt` 新增 | 3 |
| §9 → 185.6 端到端（0.6.3：断言结论驱动 aip 收包门禁） | `examples/sm2_assertion/guarded_chain.mbt` 新增 | 1 |
| §9 断言绑定与自洽（0.7.0：`iss`/`aud` fail-closed、`@2` 显式 `result=success`、字段/claims 自洽重算挡未签名字段伪造） | `registry/assertion_hardening_test.mbt`、`registry/assertion_selfcheck_wbtest.mbt` 增补 | 2 |
| 0.7.2 async 传输（TCP 回环：帧往返 / 对端直接 close / 非法地址） | `transport_async/transport_e2e_test.mbt` 新增（`async test`） | 3 |
| 0.7.2 TLS 回环（真握手 + 一帧往返 + 证书指纹 / 连不上 / 非法地址） | `examples/tls_loopback/tls_loopback_test.mbt` 新增（`async test`，握手用例限非 Windows） | 3 |
| 0.7.3 TLS 错误路径（对端非 TLS 握手失败 / 握手后直接关闭 / 收帧不读就硬关） | `examples/tls_loopback/tls_loopback_test.mbt` 增补（`async test`，后两条限非 Windows） | 3 |
| 0.8.2 授权范围加固（通配 fail-closed / 范围代数穷举 256 组 + 4096 组三元 / 委托父子 256 组 / 畸形串） | `registry/scope_test.mbt` 新增、`registry/scope_algebra_test.mbt` 新增、`registry/delegation_test.mbt` / `registry/assertion_scope_test.mbt` 增补 | 14 |
| 0.8.2 变异盲区回填（nonce 逐次前进、签发侧凭证主体绑定） | `registry/assertion_hardening_test.mbt` 增补 | 2 |
| 0.9.0 委托链每跳公钥绑定（正例双钥 / 伪造换钥必拒 / 缺钥 `UnknownDelegator` / 绑定后仍收窄） | `registry/delegation_test.mbt` 增补 | 1 |
| 0.9.2 时钟缺省守卫（断言无时钟必拒 / 有钟照过 / 会话到期授权无钟不放行 / 委托链无钟必拒） | `registry/assertion_hardening_test.mbt`、`registry/delegation_test.mbt`、`aip/auth_test.mbt` 增补 | 3 |
| 0.11.0 时间语义与资源边界（`iat` 在未来判 `NotYetValid` / `DelegationNotYetValid`；委托链跳数上限 `max_hops` 缺省 32，超限判 `ChainTooLong`） | `registry/assertion_hardening_test.mbt`、`registry/delegation_test.mbt` 增补 | 3 |
| 0.12.0 断言签发侧哨兵守卫（`now=-300, ttl=300` 必拒；`now=-299` 照签且 `expires_at == 1`、正时钟下立即 `Expired`）+ 签名适配层失败路径（hex 大小写/奇长度/非法字符/空串、自定义 id 与 65 字节公钥、私钥非法退化为空串） | `registry/assertion_hardening_test.mbt`、`signer/sm2_signer_test.mbt` 增补 | 4 |
| 0.10.0 委托签发侧有界性（`ttl<=0` / `now+ttl==0` 一律按已过期签发：`now=0,ttl=0`、`now=100,ttl=0`（零寿命）、`now=5,ttl=-5`、`now=-5,ttl=5` 四例） | `registry/delegation_test.mbt` 增补 | 4 |
| 0.9.4 拒绝臂补测（未注册主体的断言/会话/注册表操作、委托验签失败、审计链截尾检测） | `registry/assertion_hardening_test.mbt`、`registry/registry_test.mbt`、`registry/delegation_test.mbt`、`registry/audit_test.mbt` 增补 | 7 |
| 0.13.0 SM2 随机源失效的失败方式（全零随机源 8 次重抽后 `InvalidKey` 且恰好抽 8 次 / 31 字节随机源立即 `InvalidKey` 且只抽 1 次 / 一次退化后恢复可签可验 / 固定 `k` 时随机路径与确定性路径逐字节一致 / `k = n` 拒绝） | `sm/sm_test.mbt` 增补 | 1 |
| 0.13.1 `sm` 包边界补齐（`sm2_sign_with_k` 的 nonce 形状/全零/`k = n` 三种拒绝 + `check_sm2_id` 8191/8192 字节上下界） | `sm/sm_test.mbt` 增补 | 1 |
| 0.13.1 `sm2_verify` 公钥编码负例（`0x02`/`0x03`/`0x06`/`0x07`/`0x00` 五种前缀必须 `InvalidPublicKey`，不得退化成「验不过返 false」） | `sm/sm_test.mbt` 增补 | 1 |
| 0.13.1 SM4 解密入参形状（GCM 15 字节 key / 11 字节 iv、CBC 15·17 字节 key / 15 字节 iv 必须 `InvalidKey`·`InvalidIv`，并配同参数正向对照） | `sm/sm_test.mbt` 增补 | 1 |
| 0.13.1 内部原语白盒（`bytes_lt` 长度优先/首字节决定/相等返 false、`bytes_nonzero` 全零 false 置位 true） | `sm/sm_wbtest.mbt` 新增 | 2 |
| 0.13.2 `tooling` 可选字段缺省（表 2–6 五类报文的 `timestamp` 省略必须写显式 null、读回 `None`；有值时不得降级为 null） | `tooling/toolcall_optional_test.mbt` 新增 | 1 |
| 0.13.2 表 6 结果项三态（`outputParam`/`code`/`message` 全给 / 全缺 / 部分给互不顶替） | `tooling/toolcall_optional_test.mbt` 新增 | 1 |
| 0.13.2 表 4 子集项投影（省略参数 → `{}` 空对象，回投后 `validate_full` 为真） | `tooling/toolcall_optional_test.mbt` 新增 | 1 |
| 0.13.2 列表字段形状（`toolSyncList`/`toolUpdateList`/`toolResultList` 非数组先判死；`ToolUpdate` 未知 `syncType` 判 `BadValue`；非对象负载报 `syncType/object`） | `tooling/toolcall_optional_test.mbt` 新增 | 2
| 0.13.4 注册表访问器缺省（`state`/`registered_at_of`/`last_seen_of`/`aic_of` 对未登记 URN 显式 `None` + 已登记正向对照） | `registry/registry_accessor_test.mbt` 新增 | 1 |
| 0.13.4 `CredentialVerdict::issuer_urn` 访问器（签发方 URN 必须可读回） | `registry/registry_accessor_test.mbt` 新增 | 1 |
| 0.13.4 续期缺省（`cai_ref=None` + `expires_at=None` 的登记项可正常续期并落 `CredentialRenewed`） | `registry/registry_accessor_test.mbt` 新增 | 1 |
| 0.13.4 世代墓碑饱和（墓碑为 `Int32` 上限时停在上限且 `epoch_exhausted` 恒真） | `registry/registry_wbtest.mbt` 新增 | 1 |
| 0.13.4 世代墓碑 +1 与逐 URN 隔离（`7 → 8`；注销 A 不影响 B 的世代） | `registry/registry_wbtest.mbt` 新增 | 2 |
| 0.13.5 断言凭证绑定（带指纹签发 → 规范串 v4、`credential_fingerprint()` 与入参一致、六个访问器读回、同指纹出示通过） | `registry/assertion_binding_test.mbt` 新增 | 1 |
| 0.13.5 断言凭证不匹配（异指纹出示必须 `CredentialMismatch`，mac 仍对得上旧 claims 也不放行） | `registry/assertion_binding_test.mbt` 新增 | 1 |
| 0.13.5 `assertion_epoch_of`（未知 URN → `None`，已登记 → 当前世代） | `registry/assertion_binding_test.mbt` 新增 | 1 |
| 0.13.5 饱和世代上的断言（墓碑停在 `Int32` 上限后签出的一切断言必须 `StaleEpoch`） | `registry/registry_wbtest.mbt` 新增 | 1 |
| 0.13.5 委托访问器（`delegator`/`delegatee`/`scope`/`expires_at`/`claims`/`mac` 与签发入参一致，缺省 `ttl` 走 300） | `registry/delegation_accessor_test.mbt` 新增 | 2 |
| 0.13.5 委托体校验（只改 `claims` 的一跳在验签前按 `DelegationBadSignature` 拒掉 + 未篡改正向对照） | `registry/registry_wbtest.mbt` 新增 | 1 |
| 0.13.6 信封 `kind` 类型判死（`bogus`/`Event`/空串/`task-request` 必须 `BadValue("kind")` + 合法 `event` 正向对照） | `aip/aip_codec_boundary_test.mbt` 新增 | 1 |
| 0.13.6 `DiscoverResponse` 往返（节点与顺序保留、`nodes` 必须是数组、空响应编码成空数组） | `aip/aip_codec_boundary_test.mbt` 新增 | 1 |
| 0.13.6 `RegisterResponse` 可空字段（接受侧 aic 有值 reason 为 null、拒绝侧相反，两者互不顶替） | `aip/aip_codec_boundary_test.mbt` 新增 | 1 |
| 0.13.6 `AipContentMessage` 非对象负载（解字段之前按 `BadType("message")` 判死） | `aip/aip_codec_boundary_test.mbt` 新增 | 1 |
| 0.13.6 `RouteTable::add_group` 幂等（重复注册不得清空成员表） | `aip/route_test.mbt` 增补 | 1 |
| 0.13.6 未注册协议生成信封（必须抛 `Registry`，不得 panic） | `aip/mock_test.mbt` 增补 | 1 |
| 0.13.7 零状态燃烧率（新预算未花时间未出错必须 0；出错 1s 后 200；`total=1s/window=1000s` 的整除边缘零消耗 0、有消耗 2000） | `control/control_zero_state_test.mbt` 新增 | 2 |
| 0.13.7 学习项累积 + 回路层级取最短窗口（1 天→10 秒为 `Fast`，再追加 30 天不回落 `Delivery`） | `control/control_zero_state_test.mbt` 新增 | 2 |
| 0.13.7 AIC 尾点（`...478BDF.` 必须拒；去掉尾点的同一串合法） | `identity/identity_test.mbt` 增补 | 1 |
| 0.13.7 可选字符串助手对非对象（必须 `BadType(...,"object")`，对象缺键才是 `None`） | `wire/wire_errors_test.mbt` 增补 | 1 |
| 0.13.7 发现过滤器子串语义（有描述但不含词 → `false`；换命中词 → `true`） | `discovery/discovery_filter_test.mbt` 增补 | 1 |
| 0.14.0 描述发布态机与变更流程（185.4 §7 a–e：提交/核验/回执/生效/退位；§8：申请→审核→回应；每条非法迁移、19 类拒绝码值、回执与记录 JSON、摘要由注入算法决定、撤回即不可发现） | `registry/publication_test.mbt` 新增 | 34 |
| 0.15.0 发布证书（§7 a)：缺证 `WarrantRequired`、持证发布、摘要不符 `WarrantMismatch`、签发方不符 `WarrantIssuerMismatch`、只能对在途版本签发、自行发布路径可关闭、证书 JSON 与记录整体往返） | `registry/publication_test.mbt` 新增 | 8 |
| 0.15.0 发布请求附加信息（§7 c)：六类字段随 submit 存证、JSON 往返） | `registry/publication_test.mbt` 新增 | 1 |
| 0.15.0 变更申请载荷与生效判据（§8 a)：缺注册信息被拒、发布信息读回；§8 d)：新版未上线/已下线一律 `ChangeNotEffective`） | `registry/publication_test.mbt` 新增 | 4 |
| 0.15.0 证书审计与拒绝契约（Warrant 动作进同一条链；19 种拒绝的码值与人读文本；证书签发的三条拒绝路径） | `registry/publication_test.mbt` 新增 | 3 |
| 0.14.0 描述摘要规范串（可选字段缺失 vs 空串、数组边界不产生歧义、长度前缀本身参与、技能字段参与摘要、声明顺序敏感） | `capability/canonical_test.mbt` 新增 | 4 |
| 0.15.0 加固（授权规范串转义、wire 三分型、Int32 范围检查、证书存储键、挑战熵下限） | `wire/wire_errors_test.mbt` 增补 + `registry/scope_test.mbt` / `assertion_scope_test.mbt` / `delegation_test.mbt` / `challenge_test.mbt` / `publication_test.mbt` 新增 | 7 |
| 0.15.0 第二轮加固（安全整数域、空种子不中止、AIP 对端/发送者容量、空 URN 过滤） | `wire/wire_errors_test.mbt` / `wire/wire_test.mbt` / `aip/protocol_deep_test.mbt` 新增 | 4 |
| 0.15.0 第三轮加固（注册响应 AIC 校验、接收空发送者 URN 拒绝、MQ 队列表容量上限与扇出原子预检） | `aip/protocol_deep_test.mbt` / `aip/mq_test.mbt` 增补 | 3 |
| 0.15.0 第四轮测试系统加固（快照隔离、会话空标识、MCP 空 server、证据包空值/重复项、预算数值饱和、公开 API 直测） | `registry/registry_snapshot_test.mbt` 新增 + `control/control_evidence_test.mbt` / `control/control_numeric_test.mbt` 新增 + 多个测试文件增补 | 10 |
| 0.15.0 第五轮加固（挑战非正 TTL、空会话授权、审计链快照、路由/委托空标识） | `registry/challenge_test.mbt` / `aip/auth_test.mbt` / `aip/route_test.mbt` / `registry/audit_test.mbt` / `registry/delegation_accessor_test.mbt` 增补与 `registry/audit_wbtest.mbt` 迁移 | 5 |
| 0.15.1 标准身份码接线（分配路径生成标准形态并可自检、外部正式码原样接入不占序号、一码不得绑两主体、自定义段非法值失败关闭、注册响应拒收历史示意段） | `registry/registry_aic_test.mbt` 新增 + `aip/protocol_deep_test.mbt` 增补 | 8 |
| 0.15.1 第六轮加固（失败注册回滚序列号、分配区间耗尽短路、AIC 冲突回滚、断言序列饱和、凭证缺时钟过期拒绝、控制卡/工具描述空白字段、空会话负到期、裸群组前缀派发拒绝） | `registry/registry_clock_test.mbt` 新增 + `registry/registry_wbtest.mbt` / `control/control_test.mbt` / `tooling/tooling_errors_test.mbt` / `aip/auth_test.mbt` / `aip/protocol_deep_test.mbt` 增补 | 10 |
**合计（native，实测）** | | **538 / 538 全绿**（2026-12-24） |

js / wasm / wasm-gc：各 **480 / 480**（差额 58，全部来自 native-only 包：`transport_async`、`sm`、`signer` 与 `examples/*`）。

注：矩阵行为文件维度累计口径（同一文件多次增补只计一次文件），合计行为 `moon test` 实测口径。

基准文件 `aip/aip_bench_test.mbt`（4 项）不计入 Total；`AipProtocol::invariant` 可执行不变量全周期保持。

**制品探针（发布物可用性）**：还有一步不在 `moon test` 口径里——从 mooncakes 拉已发布版本，在独立模块里跑通 185.4 §7/§8（`submit → verify → publish → activate → withdraw`，外加 §8 的申请/决议/应用），实测输出与复现步骤见 [artifact-probe.md](artifact-probe.md)。它回答的不是「仓库能编译」，而是「`moon add` 之后能不能用」。

### 1.1 标准身份码接线（0.15.1）

组委会 2026-12-21 驳回点：「注册入口固定生成示意身份码，连本项目的标准形态解析器也不能接受」。本轮行为变更如下，测试矩阵最后一行即其证据。

- **分配（`register` / `register_with_validity`）**：生成 `1.2.156.3088.1.{服务方}.{请求方}.{本体序列}`，序号写成「1~Z」35 进制（第 10 个 `A`、第 35 个 `Z`、第 36 个 `11`）。生成后立即 `@identity.aic_parse` 自检：`None` 即回退序号（`self.seq -= 1`）并抛 `InvalidAic`——默认段下不可达、自定义段（服务方/请求方含 `0` 或 `.`）下可达，故该臂不是纯防御臂。
- **外部码（`register_with_aic`）**：先 `aic_parse` 非 `None`，再走 `admit`；**不消耗本段序号、不改写调用方给出的码**，随后自建注册仍从 `…1.1.1.1` 起。
- **共同收口（`admit`）**：URN 唯一 → 容量 → AIC 唯一（同一码绑第二个 URN → `InvalidAic("AIC already bound to …")`）→ 凭证主体（`verified_subject`）→ 写条目 + `Registered` 审计事件。
- **注册响应（`aip/protocol.mbt`）**：`handle_register_response` 的 AIC 校验由 `aic_validate`（点分即可）改为 `aic_parse`（标准形态），历史示意段拒绝且身份不进入 `Active`。
- **拒绝面（负例，全部要求失败）**：历史示意段 `1.2.156.185.2.1.1`、尾点码、自定义段含 `0`、同一码绑第二个 URN、注册响应回示意段。

变异对应：M159（唯一性比对反转）、M160（35 进制 `(n-1)` 偏移丢失）、M161（`register_with_aic` 形态守卫移除）、M162（分配路径自检移除）、M132（注册响应守卫，模式随源码更新）。

### 1.2 第六轮加固（0.15.1）

按测试系统四层/状态向量复核后收紧的失败关闭边界（每条都有正/负例回归）：

- **注册序列号不泄漏**（`registry/registry.mbt`）：`register` / `register_with_validity` 先预检 `seq >= aic_serial_max`（达上限抛 `InvalidAic("AIC serial space exhausted …")`）再递增；分配后任何拒绝（重复 URN、容量、AIC 冲突、凭证失败）经 `errdefer` 回退序号。
- **断言序列号饱和**（`registry/assertion.mbt`）：`assertion_seq` 达 `Int32` 上限后拒绝 `CredentialDenied`，不回绕复用 nonce 空间。
- **凭证缺时钟失败关闭**（`registry/registry.mbt` / `registry/assertion.mbt`）：`expiry_clock_rejected(now, expires_at)` 将 `now <= 0` 与 `now > expires_at` 同判过期，`authenticate` / `renew` / `issue_assertion` 三条路径同口径。
- **空白声明不算声明**（`control/card.mbt` / `tooling/`）：`Observable::measurable`、`SafetyEnvelope::bounded`、控制卡审计的 `model_basis` / `hypothesis` / `takeover` 等字段拒绝仅空白串；工具描述符 `name` / `description` / `version` 与 MCP `server` 同样拒绝仅空白（`ToolDescriptor::validate` / `from_json` / `ToolDescription::validate_full`）。
- **空会话与负到期**（`aip/auth.mbt`）：`AuthorizedSessions::grant` 忽略空 `session_id` 与负 `expires_at`，不写入授权表。
- **裸群组前缀**（`aip/protocol.mbt`）：`dispatch` 对收件人恰为 `urn:agent:group:` 抛 `Dispatch("empty group urn")`，不产生无成员群组信封。

变异对应：M163–M170（见 §3）。

## 2. 覆盖率（native 插桩点口径）

**0.8.2 口径（2026-12-14 当时）**：核心包 **2359/2450 = 96.3%**（`node scripts/coverage.mjs` 逐包 `-f full_summary` 后求和；整仓 `-f summary` 因 GAP-19 的 `conflicting trace metadata for registry$assertion` 仍不可跑，但核心口径已可一键复算）；`registry/scope.mbt` **12/12 = 100.0%**（修前 12/13，未覆盖点即通配越权分支），`registry/assertion.mbt` **121/131（92.4% 口径见 metrics）**。 <!-- metrics:history 0.8.2 -->

下列 0.7.3 整仓表仅作历史对照，数字不回写。<!-- metrics:history 0.7.3 -->

口径平台：**Ubuntu 24.04（WSL，与 CI runner 同构）**。Windows 上同命令得 2397/2895 = 82.8%，差额来自 TLS 握手用例被 `#cfg(not(platform="windows"))` 跳过（schannel 后端的服务端只接受 PKCS#12）。<!-- metrics:history 0.7.3 -->

```
moon coverage clean
moon test --target native --enable-coverage --no-parallelize
moon coverage report -f full_summary
```

| 文件（仅列存在未覆盖插桩点者） | 覆盖 |
| --- | --- |
| `transport_async/mtls.mbt` | 30/33 |
| `playground/playground.mbt` | 0/256 |
| `examples/echo_demo/main.mbt` | 0/1 |
| `examples/echo_demo_lib/demo.mbt` | 0/50 |
| `transport_async/transport.mbt` | 28/53 |
| `examples/tls_loopback/tls_loopback.mbt` | 23/29 |
| `examples/x509_anchor/anchor.mbt` | 27/40 |
| `examples/sm2_assertion/guarded_chain.mbt` | 18/25 |
| `registry/delegation.mbt` | 45/52 |
| `aip/codec.mbt` | 53/65 |
| `signer/sm2_signer.mbt` | 41/48 |
| `sm/sm2.mbt` | 51/58 |
| `examples/sm2_assertion/sm2_assertion.mbt` | 22/25 |
| `registry/assertion.mbt` | 106/117 |
| `sm/sm4.mbt` | 57/62 |
| `tooling/toolcall.mbt` | 173/188 |
| `registry/scope.mbt` | 12/13 |
| `registry/registry.mbt` | 207/224 |
| `aip/mock_data.mbt` | 20/21 |
| `registry/audit.mbt` | 21/22 |
| `control/budget.mbt` | 61/63 |
| `control/card.mbt` | 109/112 |
| `discovery/discovery.mbt` | 54/55 |
| `aip/route.mbt` | 71/72 |
| `identity/identity.mbt` | 78/79 |
| `aip/content.mbt` | 118/119 |
| **全仓合计** | **2439/2895 = 84.2%**（2026-12-10 实测，352 例插桩；GAP-19 修复后首次可整仓复跑）<!-- metrics:history 0.7.3 --> |

排除 `playground`（0/256，交互演示不进测试）后为 **2439/2639 = 92.4%**。<!-- metrics:history 0.7.3 -->

剩余未覆盖插桩点集中在：`playground`（0/256，交互演示未进测试）、`transport_async`（58/86，0.7.2 起 async test 已能驱动 TCP/TLS 回环，0.7.3 又压掉握手失败/对端关闭/收帧不读三条错误路径，仅剩证书异常等防御臂）、`examples`（90/170，演示分支）、`sm`（108/120，防御分支）、以及 `toolcall` 15 / `registry` 17（含 `assertion` 10、`delegation` 7）/ `codec` 12 的错误渲染与前置校验后不可达臂；`registry/challenge.mbt` 未覆盖点为 0–1 个防御臂；`registry/scope.mbt` 自 0.8.2 起 100%（原 1 个未覆盖臂即通配越权分支；0.15.0 加固后 42/42）。见 known-gaps GAP-9 / GAP-16 / GAP-19。

口径说明：分母为插桩点（非物理行）；`moon coverage report -f full_summary` 全量输出中取 11 个核心包（arch/wire/identity/registry/capability/discovery/aip/tooling/verify/sm/control）求和，`transport_async`（Windows 下 moon coverage 对含连字符包名的路径拼接缺陷）、`playground`、`examples` 不计入求和。旧文档「94.8%（78/1503）」分母不可复现，已废弃。

0.7.2 的 CI 侧证据：run `48494303541`（`853b56b`）11/11 success，`moon coverage analyze` 报 `Total: 165 uncovered line(s) in 14 file(s)`（该 job 用行口径做"报告可跑通"守卫，数字与本表的插桩点口径不同）。 <!-- metrics:history 0.7.2 -->

0.7.3 的 CI 侧证据：run `48507707205`（`f25e581`，含夹具竞态修复）与 run `48508914427`（`f81d440`，文档收尾）均 **11/11 success**，`moon coverage analyze` 同口径通过；修复后 11 个 job 全部 ≤0.9 min 完成，此前的挂起（run `48502627625`）已定位为并行用例共用 PEM 的竞态（GAP-27）。 <!-- metrics:history 0.7.3 -->

## 3. 变异测试（174 点，全部 KILLED）

| ID | 变异 | 文件 | 结果 |
| --- | --- | --- | --- |
| M01 | outbox 步长翻倍（`next_seq` 调两次） | aip/protocol | KILLED |
| M02 | 防重放比较放宽（`incoming - 1`） | aip/protocol | KILLED |
| M03 | 群组 URN 前缀变异 | aip/protocol | KILLED |
| M04 | ATR 客户端接受位取反 | aip/protocol | KILLED |
| M05 | 收件人校验取反 | aip/protocol | KILLED |
| M06 | 自环校验取反 | aip/protocol | KILLED |
| M07 | 身份 wire 值变异 | identity | KILLED |
| M08 | AIC 单段校验宽松化 | identity | KILLED |
| M09 | 信封版本校验取反 | aip/codec | KILLED |
| M10 | ATR 鉴权短路恒真 | registry | KILLED |
| M11 | ADP 可见性过滤失效（`AgentNode::matches`） | discovery | KILLED |
| M12 | 工具绑定构造器替换 | tooling | KILLED |
| M13 | ACS 覆盖判定/缺失诊断短路 | capability | KILLED |
| M14 | `IdentityStatus::is_active` 判定反转 | identity | KILLED |
| M15 | 消息标识分隔符变异（`#` → `:`） | aip/envelope | KILLED |
| M16 | 水位读取与接收基线归零 | aip/protocol | KILLED |
| M17 | 能力长度剪枝丢弃等长候选 | registry | KILLED |
| M18 | `ToolRegistry::is_registered` 取反 | tooling | KILLED |
| M19 | `RouteTable::is_member` 恒 false | aip/route | KILLED |
| M20 | MQ pop 改尾部（FIFO → LIFO） | aip/mq | KILLED |
| M21 | MQ 容量守卫 off-by-one（队列 max 减 1） | verify/core | KILLED |
| M22 | MQ requeue 改追加尾部 | aip/mq | KILLED |
| M23 | fanout 发送者排除禁用 | aip/route | KILLED |
| M24 | MQ 扇出成员去重禁用 | aip/mq | KILLED |
| M25 | PKCS7 pad 值 off-by-one（15 代 16） | sm/sm4 | KILLED |
| M26 | PKCS7 unpad 上限放宽（15 代 16） | sm/sm4 | KILLED |
| M27 | SM2 sk 范围放宽至 n-1（应为 n-2） | sm/sm2 | KILLED |
| M28 | SM2 `bytes_lt` 比较取反 | sm/sm2 | KILLED |
| M29 | SmError code 值变异 | sm/errors | KILLED |
| M30 | 控制卡 takeover 必填判定取反 | control/card | KILLED |
| M31 | 慢观察量降级分支短路（`&& false`） | control/card | KILLED |
| M32 | freeze 阈值塌缩为 throttle 阈值 | verify/core | KILLED |
| M33 | 窗口恰好用满记为超支（`>` → `>=`） | control/budget | KILLED |
| M34 | 幂等闸取反（非幂等放行） | control/retry | KILLED |
| M35 | 重试记账需超过一枚令牌（`>=` → `>`） | control/retry | KILLED |
| M36 | 成功不清零连续失败 | control/breaker | KILLED |
| M37 | 单副本共享依赖计为共因（`>=2` → `>=1`） | control/independence | KILLED |
| M38 | 可检验假设不再升级为 Verifiable（`!=` → `==`） | control/card | KILLED |
| M39 | 条件性实验闸门恒假（逻辑或 → 逻辑且） | control/card | KILLED |
| M40 | §9 签发忽略凭证过期 | registry/assertion | KILLED |
| M41 | ttl=0（无界断言）被接受 | registry/assertion | KILLED |
| M42 | §9 nonce 不递增（重放窗口） | registry/assertion | KILLED |
| M43 | §9 有效期边界缩一格 | registry/assertion | KILLED |
| M44 | §9 epoch 比较取反（旧断言被接受） | registry/assertion | KILLED |
| M45 | §9 成功时不记 nonce（允许重放） | registry/assertion | KILLED |
| M46 | §9 签名校验关闭 | registry/assertion | KILLED |
| M47 | §9 非 Active 主体通过断言校验 | registry/assertion | KILLED |
| M48 | §9 会话门禁被移除（未授权也收包） | aip/auth | KILLED |
| M49 | 会话授权到期边界缩一格 | aip/auth | KILLED |
| M50 | 过期判定丢弃 skew 容忍 | registry/assertion | KILLED |
| M51 | nonce 表清理变空操作（无界增长） | registry/assertion | KILLED |
| M52 | iss/aud 绑定校验关闭（跨签发方断言被接受） | registry/assertion | KILLED |
| M53 | 规范串永不升 @2（iss/aud 不进签名） | registry/assertion | KILLED |
| M54 | 字段/claims 自洽校验关闭（未签名字段可伪造） | registry/assertion | KILLED |
| M55 | @2 断言鉴别结果值被改 | registry/assertion | KILLED |
| M56 | 授权范围覆盖校验关闭（越权请求被接受） | registry/assertion | KILLED |
| M57 | 挑战-应答绑定关闭（陈旧/他人挑战被接受） | registry/assertion | KILLED |
| M58 | 可信签发方（信任锚）校验关闭 | registry/assertion | KILLED |
| M59 | 审计哈希链重算关闭（篡改日志仍验通过） | registry/audit | KILLED |
| M60 | 委托链范围单调性关闭（权限放大） | registry/delegation | KILLED |
| M61 | 委托链连续性关闭（嫁接跳被接受） | registry/delegation | KILLED |
| M62 | 委托时效校验关闭（过期委托被接受） | registry/delegation | KILLED |
| M63 | 挑战成功后不删除（重放被接受） | registry/challenge | KILLED |
| M64 | 挑战 TTL 校验关闭（过期挑战被接受） | registry/challenge | KILLED |
| M65 | 挑战会话绑定关闭（跨会话重放） | registry/challenge | KILLED |
| M66 | 凭证主体绑定关闭（用别人的凭证签发断言） | registry/assertion | KILLED |
| M67 | 断言凭证指纹校验关闭（换凭证复用断言） | registry/assertion | KILLED |
| M68 | 请求范围里的 `"*"` 被跳过（具名授权通过全量请求） | registry/scope | KILLED |
| M69 | `update` 允许擦除凭证绑定（剥证后免证续期） | registry/registry | KILLED |
| M70 | 委托首跳不再受调用方给定的根范围约束（自封根被接受） | registry/delegation | KILLED |
| M71 | 密钥环查不到该跳 delegator 时降级为放行（`None => Ok(())`） | registry/delegation | KILLED |
| M72 | 每跳公钥绑定塌缩为根钥（`keys.verify_hop(root, …)`，一把钥匙验全链） | registry/delegation | KILLED |
| M73 | `reject_fractional` 整体性守卫关掉（小数被当整数接受） | wire/helpers | KILLED |
| M74 | 必需字符串数组缺失时返回空数组（缺字段被当空） | wire/helpers | KILLED |
| M75 | 可选对象存在时接受非对象值 | wire/helpers | KILLED |
| M76 | 会话授权跳过范围门禁（`authorize_session` 恒放行） | aip/auth | KILLED |
| M77 | `revoke` 变 no-op（撤销不生效） | aip/auth | KILLED |
| M78 | 到期判定忽略 `now`（过期凭证永不过期） | aip/auth | KILLED |
| M79 | 表 1 输出参数完备性接受非对象 | tooling/toolcall | KILLED |
| M80 | 表 4 `validate` 恒真 | tooling/toolcall | KILLED |
| M81 | 未知 `requestType` 回落 RequestList | tooling/toolcall | KILLED |
| M82 | 表 5 输入参数形状检查取消 | tooling/toolcall | KILLED |
| M83 | 断言带有效期但缺时钟时放行（`now <= 0` 不再拒绝） | registry/assertion | KILLED |
| M84 | 委托跳带有效期但缺时钟时放行 | registry/delegation | KILLED |
| M85 | 会话带到期授权在缺时钟时放行 | aip/auth | KILLED |
| M86 | `lock` 丢掉 Active 守卫（已吊销主体被静默重锁） | registry/registry | KILLED |
| M87 | `unregister` 对未知 URN 不再抛 `UnknownAgent` | registry/registry | KILLED |
| M88 | 未注册主体的会话授权退化为 `false`（不抛 `UnknownAgent`） | registry/assertion | KILLED |
| M89 | 断言校验接受未注册主体 | registry/assertion | KILLED |
| M90 | 审计链尾被截断后不再被发现 | registry/audit | KILLED |
| M91 | 委托签发 `ttl<=0` 守卫移除（落到 `expires_at=0` 即成永久委托） | registry/delegation | KILLED |
| M92 | `now+ttl==0` 的哨兵碰撞不再修正 | registry/delegation | KILLED |
| M93 | `ttl<=0` 边界收紧成 `ttl<0`（`ttl=0` 漏过） | registry/delegation | KILLED |
| M94 | 哨兵分支用 `now` 代替 `now - 1`（零寿命委托在签发瞬间仍有效） | registry/delegation | KILLED |
| M95 | 断言 `iat` 未来判定移除（还没生效的断言被当生效） | registry/assertion | KILLED |
| M96 | 委托 `iat` 未来判定移除 | registry/delegation | KILLED |
| M97 | 链跳数上限移除（无界链路逐跳验签） | registry/delegation | KILLED |
| M98 | 断言签发侧哨兵守卫移除（`now + ttl == 0` 签出「不限时」断言） | registry/assertion | KILLED |
| M99 | 大写十六进制按 0–5 解码（`A`–`F` 被当 `0`–`5`） | signer | KILLED |
| M100 | 奇长度 hex 当成空签名而不是整串拒绝 | signer | KILLED |
| M101 | nonce 重抽预算砍到 1 次（一次熵源抖动即签名失败） | sm | KILLED |
| M102 | nonce 形状守卫放宽成「非空」（31 字节 nonce 直达底层） | sm | KILLED |
| M103 | 去掉非零 nonce 的重抽判据（全零 k 交给底层） | sm | KILLED |
| M104 | 发布生效时刻下界放宽（过去的时刻也被接受） | registry/publication | KILLED |
| M105 | 撤回后复用同版本不再被拦（非在途臂的重复版本判定被短路） | registry/publication | KILLED |
| M106 | gate 拒绝落进 Checked（被拒的发布者还能继续） | registry/publication | KILLED |
| M107 | 上线允许早于生效时刻 | registry/publication | KILLED |
| M108 | 只在同版本时留「旧版退位」（旧版静默消失） | registry/publication | KILLED |
| M109 | 撤回不清空上线槽位（撤了还能被发现） | registry/publication | KILLED |
| M110 | 理由校验挂到「批准」而不是「拒绝」 | registry/publication | KILLED |
| M111 | 变更决策的两种状态对调 | registry/publication | KILLED |
| M112 | 规范串漏掉 capabilities 字段（声明能力不进摘要） | capability | KILLED |
| M113 | 关闭「必须持证发布」（无证书也能发出去） | registry/publication | KILLED |
| M114 | 关闭「已注册摘要比对」（注册后被替换的描述照发） | registry/publication | KILLED |
| M115 | 关闭证书签发方校验（外部签发的证书被接受） | registry/publication | KILLED |
| M116 | 变更申请允许不带注册信息 | registry/publication | KILLED |
| M117 | Modify 变更在旧版仍在线时就算生效 | registry/publication | KILLED |
| M118 | Republish 变更在无在线版本时也算生效 | registry/publication | KILLED |
| M119 | 范围元素不再转义（逗号/换行歧义回归） | registry/scope | KILLED |
| M120 | 断言 session 字段不转义（可伪造规范串行） | registry/assertion | KILLED |
| M121 | 委托 delegator 字段不转义（可伪造规范串行） | registry/delegation | KILLED |
| M122 | string 字段类型错被当作缺失 | wire/helpers | KILLED |
| M123 | bool 字段缺失被当作类型错 | wire/helpers | KILLED |
| M124 | Int32 范围检查移除（越界静默截断） | registry/publication | KILLED |
| M125 | 证书键退回 `@` 拼接（urn/version 碰撞） | registry/publication | KILLED |
| M126 | 短随机材料被当作可用挑战（熵下限移除） | registry/challenge | KILLED |
| M127 | 安全整数域守卫移除（NaN/Inf/越界饱和成 Int64） | wire/helpers | KILLED |
| M128 | 空种子守卫移除（空串取模 SIGFPE） | wire/helpers | KILLED |
| M129 | 发现对端表上限移除（Map 无界增长） | aip/protocol | KILLED |
| M130 | 发送者水位表上限移除（新发送者无界增长） | aip/protocol | KILLED |
| M131 | 空 URN 发现节点不再跳过（占用对端槽位） | aip/protocol | KILLED |
| M132 | 注册响应 AIC 校验移除（畸形/空 AIC 激活身份） | aip/protocol | KILLED |
| M133 | 空发送者 URN 守卫移除（空发送者占用水位表） | aip/protocol | KILLED |
| M134 | MQ 队列表容量守卫移除（任意 recipient 扩张队列映射） | aip/mq | KILLED |
| M135 | 扇出队列表预检移除（批次部分入队后才触顶） | aip/mq | KILLED |
| M136 | 注册表 ACS 快照拷贝移除（调用方可改写已注册能力） | registry/registry | KILLED |
| M137 | 断言 scope 快照拷贝移除（调用方可改写内部范围） | registry/assertion | KILLED |
| M138 | 委托 scope 快照拷贝移除（调用方可改写内部范围） | registry/delegation | KILLED |
| M139 | 发布变更清单快照拷贝移除（调用方可清空/改写台账） | registry/publication | KILLED |
| M140 | 会话标识守卫移除（空标识可 send/recv） | aip/session | KILLED |
| M141 | MCP 空 server 通过描述校验 | tooling/tooling | KILLED |
| M142 | MCP 空 server 通过 from_json | tooling/tooling | KILLED |
| M143 | 证据包 decision 空白守卫弱化（空白算已填） | control/evidence | KILLED |
| M144 | 证据包替代方案不要求去重/非空 | control/evidence | KILLED |
| M145 | 证据包数组项接受空白为已填 | control/evidence | KILLED |
| M146 | SLO 允许坏时间溢出守卫移除（回绕成负） | control/budget | KILLED |
| M147 | 燃烧率饱和移除（大额燃烧回绕成负 int32） | control/budget | KILLED |
| M148 | 乘除饱和上限移除（溢出结果逃逸） | control/budget | KILLED |
| M149 | 预算已消耗累加溢出守卫移除（回绕成负） | control/budget | KILLED |
| M150 | 预算已用时间累加溢出守卫移除（回绕成负） | control/budget | KILLED |
| M151 | 挑战非正 TTL 被当作可用（时钟回拨 fail-open） | registry/challenge | KILLED |
| M152 | 空会话标识授权守卫移除（空键进入授权表） | aip/auth | KILLED |
| M153 | 审计 entries 快照拷贝移除（外部数组可改内部链） | registry/audit | KILLED |
| M154 | 路由 join 空 URN 守卫移除（空群组/成员污染） | aip/route | KILLED |
| M155 | 扇出空成员跳过移除（产生空收件人信封） | aip/route | KILLED |
| M156 | 路由 add_peer 空 URN/endpoint 守卫移除 | aip/route | KILLED |
| M157 | 路由 add_group 空 URN 守卫移除 | aip/route | KILLED |
| M158 | 委托空 root/subject 守卫移除（空零跳链放行） | registry/delegation | KILLED |
| M159 | `admit` 的 AIC 唯一性比对反转（一码绑两 URN） | registry/registry | KILLED |
| M160 | 35 进制 `(n-1)` 偏移丢失（序列 10 写成 B） | registry/registry | KILLED |
| M161 | `register_with_aic` 标准形态守卫移除 | registry/registry | KILLED |
| M162 | 分配路径自检移除（自生成不可解析 AIC 入库） | registry/registry | KILLED |
| M163 | 失败注册不回滚已消耗序列号（拒绝泄漏序号） | registry/registry | KILLED |
| M164 | 分配区间耗尽预检移除（溢出后碰撞而非显式耗尽） | registry/registry | KILLED |
| M165 | 凭证缺时钟守卫移除（`now=0` 视过期凭证仍有效） | registry/registry | KILLED |
| M166 | 断言序列饱和移除（int32 回绕复用 nonce 空间） | registry/assertion | KILLED |
| M167 | 控制卡空白字符判据丢失（空格算已填） | control/card | KILLED |
| M168 | 工具描述符空白字符判据丢失（空格算必填字段） | tooling/tooling | KILLED |
| M169 | 负会话到期被当作授权记录写入 | aip/auth | KILLED |
| M170 | 裸群组前缀被当作派发目标 | aip/protocol | KILLED |
| M171 | Republish 生效判据不比对在线版本（新版本上线后旧版本重发布仍放行） | registry/publication | KILLED |
| M172 | 证据包残余风险/接受人用非空串判定（纯空白算已接受） | control/evidence | KILLED |
| M173 | 挑战缺时钟守卫移除（`now=0` 当作尚未到期） | registry/challenge | KILLED |
| M174 | `is_expired` 缺时钟守卫移除（`now=0` 断言判未过期） | registry/assertion | KILLED |
**结果：killed=85 / survived=0（击杀率 100%）**；基线恢复后 377/377 绿（2026-12-15；M83–M85 为 0.9.2 新增的「时钟缺省」守卫，M73–M82 为 0.9.1 新增，M71/M72 为 0.9.0 新增，M68–M70 为 0.8.2 新增，M42/M66 由补的用例转杀，M21/M63 的 NOT-APPLIED 已修）。 <!-- metrics:history 0.9.2 -->

**结果（0.15.2 现行）：killed=174 / survived=0 / NOT-APPLIED=0（击杀率 100%）**；基线恢复后 538/538 绿（2026-12-24；0.15.2 第七轮加固新增 M171–M174：Republish 不比对在线版本、证据残余风险空白放行、挑战缺时钟放行、`is_expired` 缺时钟放行；0.15.1 第六轮加固新增 M163–M170：失败注册回滚序号与区间耗尽预检、AIC 冲突回滚、断言序列饱和、凭证缺时钟过期、控制卡/工具空白判据、空会话负到期与裸群组前缀；本轮同时按源码现状同步既有模式 M30/M38/M40/M141/M142/M152；0.15.1 新增 M159–M162：唯一性比对反转、35 进制偏移丢失、两条标准形态守卫；M151–M158 为第五轮加固新增的挑战非正 TTL / 空会话授权 / 审计链快照 / 路由与委托空标识守卫，M136–M150 为第四轮测试系统加固新增的快照隔离 / 会话空标识 / MCP 空 server / 证据包空值去重 / 预算数值饱和守卫，M132–M135 为第三轮加固新增的注册响应 AIC 校验 / 接收空发送者 / MQ 队列表容量与扇出预检守卫，M127–M131 为第二轮加固新增的安全整数域 / 空种子 / AIP 容量与空 URN 守卫，M119–M126 为 0.15.0 加固新增的规范串转义 / wire 三分型 / Int32 范围 / 证书键 / 挑战熵下限守卫，M113–M118 为 0.15.0 新增的发布证书 / 已注册摘要 / 变更载荷 / 生效判据守卫，M104–M112 为 0.14.0 新增的描述发布/变更态机与规范串守卫，M101–M103 为 0.13.0 新增的 SM2 随机源守卫，M86–M90 为 0.9.4 新增的拒绝臂/截尾检测守卫）。

0.8.2 同时修复了变异器自身：core 新版 `String::split` 返回 `Iter[StringView]`，`.length()` 会消费迭代器使替换结果为空串，编译失败被误判成 KILLED（假绿）；现改为先 `to_array()`、按 CRLF 归一化模式串，并对「替换后空文件」判 HARNESS-ERROR。M21/M63 因此从长期 NOT-APPLIED 转为真实执行。

变异维护规则：`old_sub` 必须随实现演进同步更新——0.2.0 中 M01/M02/M10 因早期重构曾失效（NOT-APPLIED），已改写并复验。判据为显式 `moon test --target native`——本工具链裸 `moon test` 默认为便携目标（224 例），不含 native-only 包（transport_async / sm），2026-12-04 实测 M25–M29 曾全 SURVIVED 后暴露并修复。

## 4. 基准（native release，2026-12-03）

| 基准 | 实测（mean ± σ） | 采样 |
| --- | --- | --- |
| `dispatch_pipeline` | **113.76 ns ± 1.98 ns** | 10 × 100000 |
| `registry_lookup` | **70.75 ns ± 1.79 ns** | 10 × 100000 |
| `envelope_wire_roundtrip` | **1.96 µs ± 35.55 ns** | 10 × 50272 |
| `registry_find_by_capability_1000x8` | **103.63 µs ± 22.45 µs** | 10 × 1155 |

能力检索基准数据集：1000 节点（200 个 8 能力 / 800 个 4 能力），需求 8 项，结果恒为 200（测试内断言）。未采集剪枝前后对比，故不宣称加速倍数。

## 5. 形式化验证（moon prove）

| 项 | 结果 |
| --- | --- |
| 环境 | WSL Ubuntu + Z3 4.8.12 |
| 目标 | **29 obligations / 29 verified functions**（2026-12-11 CI prove job 全绿：`29 goals proved` / `1 of 1 packages proved`，run 48768279906） |
| 核心 | `clamp_i64`（三分支完整刻画）、`next_seq`（严格递增）、`inbox_advance`（裁决恒等于 `incoming > last`）——三者均在实现中真实调用 |
| 组合 | `clamp_keeps_above`、`replay_chain`、`dispatch_seq_admitted_by_peer`（发送推进 × 接收准入闭合） |
| 状态机核 | `activation_after2` / `dispatch_allowed` / `inbox_update` / `after_register` / `gen_seq` 系（model-based oracle）+ `mq_publish_within_capacity`（0.5.0，与 `register_within_capacity` 同构） |
| 精度 | `in_js_safe_domain` / `safe_domain_no_overflow`（2^53 安全域） |
| 控制回路（0.6.0，第四档） | `budget_remaining` / `budget_policy_rank` / `budget_policy_monotone` / `retry_after_charge` / `retry_refill` / `breaker_trips` / `breaker_permits` / `redundancy_effective`（均由 `control/` 真实调用） |
| 边界 | `aic_alloc_guard`（段内钳制恒等） |

0.2.0 的 11 项新 API 未改动任何证明函数与其调用点，证明结论继续有效；0.4.0 的加固（seq≥1 / 版本 guard / AIC 耗尽 guard / 排序）同样未触及证明函数调用点（`clamp_i64` 在 AIC 生成处保留真实调用）。0.5.0 新增证明函数 `mq_publish_within_capacity`（第二档 5，与已证明的 `register_within_capacity` 同构），由 `MqBroker::publish` / `requeue` / `publish_fanout` 真实调用（「已证明 = 已使用」）；本地 WSL moon 工具链丢失（2026-12-03 实测，`/root/.moon` 不存在），该义务的证明由 CI prove job 补齐，既有 20 条义务与结论不受影响。0.6.0 追加第四档 8 个函数（29 obligations / 29 functions），全部由 `control/` 真实调用（预算剩余/政策排序/政策单调/令牌扣减/成功回填/熔断判定/半开探测/有效冗余），证明已由 CI prove job 补齐（2026-12-11，GAP-16 关闭）。

## 6. 页面与演示

- `node scripts/check_pages.mjs`：**163 项 PASS**（结构 / 移动端导航 / 钩子 / 12 导出 / AIP 编解码、URN 格式、扇出去重、MCP 命名语义 / 版本与口径）。
- `playground` 导出 12 个非 raise 函数：`aip_make_envelope`、`aip_validate`、`aip_fanout_count`、`aip_fanout_detail`、`aip_next_seq`、`aip_envelope_meta`、`aip_protocol_flow`、`capability_report`、`discovery_match`、`identity_aic_check`、`route_resolve`、`tool_descriptor_check`。

### 0.2.1 页面测试报告整改（F1–F4）

| 编号 | 问题 | 修复 |
| --- | --- | --- |
| F1 | ≤960px 顶部导航整块消失 | 新增 `#nav-toggle` 汉堡按钮 + `.nav.open` 抽屉（`aria-expanded` / Escape / 点链接 / resize 关闭） |
| F2 | `Number(...)|0` 造成 int32 回绕与精度失真 | 移除 `|0`；`Number.isSafeInteger` + int32 范围前置校验；越界给出错误提示；页面标注「int32 演示范围」 |
| F3 | 空 URN / seq=0 被判合法 | `aip_make_envelope` 拒绝空 URN、seq ≤ 0、timestamp < 0；`aip_validate` 增加取值语义（非空 URN、seq > 0、timestamp ≥ 0） |
| F4 | 扇出 0 成员返回成功 | `aip_fanout_count` 空成员返回 **-2**；页面显示「空群组拒绝（与路由卡同口径）」 |

- 页检：131 → **141**（新增移动端导航 3 项、int32 提示 1 项、空 URN/seq=0/-2 语义 5 项等）。
- E2E：17 → **26**（新增 939px 窄屏导航 5 项 + 边界输入 3 项 + 修复恢复 1 项）。

### 0.2.2 第二轮页面测试报告整改（R1–R4）

| 编号 | 问题 | 修复 |
| --- | --- | --- |
| R1 | 元数据卡接受 seq=0，与校验卡口径不一致 | `aip_envelope_meta` 与 `aip_validate` 同口径（合法 URN、seq > 0、timestamp ≥ 0） |
| R2 | URN 仅校验非空，不校验格式 | 新增简化 URN 校验（`urn:` 前缀、≤256 字符、`[A-Za-z0-9._:-]`），覆盖编码 / 校验 / 流程 / 元数据 |
| R3 | 扇出计数不去重（与路由卡相反） | `aip_fanout_count` 按 URN 去重；新增 `aip_fanout_detail`（raw / unique / duplicates / members） |
| R4 | 工具名缺 MCP 命名规范 | `tool_descriptor_check` 校验 name `[A-Za-z0-9_-]{1,64}`、description 非空且 ≤1024 |
| R5 | 移动菜单浮层截图不可见（功能正常） | `z-index: 60` + 展开时关闭顶栏 `backdrop-filter`（合成层缓解）；命中测试与 aria 已由 E2E 验证，真机目视待用户 |

- 页检：141 → **159**；E2E：26 → **30**（非法 URN、meta seq=0、扇出去重、工具名规范）。
- 演示导出：11 → **12**（`aip_fanout_detail`）。

## 7. 结论

- 377/377（native）、332/332（js / wasm / wasm-gc）全绿；四目标 `--deny-warn` 零警告（2026-12-14）。 <!-- metrics:history 0.8.2 -->
- 覆盖率（0.8.2，逐包求和）：核心包 **2359/2450 = 96.3%**；`registry/scope.mbt` **12/12 = 100.0%**（0.8.2 起），`registry/assertion.mbt` **121/131（92.4% 口径见 metrics）**；变异 **85/85 KILLED**；29 条证明义务全部机器证明（CI prove job，2026-12-11）。 <!-- metrics:history 0.8.2 -->
- 历史口径：0.7.3 整仓 84.2%（2439/2895，含 92.4% 排除 playground）、0.6.1 分步 96.8%（2010/2076）、基线 91.8%（811/883）。<!-- metrics:history 0.7.3 -->
- 0.2.0 为纯增量版本（11 项新 API + 等价优化），无破坏性变更；0.3.0 含破坏性变更（`ToolDescriptor` 字段扩展、`RegistryEvent` 变体签名、`fanout` 发送者排除，见 CHANGELOG）；0.4.0 为全面加固版本（wire 严格性三分型、接收面校验、确定性输出、AIC 耗尽防护，均为加法或收紧，见 CHANGELOG）；0.5.0 新增 MQ 分发（`MqBroker`，含 1 处破坏性加法 `AipError::Mq`，见 [migration.md](migration.md) §8）与国密 sm 包（SM2/SM3/SM4，纯加法新包，native-only）；0.6.0 为控制回路增强层（`control/`，纯加法新包，**非 GB/Z 185 条文**，明确标注为受约束的工程增强层）。
