# 对组委会五次初审驳回的回应（gbz185.mbt 0.15.3）

> 状态：【现行 · 0.15.3】｜责任：walkzzz｜数字口径：docs/metrics.json（`node scripts/check_docs.mjs` 校验）

回应对象：2026-12-11、12-14、12-18（两次）、12-21《未通过报名初审》通知。全文可直接转发。

## 0. 一页结论

1. **五次驳回全部成立，无一辩解。** 每一条都对应本仓库里可以指到行的缺陷，逐条的事实、修法、现状见 §1（一览）与 §2–§3（展开）。
2. **0.15.3 是当前状态**：注册入口生成标准形态身份码，生成即用本栈解析器自检；外部正式码可原样接入；AIP 注册响应换成同一把尺子；前四次的修复原样保留、未回退。
3. **这一版不是补措辞**：0.15.2 之后的主线又加了 DG23–DG37 共 15 条文档门禁（累计 39 条），把「文档声称与仓库实况不一致」这个反复被驳回的根因变成 CI 里会红的规则——包括版本串、驳回次数、CI run、发布日期、发布三件套、缺口台账编号、不可见控制字符、文档命令行的开关。
4. **边界照旧登记、不粉饰**：新增 GAP-48（外部码的段由谁给）、GAP-50（用例数分平台），与既有的 GAP 一起写在 `docs/known-gaps.md`。
5. **任何人都能在十五分钟内自行验证**：§6 给了可直接照抄的命令与期望输出；干净目录实测 **14 分 47 秒**，其中变异矩阵 857 秒占 96%，逐条耗时见 [coldread-20261224.md](coldread-20261224.md)。

| 项 | 现状 |
| - | - |
| 版本 | `moon.mod` = **0.15.3**（`docs/metrics.json` 唯一数字源） |
| 发布 | mooncakes `walkzzz/gbz185.mbt@0.15.3` 已上架：`moon publish` 返回 `Server status: 200 OK`，模块接口 `latest_version=0.15.3` 且 `yanked=false`，独立探针模块装得上、跑得通（见 acceptance-20261231 §二） |
| tag | `v0.15.3` = 发布提交 `7587ff5`（tag 树内 `moon.mod` 亦为 0.15.3，且在 HEAD 历史内） |
| CI | run `52078012859`（`main` @ `e558534`）全绿：四目标 check、`.mbti` drift、`moon prove`、coverage、native ubuntu/windows、js/wasm/wasm-gc、mutation matrix |
| 门禁 | `node scripts/check_docs.mjs` 的 **DG1–DG39** 全绿；`check_pages` 163 项；`check_licensing` 27/27；判据负例夹具 65 条 |

## 1. 五次驳回一览

| 日期 | 驳回要点 | 当时的缺陷（可指到行） | 修复版本 | 现状证据 |
| - | - | - | - | - |
| 2026-12-11 | 凭证验证是占位实现 | `CAIVerifier::verify` 只回布尔，主体身份未参与判定 | 0.13.x | §3 第 1 行；回归用例 + M66/M67 |
| 2026-12-14 | `"*"` 通配被当作普通串，可越权 | `scope_subset` 单向比较，`"*"` 被跳过 | 0.13.5 | §3 第 2 行；256 组子集对 + 4096 组三元穷举，M68 |
| 2026-12-18 | 185.4 §7/§8 写成「不做」 | 描述发布被当作非目标，标准条款无落点 | 0.14.0 → 0.15.0 | §3 第 3 行；`publication_test.mbt` 52 例，M104–M118 / M124–M125 |
| 2026-12-18 | 发布证书被说成发布回执 | 两个概念共用一个结构，无法分别校验 | 0.15.0 | §3 第 4 行；缺证 / 摘要不符 / 签发方不符三条拒绝路径 |
| 2026-12-21 | 注册生成的 AIC 本栈解析器不接受；外部正式码如何接入未说明 | 生成 `1.2.156.185.2.1.{序号}` 示意段，`aic_parse` 只认 `1.2.156.3088.` 前缀；无外部码入口 | 0.15.2 | §2 全文；`registry_aic_test.mbt` 7 例 + 变异 M159–M162 |

