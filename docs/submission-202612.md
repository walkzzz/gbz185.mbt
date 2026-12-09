# gbz185.mbt 项目申报书（MoonBit 开源大赛 · 十二月黑客松）

> 整改重报版：四条驳回理由的落点与命令见 §5。本次仅改许可与分发合规、构建链与文档，**库代码零改动**，版本仍 `0.6.0`（未重发 mooncakes）。

| 项 | 内容 |
| --- | --- |
| 参赛者 | 蒋本雄（GitHub：walkzzz）· 13689047817 / 745244185@qq.com |
| 仓库 / 提交 | <https://github.com/walkzzz/gbz185.mbt> · `main` = `c40500c`（整改：`bc6b8d7`、`d3a3e07`） |
| 版本 / 演示 | `0.6.0`（mooncakes.io 2026-12-08）· <https://walkzzz.github.io/gbz185.mbt/> |
| 许可证 | 代码 MIT；分发产物中 `moonbitlang/core` 编译输出按 Apache-2.0 随附正文与 NOTICE；行为准则 CC BY 4.0 |

**一句话定位**：把写在纸上的智能体互联国标，变成 MoonBit 里可编译、可测、可证明、可审计的库——12 个包、四个编译目标、零第三方运行时依赖，每条质量声明都对应一条能复跑的命令。

## 1. 项目简介

gbz185.mbt 按 GB/Z 185-2026《人工智能 智能体互联》（185.1–185.7）逐分部建模，落成 12 个 MoonBit 包：身份码、注册鉴权、能力描述与匹配、发现过滤、信封与防重放、群组扇出、工具调用、国密套件（SM2/SM3/SM4）、统一错误契约与形式化证明函数；0.6.0 增一层**受约束的控制回路增强层**（SLO/错误预算/重试预算/熔断/冗余独立性/证据包，明确标注非国标条文）。

三个硬约束：**sans-I/O**（时钟、传输、凭证校验全部注入，协议语义可脱离 I/O 单测、可在浏览器跑）；**零第三方运行时依赖**（12 包中 11 个只依赖 core，`transport_async` 是唯一扩展点）；**同一份源码四目标**（native/js/wasm/wasm-gc 全绿，演示页即产物）。设计取舍：严格 wire 不做宽容解析、错误是类型不是字符串、输出确定性可对拍、容量防护前移、控制层「不可测即不可控」写进类型。

## 2. 国标七部分 → 代码映射

| 分册 | 包 | 关键 API / 机制 |
| --- | --- | --- |
| 185.1 总体 | `arch` | 分层单向依赖、`ProtocolError(part/code/message)` 统一契约 |
| 185.2 身份码 | `identity` | `aic_parse` / `aic_validate`：逐字符状态机、标准形态、栈段前缀 |
| 185.3 注册鉴权 | `registry` | AIC 分配、凭证有效期与续期、容量防护、审计事件、长度剪枝检索 |
| 185.4 能力描述 | `capability` | `covers` / `covers_any` / `missing` / `count`，剪枝与覆盖判定等价 |
| 185.5 发现 | `discovery` | 可见性 + 能力双过滤，单节点原子判定与批量检索同源 |
| 185.6 信封分发 | `aip` | 信封编解码、单调序号防重放、独立序号空间会话、`MqBroker` FIFO + 背压不静默丢消息 |
| 185.7 工具调用 | `tooling` | `ToolDescriptor` 单源模型、`ToolRegistry` 调用日志、MCP 视图、表 1–6 格式 |
| 公共层 | `wire` `verify` `sm` `transport_async` `control` | 严格 JSON 三分型、29 条证明义务、国密 KAT、TLS 指纹钉扎、控制卡四档审计 |

## 3. 工程证据（可复跑）

| 门禁 | 结果 | 命令 |
| --- | --- | --- |
| 四目标零警告 | 通过 | `moon check --deny-warn --target all` |
| 测试 | native **298/298**；js/wasm/wasm-gc 各 **276/276**（差 22 = `transport_async` 7 + `sm` 15） | `moon test --target <t>` |
| 覆盖率 | **2010/2076 = 96.8%**（11 包插桩点，口径可复算） | `moon coverage analyze` |
| 变异矩阵 | **39/39 KILLED**（CI 硬门禁） | `moon run scripts/mutation_test.mbtx` |
| 形式化验证 | `verify/` **29 条义务 / 22 函数**，已机器证明 **20 条**（余 9 待 CI `prove`，GAP-16） | `moon prove` |
| 页面门禁 | **162 项 PASS**（结构/窄屏/钩子/12 导出/AIP·URN·MCP 语义/产物许可头） | `node scripts/check_pages.mjs` |
| 许可与分发 | **27 条判据 PASS**（LIC1–LIC9） | `node scripts/check_licensing.mjs` |
| 浏览器 E2E | CDP 真实浏览器 **30 项 PASS** | 见 `TEST_REPORT.md` §6 |

