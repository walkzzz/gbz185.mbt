# 安全说明（gbz185.mbt 0.15.1）

> 状态：【现行 · 0.15.1】｜责任：walkzzz｜数字口径：docs/metrics.json（`node scripts/check_docs.mjs` 校验）


## 1. 威胁模型

| 威胁 | 面 | 现有防护 |
| --- | --- | --- |
| 报文重放 | 185.6 交互 | 每发送者单调序号；`verify.inbox_advance`（Z3 证明）在 `receive` 真实裁决 |
| 序号回退/溢出 | 185.3 分配 / 185.6 接收 | `verify.next_seq` 严格递增证明；`clamp_i64` 硬边界；`inbox_update` 单调不变量 |
| 身份冒充 | 185.2 / 185.3 | AIC 结构校验；注册中心分配 AIC；`AipProtocol::handle_register_response` 对响应分配或沿用的 AIC 做结构校验，空串/畸形 AIC 拒绝激活（fail-closed，变异 M132）；凭证校验 `CAIVerifier` 注入；`register` / `update` / `renew` / `authenticate` / `issue_assertion` 五处均要求「答复主体 == 本条目 URN」 |
| 断言重放 | 185.3 §9.2 | nonce 单次消耗；清理判据按 `expires_at < now - skew`，容忍窗口内不回收已用 nonce（0.8.2 修复） |
| 注销后旧断言复活 | 185.3 生命周期 | 逐 URN 墓碑 `epoch_tombstones`：`unregister` 只写本 URN（取其 `auth_epoch`），重注册取「墓碑 + 1」，旧世代断言判 `StaleEpoch`；注销别的主体不影响本主体（0.8.2 修复） |
| 授权范围越权 | 185.3 §9.2 b)3/b)4 | `scope_subset` fail-closed：子集合 `"*"` 必须父集合也显式 `"*"`；断言/会话/委托三处共用同一代数；256 组穷举回归 + 变异点 M68 |
| 委托链签名主体错位 | 185.3 §9.2 b)3/b)4 | `verify_delegation_chain_bound` 逐跳按 `delegator` URN 向 `DelegationKeyRing` 取验签器；无该主体密钥判 `UnknownDelegator`（fail-closed），签名不符判 `DelegationBadSignature`；变异点 M71 / M72（0.9.0） |
| 凭证泄露/过期 | 185.3 生命周期 | 有效期 `expires_at` + `renew`；过期鉴权失败并记 `AuthenticationDenied`；0.15.1 第六轮加固：缺时钟（`now <= 0`）与过期同判（`expiry_clock_rejected`，认证/续期/断言三处统一） |
| 资源耗尽 | 注册表 / 工具表 / AIP 协议状态 | `max_entries`（默认 1024）/ `max_tools`（默认 256）容量防护；`verify.register_within_capacity`。0.15.0 第二轮加固：`AipProtocol` 对端目录与发送者水位表各上限 1024（超限丢弃新对端 / 拒绝新发送者，空 URN 忽略），避免发现响应或外部信封无限扩张 Map；0.15.0 第三轮加固：`MqBroker` 队列表上限 `max_queues`（默认 1024，publish/requeue 拒绝新收件人、fanout 原子预检）、`receive` 拒绝空发送者 URN、注册响应校验 AIC；0.15.0 第四轮测试系统加固：注册表 ACS 快照隔离、断言/委托 scope 与发布变更清单快照拷贝、会话空标识与 MCP 空 server 拒绝、证据包空白/重复项拒绝、预算数值饱和；0.15.0 第五轮加固：挑战非正 TTL fail-closed、空会话授权拒绝、审计链快照拷贝、路由/委托空标识边界；0.15.1 第六轮加固：注册序列号失败回滚与分配区间耗尽预检、断言序列饱和、控制卡/工具描述符空白字段拒绝、空会话负到期拒绝、裸群组前缀派发拒绝；变异 M129–M170 |
| 传输窃听/中间人 | transport_async | TLS + 对端证书 SHA-256 指纹钉扎（`peer_cert_fingerprint`） |
| JS 精度漂移 / 畸形数值 | wire 数字字段 | Int64 → `Json::number(to_double())` 显式转换；`verify.in_js_safe_domain`（2^53）。0.15.0 第二轮加固：`reject_unsafe_integer` 在窄化前拒绝 NaN / ±Inf / `|n| ≥ 2^53`，不再让 `Double.to_int64()` 饱和或把 NaN 变 0；变异 M127 |
| wire 格式注入 | 185.6 / 185.7 编解码 | 0.4.0 起字段级严格校验：整型三分型、标准字段对象严格校验（`json_object_field_strict`）、信封 `seq ≥ 1`、`AipSession::recv` 版本 guard；非法形态以字段级错误拒绝。0.15.0 加固：`json_string_field` 类型错报 `BadType`、`json_bool_field` 缺失报 `MissingField`；发布模块 Int32 序号做范围检查再窄化（越界 `BadValue`，不静默截断） |
| 规范串注入/歧义 | 185.3 §9 断言与委托 | 0.15.0 加固：断言/委托自由文本字段转义反斜杠与 CR/LF，范围元素额外转义逗号后再拼接，保证签名覆盖串单射；普通值字节不变（兼容 `@1`–`@4` 与 `delegation@1`）；变异点 M119–M121 |
| 发布证书存储键碰撞 | 185.4 §7 a) | 0.15.0 加固：证书按长度前缀键存储，`("urn:a","b@v")` 与 `("urn:a@b","v")` 不再共享槽位；变异点 M125 |
| 挑战随机源退化 | 185.3 §9.2 a)2) | 0.15.0 加固：`ChallengeBook::issue` 对不足 16 字节的材料标记条目不可用，`consume` 一律 `ChallengeExpired`、`purge` 回收；变异点 M126 |
| 空输入进程中止 | wire 公共辅助 / 解码入口 | 0.15.0 第二轮加固：`seed32_bytes("")` 显式返回 32 个 0 字节，不再对空数组取模触发 SIGFPE；`json_int64_field` / `json_optional_int64` 先过安全整数域守卫再窄化；变异 M127 / M128 |