## 2. 12-21 驳回（AIC）：事实核对与两条修法

### 2.1 缺陷事实：三处证据指向同一件事

| 位置 | 0.15.0 原文 | 性质 |
| - | - | - |
| `registry/registry.mbt`（注册入口） | `let aic = "1.2.156.185.2.1.\{guarded}"` | 注册即固定生成示意段，无标准形态 |
| `identity/identity_test.mbt` | `assert_true(@identity.aic_parse("1.2.156.185.2.1.42") is None)` | 项目自证：生成的码不被自己的解析器接受 |
| `identity/identity.mbt`（`aic_parse` doc） | 「本栈内生成 AIC 使用示意段 `1.2.156.185.2.*`，不通过本解析」 | 注释把缺陷写成既定事实 |

驳回第 2 句（申报材料未说明外部正式码如何接入）同样成立：0.15.0 只有「自建节点自动分配」一条入口，没有把外部码带进来的 API，也没有说明它如何进入七部分。

### 2.2 修法一：分配路径生成标准形态码（GB/Z 185.2 §5.2–5.6）

- **段结构**：`1.2.156.3088.`（§5.2 固定前缀）+ 版本 1 位（本栈恒 `1`）+ 注册服务方 ≤6 位 + 注册请求方 ≤6 位 + 本体序列号 ≤9 位，可选实例序列号（≤9 位或特定字符 `0`，§5.6c）。
- **字符集**：每段是「1~Z」共 35 个字符（1-9 与 A-Z，不含 `0`）。十进制序号到 10 就含 `0`，直接照搬只能落进非法段——这正是示意段的成因。故序号写成 **1 起点 35 进制**：第 1 个 `1`、第 10 个 `A`、第 35 个 `Z`、第 36 个 `11`。
- **生成即自检**：`mint_aic` 产出的码立刻交给 `aic_parse`；`None` 时把刚取的序号退回（`self.seq -= 1`）并抛 `InvalidAic`。默认段下不会触发，自定义段（服务方/请求方由接入方给，可能含非法字符）下必触发——所以它不是纯防御臂。
- **AIC 唯一**：`admit` 在写表前遍历条目，同一码绑第二个 URN 直接 `InvalidAic("AIC already bound to …")`（185.2「唯一标识」）。
- **两条入口同一收口**：`admit` = URN 唯一 → 容量 → AIC 唯一 → 凭证主体（`CAIVerifier` + `verified_subject`）→ 写 entry 并落 `Registered` 审计事件，避免「先验凭证还是先占号」在两条路径上分叉。

| 情形 | 0.15.0 生成 | 0.15.2 生成 | `aic_parse` |
| - | - | - | - |
| 首个注册 | `1.2.156.185.2.1.1` | `1.2.156.3088.1.1.1.1` | None → **Some** |
| 第 10 个 | `1.2.156.185.2.1.10`（含 `0`，非法） | `1.2.156.3088.1.1.1.A` | None → **Some** |
| 自定义段（服务方 `34C2`、请求方 `478BDF`） | 不适用 | `1.2.156.3088.1.34C2.478BDF.1` | **Some** |
| 自定义段含 `0` | 不适用 | 拒绝并回退序号 | 失败关闭 |

### 2.3 修法二：外部正式身份码如何接入（`register_with_aic`）

```moonbit
// 段配置：正式值来自 ACPs 注册服务；本栈不代申请，也不猜
let reg = @registry.TokenRegistry::new(aic_provider="34C2", aic_requester="478BDF")
// 原样接入外部码：不消耗本段序号，不改写调用方给出的码
@registry.TokenRegistry::register_with_aic(
  reg, node, verifier,
  aic="1.2.156.3088.1.1.34C2.478BDF.3GF546",  // GB/Z 185.2 附录 C 示例
  now=0L, validity=0L, require_credential=false,
)
```

