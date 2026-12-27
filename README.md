# gbz185.mbt

<p align="left">
  <a href="https://github.com/walkzzz/gbz185.mbt/actions/workflows/ci.yml"><img alt="CI" src="https://github.com/walkzzz/gbz185.mbt/actions/workflows/ci.yml/badge.svg"></a>
  <a href="https://github.com/walkzzz/gbz185.mbt/blob/main/LICENSE"><img alt="License" src="https://img.shields.io/badge/license-MIT-blue.svg"></a>
  <a href="https://mooncakes.io/docs/walkzzz/gbz185.mbt"><img alt="version" src="https://img.shields.io/badge/version-0.15.3-blueviolet"></a>
  <img alt="MoonBit" src="https://img.shields.io/badge/MoonBit-%E6%9C%88%E5%85%94-purple">
  <img alt="Tests" src="https://img.shields.io/badge/tests-538%20native%20%C2%B7%20480%C3%973-brightgreen">
  <img alt="Prove" src="https://img.shields.io/badge/moon%20prove-29%20obligations-blue">
  <img alt="Mutation" src="https://img.shields.io/badge/mutation-174%2F174%20KILLED-success">
  <img alt="Targets" src="https://img.shields.io/badge/targets-native%7Cjs%7Cwasm%7Cwasm--gc-orange">
  <img alt="Standard" src="https://img.shields.io/badge/GB%2FZ%20185--2026-%E6%99%BA%E8%83%BD%E4%BD%93%E4%BA%92%E8%81%94-red">
</p>