- CI `ci.yml` **11 job 全绿**：run [`48273475203`](https://github.com/walkzzz/gbz185.mbt/actions/runs/48273475203)（check / contract / prove / test-native×3 OS / test-portable×3 / coverage / mutation）。
- Pages 已上线核实：`licenses/Apache-2.0.txt` 200（11,367 B，含 END OF TERMS）、`licenses/NOTICE` 200（12,710 B，含 IDEA 行）、`playground.js` 200 且首行为许可头、页脚四链接在位。
- 性能（native release）：`dispatch_pipeline` 113.76 ns、`registry_lookup` 70.75 ns、信封往返 1.96 µs、能力检索（1000×8）103.63 µs。

## 4. 移植说明

- **上游**：`agentskills-runtime`（仓颉），<https://gitcode.com/UCToo/agentskills-runtime>，MIT，`Copyright (c) Huawei, Inc. and its affiliates.`
- **移植**：仅取 185.1–185.7 协议要素，重组为独立 MoonBit 库；**不移植**调度、skills 体系、端点服务。
- **修改**：MoonBit 原生包结构；改 sans-I/O（时间戳/传输/`CAIVerifier` 注入）；错误改为 `ProtocolError` 类型化契约（错误码稳定，含 `CTL-1001`~`CTL-1005`）；Int64 字段显式 `Json::number` 避免 JS 字符串化漂移；新增上游没有的形式化验证、变异矩阵、覆盖率管线、页面门禁、`.mbti` 漂移检查、控制回路四档判据。
- **许可**：自有部分 MIT（根 `LICENSE`）；上游版权行与 MIT 全文保留在 `THIRD_PARTY_NOTICES.md` §3。

## 5. 许可与分发合规（整改专节）

| # | 驳回理由 | 落点 | 复验 |
| --- | --- | --- | --- |
| 1 | `docs/playground.js` 分发 core 编译代码，缺 Apache-2.0 正文与 IDEA NOTICE（根 MIT + 依赖名表 ≠ §4(a)(d)） | `LICENSES/Apache-2.0.txt`（11,367 B 逐字正文）；`NOTICE`（12,710 B = 范围声明 + core NOTICE 正文 11,834 B，含 IDEA 归属行与 fdlibm/v8/Go/musl/Arm/FreeBSD 改编声明）；站点 `docs/licenses/` 同址四件套；产物首部 `/*! @license gbz185.mbt */` | `node scripts/check_licensing.mjs`；`head -20 docs/playground.js` |
| 2 | 上游 MIT 版权文字从根 LICENSE 移除后仅在 proposal/CHANGELOG 留痕（提示项） | `THIRD_PARTY_NOTICES.md` §3：上游链接 + `Copyright (c) Huawei, Inc. and its affiliates.` + MIT 全文 + 与自有 MIT 的关系 | LIC9 |
| 3 | `CODE_OF_CONDUCT.md` 未明示 CC BY 4.0 | 归属节明示改编文本以 CC BY 4.0 授权、附链接、声明无 NC/ND/SA 附加限制 | LIC6 |
| 4 | 未见覆盖缺项的另行授权 | 不主张授权，直接补齐缺项并写成 CI 门禁 | 全部 LIC |

产物许可头（最易回退处）由脚本幂等注入，重建不丢：

```bash
moon build --target js --release playground          # _build/js/release/build/playground/playground.js
node scripts/license_banner.mjs docs/playground.js   # 幂等注入；--check 只校验，--strip 去掉
```

`check_pages.mjs` 在每次 `copyFileSync` 后自动注入；`pages.yml` 复制到 `_site/` 后再注入一次，并执行 `check_licensing.mjs --site _site`——缺正文或 NOTICE 则部署失败。`playground.wasm` 无法内嵌注释，以「随附 `docs/licenses/`」满足 §4(a)/(d)。

**LIC1–LIC9（27 条，接 CI `check` job）**：① 正文完整（含 END OF TERMS，>10 KB）② NOTICE 与 `docs/licenses/notice-source.json` 记录的 sha256 一致（正文+全文双校验）③ 当前工具链 `~/.moon/lib/core/NOTICE` 提到的**每个改编文件路径**都被收入（缺一即红，长度差异只告警）④ `docs/licenses/` 与根文件字节一致 ⑤ 产物许可头在位且指向 `./licenses/` 下正文与 NOTICE ⑥ CoC 明示 CC BY 4.0 ⑦ 首页可见归属 ⑧ `moon.mod` 与 `LICENSE` 自洽 ⑨ 上游版权行有权威落点。

> 诚实边界：LIC2 **不承诺**「与工具链副本逐字相同」——工具链升级会让逐字比对必红；它承诺「不漏任何改编文件路径」，已用临时 `HOME` 注入 `newpkg/newfile.mbt` 反证（缺则 26/27 FAIL）。

## 6. 本次提交的变更

| 提交 | 内容 |
| --- | --- |
| `bc6b8d7` | 许可整改主体：Apache 正文、NOTICE、`docs/licenses/`、许可头注入链、LIC 门禁、第三方声明重写、CC BY 4.0、页脚归属、README 许可表、`licensing-review.md`；`check_pages` 161 → 162 |
| `d3a3e07` | NOTICE 正文改用上游 core main（190 行，为本地工具链 129 行的超集）+ `notice-source.json`；LIC2 从逐字比对改为「来源记录 + 路径覆盖」 |
| `c40500c` | 本申报书 + README 文档表索引 |

**未改动**：所有 `*.mbt`、`moon.mod` 版本号、已发布产物行为——故测试与覆盖率数字保持 0.6.0 口径。

## 7. 复现

```bash
git clone https://github.com/walkzzz/gbz185.mbt.git && cd gbz185.mbt
moon run examples/echo_demo                    # 30 秒：identity → capability → aip → 扇出 → 会话状态
moon check --deny-warn --target all            # 四目标零警告
moon test --target native                      # 298/298
node scripts/check_licensing.mjs               # 27 条许可判据
node scripts/check_pages.mjs                   # 162 项（会重建 docs/playground.js）
bash scripts/local_ci.sh                       # 全套（含变异矩阵，慢）
```

## 8. 计划与边界

- **计划**：0.6.x 补齐 CI 9 条待证义务（GAP-16）+ `transport_async` `.mbti` 缺口跟踪（GAP-7）；1.0 前完成跨版本升级/回滚实证与一轮外部互操作一致性测试（当前全部为自测口径，`production-readiness` B7）。
- **未做**：mTLS 双向证书（以对端证书 SHA-256 指纹钉扎等效，GAP-2）；185.1 描述管理侧流程（GAP-13）、185.3 §9 鉴别断言（GAP-14）；控制层组织侧（真实发布/回滚、事故归因，GAP-17）。
- **不承诺**：96.8% 覆盖率不是正确性证明，只是遗漏面的度量；`moon prove` 尚有 9 条义务未转绿。

## 9. AI 使用说明

架构、实现、测试补全与文档撰写使用 AI 辅助（MoonBit 官方助手 + 通用大模型）；标准条文核对（七部分 237 条）、工具链事实确认、门禁与验收结论由人工拍板；验收以实测门禁为准，不以生成内容为事实来源（逐条对照见 `acceptance.md`）。未提交任何未经授权的私有/闭源/商业代码或来源不明内容。

## 10. 报名表格逐字段填写建议

**项目简介**：GB/Z 185-2026 七部分协议栈的 MoonBit 实现：12 包覆盖身份码、注册鉴权、能力匹配、发现、信封防重放、群组扇出、工具调用、国密套件、统一错误契约与证明函数；核心 sans-I/O、零第三方运行时依赖，同一份源码编译四目标并直接产出浏览器演示。

**现有基础**：四目标零警告；298/276×3；覆盖率 2010/2076=96.8%；变异 39/39；证明 29 条（20 已证）；页面门禁 162 项；许可门禁 27 条；CI 11 job 全绿；mooncakes 0.6.0；演示页 <https://walkzzz.github.io/gbz185.mbt/>。

**本次计划新增**：① 补齐 9 条待证义务并转绿 ② 跨版本升级/回滚实证 ③ 一轮外部互操作测试 ④ `transport_async` `.mbti` 缺口补齐（待工具链）。均为把已声明能力做成可验证事实，不新增功能面。

**技术路线**：237 条条款级审计 → 分批整改 → 加固（严格 wire / 确定性输出 / 容量防护）→ 四目标零警告 + 变异 + 覆盖率 + 页面门禁 + 许可门禁 → SemVer 版本门禁。

**移植说明**：源自 agentskills-runtime（仓颉，MIT，Copyright (c) Huawei, Inc. and its affiliates.）；仅取协议核心；自有部分 MIT，上游版权与全文见 `THIRD_PARTY_NOTICES.md` §3；分发产物中 core 编译输出按 Apache-2.0 随附正文与 NOTICE。

> 延伸阅读：`README.md`（总览与 API）、`architecture.md`、`acceptance.md`（承诺↔证据）、`GATE_REPORT.md`、`TEST_REPORT.md`、`performance.md`、`known-gaps.md`（GAP-1…18）、`licensing-review.md`、`THIRD_PARTY_NOTICES.md`。