# 已知边界与缺口（真话台账）

> 维护者人工维护的诚实台账：记录已知缺口与平台边界，避免「宣传面与事实面漂移」。
> README 只描述能力；本文件描述边界。评审/集成前请先读此页。

## 平台与工具链

| 编号 | 描述 | 影响面 | 状态/规避 |
| --- | --- | --- | --- |
| GAP-1 | Windows 本地 `moon prove` 触发 moon 工具链 `\\?` mkdir 平台 bug（EACCES/EINVAL） | Windows 开发者本地跑 prove | **规避：CI prove job**（ubuntu + Z3）；本地 WSL 通道不可用（2026-12-03 实测：WSL moon 工具链已丢失）；待工具链修复 |
| GAP-2 | mTLS 双向客户端证书受 `@tls` API 限制 | transport_async 安全面 | 等效实现：对端证书 SHA-256 指纹钉扎（`peer_cert_fingerprint`） |
| GAP-5 | MoonBit `Compare for String` 为 shortlex（先长度后逐字符），`sort()` 不是字典序 | `urn_list` / `peer_urns` / `names` 的排序 | 文档明示 shortlex；需要字典序时自定义比较 |
| GAP-6 | 旧覆盖率「94.8%（78/1503）」分母不可复现 | 质量数字口径 | 已统一为 native 插桩点口径：**2010/2076 = 96.8%**（2026-12-08；基线 2026-11-24：811/883 = 91.8%） |
| GAP-7 | `moon info` 不覆盖 native-only 包：当前工具链（0.1.20261126）对 `supported_targets = "native"` 的包**完全不生成 `.mbti`**（2026-12-04 实测：删除 `transport_async` 的 `.mbti` 后重跑 `moon info` 未再生成，跨目标包 wire 则正常再生成）；`transport_async` 现存 `.mbti` 为旧工具链遗留 stub（仅 `package_id`，async API 缺失），`sm` 包无 `.mbti` | 下游阅读公开契约（transport_async / sm） | 以源码 doc 为准；核心不受影响；待工具链修复后补契约 |

## 功能边界

