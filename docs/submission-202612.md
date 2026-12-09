# gbz185.mbt 项目申报书（MoonBit 开源大赛 · 十二月黑客松）

> 本版为初审驳回后的**整改重报版**。四条驳回理由的整改落点与复验命令见 §6；本次仅改动许可与分发合规、构建链与文档，**库代码零改动**，版本仍为 `0.6.0`（未重新发布 mooncakes）。

## 1. 基本信息

| 项 | 内容 |
| --- | --- |
| 项目名称 | gbz185.mbt — GB/Z 185-2026《人工智能 智能体互联》七部分协议栈的 MoonBit 实现 |
| 参赛赛事 | MoonBit 开源大赛 · 十二月黑客松 |
| 参赛者 | 蒋本雄（GitHub：walkzzz） |
| 联系方式 | 13689047817 / 745244185@qq.com |
| 仓库 | <https://github.com/walkzzz/gbz185.mbt> |
| 本次提交 | `main` = `d3a3e07`（整改：`bc6b8d7`、`d3a3e07`） |
| 版本 | `0.6.0`（mooncakes.io 已发布，2026-12-08） |
| 在线演示 | <https://walkzzz.github.io/gbz185.mbt/>（同源编译产物，无后端） |
| 项目方向 | MoonBit 协议基础库 / 智能体互联国标实现 |
| 是否移植 | 是（移植自仓颉实现 `agentskills-runtime`，MIT，见 §7） |
| 许可证 | 代码 MIT；分发产物中的 `moonbitlang/core` 编译输出按 Apache-2.0 随附正文与 NOTICE；行为准则 CC BY 4.0（见 §6） |

**一句话定位**：把一份国家标准里“写在纸上的智能体互联协议”变成 MoonBit 里**可编译、可测、可证明、可审计**的库——十二个包、四个编译目标、零第三方运行时依赖，且每一条质量声明都对应一条能复跑的命令。

## 2. 项目简介

gbz185.mbt 按 GB/Z 185-2026《人工智能 智能体互联》（185.1–185.7 七部分）逐分部建模，把智能体互联的协议要素落成 12 个 MoonBit 包：身份码（AIC）、注册鉴权（ATR）、能力描述与匹配（ACS）、发现过滤（ADP）、信封编解码与防重放（AIP）、群组路由扇出、工具调用（185.7）、国密套件（SM2/SM3/SM4）、统一错误契约与形式化证明函数；0.6.0 另增一层**受约束的控制回路增强层**（SLO/错误预算/重试预算/熔断/冗余独立性/证据包，明确标注为非国标条文）。

设计上的三个硬约束：

1. **sans-I/O**：核心包不感知时钟与网络，时间戳、传输、凭证校验全部由调用方注入——协议语义可脱离 I/O 单测、可跨目标复用、可在浏览器里跑。
2. **零第三方运行时依赖**：十二包中十一个只依赖 MoonBit core（`transport_async` 是唯一扩展点，依赖 `moonbitlang/async` + `cc06b/mooncry`）。
3. **同一份源码四目标**：native / js / wasm / wasm-gc 全绿，`playground` 直接编译到浏览器，演示页即产物。

## 3. 国标七部分 → 代码映射

| 分册 | 包 | 关键 API / 机制 | 证据 |
| --- | --- | --- | --- |
| 185.1 总体 | `arch` | 分层与单向依赖、`ProtocolError` 统一契约 | 架构文档 + `.mbti` 契约漂移检查 |
| 185.2 身份码 | `identity` | `aic_parse` / `aic_validate`（逐字符状态机、标准形态、栈段前缀） | 单元测试 + 页面导出 |
| 185.3 注册鉴权 | `registry` | AIC 分配、凭证有效期与续期、容量防护、审计事件、长度剪枝检索 | `registry_lookup` 70.75 ns |
| 185.4 能力描述 | `capability` | `covers` / `covers_any` / `missing` / `count`（全量覆盖、任一匹配、缺失诊断） | 检索剪枝与覆盖判定等价性测试 |
| 185.5 发现 | `discovery` | 可见性 + 能力双过滤，单节点原子判定与批量检索同源 | 页面对拍 |
| 185.6 信封与分发 | `aip` | 信封编解码、单调序号防重放、独立序号空间会话、`MqBroker` 按收件人 FIFO + 背压不静默丢消息 | `dispatch_pipeline` 113.76 ns；`invariant` 可执行 |
| 185.7 工具调用 | `tooling` | `ToolDescriptor` 单源模型、`ToolRegistry` 调用日志、MCP 视图、表 1–6 消息格式 | 命名/长度语义校验测试 |
| 公共层 | `wire` / `verify` / `sm` / `transport_async` / `control` | 严格 JSON 三分型、29 条证明义务、国密 KAT、TLS 指纹钉扎、控制卡四档审计 | 见 §5 |