**简体中文（默认）** · [English](#english)

**目录**：[协议栈总览](#协议栈总览) · [环境要求](#环境要求) · [安装](#安装) · [快速开始](#快速开始可直接跑通) · [可运行示例](#可运行示例仓库内四条命令) · [从零复现](#从零复现) · [API 速览](#api-速览) · [质量门禁](#质量门禁) · [能力与边界](#能力与边界) · [FAQ](#常见问题--faq) · [文档](#文档) · [许可证](#许可证)

---

MoonBit 实现的 **GB/Z 185-2026《人工智能 智能体互联》国家标准指导性技术文件协议栈**（第 1-7 部分），从 agentskills 运行时移植项目中抽取的独立、可复用协议资产。零第三方运行时依赖（核心包仅依赖 MoonBit 核心库），四目标编译（native/js/wasm/wasm-gc）。

## 协议栈总览

```
             GB/Z 185-2026 协议栈（自上而下调用）
 ──────────────────────────────────────────────────────
  GB/Z 185.7   tooling/      ToolDescriptor 单源模型 · ToolRegistry
  GB/Z 185.6   aip/          AIP 信封 · 会话 · 群组路由 · MQ 分发 · FakeTransport
  GB/Z 185.5   discovery/    ADP 发现 · AgentNode · match_nodes
  GB/Z 185.4   capability/   ACS 能力集 · covers 覆盖判断
  GB/Z 185.3   registry/     ATR 注册表 · 鉴权 · 生命周期 · 审计
  GB/Z 185.2   identity/     AIC 身份码逐字符校验
  GB/Z 185.1   (根包)        arch 双模式 · 全局模型 · 互联角色
 ──────────────────────────────────────────────────────
  公共层       wire/         ProtocolError 特征 · JSON 编解码
               transport_async/   TCP NDJSON · TLS 指纹钉扎
               verify/       moon prove 形式化验证（Z3）
  增强层       control/      三层回路 · 控制卡 · 错误预算 · 重试熔断 · 证据包
```

| 部分 | 包 | 内容 | 状态 |
| --- | --- | --- | --- |
| GB/Z 185.1 | `arch.mbt`（根包） | 总体架构：双模式（本地/互联）、全局模型（agents/agent_skills/agent_messages/agent_tasks/sessions）、互联角色定义 | ✅ |
| GB/Z 185.2 | `identity/` | 身份码 **AIC**（Agent Identity Code）点分编码结构与校验（0-9 + A~Z 大小写不敏感）、标准形态五组件解析 `aic_parse`（前缀 `1.2.156.3088`）、CAI 凭证引用、`identity_status`（none/active/locked/revoked） | ✅ |
| GB/Z 185.3 | `registry/` | 身份管理 **ATR**（Agent Token Registry）：注册（AIC 分配）、凭证、鉴权（CAIVerifier 注入）、生命周期（lock/unlock/revoke，原因代码）、身份更新（AIC 不变）、注销；**§9 身份鉴别断言**三段式（过程凭证验证 → 断言签发 → 会话授权衔接）；0.7.0 加 `scope` 授权范围、`chal` 挑战绑定、`delegation` 委托链（逐跳验签、范围只能收窄）、`trusted_issuers` 信任锚与 SM3 审计哈希链；0.8.0 起 `CAIVerifier::verify(cai_ref, subject_urn)` 返回凭证主体/签发者/指纹，主体不符即拒，指纹进断言 `@4` 的 `cred=`，换凭证即 `CredentialMismatch`；要素/字段对照见 [docs/assertion-spec-map.md](docs/assertion-spec-map.md) | ✅ |
| GB/Z 185.4 | `capability/` | 智能体描述 **ACS**（Agent Capability Statement）：能力元数据、输入输出类型、约束（constraints）、匹配原语；`AgentDescription`（表 1 全 15 属性）/ `AgentSkill`（表 2）+ 严格 wire codec | ✅ |
| GB/Z 185.5 | `discovery/` | 智能体发现 **ADP**（Agent Discovery Protocol）：检索、能力匹配、`discoverable` 可见性过滤、`DiscoveryFilter` 多维发现条件（描述/名称/身份码） | ✅ |
| GB/Z 185.6 | `aip/` | 智能体交互 **AIP**（Agent Interconnection Protocol）：报文信封、单调序号防重放、群组 URN 路由（扇出排除发送者）、内容平面（表 2-5 数据/消息/任务/会话）、MQ 分发（`MqBroker` sans-I/O 队列：FIFO / 容量背压 / 死信 / 扇出原子入队）、FakeTransport（sans-I/O） | ✅（国密为 0.5.0 候选） |
| GB/Z 185.7 | `tooling/` | 智能体工具调用：`ToolDescriptor` 单源模型（表 1 六属性）、表 2-6 消息格式类型 + wire codec、调用流程、绑定契约（ToolCallable） | ✅ |
| 增强层 | `control/` | 控制回路（**非国标条文**）：控制卡审计四档（对应可建模/可验证/仅可启发三分类）· 三层回路 · SLO 错误预算 · 重试预算/熔断 · 冗余独立性 · 证据包 | ✅ |

公共层：`wire/`（**ProtocolError** 统一错误特征 + JSON 编解码工具 + 信封常量）、`transport_async/`（传输扩展：TCP NDJSON + TLS 对端指纹钉扎）、`signer/`（§9 断言完整性：`Sm2AssertionSigner` 把 `AssertionSigner` 接到 `sm` 的 SM2，`mac` = 64 字节签名的 hex，native-only）、`verify/`（`proof_enabled` 形式化验证：**29 个验证函数 / 29 条证明义务**（全部由 CI prove job 机器证明，2026-12-11）——防重放链、钳制防护、ATR 状态机核、跨机组合、容量防护、JS 精度安全域）。控制回路增强层 `control/`（非国标条文）见 [docs/control-loop.md](docs/control-loop.md)。

## 在线演示（浏览器内 AIP 编解码）

**<https://walkzzz.github.io/gbz185.mbt/>**（启用 Pages 后）—— 信封编码/校验、元数据、群组扇出、序号推进、AIP 完整流程、能力匹配、发现过滤、AIC 校验、路由解析与工具描述；全部由编译到 JavaScript 的同一份 MoonBit 实现实时完成（`playground/` 导出层 12 个函数，`docs/` 页面）。

- 本地预览：`node scripts/serve_pages.mjs` → <http://127.0.0.1:8080/>
- 启用 GitHub Pages（维护者一次性）：Settings → Pages → Source = *Deploy from a branch* → `main` / `/docs`（`docs/playground.js` 已入库，零构建）；或 Actions 模式并运行 `gh workflow run pages.yml -R walkzzz/gbz185.mbt`。

## 环境要求

| 项 | 要求 | 本文实测 |
| --- | --- | --- |
| 编译器 | **`moonc` ≥ 1.0.0-rc3** | `v1.0.0-rc3+59b6157b9`（2026-12-22 构建） |
| 构建工具 | `moon`（随工具链分发） | `0.1.20261218 (6ec65ea)` |
| 目标后端 | `native` / `js` / `wasm` / `wasm-gc` | 四目标全绿（见「质量门禁」） |
| 系统依赖 | 无。依赖由 `moon` 自动拉取（`moonbitlang/async`、`cc06b/mooncry`、`moonbitstack/mooncred` 等） | 干净克隆仅需 `moon check` 即可 |

升级工具链：`moon version --all` 查看当前版本，`moon upgrade` 升级；本仓库 CI 始终跟最新稳定版（浮动工具链的适配记录见 [docs/known-gaps.md](docs/known-gaps.md) 的 GAP-49）。

## 安装

```bash
moon add walkzzz/gbz185.mbt
moon update
```

## 快速开始（可直接跑通）

建一个空模块，粘贴以下两个文件后 `moon run . --target native`。

`moon.pkg`：

```
import {
  "walkzzz/gbz185.mbt/aip",
  "walkzzz/gbz185.mbt/discovery",
  "walkzzz/gbz185.mbt/identity",
}

pkgtype(kind: "executable")

supported_targets = "native"
```

`main.mbt`：

```moonbit
fn main {
  // GB/Z 185.5：构造智能体节点（AGENTS.md frontmatter 字段映射）
  let node = @discovery.AgentNode::from_frontmatter(
    "urn:agent:probe:node-1", "验收探针", @identity.Active, true,
    ["skill:demo"], ["text"], ["text"],
  )
  let proto = @aip.AipProtocol::new(node)

  // GB/Z 185.6：交互 —— 群组 URN 直通分发，单调序号（seq 从 1 起）防重放
  let env = @aip.AipProtocol::dispatch(
    proto, @aip.Event, "urn:agent:group:ops", ("hello" : Json),
  )
  println("seq=\{env.seq} to=\{env.recipient_urn} id=\{@aip.AipEnvelope::message_id(env)}")
  println("json=\{@aip.AipEnvelope::to_json(env).stringify()}")
}
```

实测输出（2026-12-27，`moonc v1.0.0-rc3`，消费 mooncakes 上的 `0.15.2`）：

```
seq=1 to=urn:agent:group:ops id=urn:agent:probe:node-1#1
json={"envelope_version":"1","protocol":"aip","sender_urn":"urn:agent:probe:node-1","recipient_urn":"urn:agent:group:ops","seq":1,"timestamp":0,"kind":"event","payload":"hello"}
```

两点约定，先看能省一轮排查：

- **身份须为 `Active` 才能收发**：`NoIdentity` / `Locked` / `Revoked` 节点调 `dispatch` 会中止并提示先注册（注册与凭证校验见「API 速览」的 `TokenRegistry`，需注入 `CAIVerifier`）。上面为了独立跑通直接用 `@identity.Active`。
- **`timestamp` 是调用方给的**：库不自带时钟，示例里为 0；生产路径一律显式传 `now`，缺时钟的判定一律 fail-closed。

## 可运行示例（仓库内，四条命令）

| 命令 | 看到什么 |
| --- | --- |
| `moon run examples/echo_demo --target native` | 端到端演示：`Replay rejected: true` / `Tampered claims rejected: true` / `Guarded chain: authorized=true recv=true revoked_rejects=true` / `Session messages: 1` |
| `moon test examples/sm2_assertion --target native` | SM2 真签名断言（`Total tests: 5, passed: 5`） |
| `moon test examples/x509_anchor --target native` | X.509 两段链（自签根 → 叶）（`Total tests: 8, passed: 8`） |
| `moon test examples/tls_loopback --target native` | TLS 回环与错误路径（Linux/macOS 6 条；Windows 3 条，另 3 条带 `#cfg(not(platform="windows"))`） |

浏览器版（同一份 MoonBit 编译到 JavaScript）：`node scripts/serve_pages.mjs` → <http://127.0.0.1:8080/>，或线上页 <https://walkzzz.github.io/gbz185.mbt/>。

## 从零复现

```bash
git clone https://github.com/walkzzz/gbz185.mbt.git
cd gbz185.mbt
moon check --target all --warn-list +73 --deny-warn   # 首次会自动拉取依赖
moon test --target native
moon run examples/echo_demo --target native
```

实测耗时（2026-12-27，Windows 11 + `moonc v1.0.0-rc3`）：**依赖与编译器缓存已热时全流程 38 秒**；空缓存首次约十几分钟（逐分钟记录见 [docs/coldread-20261224.md](docs/coldread-20261224.md)）。平台口径：`moon test --target native` 在 Linux/macOS 报 `Total tests: 538`，Windows 报 `535`——差额是 3 条 Windows 上不参与编译的 TLS 用例，不是缺失或跳过。

## API 速览

| 任务 | 入口 |
| --- | --- |
| 身份码校验（185.2） | `@identity.aic_validate` · `aic_parse`（标准形态五组件） · `AgentIdentity::from_json` · `IdentityStatus::is_active` |
| 注册 / 鉴权 / 生命周期（185.3） | `@registry.TokenRegistry::register` → `authenticate` → `lock / unlock / revoke / renew` · `update`（AIC 不变） |
| 注册表查询 | `@registry.TokenRegistry::is_registered` · `urn_list` · `find_by_capability`（去重 + 长度剪枝） |
| 能力描述与覆盖判断（185.4） | `@capability.AgentCapabilitySet::covers` · `covers_any` · `missing` · `count` · `AgentDescription` / `AgentSkill`（表 1/2 wire codec） |
| 智能体发现与匹配（185.5） | `@discovery.AgentNode::from_frontmatter` · `AgentNode::matches` · `match_nodes` · `DiscoveryFilter`（描述/名称/身份码可选维度） |
| 交互收发（185.6） | `@aip.AipProtocol::dispatch / receive` · `is_registered` · `outbox_seq` · `inbox_watermark` · `peer_urns` · `AipContentMessage` / `AipTask` / `AipSessionInfo`（表 3/4/5） |
| 群组路由与扇出 | `@aip.RouteTable::add_group` · `resolve` · `is_member` · `fanout`（排除发送者） |
| MQ 分发（185.6 互联面） | `@aip.MqBroker::new` · `publish` / `front` / `pop_next` · `requeue` · `dead_letter` · `publish_fanout`（原子容量预检） · `queue_urns` / `pending_count` / `total_pending` |
| 信封 JSON 编解码 | `@aip.AipEnvelope::to_json / from_json` · `message_id`（`sender#seq` 单源） |
| 工具单源模型（185.7） | `@tooling.ToolDescriptor::validate` · `ToolRegistry::invoke_tool` · `is_registered` · `names` · `to_mcp_entry` · `ToolDescription` / `ToolInvokeRequest` / `ToolInvokeResult`（表 1-6 wire codec） |
| 统一错误契约 | `@wire.ProtocolError` 特征（全栈 suberror 分型） |
| 传输扩展 | `@transport_async.TcpChannel` · `TlsTcpChannel` · `ndjson_encode / ndjson_decode` |
| 形式化验证 | `@verify.clamp_i64 / next_seq / inbox_advance` |
| 控制回路（增强层） | `@control.ControlCard::audit` · `ControlTier::of_window_seconds` · `ErrorBudget::policy` · `RetryBudget::allow_retry` · `CircuitBreaker::allow` · `common_causes` · `EvidencePack::missing` |

## 质量门禁

| 门禁 | 结果 |
| --- | --- |
| `moon check --target all --warn-list +73 --deny-warn` | 四目标零警告 |
| `moon test --target native` | **538/538 全绿（2026-12-24 实测）**；js / wasm / wasm-gc 各 **480/480**（差额 58 全部来自 native-only 包：`transport_async` / `sm` / `signer` / examples；黑盒/白盒/Fake Transport/quickcheck 属性/小模型 mock 消费，seed 固定可复现）。Windows 本地报 `Total tests: 535`——3 条 TLS 用例带 `#cfg(not(platform="windows"))`（Windows 的 schannel 只收 PKCS#12），差额就这 3 条，不是跳过或缺失 |
| 形式化验证 | `verify/` 包 `proof_enabled`——**29 条证明义务（29 个验证函数）**：全部由 CI prove job 机器证明（Z3；`moon prove` 报 `29 goals proved` / `1 of 1 packages proved`，2026-12-11，run 48768279906），含 MQ 容量义务 `mq_publish_within_capacity` 与 0.6.0 第四档 8 条控制回路义务——防重放、钳制、预算、熔断均由证明覆盖 |
| 覆盖率 | 核心包 **3168/3180 = 99.6%**（`moon coverage report -f full_summary` + 显式 trace 列表，2026-12-24，538 例插桩；逐包报告求和（`node scripts/coverage.mjs`，含 native-only 的 `sm`/`signer`；GAP-19 已由逐包口径绕开））；`registry/assertion.mbt` **147/147（100.0%）**；`playground` 为交互演示，不计入插桩口径。唯一数字来源 [docs/metrics.json](docs/metrics.json) |
| 变异测试 | **174/174 KILLED**（击杀率 100%；0.15.1 第六轮加固新增 M163–M170：失败注册回滚序列号与分配区间耗尽短路、注册 AIC 冲突回滚、断言序列饱和拒绝、凭证缺时钟过期拒绝（认证/续期/断言）、控制卡空白声明与工具描述空白字段拒绝、空会话授权（空标识/负到期）拒绝、裸群组前缀派发拒绝；0.15.1 新增 M159–M162：`admit` 的 AIC 唯一性比对反转、35 进制偏移丢失、`register_with_aic` 形态守卫移除、分配路径自检移除；0.15.0 第五轮加固新增 M151–M158：挑战非正 TTL、空会话授权、审计链快照与路由/委托空标识边界；0.15.0 第四轮测试系统加固新增 M136–M150：快照隔离、会话空标识、MCP 空 server、证据包空串/重复项与预算数值饱和，以及变异器源文件加载守卫；0.15.0 第三轮加固新增 M132–M135：注册响应 AIC 校验、接收空发送者 URN 拒绝、MQ 队列表容量上限与扇出原子预检；0.15.0 第二轮加固新增 M127–M131：安全整数域、空种子守卫、AIP 对端/发送者容量与空 URN 过滤；0.15.0 加固新增 M119–M126：授权规范串转义、wire 三分型、Int32 范围、证书存储键、挑战熵下限；0.15.0 新增 M113–M118：发布证书/摘要/签发方/载荷/生效判据；0.14.0 新增 M104–M112：描述发布态机的在途/生效/退位/撤回与变更决策；§9 共 M40–M62 二十三点：断言与会话门禁 16 点 + 范围/委托/审计/信任锚 7 点；0.8.0 加 M66/M67：凭证主体绑定与断言凭证指纹；0.9.1–0.13.0 扩到 M73–M103：wire 严格性 / 会话授权门禁 / 工具表约束 / 时钟与哨兵守卫 / SM2 重抽预算） |
| §9 断言完整性 | `signer/Sm2AssertionSigner` **SM2 真签名**（GB/T 32918，`mac` = 64 字节 `r‖s` 的 hex，native-only）；`examples/sm2_assertion` 端到端；要素对照 [docs/assertion-spec-map.md](docs/assertion-spec-map.md) |
| §9 → 185.6 会话门禁 | `AipSession::recv_authorized` + `AuthorizedSessions`：授权前拒收、撤销即失效、到期自动失效；`AipError::Authorization` = AIP-6007（域归 185.3） |
| §9 时效与重放 | `authorize_session(skew=…)` 时钟偏移容忍（只放宽过期判定）；nonce 表按断言到期清理（`purge_nonces`，上界=未过期断言数）；`auth_epoch` 到上限饱和并 fail-closed（`epoch_exhausted`） |
| §9 断言绑定与自洽 | `iss`/`aud` 进签名（规范串 `@2`）+ `result=success`；自带绑定即须显式声明并逐字相等（`IssuerMismatch`/`AudienceMismatch`，拒绝原因 9 种）；字段重算规范串与签名覆盖串逐字比对，未签名字段伪造即 `BadSignature` |
| 基准实测 | dispatch 113.76ns / registry_lookup 70.75ns / envelope_roundtrip 1.96µs / find_by_capability 103.63µs（1000 节点 × 8 需求，2026-12-03） |
| 传输层错误路径 | `examples/tls_loopback` 6 条（正常往返 / 连不上 / 非法地址 / 对端非 TLS / 握手后直接关闭 / 收帧不读就硬关）；`transport_async/mtls.mbt` 覆盖 **30/33**（余为证书异常/缺失防御臂） |
| 页面门禁 | `node scripts/check_pages.mjs` **163 项 PASS**（结构 / 移动端导航 / 钩子 / 12 导出 / URN·MCP 校验语义） |
| 许可与分发 | `node scripts/check_licensing.mjs` **LIC1–LIC9 全过**（Apache-2.0 正文与 NOTICE 逐字一致、站点副本字节一致、产物许可头、上游 MIT 全文、CC BY 4.0） |
| 产物许可头 | `node scripts/license_banner.mjs --check docs/playground.js`（复制/部署后自动注入，幂等） |
| 统一错误契约 | `ProtocolError` 特征（part/code/message），全栈 suberror 分型 |

## 能力与边界

- **定位即库**：仅协议建模与交互状态机，不含协议端点服务、编码侧与 UI；服务端组装属上层应用。
- 协议核心 **sans-I/O**：不感知传输；传输扩展覆盖 TCP NDJSON 与 TLS（对端 SHA-256 指纹钉扎）。
- 国密套件（SM2/SM3/SM4）已以 `sm/` 交付（0.5.0，native-only，国标 KAT 验证）；互联安全层的协议集成属上层。
- **控制回路（0.6.0）**：`control/` 只给判据与证据结构（控制卡审计 / 错误预算 / 重试预算 / 熔断 / 冗余独立性 / 证据包），不执行限流回滚、不做组织治理与因果推断（[control-loop.md](docs/control-loop.md) §9）。
- MQ 分发（0.5.0）：sans-I/O 队列模型（`MqBroker` 按收件人 FIFO / 容量背压 / 死信 / 扇出原子入队）；真实 MQ 后端接入属上层。
- mTLS 双向客户端证书受 @tls API 限制，以对端证书 SHA-256 指纹钉扎等效实现（GAP-2）。
- 传输层失败可观测性（0.7.2–0.7.3）：TCP/TLS 均用 `async test` 回环驱动，正向与失败路径（对端不守约、不发 `close_notify`、收帧不读）都有用例；`TlsTcpChannel::shutdown` 负责刷 `close_notify`，`close` 保留硬关闭语义。
- Windows 本地 `moon prove` 受 moon 工具链 `\\?` mkdir 平台 bug 影响，本地 WSL 工具链已丢失（2026-12-03 实测），证明验证走 CI prove job（GAP-1）。
- **排序语义**：`urn_list` / `peer_urns` / `names` 使用 MoonBit 原生 `Compare`（shortlex：先长度后逐字符），等长 URN 时等价字典序；需要严格字典序请自定义比较（GAP-5）。
- **覆盖率口径**：核心包 **3168/3180 = 99.6%**（逐包报告求和，2026-12-24，538 例插桩）；`registry/assertion.mbt` **147/147（100.0%）**。数字只允许来自 [docs/metrics.json](docs/metrics.json)，由 `node scripts/check_docs.mjs` 校验，禁止在散文里另抄一份。
- 完整真话台账见 [docs/known-gaps.md](docs/known-gaps.md)；适用：需要 GB/Z 185-2026 协议建模的 MoonBit 智能体/多智能体项目。

## 常见问题 / FAQ

### AIP 信封序号为什么从 1 开始？

序号从 1 起单调递增是本协议栈的工程防重放设计（GB/Z 185.6 条文未规定序号条款，此归因以本栈口径为准）——每信封序号严格大于该发送者历史最大序号，由 `verify/next_seq` 经 Z3 形式化证明（见 `docs/TEST_REPORT.md` §6）。

### 如何切换传输方式？

协议核心（`aip` 包）为 **sans-I/O** 设计，不感知传输。当前内置 `FakeTransport`（内存直连）、`MqBroker` 队列模型（MQ 分发，sans-I/O，真实后端由上层接入）与 `TcpChannel`/`TlsTcpChannel`（transport_async，TCP NDJSON/TLS trust 三模式）。mTLS 双向客户端证书受 @tls API 限制，以对端证书 SHA256 指纹钉扎等效实现。

### 群组消息序号会冲突吗？

不会——各对端 inbox 序号空间独立，群组扇出的同序号信封发往不同成员互不干扰（`aip/fanout`）。

### AIC 身份码是什么格式？

标准形态为前缀 `1.2.156.3088.` + 版本（1 位）+ 注册服务方（≤6 位）+ 注册请求方（≤6 位）+ 本体序列号（≤9 位）+ 可选实例序列号（≤9 位或 `0`），每段字符集「1~Z」共 35 个（1-9 与 A-Z，不含 `0`；GB/Z 185.2 §5.2–5.6），解析见 `identity/aic_parse`。**注册入口生成的就是这个形态**：`TokenRegistry::register` 分配序号并写成 35 进制段（第 10 个是 `A`），生成后用 `aic_parse` 自检；**外部正式码**由 ACPs 注册服务分配，经 `TokenRegistry::register_with_aic` 原样接入（不消耗本段序号、不改写码值），服务方/请求方段由 `TokenRegistry::new(aic_provider~, aic_requester~)` 配置。宽松点分校验见 `identity/aic_validate`（逐字符状态机，供兼容性检查用，不用于注册判定）。

### 国密套件（SM2/SM3/SM4）何时可用？

0.5.0 已交付（`sm/` 包，native-only，国标 KAT 验证）；互联安全层集成属上层。

## 文档

| 文档 | 内容 |
| --- | --- |
| [AGENTS.md](AGENTS.md) | Agent 指南：门禁纪律 · Mock 模式 · wire 陷阱 · 变异基线 |
| [docs/architecture.md](docs/architecture.md) | 架构设计：十包边界 · 依赖方向 · 数据流 · 排序语义 |
| [docs/performance.md](docs/performance.md) | 性能报告：基准实测 · 复杂度 · 剪枝等价性 · 覆盖率口径 |
| [docs/comparison.md](docs/comparison.md) | 方案对比：手写协议 / 通用 RPC / 上游实现的差异 |
| [docs/assessment.md](docs/assessment.md) | 立项评估：11 维自评（92.6 / A）与风险清单 |
| [docs/proposal.md](docs/proposal.md) | 立项建议书：目标 · 范围 · 里程碑 · 验收口径 |
| [docs/migration.md](docs/migration.md) | 迁移指南：映射步骤 · 对齐检查表 · 常见坑 |
| [docs/security.md](docs/security.md) | 安全说明：威胁模型 · 信任边界 · 已知安全边界 |
| [docs/roadmap.md](docs/roadmap.md) | 路线图：0.4.0 收口与 0.5.0 候选 |
| [docs/TEST_REPORT.md](docs/TEST_REPORT.md) | 测试矩阵（538 用例）· 形式化验证（29/29 已证）· 基准实测 |
| [docs/GATE_REPORT.md](docs/GATE_REPORT.md) | 质量门禁报告（95/100 优秀 PASS） |
| [docs/control-loop.md](docs/control-loop.md) | 控制回路增强层：三档回路 · 控制卡审计 · 错误预算政策 · 重试/熔断 · 冗余独立性 · 证据包（非国标条文） |
| [docs/standard-conformance.md](docs/standard-conformance.md) | 国标符合性：185.1–185.7 逐条（应/宜）对照 · 差距汇总（GAP-20 保留；GAP-21/22 已在 0.7.0 关闭） |
| [docs/fusion-review-0.6.0.md](docs/fusion-review-0.6.0.md) | 融合评审（v1.3 框架）：四问闸门逐机制 · 偏差表 · 自评控制卡 · 17/20 评分 · FCR 候选 |
| [docs/production-readiness.md](docs/production-readiness.md) | 上线就绪清单：五域 34 项门禁 · 库侧/使用方责任划分 · 试点/正式放行判定 · 签字表 |
| [docs/acceptance.md](docs/acceptance.md) | 验收材料：16 项承诺 ↔ 实测证据对照 · 复算命令 · 偏离清单 D1–D6 · 签署页 |
| [docs/proposal-osc2026.md](docs/proposal-osc2026.md) | OSC2026 提交用申报书（28 行，含仓库链接与既有基础） |
| [docs/submission-202612.md](docs/submission-202612.md) | 十二月黑客松申报书（整改重报版）：基础信息 · 组委会四项关切逐条回应 · 合规门禁机制 · 工程证据与国标映射 |
| [docs/osc2026-review.md](docs/osc2026-review.md) | OSC2026 自查报告：验收硬标准逐条对照 · 4 项提交前问题 · 证据与命令 |
| [docs/review-checklist-202612.md](docs/review-checklist-202612.md) | 立项自查表：驳回意见 → 整改动作 → 代码位置 → 复现命令 → 证据 |
| [docs/response-to-committee-202612.md](docs/response-to-committee-202612.md) | 对组委会关切的逐条答复（≤150 行，一页式，可直接转发） |
| [docs/known-gaps.md](docs/known-gaps.md) | 真话台账：已知边界与缺口（诚实记录） |
| [CHANGELOG.md](CHANGELOG.md) | 版本变更（Keep a Changelog） |
| [CONTRIBUTING.md](CONTRIBUTING.md) | 贡献指南 |
| [SECURITY.md](SECURITY.md) | 安全政策：漏洞报告渠道 · 防重放证明背书 |
| [THIRD_PARTY_NOTICES.md](THIRD_PARTY_NOTICES.md) | 第三方组件披露（Apache-2.0 等） |
| [CODE_OF_CONDUCT.md](CODE_OF_CONDUCT.md) | 行为准则（Contributor Covenant 2.1） |

## 许可证

| 对象 | 许可 | 文件 |
| --- | --- | --- |
| 本项目代码（根 `LICENSE`；`moon.mod` 的 `license = "MIT"` 与之一致） | MIT | [`LICENSE`](LICENSE) |
| 分发产物 `docs/playground.js` / `playground.wasm` 中 MoonBit 标准库（moonbitlang/core）的编译输出 | Apache-2.0 | [`LICENSES/Apache-2.0.txt`](LICENSES/Apache-2.0.txt) + [`NOTICE`](NOTICE) |
| 行为准则 `CODE_OF_CONDUCT.md` | CC BY 4.0（改编自 Contributor Covenant 2.1） | `CODE_OF_CONDUCT.md` |
| 上游移植来源 [UCToo/agentskills-runtime](https://gitcode.com/UCToo/agentskills-runtime)（仓颉实现，`Copyright (c) Huawei, Inc. and its affiliates.`） | MIT（版权行与全文保留） | [`THIRD_PARTY_NOTICES.md`](THIRD_PARTY_NOTICES.md) §3 |

站点（GitHub Pages 的 `docs/`）随产物同址分发同一组许可文件：`docs/licenses/`。组件清单、Apache-2.0 §4(a)/§4(d) 义务映射与产物许可头的生成方式见 [`THIRD_PARTY_NOTICES.md`](THIRD_PARTY_NOTICES.md)；整改背景与逐条回应见 [`docs/licensing-review.md`](docs/licensing-review.md)。

机器校验：`node scripts/check_licensing.mjs`（LIC1–LIC9，已接入 CI）；产物许可头：`node scripts/license_banner.mjs --check docs/playground.js`。

---

<a id="english"></a>

## English

MoonBit implementation of the **GB/Z 185-2026 "AI Agent Interconnection" national standard stack** (Parts 1-7), extracted from the agentskills runtime port as an independent, reusable protocol asset. Zero third-party runtime dependencies (core packages depend only on the MoonBit core library); compiles to four targets (native/js/wasm/wasm-gc).

### Stack

```
             GB/Z 185-2026 protocol stack (top-down calls)
 ──────────────────────────────────────────────────────
  GB/Z 185.7   tooling/      ToolDescriptor single source · ToolRegistry
  Augment      control/      tiers · control card · error budget · retry/breaker · evidence pack
  GB/Z 185.6   aip/          AIP envelope · session · group routing · MQ dispatch · FakeTransport
  GB/Z 185.5   discovery/    ADP discovery · AgentNode · match_nodes
  GB/Z 185.4   capability/   ACS capability set · covers
  GB/Z 185.3   registry/     ATR registry · auth · lifecycle · audit
  GB/Z 185.2   identity/     AIC per-character validation
  GB/Z 185.1   (root)        arch dual-mode · global model · interconnect roles
 ──────────────────────────────────────────────────────
  Common       wire/         ProtocolError trait · JSON codecs
               transport_async/   TCP NDJSON · TLS fingerprint pinning
               verify/       moon prove formal verification (Z3)
```

| Part | Package | Content | Status |
| --- | --- | --- | --- |
| GB/Z 185.1 | `arch.mbt` (root) | Overall architecture: dual mode (local/interconnect), global model, interconnect roles | ✅ |
| GB/Z 185.2 | `identity/` | **AIC** identity code structure/validation (0-9 + A~Z case-insensitive), standard-form component parsing `aic_parse` (prefix `1.2.156.3088`), CAI credential reference, `identity_status` | ✅ |
| GB/Z 185.3 | `registry/` | **ATR**: register (AIC assignment), credentials, authentication (CAIVerifier injection), lifecycle (lock/unlock/revoke, reason codes), identity update (AIC unchanged), unregister; §9 assertions with `scope` / `chal` binding, delegation chain verification, trust anchors and an SM3 audit hash chain (0.7.0); since 0.8.0 a credential verifier returns subject/issuer/fingerprint, the subject must equal the authenticated URN, and the fingerprint is signed into assertion `@4` (`cred=`), so a swapped credential yields `CredentialMismatch` | ✅ |
| GB/Z 185.4 | `capability/` | **ACS**: capability metadata, input/output types, constraints, match primitive; `AgentDescription` (Table 1, 15 attributes) / `AgentSkill` (Table 2) + strict wire codecs | ✅ |
| GB/Z 185.5 | `discovery/` | **ADP**: search, capability matching, `discoverable` visibility filtering, `DiscoveryFilter` multi-dimensional conditions (description/name/identity code) | ✅ |
| GB/Z 185.6 | `aip/` | **AIP**: envelope, monotonic-sequence anti-replay, group URN routing (fanout excludes sender), content plane (Tables 2-5: data/message/task/session), MQ dispatch (`MqBroker` sans-I/O queues: FIFO / capacity backpressure / dead-letter / atomic fanout publish), FakeTransport (sans-I/O) | ✅ (SM-suite delivered at 0.5.0) |
| GB/Z 185.7 | `tooling/` | Tool invocation: `ToolDescriptor` single-source model (Table 1, six attributes), Tables 2-6 message formats + wire codecs, invocation flow, binding contract | ✅ |
| Augment | `control/` | Control loops (**not** a GB/Z clause): control-card audit tiers · 3-tier loops · SLO error budget · retry budget/breaker · replica independence · evidence pack | ✅ |

Common layers: `wire/` (**ProtocolError** unified error trait + JSON helpers + envelope constants), `transport_async/` (transport extension: TCP NDJSON + TLS peer fingerprint pinning), `verify/` (`proof_enabled` formal verification: **29 verified functions / 29 proof obligations** (all machine-proved by the CI prove job, 2026-12-11) — anti-replay chain, clamp guard, ATR state-machine core, cross-machine composition, capacity guard, JS precision safe domain). The control-loop augment layer lives in `control/` (**not** a GB/Z clause) — see [docs/control-loop.md](docs/control-loop.md).

### Install

```bash
moon add walkzzz/gbz185.mbt
moon update
```

### Quick start

```moonbit
// GB/Z 185.5: build an agent node (AGENTS.md frontmatter mapping)
let node = @discovery.AgentNode::from_frontmatter(
  "urn:agent:walkzzz:node-1", "demo-agent", @identity.NoIdentity, true,
  ["skill:demo"], ["text"], ["text"],
)
let proto = @aip.AipProtocol::new(node)

// GB/Z 185.3: register -> activate (AIC assigned & validated by the registry)
// GB/Z 185.6: interact — group URN routing, monotonic-sequence anti-replay
let env = @aip.AipProtocol::dispatch(
  proto, @aip.Event, "urn:agent:group:ops", ("hello" : Json),
)
```

### API quick reference

| Task | Entry points |
| --- | --- |
| Identity code validation (185.2) | `@identity.aic_validate` · `aic_parse` (standard-form components) · `AgentIdentity::from_json` · `IdentityStatus::is_active` |
| Register / auth / lifecycle (185.3) | `@registry.TokenRegistry::register` → `authenticate` → `lock / unlock / revoke / renew` · `update` (AIC unchanged) |
| Registry queries | `@registry.TokenRegistry::is_registered` · `urn_list` · `find_by_capability` (dedup + length pruning) |
| Capability & coverage (185.4) | `@capability.AgentCapabilitySet::covers` · `covers_any` · `missing` · `count` · `AgentDescription` / `AgentSkill` (Table 1/2 wire codecs) |
| Discovery & matching (185.5) | `@discovery.AgentNode::from_frontmatter` · `AgentNode::matches` · `match_nodes` · `DiscoveryFilter` (optional description/name/identity-code dimensions) |
| Send / receive (185.6) | `@aip.AipProtocol::dispatch / receive` · `is_registered` · `outbox_seq` · `inbox_watermark` · `peer_urns` · `AipContentMessage` / `AipTask` / `AipSessionInfo` (Tables 3/4/5) |
| Group routing & fanout | `@aip.RouteTable::add_group` · `resolve` · `is_member` · `fanout` (excludes sender) |
| MQ dispatch (185.6 interconnect surface) | `@aip.MqBroker::new` · `publish` / `front` / `pop_next` · `requeue` · `dead_letter` · `publish_fanout` (atomic capacity pre-check) · `queue_urns` / `pending_count` / `total_pending` |
| Envelope JSON codec | `@aip.AipEnvelope::to_json / from_json` · `message_id` (`sender#seq` single source) |
| Tool single source (185.7) | `@tooling.ToolDescriptor::validate` · `ToolRegistry::invoke_tool` · `is_registered` · `names` · `to_mcp_entry` · `ToolDescription` / `ToolInvokeRequest` / `ToolInvokeResult` (Tables 1-6 wire codecs) |
| Unified error contract | `@wire.ProtocolError` trait (typed suberrors across the stack) |
| Transport extension | `@transport_async.TcpChannel` · `TlsTcpChannel` · `ndjson_encode / ndjson_decode` |
| Formal verification | `@verify.clamp_i64 / next_seq / inbox_advance` |

### Quality

| Gate | Result |
| --- | --- |
| `moon check --target all --warn-list +73 --deny-warn` | zero warnings on 4 targets |
| `moon test --target native` | **538/538 green (measured 2026-12-24)**; js / wasm / wasm-gc **480/480** each (the 58-test delta comes entirely from native-only packages: `transport_async` / `sm` / `signer` / examples; blackbox/whitebox/Fake Transport/quickcheck properties/model-based mock consumption, fixed seeds). On Windows the same command reports `Total tests: 535`: three TLS cases carry `#cfg(not(platform="windows"))` (schannel accepts PKCS#12 only) |
| Formal verification | `verify/` with `proof_enabled` — **29 proof obligations (29 verified functions)**: all machine-proved by the CI prove job (Z3; `moon prove` reports `29 goals proved` / `1 of 1 packages proved`, 2026-12-11, run 48768279906) |
| Coverage | Core packages **3168/3180 = 99.6%** (`-f full_summary` with an explicit trace list, 2026-12-24, 538 instrumented tests; the whole-repo summary is still blocked by GAP-19's `conflicting trace metadata`); `registry/assertion.mbt` **147/147（100.0%）**. Single source of numbers: [docs/metrics.json](docs/metrics.json) |
| Mutation testing | **174/174 KILLED** (100% kill rate; M163–M170 cover failed-registration serial rollback and serial-range exhaustion short-circuit, registration AIC-collision rollback, assertion-sequence saturation, missing-clock expiry rejection (authenticate/renew/issue_assertion), blank control-card declarations and blank tool-descriptor fields, empty-session negative expiry and negative TTL grants, and bare group-prefix dispatch rejection; M159–M162 cover AIC uniqueness inversion, the 35-ary offset loss, and the two standard-form guards; M151–M158 cover non-positive challenge TTL, empty session grants, audit-chain snapshots and empty URN boundaries in routing/delegation; M136–M150 cover snapshot isolation, session identifier guards, empty MCP servers, evidence-pack blank/duplicate gating, budget numeric saturation and the mutation-harness source guard; M132–M135 cover register-response AIC validation, empty-sender rejection and the MQ queue-table cap with atomic fanout precheck; M127–M131 cover the safe-integer domain, empty-seed guard, AIP peer/sender caps and empty-URN filtering; M119–M126 cover canonical claim escaping, wire tri-class errors, Int32 range checks, warrant key separation and the challenge entropy floor; M104–M112 cover the description publication state machine and change flow; M40–M62 cover §9 assertions, session gating, scope/delegation/audit/trust anchors; M66/M67 cover credential-subject and credential-fingerprint binding) |
| Benchmarks | dispatch 113.76ns / registry_lookup 70.75ns / envelope_roundtrip 1.96µs / find_by_capability 103.63µs (1000 nodes × 8 needs, 2026-12-03) |
| Pages gate | `node scripts/check_pages.mjs` **163 checks PASS** (structure / mobile nav / hooks / 12 exports / URN & MCP semantics) |
| Licensing gate | `node scripts/check_licensing.mjs` **LIC1–LIC9 all pass** (Apache-2.0 text & verbatim NOTICE, byte-identical site copies, artifact banner, upstream MIT full text, CC BY 4.0) |
| Unified error contract | `ProtocolError` trait (part/code/message), typed suberrors across the stack |

### Capabilities & Boundaries

- **Library only**: protocol modeling and interaction state machines; no protocol endpoint services, encoding side, or UI — server assembly belongs to the host application.
- The protocol core is **sans-I/O**: transport-agnostic; the transport extension covers TCP NDJSON and TLS (peer SHA-256 fingerprint pinning).
- SM-suite (SM2/SM3/SM4) is delivered as `sm/` (0.5.0, native-only, GB KAT-verified); interconnect-layer protocol integration belongs to the host.
- **Control loops (0.6.0)**: `control/` supplies criteria and evidence structures only (control-card audit / error budget / retry budget / breaker / replica independence / evidence pack); it does not perform throttling or rollback, nor organizational governance or causal inference ([control-loop.md](docs/control-loop.md) §9).
- MQ dispatch (0.5.0): sans-I/O queue model (`MqBroker` per-recipient FIFO / capacity backpressure / dead-letter / atomic fanout publish); real MQ backend wiring belongs to the host application.
- mTLS mutual client certificates are limited by the @tls API; implemented equivalently via peer certificate SHA-256 fingerprint pinning (GAP-2).
- Windows-local `moon prove` is affected by a moon toolchain `\\?` mkdir platform bug; the local WSL toolchain is gone (measured 2026-12-03) — proof verification runs in the CI prove job (GAP-1).
- **Ordering semantics**: `urn_list` / `peer_urns` / `names` use MoonBit's native `Compare` (shortlex: length first); equal-length URNs are lexicographic. Use a custom comparator when strict lexicographic order is required (GAP-5).
- **Coverage basis**: core packages **3168/3180 = 99.6%** (explicit trace, 2026-12-24, 538 instrumented tests; the whole-repo summary remains blocked by GAP-19); `registry/assertion.mbt` **147/147（100.0%）**. Numbers come only from [docs/metrics.json](docs/metrics.json), enforced by `node scripts/check_docs.mjs` — do not copy them into prose again.
- Full honest ledger: [docs/known-gaps.md](docs/known-gaps.md). Suitable for MoonBit agent / multi-agent projects that need GB/Z 185-2026 protocol modeling.

### FAQ

**Why do envelope sequence numbers start at 1?**
Monotonic increase from 1 is this stack's engineering anti-replay design (the GB/Z 185.6 text specifies no sequence-number clause; the attribution belongs to this stack) — each envelope's sequence must be strictly greater than the sender's historical max, formally proved by `verify/next_seq` via Z3 (see `docs/TEST_REPORT.md` §6).

**How do I switch transports?**
The protocol core (`aip`) is sans-I/O and transport-agnostic. Built-ins: `FakeTransport` (in-memory), the `MqBroker` queue model (MQ dispatch, sans-I/O — real backends wired by the host application), `TcpChannel`/`TlsTcpChannel` (transport_async, TCP NDJSON / TLS with peer SHA256 fingerprint pinning).

**Do group-message sequences collide?**
No — each peer's inbox has an independent sequence space; same-sequence envelopes fanned out to different members never interfere (`aip/fanout`).

**What does an AIC look like?**
Dot-separated identifier arcs (OID style, ≥ 2 segments); each arc uses 0-9 or A~Z, case-insensitive (GB/Z 185.2 §5.1). The standard form is prefix `1.2.156.3088` + five components (version / service provider / registration requester / ontology serial / optional instance serial), parsed by `identity/aic_parse`. **Registration mints exactly this form** (`TokenRegistry::register` writes the serial as a 35-ary arc — the 10th is `A` — and re-parses it before commit); foreign official codes issued by the ACPs registry service are admitted verbatim through `TokenRegistry::register_with_aic` (no local serial consumed, code not rewritten), with the provider/requester arcs set by `TokenRegistry::new(aic_provider~, aic_requester~)`. Skeleton validation: `identity/aic_validate` (per-character state machine).

**When will SM2/SM3/SM4 be available?**
0.5.0 candidate (mooncry primitives ready, transport_async integration unscheduled); the current interconnect security layer is TLS + peer fingerprint pinning.

### License

MIT. Upstream reference: [UCToo/agentskills-runtime](https://atomgit.com/UCToo/agentskills-runtime) (Cangjie implementation).