| 编号 | 描述 | 影响面 | 状态 |
| --- | --- | --- | --- |
| GAP-3 | 国密已以 sm 包交付（0.5.0，native-only，国标 KAT 验证）；MQ 分发（0.5.0）为 sans-I/O 队列模型（`aip/mq.mbt` `MqBroker`），真实 MQ 后端/传输接入属上层 | 185.6 生产部署 | sm 包 + MQ 模型均已交付（2026-12-03/04）；生产传输与后端接入属上层应用 |
| GAP-4 | 协议栈为库形态：不含协议端点服务、编码侧与 UI | 集成方预期 | 定位即库；服务端组装属上层应用 |
| GAP-8 | 审计事件为内存数组，进程退出即失 | 生产审计 | 持久化属上层职责 |
| GAP-9 | 覆盖率未覆盖的 66 个插桩点（2076-2010）集中在 `toolcall`（15）/`registry`（17）/`codec`（12）错误渲染分支、4 个已核实死分支（route 群组成员 None 臂、`AipContentMessage::from_json` 外层 "message" 臂、aip mock 生成器 panic 兜底、`aic_parse` 段数防御臂）与 0.5.0 新增 sm 包的 12 个防御分支（`sm2` 7：`bytes_lt` 长度不等臂等——调用点均固定 32 字节；`sm4` 5：前置校验后不可达的 `Err` 兜底臂等）（0.4.0 回填后自 94 收敛口径） | 覆盖率上限 | 0.6.0 实测 **96.8%（2010/2076）**（11 核心包含 sm/control），达成 ≥95% 目标（0.5.0-MQ：96.8%（1470/1519）；0.4.0：96.6%；0.3.0：93.2%；基线 91.8%）；剩余为深层错误渲染/防御分支，不影响已测语义 |
| GAP-10 | 演示层数字参数为 **int32 范围**（seq 1..2147483646 / timestamp 0..2147483647）；越界由页面与 playground 双侧拒绝，不回绕 | 浏览器演示数值边界 | 文案标注「int32 演示范围」；i64 语义由 `verify` 证明覆盖（0.2.1 修复 `|0` 截断） |
| GAP-11 | 演示层 URN 校验为 **RFC 8141 简化子集**（`urn:` 前缀、≤256、`[A-Za-z0-9._:-]`），不含完整 NSS 解析 | 演示输入校验强度 | 0.2.2 起编码/校验/流程/元数据四处统一；完整 URN 解析属上层应用 |
| GAP-12 | 185.1 五概念域 + FRAI-01~10 接口清单为**描述性架构**（标准概念模型/接口列举），非可类型化的协议构型——本库以十包协作落地功能实质，`arch.mbt` 仅承载上游衍生 3 枚举（ArchitectureMode/GlobalModelEntity/InterconnectRole）+ `stack_part` 门面；FRAI 接口清单不作类型建模、无逐条映射表 | 期望在 arch 找到 FRAI 类型级接口的读者 | 0.3.0 定性（2026-12-02 条款级审计 Top10 #10）；不改 arch.mbt（文档动作） |
| GAP-13 | 185.1「描述管理」方审核/更新/描述级注销流程未实现（注册表侧身份更新已于 0.3.0 按 185.3 §7.2 补齐，描述管理侧生命周期属 ACPs/描述管理系统职责） | 集成方的描述管理面 | 属上层应用（见 GAP-4 库形态）；0.3.0 补录 |
| GAP-14 | ~~185.3 §9 鉴别断言模型（过程凭证包/动态挑战）未实现~~ | 生产鉴权断言强度 | **0.6.1 已关闭，0.6.2 加强，0.6.3 接到会话门禁**：`registry/assertion.mbt` 落地三段式——`CAIVerifier` 过程凭证验证 → `AuthAssertion` 签发（规范串 + `AssertionSigner`，含主体/AIC/会话/nonce/iat/exp/epoch）→ `authorize_session` 会话授权衔接（签名 / 有效期 / 主体活性 / 世代 / 会话绑定 / nonce 单次），`lock`·`unlock`·`update`·`revoke`·`renew` 推进 `auth_epoch` 使旧断言立即失效；10 条黑盒测试 + 端到端演示。0.6.2 补上**库内真实签名**：`signer/Sm2AssertionSigner` 用 `sm` 的 SM2 产出/校验 64 字节签名（不再只有注入点），`examples/sm2_assertion` 与 `examples/echo_demo` 均改为真签名，要素/字段对照见 [`assertion-spec-map.md`](assertion-spec-map.md)。**动态挑战（challenge-response）**：0.7.0 起断言可绑定 `chal` 并在 `check_assertion(challenge~)` 强制比对（§9.2 a)2 的校验侧已落地）；**0.7.1 补上生成侧**：`registry/challenge.mbt` 的 `ChallengeBook` 把挑战值的生命周期入库——`ChallengeSource` 注入随机材料（库不内置 CSPRNG）、`issue` 产生 `chal:<hex>-<seq>`、`consume` 一次性消耗且校验 TTL 与**会话绑定**、`purge` 回收、三值 `ChallengeRejection`；传输与随机源本身仍归接入方（sans-I/O，与 GAP-2 同口径） |
| GAP-16 | 0.6.0 `control/` 第四档 8 条证明义务（预算剩余/政策排序/政策单调/令牌扣减/成功回填/熔断判定/半开探测/有效冗余）**尚未机器证明**——本地 WSL moon 工具链丢失（2026-12-03 实测），`moon prove` 无法本地执行 | 依赖「已证明 = 已使用」链条的读者 | 8 个函数均已由 `control/` 真实调用并有单测/属性测试覆盖；证明由 CI prove job 补齐（与 GAP-1 同口径），未证前不得宣称全部机器证明 |
| GAP-17 | `control/` 为**工程增强层，非 GB/Z 185 条文**：只提供判据与证据结构（控制卡审计/错误预算/重试预算/熔断/冗余独立性/证据包），**不做**组织治理、因果推断、真实执行器（限流/回滚/网关接线）；未覆盖 5 个防御分支（card 3、budget 2） | 期望「库 = 自动治理系统」的读者 | README/architecture/control-loop.md 均显式标注「非国标条文」；理论边界见融合框架 §9 与 control-loop.md §9 |
| GAP-18 | `control/` 的四项已登记边界（0.6.0 融合评审 17/20 的扣分点）：① `ControlDefect` 未建模“反馈操纵”（被控对象因控制动作改变行为，如限流引发用户重试）；② `audit` 不强制“至少一条可逆动作或人工接管覆盖”（`reversible` 仅标注）；③ `EvidencePack` 只判非空，无统一关联 ID（框架要求可查找/可关联/可重现/可审计）；④ L1—L5 成熟度不入库（属组织状态判据，库只提供 L3/L4 构件） | 期望“库内自带治理完备性”的读者 | 均登记为 FCR 候选（FCR-1/2/3），按“同类失败 ≥2 次才新增条款”的纪律暂不实施；详见 [fusion-review-0.6.0.md](fusion-review-0.6.0.md) §4/§10 |
| GAP-15 | message_id 双口径并存：协议层信封 `sender_urn#seq`（`aip/envelope.mbt`）与会话层 `session_id#seq`（`aip/session.mbt`）——两标识**有意不统一**（会话域标识保留会话关联，协议层单源为 `AipEnvelope::message_id`） | 解析 message_id 的消费方 | 0.3.0 补录（2026-12-02 审计 Top10 #9）；0.4.0 在 `AipSession::recv` 代码注释钉扎双口径定性；README FAQ「防重放契约」过度归因随 0.3.0 文档同步修正 |
| GAP-19 | ~~0.6.2 起全仓 coverage 汇总被工具链阻塞：`examples/echo_demo`（executable 主包）在插桩构建下产生重复 file id，`moon coverage report` 报 `conflicting trace metadata for file id …/examples/echo_demo$main`~~ | 覆盖率数字的可复跑性 | **0.7.1 已关闭**：把 `examples/echo_demo` 拆成 `examples/echo_demo_lib`（`pub fn run()`，普通库包）+ `examples/echo_demo`（只剩 `fn main` 调用），executable 主包不再被插桩两次；`moon coverage clean && moon test --target native --enable-coverage` 后 `moon coverage report -f summary` 一次跑通、不再报 stale counter，得到全仓 **2439/2895 = 84.2%**（352 例插桩）、排除 `playground`/`transport_async` 后 **2439/2639 = 92.4%**（2026-12-10） |
| GAP-21 | ~~审计日志非防篡改~~ | 生产审计可信度 | **0.7.0 已关闭**：新增 `registry/audit.mbt` 哈希链——每条记录 `mac = H(prev ‖ seq ‖ body)`，创世锚固定，`AuditChain::first_tampered` 能定位被改/被换序的位置，`head()` 可对外锚定（第三方只记一个摘要即可验证整链）；摘要算法以 `EventDigest` trait 注入，SM3 实现 `signer/Sm3EventDigest`（对齐 GB/T 32905 `abc` 向量），`registry` 侧保持可跨 target 编译。**边界**：链本身不解决「日志被整体重写并重建链」——那需要把 `head()` 定期外锚（时间戳/另一系统），属部署侧动作，已写入 §9 边界 |
| GAP-22 | ~~授权范围（scope）与委托链（delegator chain）未建模~~ | 细粒度授权与代理场景 | **0.7.0 已关闭**：① `AuthAssertion` 携带 `scope`（规范串升 `@3`，`scope=` 参与签名），`check_assertion(scope~)` 按 `scope_covers` 判定「请求 ⊆ 授予」，越界返回 `ScopeDenied`；② 新增 `registry/delegation.mbt`：`issue_delegation` 签发逐跳签名委托，`verify_delegation_chain` 校验根匹配、链路连续、逐跳验签与自洽、时效、**范围只能收窄**（放大返回 `ScopeEscalation`），成功返回有效范围；③ 挑战-应答（§9.2 a)2）落为断言 `chal` 绑定，`check_assertion(challenge~)` 逐字比对，不匹配/未提供即 `ChallengeMismatch`（fail-closed）。**边界**：挑战值的生成与传输仍由接入方（sans-I/O，与 GAP-2 同口径）；委托链的「谁可信为根」由调用方给出 root 字符串 |
| GAP-23 | ~~X.509 信任链只有「锚集合」没有实机验证~~ | 185.3 §9.2 b)1) 生产鉴权强度 | **0.7.1 已关闭**：新增 `examples/x509_anchor`——`moonbitstack/mooncred@0.9.0` 的 `x509::self_signed` 用 P-256 私钥（`moonseed::Replay` 确定性种子，可复现）真生成自签根证书 DER，`Roots::new(certs=[der])` + `x509::verify` 验链得 path=2（叶 + 根锚），过期时间 `now=2100000000L` 被拒；证书 CN `urn:agent:root:ca` 作为 `iss` 注入 `check_assertion(trusted_issuers=[cn])` 得 `Ok`，换成 `urn:agent:root:other` 得 `Err(UntrustedIssuer)`。**边界**：证书解析/链验/策略在生态库（Apache-2.0），库内只负责信任锚判定与断言 `iss` 绑定；示例为 native-only |
| GAP-25 | ~~`transport_async` 的 `async fn` 行在插桩构建下 0 命中（旧测试块不能 await）~~ | 安全层测试真实性 | **0.7.2 已关闭**：新工具链支持 `async test`，补 `transport_e2e_test.mbt`（TCP 回环 3 条）与 `examples/tls_loopback`（TLS 真握手 6 条：正常往返 + 非 TLS 对端 / 握手后关闭 / 不读就硬关 四条错误注入）；`mtls.mbt` 30/33、`transport.mbt` 28/53，全仓覆盖不再需要排除该包 |
| GAP-26 | `TlsTcpChannel::close` 丢弃 TLS 写缓冲：发完最后一帧立刻 hard close，对端 `recv_env` 永久阻塞 | 互联模式收尾可靠性 | **0.7.2 已关闭**：TLS 回环复现该阻塞后新增 `TlsTcpChannel::shutdown`（先 `Tls::shutdown` 刷 close_notify 再释放），`close` 保留为硬关闭并在 doc 注释标注适用场景 |
| GAP-27 | ~~`examples/tls_loopback` 并行用例共用 `tls_lo_cert.pem` / `tls_lo_key.pem`，读方可能读到半写文件 → 服务端握手失败、客户端无超时永久等待（CI job 挂住）~~ | 测试可信度 | **0.7.3 已关闭**：夹具改为按用例 tag 生成独立 PEM（`lo_cert(tag)` / `lo_key(tag)`），客户端握手加 `@async.with_timeout(8000)` 硬超时；Linux 连跑 3 轮 6/6、全量 352/352，CI 11/11 |
| GAP-24 | 依赖面扩张：为 X.509 引入 `moonbitstack/mooncred@0.9.0`（连带 `moonseed@0.2.2`、`mooncrypt@0.5.3`、`moonjson`/`moonzip`/`moondate`/`moonbase`/`moonknob`、`moonbitlang/x`） | 供应链与 CI 时长 | 只在 `examples/x509_anchor`（native-only 示例）使用，核心库（`aip`/`registry`/`discovery`/`signer`/`sm`）不依赖它们；CI 会多拉 7 个包、native 构建时间上浮，已接受并记录。许可证 Apache-2.0，与 MIT 兼容，`check_licensing` 27/27 通过 |
| GAP-20 | 侧信道与密钥托管：`sm` 的 SM2/SM3 是纯 MoonBit 自实现，**未做常量时间实现/掩码防护，未过国密认证**；库不保存私钥（`Sm2AssertionSigner` 由调用方注入 `sk` 与随机源） | 生产密钥安全性 | 明示边界，不在本版范围。答辩口径：算法正确性以 GB/T 32918 测试向量对齐，生产需 KMS/HSM + CSPRNG，见 `SECURITY.md` |

