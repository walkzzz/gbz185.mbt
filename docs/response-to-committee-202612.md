# 对组委会五次初审驳回的回应（gbz185.mbt 0.15.1）

> 状态：【现行 · 0.15.1】｜责任：walkzzz｜数字口径：docs/metrics.json（`node scripts/check_docs.mjs` 校验）

回应对象：2026-12-11、12-14、12-18（两次）、12-21《未通过报名初审》通知。全文可直接转发。

## 0. 结论

1. **2026-12-21 驳回成立。** 0.15.0 的注册入口生成的是示意段码 `1.2.156.185.2.1.{序号}`，而本栈标准形态解析器 `aic_parse` 只接受 `1.2.156.3088.` 前缀；源码注释当时甚至写明「本栈内生成 AIC 使用示意段，不通过本解析」。生成的码自己解析不了，身份码只在名字上接进了注册流程。
2. **0.15.1 不是补措辞。** 分配路径改为标准形态（`1.2.156.3088.1.{服务方}.{请求方}.{35 进制序号}`），生成后立即用 `aic_parse` 自检，失败关闭并回退已取序号；新增 `register_with_aic`，外部注册服务（ACPs）分配的正式码原样接入，不消耗也不改写本段序号。
3. **同类缺口一并收口**：AIP 注册响应（`aip/protocol.mbt`）原先只过宽松点分校验，现与注册表侧同一把尺子——标准形态，历史示意段拒收，并新增黑盒用例钉住。
4. **七部分如何共用这一个码**在 §3 逐条列表：身份码进注册表后，断言/会话（185.3）、发布（185.4）、发现（185.5）、信封与注册响应（185.6）、控制与工具（185.7）读的都是同一条目里的 `aic`。
5. **本轮实测**：native **534/534**、便携目标（js/wasm/wasm-gc）各 **476/476**、变异 **170/170 KILLED**、核心覆盖 **3164/3176 = 99.6%**、文档门禁 DG1–DG22 全绿；版本号升至 0.15.1（moon.mod，与本次提交同源）。CI 在当前 HEAD `263c8f9` 上 [run 50945548102](https://github.com/walkzzz/gbz185.mbt/actions/runs/50945548102) 全 job success（含 mutation matrix、prove、ubuntu/windows 双 native）。
6. **已上架、可直接复验**：0.15.1 已 `moon publish` 上架，`GET https://mooncakes.io/api/v0/modules/walkzzz/gbz185.mbt` 返回 `latest_version=0.15.1`、`build_status=success`（2026-12-22 复核）；在独立模块 `moon add walkzzz/gbz185.mbt@0.15.1` 跑制品探针，输出与本信 §5 一致。
7. **一处口径要说明**：native 534 是 Linux/CI 口径；本机 Windows 跑出 531，差 3 条是 `examples/tls_loopback/tls_loopback_test.mbt` 中 `#cfg(not(platform="windows"))` 的握手类用例（Windows 走 schannel，服务端只接受 PKCS#12，GAP-2）。这不是用例缺失，CI 的 ubuntu job 全跑。
8. **前四次驳回的修复原样保留**，逐条现状见 §6；新增与收窄的边界登记在 §7，不粉饰。

## 1. 事实核对（三处证据，指向同一件事）

| 位置 | 0.15.0 原文 | 性质 |
| - | - | - |
| `registry/registry.mbt`（注册入口） | `let aic = "1.2.156.185.2.1.\{guarded}"` | 注册即固定生成示意段，无标准形态 |
| `identity/identity_test.mbt` | `assert_true(@identity.aic_parse("1.2.156.185.2.1.42") is None)` | 项目自证：生成的码不被自己的解析器接受 |
| `identity/identity.mbt`（`aic_parse` doc） | 「本栈内生成 AIC 使用示意段 `1.2.156.185.2.*`，不通过本解析」 | 注释把缺陷写成既定事实 |

驳回第 2 句（申报材料未说明外部正式码如何接入）同样成立：0.15.0 只有「自建节点自动分配」一条入口，没有把外部码带进来的 API，也没有说明它如何进入七部分。

## 2. 修法一：分配路径生成标准形态码（GB/Z 185.2 §5.2–5.6）

- **段结构**：`1.2.156.3088.`（§5.2 固定前缀）+ 版本 1 位（本栈恒 `1`）+ 注册服务方 ≤6 位 + 注册请求方 ≤6 位 + 本体序列号 ≤9 位，可选实例序列号（≤9 位或特定字符 `0`，§5.6c）。
- **字符集**：每段是「1~Z」共 35 个字符（1-9 与 A-Z，不含 `0`）。十进制序号到 10 就含 `0`，直接照搬只能落进非法段——这正是示意段的成因。故序号写成 **1 起点 35 进制**：第 1 个 `1`、第 10 个 `A`、第 35 个 `Z`、第 36 个 `11`。
- **生成即自检**：`mint_aic` 产出的码立刻交给 `aic_parse`；`None` 时把刚取的序号退回（`self.seq -= 1`）并抛 `InvalidAic`。默认段下不会触发，自定义段（服务方/请求方由接入方给，可能含非法字符）下必触发——所以它不是纯防御臂。
- **AIC 唯一**：`admit` 在写表前遍历条目，同一码绑第二个 URN 直接 `InvalidAic("AIC already bound to …")`（185.2「唯一标识」）。
- **两条入口同一收口**：`admit` = URN 唯一 → 容量 → AIC 唯一 → 凭证主体（`CAIVerifier` + `verified_subject`）→ 写 entry 并落 `Registered` 审计事件，避免「先验凭证还是先占号」在两条路径上分叉。

| 情形 | 0.15.0 生成 | 0.15.1 生成 | `aic_parse` |
| - | - | - | - |
| 首个注册 | `1.2.156.185.2.1.1` | `1.2.156.3088.1.1.1.1` | None → **Some** |
| 第 10 个 | `1.2.156.185.2.1.10`（含 `0`，非法） | `1.2.156.3088.1.1.1.A` | None → **Some** |
| 自定义段（服务方 `34C2`、请求方 `478BDF`） | 不适用 | `1.2.156.3088.1.34C2.478BDF.1` | **Some** |
| 自定义段含 `0` | 不适用 | 拒绝并回退序号 | 失败关闭 |

## 3. 修法二：外部正式身份码如何接入（`register_with_aic`）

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

**这个码在七部分里的位置**（同一份注册表条目，不另造标识）：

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

## 4. 同类缺口的收口（AIP 注册响应）

`aip/protocol.mbt` 的 `handle_register_response` 原先用 `aic_validate`（只要求点分、每段数字/字母），因此外部注册服务回一个历史示意段也能把身份置成 `Active`。0.15.1 改为 `aic_parse`（标准形态），并新增用例：回 `1.2.156.185.2.1.42` 必须 `Registry` 拒绝，且 `aic` 保持空、状态不进入 `Active`；变异 M132 的击杀模式随源码更新。

## 5. 证据

| 项 | 内容 |
| - | - |
| `registry/registry_aic_test.mbt`（新增 7 例） | 生成码 == `1.2.156.3088.1.1.1.1` 且各段（版本/服务方/请求方/本体）逐段断言；第 10 个序号 == `…1.1.1.A`；外部附录 C 码原样落表；历史示意段与尾点码拒收；一码不得绑两 URN；外部码不消耗序号（随后自建仍为 `…1.1.1.1`）；自定义段 `34C2`/`478BDF` 生效、非法段 `0` 拒绝且表为空 |
| `aip/protocol_deep_test.mbt`（新增 1 例） | 注册响应带历史示意段 → `Registry` 拒绝，身份不置 `Active` |
| 第六轮加固（新增 10 例） | 失败注册回滚序列号与分配区间耗尽短路、AIC 冲突回滚、断言序列饱和拒绝、凭证缺时钟过期拒绝（认证/续期/断言）、控制卡/工具空白字段拒绝、空会话负到期拒绝、裸群组前缀派发拒绝 |
| 测试 | native **534/534**；js / wasm / wasm-gc 各 **476/476**（差额 58 全为 native-only 包） |
| 变异 | **170/170 KILLED**；本轮新增 M159（`admit` 唯一性比对反转）、M160（35 进制偏移丢失）、M161（`register_with_aic` 形态守卫移除）、M162（分配路径自检移除）、M163–M170（第六轮硬化八点） |
| 覆盖率 | 核心 **3164/3176 = 99.6%**（`node scripts/coverage.mjs` 逐包求和；`registry/registry` 283/291 = 97.2%） |
| 门禁 | `moon check --target all --warn-list +73 --deny-warn` 零警告；`check_pages` 163 项；`check_licensing` 27/27；`check_docs` DG1–DG22 全绿 |
| CI（当前 HEAD） | [run 50945548102](https://github.com/walkzzz/gbz185.mbt/actions/runs/50945548102)（commit `263c8f9`）：check 四目标、`.mbti` contract、prove、coverage、mutation matrix、native ubuntu·windows、便携 js·wasm·wasm-gc 全 success；macOS 按需 job 未触发 |
| 线上制品 | mooncakes `latest_version=0.15.1`、`build_status=success`（2026-12-22 复核）；独立模块 `moon add walkzzz/gbz185.mbt@0.15.1` 跑探针：`no warrant: rejected` / `warrant … digest=d213` / `receipt … audit_seq=3` / `change … state=applied live_version=1.0.1` / `after withdraw live: false`，与 0.15.0 探针输出逐行一致，说明 0.15.1 只增不改 |

## 6. 前四次驳回的处置现状（未回退）

| 驳回 | 修法 | 现状 |
| - | - | - |
| 12-11 凭证验证占位 | `CAIVerifier::verify` 返回 `CredentialVerdict?`（主体/签发者/指纹），四入口 `verified_subject` 二次比对 | 回归用例与变异 M66/M67 在门禁内 |
| 12-14 `"*"` 越权 | `scope_subset` fail-closed（双向显式通配） | 256 组子集对 + 4096 组三元穷举；M68 |
| 12-18 §7/§8「不做」 | 0.14.0 建态机，0.15.0 补证书、附加信息、变更载荷、生效判据 | `publication_test.mbt` 52 例；M104–M118 / M124–M125 |
| 12-18 §7 a) 证书 ≠ 回执 | `PublishWarrant` 与 `PublishReceipt` 分开，发布默认持证 | 缺证/摘要不符/签发方不符三条拒绝路径 |

## 7. 主动登记的边界（不掩饰）

- **GAP-48（0.15.1 新增）**：注册标准码的接入边界——服务方段/请求方段由接入方按 ACPs 注册信息给出，本栈不代向注册服务申请、不缓存其分配状态；实例序列号不由本栈分配。链验、主体绑定、唯一性三项能力不受影响；接入正式码只需 `register_with_aic` 或构造时给两个段参数，校验代码不变。
- **GAP-43（0.15.1 收窄）**：0.13.4 登记的三处不可达防御臂中，`register_with_validity` 的 AIC 守卫已换成 `aic_parse` 自检并**可经自定义段到达**（新用例覆盖）；`list_active` / `find_by_capability` 的两处 `None => ()` 仍保留。
- **GAP-45 / GAP-46 / GAP-47**：发布的传输与时刻调度、六处「宜/可」级条款、表 1 自定义数据类型以字符串承载——性质与处置见 `docs/known-gaps.md`，本轮未改。
- **GAP-19 / GAP-20 / GAP-16**：整仓 `coverage report -f summary` 的合并冲突（逐包求和替代）、SM2 无常量时间承诺、`verify` 29 条义务已在 CI prove job 全证。
- **GAP-41 / GAP-42 / GAP-44 / GAP-29**：其余不可达防御臂与变异覆盖边界照旧，7 个插桩点如实计入未覆盖，不造用例凑数。

## 8. 复审入口

```bash
git clone https://github.com/walkzzz/gbz185.mbt && cd gbz185.mbt
moon test --target native -p registry          # 标准身份码 7 例 + 生命周期
moon test --target native                      # 期望 534/534
moon run scripts/mutation_test.mbtx            # 期望 170/170 KILLED
node scripts/check_docs.mjs                    # 期望 DG1–DG22 全绿
```

想只看本轮改动：`registry/registry.mbt` 的 `aic_serial_arc` / `mint_aic` / `admit` / `register_with_aic` / `register_with_validity`（自检与回退），`identity/identity.mbt` 的 `aic_parse`，`aip/protocol.mbt` 的 `handle_register_response`。

## 9. 可直接发送的回复正文（复制即用）

```text
老师好，我是「MoonBit 开源大赛-十二月黑客松」报名项目《gbz185.mbt》的蒋本雄。

12-21 的驳回意见成立：注册入口固定生成 1.2.156.185.2.1.{序号} 这种示意段码，而本栈的标准形态解析器 aic_parse 只认 1.2.156.3088. 前缀，源码注释当时还写着"本栈生成示意段、不通过本解析"。等于身份码只在名字上接进了注册流程。0.15.1 从两条路改：

一、分配路径改成标准形态
结构 1.2.156.3088. + 版本(1位) + 服务方(≤6) + 请求方(≤6) + 本体序列(≤9)，每段字符集是 1~Z（1-9 与 A-Z，不含 0）。十进制序号到 10 必含 0，所以序号改写成 1 起点 35 进制：第 10 个是 A、第 35 个是 Z、第 36 个是 11。生成后立即用 aic_parse 自检，不通过就退回序号并抛 InvalidAic。首个注册现在是 1.2.156.3088.1.1.1.1，本栈自己解析得开。

二、外部正式码接入
新增 register_with_aic(reg, node, verifier, aic="…")：码由 ACPs 注册服务分配，本栈只做形态校验与绑定，不消耗本段序号、不改写调用方给的码。段配置由 TokenRegistry::new(aic_provider="34C2", aic_requester="478BDF") 给。附录 C 示例 1.2.156.3088.1.1.34C2.478BDF.3GF546 可直接落表；历史示意段、尾点码一律拒收。

三、两条入口同一收口
admit：URN 唯一 → 容量 → AIC 唯一（同一码绑第二个 URN 直接拒） → 凭证主体（CAIVerifier + verified_subject） → 写条目并落 Registered 审计事件。

四、同类缺口一并收口
AIP 注册响应 aip/protocol.mbt 原先只过宽松点分校验，现在也用 aic_parse；回历史示意段会被拒，身份不会进 Active。

五、七部分怎么共用这个码
185.2 定形态（identity.aic_parse）、185.3 注册与断言（条目 aic 进断言规范串的 aic= 行）、185.4 发布按 URN 定位、185.5 发现随节点返回 aic、185.6 注册响应严格校验后才 Active、185.7 会话与工具用 aic_of(urn) 反查。外部码的段由接入方给、实例段不由本栈分配，这条边界登记为 GAP-48，写在 docs/known-gaps.md。

证据（0.15.1 实跑，2026-12-22 复核）：
  registry/registry_aic_test.mbt 7 例（生成码逐段断言、35 进制边界、外部码原样接入、示意段拒收、一码一主体、外部码不占序号、自定义段与非法段）
  aip/protocol_deep_test.mbt 新增 1 例（注册响应拒收历史示意段）
  native 534/534（Linux/CI 口径）；js/wasm/wasm-gc 各 476/476
  本机 Windows 的 native 是 531，差 3 条是 tls_loopback 里 #cfg(not(platform="windows")) 的握手用例（Windows 走 schannel，服务端只接受 PKCS#12，GAP-2），CI 的 ubuntu job 全跑
  变异 170/170 KILLED（新增 M159–M162 专打唯一性比对、35 进制偏移、两条形态守卫；M163–M170 覆盖第六轮硬化边界）
  核心覆盖 3164/3176 = 99.6%；moon check 四目标零警告；DG1–DG22 全绿
  CI 在当前 HEAD 263c8f9 上 run 50945548102 全 job success（含 mutation matrix 与 prove）
  tag v0.15.1 与本次提交同源；0.15.1 已 moon publish 上架，目录 API 返回 latest_version=0.15.1、build_status=success（2026-12-22 复核）
前四次驳回的修复原样保留：凭证验证返回身份结论（12-11）、通配 fail-closed（12-14）、185.4 §7/§8 态机与发布证书（12-18 两次）。

若仍有不满足之处，请指出具体条款号，我按条整改并在同一仓库留痕，谢谢。
```