## 2. 信任边界

- **协议核心**不含秘密：不读环境变量、不持私钥、不做 I/O；密钥与凭证由调用方通过 `CAIVerifier` 注入。
- **传输扩展**独立成包（native-only），核心不依赖其安全实现；证书指纹校验由调用方在连接期比较。
- **工具调用**执行函数由调用方注入；库只负责查找、分发与审计日志，不执行沙箱策略。

## 3. 已知安全边界（真话）

- mTLS 双向客户端证书受 `@tls` API 限制，以对端指纹钉扎**等效**实现，不等同于完整双向证书链校验（GAP-2）。
- MQ 分发与国密套件（SM2/SM3/SM4）未实现（GAP-3），互联生产部署需上层补齐。
- 审计事件为内存数组，进程退出即失；持久化审计属上层职责。
- `transport_async` 的 async API 未出现在 `.mbti` 契约（工具链限制），使用前请阅读源码文档。
- **空请求不限制范围**：`check_assertion` / `authorize_session` 的 `scope~` 传空数组时不做覆盖判定（沿用 GB/Z 185.3 的「未声明」语义）。资源侧调用必须显式传所需能力；本库不替调用方推断。
- **时钟偏移 `skew` 由调用方注入**：过大的容忍窗口会延长过期断言的可用期；用例只保证「容忍有上界」与「过期仍会被拒」，不限制注入值。nonce 清理判据已同步扣减 `skew`，因此窗口大小只影响可用期，不再引入重放面。
- **世代墓碑逐 URN 记录**：`epoch_tombstones` 只记本 URN 上次注销时的 epoch，重新注册取「墓碑 + 1」（饱和于 `2147483647`，该值被判 `StaleEpoch`）；注销别的 URN 不影响本 URN 的世代。饱和后该 URN 无法再鉴权——fail-closed，不是绕过路径。
- **未携带 `cai_ref` 的节点默认不做凭证校验**：`register` / `register_with_validity` 的 `require_credential~ = true` 会把无凭证注册判 `CredentialDenied`；默认 `false` 保留向后兼容。`update` 不允许把已登记的凭证绑定清空（0.8.2 起），否则「先带证注册、再剥证续期」可绕过鉴权。
- **委托链两条路径，语义不同**：`verify_delegation_chain_bound`（推荐）逐跳向 `DelegationKeyRing` 要「这个 `delegator` 的验签器」，无密钥判 `UnknownDelegator`——每跳签名主体被绑定；`verify_delegation_chain`（兼容）仍用一个 `&AssertionSigner` 验所有跳，只保证「签名对这把钥匙有效」，**不做主体绑定**，跨信任域请改用 bound 版本。两条路径都支持 `root_scope~`：传非空时首跳必须是「调用方认定的根范围」的子集（挡自封根）。根的信任锚（root 真实持有什么、其公钥是否可信）始终由调用方给定——库是 sans-I/O 协议层，不内含 PKI。
- **`AipProtocol::receive` 不做授权判定**：授权只在 `AipSession::recv_authorized` 这一层；直接调用协议层 receive 视为已完成鉴权。`json_int64_field` 对非整值、NaN/±Inf 与 `|n| ≥ 2^53` 一律按 `BadType(key, "integer")` 拒绝（与 `verify.in_js_safe_domain` 同边界）。

## 4. 依赖与供应链

- 核心包零 mooncakes 依赖（仅 MoonBit core）；
- `transport_async` 依赖 `moonbitlang/async`、`cc06b/mooncry`，版本在 `moon.mod` 钉扎；
- 第三方组件与许可证见 [`THIRD_PARTY_NOTICES.md`](../THIRD_PARTY_NOTICES.md)。

## 5. 漏洞报告

请按 [`SECURITY.md`](../SECURITY.md) 的私密渠道报告；请勿在公开 issue 中披露可利用细节。建议附最小复现（输入 JSON / 调用序列）与影响面判断。