## 4. 关键设计决策（为什么这样写）

- **严格 wire，不做“宽容解析”**：整型三分型、对象字段严格校验、信封 `seq ≥ 1`、会话级版本校验；非法形态以字段级错误拒绝，不静默降级。宽松解析在多实现互联中会把“协议不一致”变成“偶发数据错乱”。
- **错误是类型，不是字符串**：全栈 `ProtocolError(part/code/message)` suberror，错误码稳定（含 `CTL-1001`~`CTL-1005`），调用方可分型处理；无静默吞错。
- **确定性输出**：序列化字段顺序与成员清单确定，便于跨语言对拍与哈希比对。
- **容量防护前移**：注册表、会话、队列均在入口做上限判定，背压显式返回而非丢消息。
- **控制层拒绝伪装**：`ControlCard::audit()` 四档（不可建模 / 仅可启发 / 可验证 / 可定量），观察时延大于观察窗口就判 `HeuristicOnly`；“不可测即不可控”写进类型，而不是注释。
- **证明义务必须被真实调用**：`verify/` 的函数由 `dispatch` / `receive` / `register` 等真实路径调用，避免“证了一个没人用的引理”。

## 5. 工程证据（可复跑）

**测试与门禁（0.6.0，2026-12-08 实测；2026-12-09 复核不变）**

| 门禁 | 结果 | 命令 |
| --- | --- | --- |
| 四目标零警告 | `moon check --deny-warn --target all` 通过 | 同左 |
| 测试 | native **298/298**；js / wasm / wasm-gc 各 **276/276**（差额 22 = `transport_async` 7 + `sm` 15，native-only） | `moon test --target <t>` |
| 覆盖率 | 核心 **2010/2076 = 96.8%**（11 包插桩点，口径可复算） | `moon coverage analyze` |
| 变异矩阵 | **39/39 KILLED**（CI 硬门禁） | `moon run scripts/mutation_test.mbtx` |
| 形式化验证 | `verify/` **29 条义务 / 22 个函数**，当前机器证明 **20 条**（余 9 条待 CI `prove` job 转绿，GAP-16） | `moon prove` |
| 页面门禁 | **162 项 PASS**（结构 / 移动端导航 / 钩子 / 12 导出 / AIP·URN·MCP 语义 / 产物许可头） | `node scripts/check_pages.mjs` |
| 许可与分发 | **27 条判据 PASS**（LIC1–LIC9） | `node scripts/check_licensing.mjs` |
| 浏览器 E2E | CDP 真实浏览器 **30 项 PASS**（含 939 px 窄屏导航、int32 越界、非法 URN） | 见 TEST_REPORT §6 |

**CI / 部署**