| 入口 | 谁分配 | 消耗本段序号 | 校验 |
| - | - | - | - |
| `register` / `register_with_validity` | 本栈 | 是 | `mint_aic` → `aic_parse` 自检 → `admit`（URN/AIC 唯一 + 凭证） |
| `register_with_aic` | ACPs 注册服务 | 否 | `aic_parse` 非 `None` → `admit`（同上） |

### 2.4 这个码在七部分里的位置（同一份注册表条目，不另造标识）

| 标准部分 | 落点 | 身份码在这里的角色 |
| - | - | - |
| 185.1 术语与参考模型 | `identity` | AIC 是主体标识，与 URN 并列（URN 管内，AIC 管跨域） |
| 185.2 身份与凭证 | `identity.aic_parse` / `aic_validate`；`registry.mint_aic` | 形态、段宽、字符集、唯一性 |
| 185.3 注册鉴权 | `registry.register_with_aic` → `admit` → `issue_assertion` / `authorize_session` | 条目 `aic` 进断言规范串 `aic=` 行，进 MAC 覆盖 |
| 185.4 描述发布 | `registry/publication.mbt` | 发布记录按 URN 定位；URN↔AIC 在注册表绑定，发布不另造标识 |
| 185.5 发现 | `discovery` | `identity.aic` 随发现结果返回，可按 AIC 过滤/比对 |
| 185.6 信封与协作 | `aip/protocol.mbt` | 注册响应携带的 AIC 按标准形态校验后才置 `Active` |
| 185.7 控制与工具 | `control` / `tooling` | 会话与工具调用以 URN 为主体，`aic_of(urn)` 反查身份码 |

**外部码的语义边界**（不代劳）：服务方段、请求方段由接入方按其在 ACPs 的注册信息给出；实例序列号不由本栈分配（§5.6c 的 `0` 与实例段由签发方给）。登记为 **GAP-48**。

### 2.5 同类缺口的收口（AIP 注册响应）

`aip/protocol.mbt` 的 `handle_register_response` 原先用 `aic_validate`（只要求点分、每段数字/字母），因此外部注册服务回一个历史示意段也能把身份置成 `Active`。0.15.2 改为 `aic_parse`（标准形态），并新增用例：回 `1.2.156.185.2.1.42` 必须 `Registry` 拒绝，且 `aic` 保持空、状态不进入 `Active`；变异 M132 的击杀模式随源码更新。

## 3. 前四次驳回：修法与现状（未回退）

| 驳回 | 修法 | 现状与回归证据 |
| - | - | - |
| 12-11 凭证验证占位 | `CAIVerifier::verify` 返回 `CredentialVerdict?`（主体/签发者/指纹），四入口 `verified_subject` 二次比对 | 回归用例与变异 M66/M67 在门禁内 |
| 12-14 `"*"` 越权 | `scope_subset` fail-closed（双向显式通配） | 256 组子集对 + 4096 组三元穷举；M68 |
| 12-18 §7/§8「不做」 | 0.14.0 建态机，0.15.0 补证书、附加信息、变更载荷、生效判据 | `publication_test.mbt` 52 例；M104–M118 / M124–M125 |
| 12-18 §7 a) 证书 ≠ 回执 | `PublishWarrant` 与 `PublishReceipt` 分开，发布默认持证 | 缺证/摘要不符/签发方不符三条拒绝路径 |

## 4. 逐条证据索引（哪个数字由哪条规则看着）

这张表是给复核用的：左边每一句都是正文里出现过的声称，右边指出它落到哪个文件、被哪条门禁盯着。门禁不是给人看的文档，是 CI 里会红的脚本（`node scripts/check_docs.mjs`）。