## 测试口径

- 测试：**native 352/352**；**js / wasm / wasm-gc 各 311/311**（差额 41 = 352 − 311，全部来自 native-only 包：`transport_async` 10、`examples/tls_loopback` 3、`sm` 15、`signer` 3、`examples/sm2_assertion` 4、`examples/x509_anchor` 2；Windows 实测 348，差 1 为 `#cfg` 跳过的 TLS 握手用例）。2026-12-10 实测。
- 覆盖率：**2439/2895 = 84.2%**（全仓，`moon coverage report -f summary`，2026-12-10，352 例插桩；GAP-19 的重复 file id 冲突已随 `echo_demo` 拆分消除，汇总可一次复跑）；排除 `playground`（0/256，交互演示不进测试）后 **2439/2639 = 92.4%**；`registry/assertion.mbt` **106/117 = 90.6%**、`registry/audit.mbt` 21/22、`registry/delegation.mbt` 26/32、`registry/challenge.mbt` 100%（未出现在未覆盖清单）、`examples/x509_anchor` 27/40（演示分支）。**0.7.2 起不再排除 `transport_async`**：`transport_async/mtls.mbt` 0/29 → **30/33**、`transport_async/transport.mbt` 13/53 → **28/53**、新包 `examples/tls_loopback` **23/29**（口径：Ubuntu 24.04 / WSL，与 CI runner 同构；Windows 同口径 2391/2891 = 82.7%，差在 TLS 握手用例被 `#cfg` 跳过、`tls_loopback` 的 25 个点未执行）。
- 变异：**65/65 KILLED**（0.7.0 新增 M52–M55：iss/aud 绑定关闭 / 规范串不升 @2 / 自洽校验关闭 / 鉴别结果值被改；M56–M62：范围覆盖关闭 / 挑战绑定关闭 / 信任锚关闭 / 审计链重算关闭 / 委托范围单调性关闭 / 委托链路连续性关闭 / 委托时效关闭；0.7.1 新增 M63–M65：挑战成功后不删除 / 挑战 TTL 不检 / 挑战会话绑定不检）（`scripts/mutation_test.mbtx`；0.6.1 新增 M40–M47 覆盖 §9 断言：凭证过期 / ttl 边界 / nonce 递增 / 有效期边界 / epoch / nonce 消耗 / 签名 / 活性；判据仍为显式 `moon test --target native`——本工具链裸 `moon test` 默认便携目标、不含 native-only 包，2026-12-04 实测陷阱修复）。
- 基准（2026-12-03，native release）：dispatch 113.76ns / registry_lookup 70.75ns / envelope 往返 1.96µs / find_by_capability 103.63µs（1000 节点 × 8 需求）。
- 证明：**29 obligations / 22 verified functions**（前 20：2026-11-19，WSL + Z3 4.8.12；第 21 条 MQ 容量义务与 0.6.0 新增 8 条控制回路义务待 CI prove job，GAP-1）。
- 页面：`node scripts/check_pages.mjs` **162 项 PASS**；CDP 真实浏览器 E2E **30 项 PASS**（含 939px 窄屏导航、int32 越界、非法 URN、meta seq=0、扇出去重、工具名规范）。