- `ci.yml` **11 个 job 全绿**：run [`48273475203`](https://github.com/walkzzz/gbz185.mbt/actions/runs/48273475203)（check / contract / prove / test-native×3 OS / test-portable×3 target / coverage / mutation）。
- Pages 构建成功并已上线核实：`licenses/Apache-2.0.txt` 200（11,367 B，含 `END OF TERMS AND CONDITIONS`）、`licenses/NOTICE` 200（12,710 B，含 IDEA 归属行）、`playground.js` 200 且首行为许可头、首页页脚含四个许可链接。
- mooncakes：`walkzzz/gbz185.mbt@0.6.0`。

**性能（native release，0.4.0 口径，见 `docs/performance.md`）**

| 场景 | 结果 |
| --- | --- |
| `dispatch_pipeline`（185.6 分发） | 113.76 ns ± 1.98 ns |
| `registry_lookup`（185.3 按 URN 查询） | 70.75 ns ± 1.79 ns |
| 信封 wire 往返 | 1.96 µs ± 35.55 ns |
| 能力检索（1000 节点 × 8 需求） | 103.63 µs ± 22.45 µs |

## 6. 许可与分发合规（整改专节）

初审驳回的四条，逐条给出落点与命令。整份回应另见 [`licensing-review.md`](licensing-review.md)，组件清单与 §4 义务映射见 [`../THIRD_PARTY_NOTICES.md`](../THIRD_PARTY_NOTICES.md)。

| # | 驳回理由 | 整改落点 | 复验 |
| --- | --- | --- | --- |
| 1 | `docs/playground.js` 分发 core 编译代码，未携带 Apache-2.0 正文与 IDEA NOTICE（根 MIT + 依赖名表不能代替 §4(a)(d)） | `LICENSES/Apache-2.0.txt`（11,367 B 逐字正文）；`NOTICE`（12,710 B：适用范围 + core NOTICE 正文 11,834 B，含 IDEA 归属行与 fdlibm/v8/Go/musl/Arm/FreeBSD 改编声明）；站点 `docs/licenses/` 同址副本四件套；产物首部 `/*! @license gbz185.mbt */` 许可头 | `node scripts/check_licensing.mjs`；`head -20 docs/playground.js` |
| 2 | 上游 MIT 版权文字从根 LICENSE 移除后仅在 proposal/CHANGELOG 留痕（提示项） | `THIRD_PARTY_NOTICES.md` §3：上游项目与链接、`Copyright (c) Huawei, Inc. and its affiliates.`、MIT 全文、与自有 MIT 的关系 | 同上（LIC9） |
| 3 | `CODE_OF_CONDUCT.md` 未明示适用 CC BY 4.0 | 归属节明示改编文本以 CC BY 4.0 授权、附许可链接、声明无 NC/ND/SA 附加限制 | 同上（LIC6） |
| 4 | 未找到覆盖缺项的另行授权 | 不主张授权，直接补齐缺项本身，并把补齐写成 CI 门禁 | 同上 |

**产物许可头的生成与保持**（这是驳回的核心，也是最容易回退的地方）：

```bash
moon build --target js --release playground          # 产物：_build/js/release/build/playground/playground.js
node scripts/license_banner.mjs docs/playground.js   # 幂等注入许可头（--check 只校验，--strip 去掉）
```

`scripts/check_pages.mjs` 每次 `copyFileSync` 之后自动调用注入；`pages.yml` 在复制到 `_site/` 之后再调用一次，并执行 `node scripts/check_licensing.mjs --site _site` —— 缺正文或缺 NOTICE 则部署失败。`playground.wasm` 无法内嵌注释，以“随附 `docs/licenses/`”满足 §4(a)/(d)。

**新门禁 LIC1–LIC9（27 条判据，接 CI `check` job）**

1. Apache-2.0 正文存在且完整（含 `END OF TERMS AND CONDITIONS`，>10 KB）
2. NOTICE 存在并与 `docs/licenses/notice-source.json` 记录的 sha256 一致（正文与全文双校验，防静默改动）
3. 当前工具链 `~/.moon/lib/core/NOTICE` 提到的**每个改编文件路径**都已收入本 NOTICE（缺一个即红；文本长度差异只告警，避免工具链升级制造假红）
4. `docs/licenses/` 四件套与根文件**字节一致**（防止只改一处的半更新）
5. `docs/playground.js` 首部许可头在位，且指向 `./licenses/Apache-2.0.txt` 与 `./licenses/NOTICE`
6. `CODE_OF_CONDUCT.md` 明示 CC BY 4.0
7. 站点首页有可见归属（链接正文与 NOTICE）
8. `moon.mod` 的 `license` 与根 `LICENSE` 自洽
9. 上游 MIT 版权行有权威落点

> 诚实边界：LIC2 不承诺“与工具链副本逐字相同”——工具链版本会变，逐字比对只会制造假红；它承诺的是“不漏任何改编文件路径”。这条判据已用临时 `HOME` 注入 `newpkg/newfile.mbt` 反证过（缺则 26/27 FAIL）。

## 7. 移植说明

- **上游**：`agentskills-runtime`（Agent Skills Runtime，仓颉实现），<https://gitcode.com/UCToo/agentskills-runtime>，MIT，`Copyright (c) Huawei, Inc. and its affiliates.`
- **移植范围**：185.1–185.7 协议要素（AIC / ATR / ACS / ADP / AIP / 群组扇出 / 工具调用），从上游运行时中抽取协议核心，重组为独立 MoonBit 库。
- **不移植**：上游的调度、skills 体系、端点服务等非协议核心能力。
- **所做的修改**：
  - MoonBit 原生包结构重组（12 包对应七分部 + 公共层），不复刻上游工程结构；
  - 改为 sans-I/O：时钟、传输、`CAIVerifier` 全部注入；
  - 错误机制改写为统一 `ProtocolError` 类型化契约，错误码稳定；
  - Int64 数字字段显式序列化为 `Json::number`，避免 JS 端字符串化漂移；
  - 新增上游没有的工程设施：形式化验证、变异矩阵、覆盖率管线、页面门禁、`.mbti` 契约漂移检查、控制回路四档判据。
- **许可处理**：本项目自有部分 MIT（根 `LICENSE`），上游版权行与 MIT 全文保留在 `THIRD_PARTY_NOTICES.md` §3；参见 §6。

## 8. 与上游及同类实现的差异

| 维度 | 上游（仓颉运行时） | 本项目 |
| --- | --- | --- |
| 语言/生态 | 仓颉 | MoonBit（四目标） |
| 范围 | 运行时 + 调度 + skills + 端点 | 只做协议栈，sans-I/O |
| 形式化 | 无 | `verify/` 29 条义务（Z3 机器可查） |
| 变异测试 | 无 | 39 点矩阵，CI 硬门禁 |
| 覆盖率口径 | 未公开 | 2010/2076 = 96.8%，可复算 |
| 浏览器可运行 | 无 | 演示页由同一份源码编译 |

## 9. 本次提交的变更（相对初审版本）

| 提交 | 内容 |
| --- | --- |
| `bc6b8d7` | 许可整改主体：Apache 正文、NOTICE、`docs/licenses/`、许可头注入链、LIC 门禁、第三方声明重写、CC BY 4.0、页脚归属、README 许可表、`docs/licensing-review.md`；`check_pages` 161 → 162 项 |
| `d3a3e07` | NOTICE 正文换为上游 `moonbitlang/core` main 的 NOTICE（190 行，为本地工具链 129 行的超集），新增 `notice-source.json`；LIC2 改为“来源记录 + 路径覆盖”判定（CI 首跑因逐字比对跨版本必红，已修正） |

**未改动**：所有 `*.mbt` 源码、`moon.mod` 版本号、已发布产物行为。测试与覆盖率数字因此保持 0.6.0 口径不变。

## 10. 复现指南

```bash
git clone https://github.com/walkzzz/gbz185.mbt.git && cd gbz185.mbt

# 30 秒：跑通一条主链路（identity → capability → aip → 扇出 → 会话状态）
moon run examples/echo_demo

# 基础门禁
moon check --deny-warn --target all
moon test --target native

# 许可与分发（本次整改的核心，27 条判据）
node scripts/check_licensing.mjs
node scripts/license_banner.mjs --check docs/playground.js

# 页面门禁（会重建 docs/playground.js，之后可 git checkout 还原）
node scripts/check_pages.mjs      # 期望 162 项 PASS

# 全套（含变异矩阵，慢）
bash scripts/local_ci.sh
```

## 11. 后续计划

| 阶段 | 内容 |
| --- | --- |
| 0.6.x | CI `prove` 补齐 9 条待证义务（GAP-16 转绿）；`transport_async` 的 `.mbti` 契约缺口跟踪（GAP-7，待工具链修复） |
| 1.0 前 | 跨版本并存升级与回滚实证；至少一轮外部互操作一致性测试（当前为自测口径，见 `production-readiness` B7） |
| 持续 | 每次版本发布同步真话台账（`known-gaps` GAP-1…GAP-18）、验收材料与 mooncakes 页面；控制层三项登记项（FCR-1/2/3）在出现第二次同类失败后再升级为条款，不提前加码 |

## 12. 边界与未完成（如实登记）

- mTLS 双向客户端证书未实现，以对端证书 SHA-256 指纹钉扎等效（受 `@tls` API 限制，GAP-2）。
- 185.1 描述管理侧流程（GAP-13）、185.3 §9 鉴别断言模型/过程凭证包（GAP-14）属上层应用职责，未做。
- 控制回路增强层的组织侧部分（真实发布/回滚、事故归因、L1–L5 成熟度）刻意不做，只提供判据与证据结构（GAP-17）。
- `moon prove` 尚有 9 条义务未在 CI 转绿；覆盖率 96.8% 不是正确性证明，只是遗漏面的度量。
- 外部互操作验证尚未进行，当前所有一致性结论均为自测口径。

## 13. AI 使用说明

- 使用范围：架构设计、代码实现、测试补全、文档撰写与系统性审计整改（F1–F19 批次）过程中使用 AI 辅助（MoonBit 官方助手与通用大模型）。
- 人工负责：项目目标与技术路线决策、GB/Z 185-2026 七部分 237 条条款级核对、工具链与 FFI 事实确认、质量门禁与验收结论拍板。
- 验收以实测门禁为准，不以生成内容作为事实来源；逐条对照见 [`acceptance.md`](acceptance.md)。
- 合规声明：未提交任何未经授权的私有/闭源/商业代码或来源不明内容；AI 生成内容均经人工复核与机器门禁双重确认。

## 14. 附件与文档地图

| 文档 | 内容 |
| --- | --- |
| [`../README.md`](../README.md) | 中英双语总览、包表、质量门禁表、API 速览 |
| [`architecture.md`](architecture.md) | 分层、依赖方向、决策表、不变量 |
| [`acceptance.md`](acceptance.md) | 16 项申报承诺 ↔ 实测证据、复算命令、偏离项 |
| [`GATE_REPORT.md`](GATE_REPORT.md) | 质量门禁评分与 7 项否决项核查 |
| [`TEST_REPORT.md`](TEST_REPORT.md) | 测试/覆盖率/变异/页面/E2E 明细 |
| [`performance.md`](performance.md) | 基准方法与数字、口径限制 |
| [`known-gaps.md`](known-gaps.md) | GAP-1…GAP-18 真话台账 |
| [`licensing-review.md`](licensing-review.md) | 本次许可整改逐条回应 |
| [`../THIRD_PARTY_NOTICES.md`](../THIRD_PARTY_NOTICES.md) | 组件清单、Apache §4(a)–(d) 义务映射、上游 MIT 全文 |
| [`production-readiness.md`](production-readiness.md) | 五域 34 项上线就绪门禁与判定规则 |
| [`control-loop.md`](control-loop.md) | 控制回路增强层的条款映射与边界声明 |
## 15. 报名表格逐字段填写建议（可直接粘贴）

**项目简介**

> gbz185.mbt 是 GB/Z 185-2026《人工智能 智能体互联》七部分协议栈的 MoonBit 实现：12 个包覆盖身份码、注册鉴权、能力描述与匹配、发现、信封与防重放、群组扇出、工具调用、国密套件、统一错误契约与形式化证明函数，核心 sans-I/O、零第三方运行时依赖，同一份源码编译到 native / js / wasm / wasm-gc 四目标，并直接编译成浏览器可用的在线演示。0.6.0 另加一层受约束的控制回路增强层（SLO / 错误预算 / 重试预算 / 熔断 / 冗余独立性 / 证据包，明确标注为非国标条文）。

**现有基础（0.6.0，实测）**

> 四目标 `moon check --deny-warn` 零警告；测试 native 298/298、便携 276×3；核心覆盖率 2010/2076 = 96.8%；变异矩阵 39/39 KILLED（CI 硬门禁）；`verify/` 29 条证明义务（20 条已机器证明）；页面门禁 162 项；许可与分发门禁 27 条判据（Apache-2.0 正文与 NOTICE 随产物分发）；CI 11 个 job 全绿；mooncakes.io 已发布 0.6.0；在线演示 <https://walkzzz.github.io/gbz185.mbt/>。

**本次计划新增**

> ① CI `prove` 补齐 9 条待证义务并转绿；② 跨版本并存升级与回滚实证；③ 至少一轮外部互操作一致性测试；④ `transport_async` 的 `.mbti` 契约缺口跟踪与补齐（待工具链修复）。以上均为“把已声明的能力做成可验证事实”，不新增功能面。

**技术路线**

> 国标七部分 237 条条款级审计 → 分批整改 → 加固（严格 wire、确定性输出、容量防护）→ 四目标零警告 + 变异矩阵 + 覆盖率管线 + 页面门禁 + 许可门禁 → SemVer 版本门禁（每版本回归全绿方可出口）。

**预期交付**

> 12 包协议栈（已交付）+ 控制回路增强层（已交付）；测试 ≥298；覆盖率 ≥95%（当前 96.8%）；证明义务机器可查；每次发布同步真话台账与验收材料。

**移植说明**

> 源自 agentskills-runtime（仓颉，MIT，Copyright (c) Huawei, Inc. and its affiliates.，<https://gitcode.com/UCToo/agentskills-runtime>）；仅取协议核心，不移植调度 / skills / 端点；本项目自有部分 MIT，上游版权行与 MIT 全文保留在 `THIRD_PARTY_NOTICES.md` §3；分发产物中的 MoonBit 标准库编译输出按 Apache-2.0 随附正文与 NOTICE（`LICENSES/Apache-2.0.txt`、`NOTICE`、`docs/licenses/`）。

**AI 使用说明**

> 架构设计、实现、测试补全与文档撰写使用 AI 辅助；标准条文核对、工具链事实确认、门禁与验收结论由人工拍板；验收以实测门禁为准（check / test / coverage / mutation / page gate / licensing gate），不以生成内容作为事实来源。