| 声称 | 证据来源 | 机器校验 |
| - | - | - |
| 版本 0.15.3（文档内所有版本串、`CHANGELOG` 顶部） | `moon.mod` / `docs/metrics.json` | DG10 / DG11 / DG23 |
| 五次驳回 | `docs/metrics.json` 的 `rejections.dates` | DG24 |
| 发布日、复核日不是笔误 | `metrics.published_at` / `metrics.date` | DG30 |
| `tag v0.15.3` 存在、tag 树内版本一致、tag 在 HEAD 历史内 | git | DG31 |
| CI run `52078012859` 与 `main` @ `e558534` | `metrics.ci` | DG29 |
| 测试 native **538/538**（CI 口径）、便携各 **480/480** | `metrics.tests`；CI 日志 | DG2–DG5（口径一致；数本身来自 CI） |
| 变异 **174/174 KILLED** | `scripts/mutation_test.mbtx` | DG26（点数）；DG2–DG5（文档一致） |
| 核心覆盖 **3168/3180 = 99.6%** | `metrics.coverage`（`node scripts/coverage.mjs` 逐包求和） | DG2–DG5 |
| 形式化证明 **29/29** | `verify/*.mbt` 的 `pub fn` 与 `proof_ensure:` | DG28 |
| 13 个包 | 仓库内 `moon.pkg` 计数 | DG27 |
| 页面自检 **163 项** | `node scripts/check_pages.mjs` 实测 | DG35 |
| 缺口编号（GAP-48 / GAP-50 等）都存在、无重号 | `docs/known-gaps.md` | DG32 |
| 文档里的命令真能跑（开关是脚本认的） | 脚本源码 | DG34 |
| 文档里没有不可见控制字符 | 全部受管文本文件 | DG33 |

## 5. 主动登记的边界（不掩饰）

- **GAP-48（0.15.2 新增）**：注册标准码的接入边界——服务方段/请求方段由接入方按 ACPs 注册信息给出，本栈不代向注册服务申请、不缓存其分配状态；实例序列号不由本栈分配。链验、主体绑定、唯一性三项能力不受影响；接入正式码只需 `register_with_aic` 或构造时给两个段参数，校验代码不变。
- **GAP-50（0.15.2 之后新增）**：用例数分平台——CI（Linux）`moon test --target native` 跑 538 条，本机 Windows 跑 531 条，差 3 条为 `examples/tls_loopback` 的握手用例（Windows 走 schannel，服务端只接受 PKCS#12，GAP-2）。文档里的 538 一律指 CI 口径；本地跑出 531 不是缺陷。
- **GAP-43（0.15.2 收窄）**：0.13.4 登记的三处不可达防御臂中，`register_with_validity` 的 AIC 守卫已换成 `aic_parse` 自检并**可经自定义段到达**（新用例覆盖）；`list_active` / `find_by_capability` 的两处 `None => ()` 仍保留。
- **GAP-45 / GAP-46 / GAP-47**：发布的传输与时刻调度、六处「宜/可」级条款、表 1 自定义数据类型以字符串承载——性质与处置见 `docs/known-gaps.md`，本轮未改。
- **GAP-19 / GAP-20 / GAP-16**：整仓 `coverage report -f summary` 的合并冲突（逐包求和替代）、SM2 无常量时间承诺、`verify` 29 条义务已在 CI prove job 全证。
- **GAP-41 / GAP-42 / GAP-44 / GAP-29**：其余不可达防御臂与变异覆盖边界照旧，7 个插桩点如实计入未覆盖，不造用例凑数。

## 6. 复审入口

```bash
git clone https://github.com/walkzzz/gbz185.mbt && cd gbz185.mbt   # 不要 --depth 1：DG31 要读 tag
moon new ../probe --user coldread --name probe && cd ../probe   # 消费模块（--user/--name 必填）
moon add walkzzz/gbz185.mbt@0.15.3             # 已发布制品，落到 moon.mod
moon test --target native -p registry          # 标准身份码 7 例 + 生命周期
moon test --target native                      # 期望 538/538（CI 口径；Windows 本机 535）
moon run scripts/mutation_test.mbtx            # 期望 174/174 KILLED
node scripts/check_docs.mjs                    # 期望 DG1–DG39 全绿
```

想只看本轮改动：`registry/registry.mbt` 的 `aic_serial_arc` / `mint_aic` / `admit` / `register_with_aic` / `register_with_validity`（自检与回退），`identity/identity.mbt` 的 `aic_parse`，`aip/protocol.mbt` 的 `handle_register_response`。

## 7. 可直接发送的回复正文（复制即用）

```text
老师好，我是「MoonBit 开源大赛-十二月黑客松」报名项目《gbz185.mbt》的蒋本雄。

五次驳回我都认，并且每一条都在仓库里留了痕。当前状态：0.15.3 已由 moon publish 上架 mooncakes（模块接口 `latest_version=0.15.3` 且 `yanked=false`），tag v0.15.3 指向发布提交 7587ff5（制品即该提交的树），CI run 52078012859（main @ e558534）全绿，文档门禁 DG1–DG39 全绿。

最新一次（12-21）的驳回意见成立：注册入口固定生成 1.2.156.185.2.1.{序号} 这种示意段码，而本栈的标准形态解析器 aic_parse 只认 1.2.156.3088. 前缀，源码注释当时还写着"本栈生成示意段、不通过本解析"。等于身份码只在名字上接进了注册流程。0.15.2 从两条路改：

一、分配路径改成标准形态
结构 1.2.156.3088. + 版本(1位) + 服务方(≤6) + 请求方(≤6) + 本体序列(≤9)，每段字符集是 1~Z（1-9 与 A-Z，不含 0）。十进制序号到 10 必含 0，所以序号改写成 1 起点 35 进制：第 10 个是 A、第 35 个是 Z、第 36 个是 11。生成后立即用 aic_parse 自检，不通过就退回序号并抛 InvalidAic。首个注册现在是 1.2.156.3088.1.1.1.1，本栈自己解析得开。

二、外部正式码接入
新增 register_with_aic(reg, node, verifier, aic="…")：码由 ACPs 注册服务分配，本栈只做形态校验与绑定，不消耗本段序号、不改写调用方给的码。段配置由 TokenRegistry::new(aic_provider="34C2", aic_requester="478BDF") 给。附录 C 示例 1.2.156.3088.1.1.34C2.478BDF.3GF546 可直接落表；历史示意段、尾点码一律拒收。

三、两条入口同一收口
admit：URN 唯一 → 容量 → AIC 唯一（同一码绑第二个 URN 直接拒） → 凭证主体（CAIVerifier + verified_subject） → 写条目并落 Registered 审计事件。

四、同类缺口一并收口
AIP 注册响应 aip/protocol.mbt 原先只过宽松点分校验，现在也用 aic_parse；回历史示意段会被拒，身份不会进 Active。

五、七部分怎么共用这个码
185.2 定形态（identity.aic_parse）、185.3 注册与断言（条目 aic 进断言规范串的 aic= 行）、185.4 发布按 URN 定位、185.5 发现随节点返回 aic、185.6 注册响应严格校验后才 Active、185.7 会话与工具用 aic_of(urn) 反查。外部码的段由接入方给、实例段不由本栈分配，这条边界登记为 GAP-48。

证据（0.15.2 实跑）：
  registry/registry_aic_test.mbt 7 例（生成码逐段断言、35 进制边界、外部码原样接入、示意段拒收、一码一主体、外部码不占序号、自定义段与非法段）
  aip/protocol_deep_test.mbt 新增 1 例（注册响应拒收历史示意段）
  native 538/538（Linux/CI 口径）；js/wasm/wasm-gc 各 480/480
  本机 Windows 单跑为 535，差 3 条是 tls_loopback 里 #cfg(not(platform="windows")) 的握手用例（Windows 走 schannel，服务端只接受 PKCS#12，GAP-2、GAP-50），CI 的 ubuntu job 全跑
  变异 174/174 KILLED（新增 M159–M162 专打唯一性比对、35 进制偏移、两条形态守卫；M163–M170 覆盖硬化边界）
  核心覆盖 3168/3180 = 99.6%；moon check 四目标零警告；DG1–DG39 全绿

前四次驳回的修复原样保留：凭证验证返回身份结论（12-11）、通配 fail-closed（12-14）、185.4 §7/§8 态机与发布证书（12-18 两次）。

0.15.2 之后我又把「文档说的和仓库实际不一致」这类问题做成了 CI 规则：版本串、驳回次数、CI run 与 head、发布日期、发布三件套、缺口台账编号、文档命令行的开关，全都由脚本比对，写错就红。

若仍有不满足之处，请指出具体条款号，我按条整改并在同一仓库留痕，谢谢。
```

## 8. 立项评审版回复正文（复制即用）

> 与 §7 的区别：§7 是 12-21 驳回后的**初审回复**（讲 AIC 怎么改）；这一版是**立项评审**用，讲「五次驳回是同一类问题、现在怎么被规则守住、立项后三个月交什么」。全篇数字都取自 `docs/metrics.json` 与门禁实测，改数字请先改事实源。

```text
老师好，我是「MoonBit 开源大赛-十二月黑客松」报名项目《gbz185.mbt》的蒋本雄。这是立项评审的正式回复。

一、五次驳回是同一类问题，不是五次措辞
12-11 凭证验证占位、12-14 scope 通配符跳检、12-18 两次（185.4 §7/§8 误写「不做」、发布证书与回执混用）、12-21 注册入口生成示意段 AIC——每条都指向同一件事：文档声称的事与仓库实况不一致。现在这一类问题由 39 条可执行文档门禁（DG1–DG39）在 CI 里守着：版本串、驳回次数、CI run 与 head、发布日、发布三件套、缺口编号、章节互指、标题版本、反序版本句、派生数字同源，写错即红；门禁自己的判据另有 91 条负例夹具，CI 第一步就跑。

二、当前状态（可复核）
0.15.3 已发布至 mooncakes；13 个包；native 538/538（Linux/CI 口径）、便携 480/480 × 3；变异 174/174 KILLED；核心 12 包覆盖 3168/3180 = 99.6%；moon prove 29/29；页面自检 163 项；许可 27/27。文档 49 份、活文档 33 份，每份带状态抬头。

三、十五分钟内可以自己验
回应信 §6 给了可直接照抄的命令（两个坑已写在里面：不要 --depth 1、moon add 必须在消费模块里跑），在空目录实测 14 分 47 秒出全部结论，逐步耗时见 coldread-20261224.md。

四、立项之后三个月交什么
M1 跨版本并存升级与回滚（T0+4 周）、M2 一轮外部互操作一致性测试（T0+8 周）、M3 transport_async 契约补齐与覆盖率整仓口径（T0+12 周）——每项都写了交付物、时间盒和「评审怎么自己验」，见 docs/roadmap.md 的里程碑表。三个月内不做的五项（SM2 常量时间、mTLS 双向证书、185.1 组织内流程、控制层组织侧、通用 X.509 解析库）也已写明，到期不必解释。

五、主动承认的边界
SM2 是非常量时间实现、未过国密认证（GAP-20）；无第三方互操作实证，当前全部为自测口径；99.6% 是核心 12 包的逐包求和口径，整仓 -f summary 仍受上游合并缺陷影响（GAP-19）。

请指具体条款号，我按条整改并在同一仓库留痕。
```
