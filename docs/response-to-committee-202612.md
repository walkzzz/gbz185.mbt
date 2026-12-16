# 对组委会两次初审驳回的回应（gbz185.mbt 0.13.7）

> 状态：【现行 · 0.13.7】｜责任：walkzzz｜数字口径：docs/metrics.json（`node scripts/check_docs.mjs` 校验）

回应对象：2026-12-11 与 2026-12-14 两次《未通过报名初审》通知。全文可直接转发。

## 0. 结论

1. **本轮（12-14）驳回成立。** `registry/scope.mbt` 的 `scope_subset` 把子集合里的 `"*"` 当作可忽略项跳过，于是「请求全部权限」在只授 `cap:read` 时也返回真，断言校验、会话授权、委托链三处同时越权。
2. **已按 fail-closed 修复并发布。** 代码修复首发于 0.8.2，文档同步版为 0.8.3，随后 0.9.0 把同一方向从「范围」推进到「签名主体」，0.9.1 把变异矩阵扩到会话授权门禁、工具表约束与 wire 严格性，0.9.2 再补「时钟缺省不得等于永不过期」，0.9.3 修掉 CI `+73` 门禁抓出的包内冗余注解，0.9.4 把 6 个「只在拒绝时执行」的臂（未注册主体、已吊销主体、验签失败、审计链截尾）逐条打上测试与变异点，0.9.5 把文档门禁从 9 条扩到 12 条，0.9.6 再扩到 14 条，0.9.7 补到 16 条（缺陷计数 + 门禁范围自检），0.9.8 补到 18 条（条数散文 + 规则清单逐条对应），0.9.9 再补到 19 条（CI 定义与「本地绿、CI 不跑」都入检）；**0.10.0 转入协议语义层**，补掉委托签发侧的有界性缺口（F-14：`ttl<=0` 或 `now+ttl==0` 曾能签出永久委托）；mooncakes 最新为 `walkzzz/gbz185.mbt@0.13.7`（`build_status=success`），仓库 tag `v0.13.4`。
3. **同批消解了审计发现的 14 项同类缺陷**（F-05~F-18），门禁：native **433/433**、变异 **103/103 KILLED**、核心覆盖 **2456/2463 = 99.7%**、CI 10 项门禁全绿（macOS 原生 job 因托管 runner 连续未分配改为按需触发，不阻断）。
4. **0.9.0 进一步关闭「委托链每跳公钥未绑定」**：旧路径一把钥匙能验完整条链，库无法判定「这一跳是谁签的」；现提供 `DelegationKeyRing` + `verify_delegation_chain_bound`，缺钥判 `UnknownDelegator`（fail-closed），M71/M72 守护。此举针对驳回原文「委托链」半边，把「超出已授」的两个维度（范围、签名人）都堵住。

## 1. 本轮驳回：`"*"` 被跳过导致全量越权

**驳回原文**：「会话授权和委托链会放行超出已授范围的全部权限。registry/scope.mbt 跳过子范围中的 `"*"`，使只有 `cap:read` 的授权也能通过全部权限校验。」

### 1.1 事实核对

0.8.1 的实现（`registry/scope.mbt`）：

```text
for s in sub {
  if s == "*" { continue }        // 子集合里的 "*" 被当成「无需检查」
  ...
}
```

`"*"` 在该模型里表示「全部能力」，不是「随便」。跳过它，等价于「请求全量 = 无需授权」。这个函数不是局部工具函数，而是三处判定的共同底座：

| 调用点 | 被放行的东西 |
| - | - |
| `check_assertion` | 断言的 `scope` 是否覆盖本次请求 |
| `authorize_session` | 会话授权范围是否覆盖实际操作 |
| `verify_delegation_chain` | 每跳范围是否单调收窄 |

### 1.2 修法：通配必须双向显式（fail-closed）

`sub` 含 `"*"` 时，只有 `sup` 也含 `"*"` 才成立；`sup` 含 `"*"` 仍覆盖任意请求（授予方向不变）。

| 请求 `sub` | 授予 `sup` | 修前 | 修后 |
| - | - | - | - |
| `["*"]` | `["cap:read"]` | true ❌ | **false** |
| `["cap:read", "*"]` | `["cap:read"]` | true ❌ | **false** |
| `["*"]` | `["*"]` | true | true |
| `["cap:read"]` | `["*"]` | true | true |
| `["cap:read"]` | `["cap:write"]` | false | false |

### 1.3 回归证据

| 证据 | 落点 |
| - | - |
| 双向成对用例（父方向 + 子方向，含混合 `["cap:read","*"]`） | `registry/scope_test.mbt` |
| 代数穷举：256 组子集对 + 4096 组三元（自反 / 传递 / 通配支配 / 授予单调） | `registry/scope_algebra_test.mbt` |
| 变异点 **M68**：把「跳过子集合 `"*"`」硬编码回去，必须被用例杀死 | `scripts/mutation_test.mbtx` |
| 命令 | `moon test --target native`（期望 **433/433**）；`moon run scripts/mutation_test.mbtx`（期望 **103/103 KILLED**） |

## 2. 上一轮驳回（12-11）：凭证验证占位实现

- **事实核对**：0.7.3 的 `CAIVerifier` 实现确实是 `fn verify(_self, _cai) { true }`，X.509 示例也没把传入凭证接入断言签发——驳回逐字成立。
- **处置**：0.8.0 把返回值改成 `verify(cai_ref, subject_urn) -> CredentialVerdict?`，结论携带主体 / 签发者 / SM3 指纹，指纹进 `gbz185.3/assertion@4` 签名；0.8.1 把示例升级为 CA → 叶两段链（锚只放 CA 根）。
- **仍未闭环的一半**：当时 `register` / `update` / `renew` / `authenticate` 只判断「校验器没返回 `None`」，宽松校验器回答别人的主体也放行。0.8.2 用 `verified_subject` 在四个入口统一二次比对（F-07）。
- 逐条对照见 `submission-202612.md` §2 与 `mvp-credential-chain.md` §5。

## 3. 同批消解的 14 项缺陷（F-05~F-18）

| 编号 | 症状 | 修法 | 证据 |
| - | - | - | - |
| F-05 | 时钟容忍窗口内重放：nonce 在 `[exp, exp+skew]` 被提前清掉 | `purge_nonces` 增 `skew~`，判据改 `expires_at < now - skew` | M51 + 重放用例 |
| F-06 | 注销后立即重注册，上一轮断言复活 | 逐 URN 墓碑 `epoch_tombstones`，重注册取「墓碑 + 1」 | 生命周期用例 |
| F-07 | 四入口未复验校验器主体 | `verified_subject(verifier, cai_ref, urn)` 统一二次比对 | M10 |
| F-08 | `update` 传不带凭证的节点可擦掉绑定，之后免证续期 | 已有绑定而新节点未带凭证 → `CredentialDenied` | M69 |
| F-09 | 世代下限是注册表级单值，注销任一会抬高全表 | 改逐 URN 墓碑（只影响本 URN） | 多主体用例 |
| F-10 | 委托链第一跳可自封根范围 | `verify_delegation_chain` 增 `root_scope~`，非空时首跳必须为其子集 | M70 |
| F-11 | JSON 小数被静默截断（`1.9 → 1`） | `reject_fractional`：2^53 内非整值 → `BadType(key,"integer")` | `wire/wire_errors_test.mbt` |
| F-12 | 无凭证注册是唯一可走路径 | `register(_with_validity)` 增 `require_credential~`，`true` 时无凭证即拒绝 | 两例（拒绝 / 默认放行） |
| F-13 | 时钟缺省即「永不过期」：`now` 默认 0，带有效期的断言/委托/会话授权在调用方漏传时钟时全部放行 | 三处守卫：断言 `expires_at != 0 && now <= 0 → Expired`、委托跳 `→ DelegationExpired`、会话到期授权 `→ 不放行` | M83/M84/M85 + 3 例 |
| F-14 | 委托签发侧无过期下界：`ttl <= 0` 时 `expires_at = now + ttl` 可能落 0，而 0 被校验侧当「永不过期」 | `ttl <= 0` 或算不出正的有效期 → 按已过期签发（`now - 1`），四项用例覆盖 `now=0/ttl=0`、`now=100/ttl=0`、`now=5/ttl=-5`、`now=-5/ttl=5` | 4 例 + M91–M94 |
| F-15 | 未来签发的令牌被当已生效：`iat` 只进签名规范串、不参与判定 | 断言 `NotYetValid`、委托 `DelegationNotYetValid`，判据 `iat - skew > now`，仅在非零时钟下判定 | 3 例 + M95/M96 |
| F-16 | 委托链跳数无上界，构造长链零权限（DoS 面） | 两个校验入口新增 `max_hops~`（缺省 32），超限在验签前判 `ChainTooLong` | 1 例 + M97 |

| F-17 | 断言签发侧只挡 `ttl <= 0`，没挡 `now + ttl == 0`；校验侧把 `expires_at == 0` 读作「不限时」，且「无时钟即拒」的守卫在哨兵命中时整段跳过 | 算不出正的有效期一律 `CredentialDenied`（断言不允许无界，不做降级签发） | 1 例（含否定臂）+ M98 |
| F-18 | SM2 随机源退化会让进程 abort：`sm2_sign` 把随机源原样交给上游，上游连续抽到退化 nonce（全零 / `≥ n`）直接 `panic`；`signer`（断言签发）正走这条路，一次熵源故障即打死宿主进程，与本包「前置边界校验防 abort」相反 | `sm2_sign` 自抽 nonce：形状错（非 32 字节）立即 `InvalidKey`，取值退化重抽至多 8 次后 `InvalidKey`，合法转 `sm2_sign_with_k`（两路同判据、签名逐字节一致） | 1 例（5 组断言）+ M101–M103 |
## 4. 负例（全部要求失败，失败即通过）

| 输入 | 期望 |
| - | - |
| 只授 `cap:read`，请求 `["*"]`（断言 / 会话 / 委托三处） | 失败（`ScopeEscalation` 或授权拒绝） |
| 同一凭证、换被鉴权主体 | `CredentialDenied` |
| 非 PEM / 空字符串 | 拒绝 |
| 已过期凭证 | 拒绝 |
| 锚集合里没有该签发者 | `UntrustedIssuer` |
| 换一份凭证配旧断言 | `CredentialMismatch` |
| 篡改断言正文（含 `cred=` 行） | `BadSignature` |
| 同一断言在 `[exp, exp+skew]` 内重放 | 第二次 `Replayed` |
| 注销后重注册、用上一轮断言 | `StaleEpoch` |
| 宽松校验器回答别人的 subject（四入口） | `CredentialDenied` |
| `update` 剥掉凭证绑定 | `CredentialDenied` |
| 委托首跳声明超出 `root_scope` | `ScopeEscalation` |
| `json_int64_field` 收到 `1.9` | `BadType(_, "integer")` |

## 5. 工程证据（2026-12-16 本机复跑）

| 门禁 | 结果 | 命令 |
| - | - | - |
| 四目标零警告 | 通过 | `moon check --target all --warn-list +73 --deny-warn` |
| 测试 | native **433/433**；js / wasm / wasm-gc 各 **379/379** | `moon test --target <t>` |
| 覆盖率 | 核心包 **2456/2463 = 99.7%**（12 包里 8 个到 100%）；`registry/scope.mbt` **12/12**、`registry/assertion.mbt` **134/134**、`registry/delegation.mbt` **50/50**、`control/control` **363/363**、`wire/wire` **189/189**、`identity/identity` **77/77**、`discovery/discovery` **76/76** 均为 100.0%；余 7 点为已登记不可达（GAP-41/42/43/44） | `node scripts/coverage.mjs` |
| 变异 | **103/103 KILLED** | `moon run scripts/mutation_test.mbtx` |
| 形式化证明 | **29 条义务 / 29 函数全证** | `moon prove`（WSL） |
| CI | 0.13.7 提交 `eb37791`（CI #143）、0.13.6 提交 `ff5bdc0`（CI #141）、0.13.5 提交 `03775f8`（CI #139）与 0.13.4 提交 `817b17c`（CI #137）的 10 项门禁全绿（0.13.3 的 tag 提交 `551323d` 为 #135）（0.13.2 的 tag 提交 `ff616ea` 为 #132 success；红过的 #128/#130 是门禁与流程抓到的真实失步，成因见 CHANGELOG）（[run 清单](https://github.com/walkzzz/gbz185.mbt/actions/workflows/ci.yml?query=branch%3Amain)：check 四目标（含 `--warn-list +73`）/ js·wasm·wasm-gc / native ubuntu·windows / prove / coverage / mutation / `.mbti` 漂移）；0.9.2 的同名 check job 曾因本地未开 `+73` 漏掉一处包内冗余注解而红（run 49442134603），0.9.3 已把本地门禁改成与 CI 逐字一致（见 [test-audit §15](test-audit-20261214.md)）；macOS 原生 job 改为 `workflow_dispatch` 按需（见 §9） | GitHub Actions |
| 许可与分发 | 27/27 PASS | `node scripts/check_licensing.mjs` |
| 页面门禁 | 163 项 PASS | `node scripts/check_pages.mjs` |
| 文档治理 | DG1–DG20 全绿 | `node scripts/check_docs.mjs` |

## 6. 主动登记的边界（不掩饰）

- **GAP-30**：`require_credential` **默认 false**——「注册必须有过程凭证」需部署显式打开；库不替调用方选策略。
- **GAP-31（0.9.0 已关）**：每跳公钥绑定由 `DelegationKeyRing` 强制；剩余边界是「根的信任锚」——root 真实持有什么、其公钥是否可信由调用方给定（库为 sans-I/O 协议层，不内含 PKI）。
- **GAP-32**：墓碑饱和于 `Int32` 上限，方向 fail-closed（锁死不越权）。
- **GAP-33**：整值性只在 2^53 内强制；超出交给 `verify.in_js_safe_domain`。
- **GAP-19**：`moon coverage report -f summary` 整仓合并仍报 `conflicting trace metadata`，核心口径由 `coverage.mjs` 逐包求和复算。
- **GAP-20**：`sm/` 是 `mooncry` 薄包装，不承诺常量时间，未过国密认证。
- **GAP-41（0.13.1 新增）**：`sm4_cbc_decrypt` 里 `Err(_) => InvalidData` 是长度守卫之后的**不可达防御臂**，我们选择保留并在源码注明理由（上游错误契约一变就漏半截明文），该 1 个插桩点如实计入未覆盖，不造用例凑数——`sm` 覆盖因此停在 **180/181 = 99.4%**。

- **GAP-42（0.13.2 新增）**：`tooling` 的两个报文级形状臂（`ToolSync`/`ToolUpdate` 的 `BadType("sync"/"update","object")`）被前置字段守卫挡成不可达，**保留并注明**；`tooling` 覆盖停在 **298/300 = 99.3%**，那 2 个点如实计入不可达，用例断言的是**实际**错误分型 `syncType/object`。
- **GAP-43（0.13.4 新增）**：`registry/registry.mbt` 三处防御臂（`list_active`/`find_by_capability` 的 `None => ()`、`register_with_validity` 的 `InvalidAic` 守卫）在正常路径打不到，保留并加中英双语注释；该 3 点如实计入不可达。
- **GAP-44（0.13.7 新增）**：`signer/sm2_signer.mbt` 的 `catch { _ => false }` 同理保留——`verify_claims` 是 trait 的 `Bool` 契约，不能为了 1 个覆盖率点改成 `raise`；该 1 点如实计入不可达。
- **GAP-29（已收窄，未清零）**：变异矩阵覆盖 28 个源文件、103 个点（0.9.1 起含 `aip/auth.mbt`、`tooling/toolcall.mbt`、`wire/helpers.mbt`）；仍未覆盖编解码其余臂、`wire/errors.mbt`、`sm/` 常量时间与工具表其余约束。

## 7. 复审入口

- 仓库：<https://github.com/walkzzz/gbz185.mbt>；最新发布点 tag **`v0.13.7`**（文档门禁 DG1–DG20，20 条全绿；DG10 已覆盖全部活文档的安装指令），上一发布点 `v0.9.8`（18 条）/ `v0.9.7`（16 条）/ `v0.9.6`（14 条）/ `v0.9.5`（12 条），再往前 `v0.9.4`（拒绝臂补测 + 变异 90 点）/ `v0.9.3`（CI `+73` 注解修正）/ `v0.9.2`（时钟缺省守卫）/ `v0.9.1`（变异矩阵扩容）/ `v0.9.0`（委托链每跳公钥绑定），更早 `v0.8.3`（材料同步）/ `v0.8.2`（`be8cdfe`，通配越权修复首发）。
- 制品：`moon add walkzzz/gbz185.mbt@0.13.7`（2026-12-16 发布；目录 API 实测 `latest_version=0.13.7`、`build_status=success`）。0.10.0 是协议行为变更（委托签发侧的过期下界，F-14）；0.11.0 继续补**时间窗口的另一向**（`iat` 在未来的令牌不再当已生效，F-15）并给委托链加跳数上界（F-16）；0.9.4–0.9.9 之间协议行为一致（仅测试、文档、门禁脚本与 CI 步骤）；0.9.2 起含时钟缺省守卫；0.9.0 起含委托链每跳公钥绑定；0.8.2/0.8.3 已含通配越权修复但不含委托链绑定；0.8.1 及更早**不含**本轮任何修复。
- 材料：申报书 `docs/submission-202612.md` §2；证据包 `docs/mvp-credential-chain.md`；逐条自查 `docs/review-checklist-202612.md`；审计台账 `docs/test-audit-20261214.md`。
- 在线演示：<https://walkzzz.github.io/gbz185.mbt/>（同源编译产物，无后端）。

## 8. 更早的四项许可关切现状

| # | 关切 | 现状 |
| - | - | - |
| 1 | 分发 core 编译代码未带 Apache-2.0 正文与 NOTICE | 已闭环：`LICENSES/Apache-2.0.txt`、`NOTICE`、产物许可头 |
| 2 | 上游 MIT 版权文字散落 | 已闭环：`THIRD_PARTY_NOTICES.md` 为权威落点 |
| 3 | `CODE_OF_CONDUCT.md` 未明示 CC BY 4.0 | 已闭环：归属节明示 |
| 4 | 未找到覆盖缺项的另行授权 | 不依赖授权，缺项已补齐并纳入 CI（LIC1–LIC9） |

## 9. 评审 5 分钟路径

```bash
git clone https://github.com/walkzzz/gbz185.mbt && cd gbz185.mbt
moon test --target native -p registry     # 期望全绿（通配越权回归 + 委托/断言加固 + 时间语义）
moon test --target native                 # 期望 433/433
moon run scripts/mutation_test.mbtx       # 期望 103/103 KILLED
node scripts/check_licensing.mjs          # 期望 27/27
```

如仍有不满足之处，请指出具体条目，我按条整改并在同一仓库留痕。

## 10. 可直接发送的回复正文（复制即用）

> 若通过微信群或 MoonBit 小助手（moonbit_helper）回复，直接粘贴下面这段；若走邮件，主题用「gbz185.mbt 报名初审整改说明（0.13.7）」。

```text
老师好，我是「MoonBit 开源大赛-十二月黑客松」报名项目《gbz185.mbt》的蒋本雄。

两次初审意见都已修复并上线，逐条对应如下：

一、2026-12-14 驳回：会话授权与委托链放行超出已授范围
驳回点：registry/scope.mbt 在计算子范围时跳过“*”，只有 cap:read 的授权也能通过全部权限校验。
处置：已改为 fail-closed——子集出现“*”时父集必须同样显式含“*”，否则判越权；断言校验、会话授权、委托链校验三个入口共用这一判定，不再有绕过口。
证据：registry/scope.mbt 的 scope_subset 与三处调用点，配套回归测试（scope 12/12）+ 变异点守护。

二、2026-12-11 驳回：凭证验证占位实现
处置：占位路径已删除，未实现的校验一律拒绝（不再「通过」）；验签、过期、吊销均走真实判定。
证据：registry/assertion.mbt 的 check_assertion 与 AuthorizedSessions::is_granted 的拒绝分支均有负例测试。

三、同批自查消解的 18 项缺陷（F-01~F-18）
含：委托链每跳公钥未绑定（新增 DelegationKeyRing / verify_delegation_chain_bound，缺钥判 UnknownDelegator）、时钟缺省被当成永不过期、注销后重注册使旧断言复活、审计链被截尾无人察觉等。最新一轮 0.13.5 继续消解「绑定值只写不读」这一类：断言侧凭证指纹、委托侧每跳重算串，此前签发时写得很完整、校验侧却没有任何用例证明它真的在比对。
0.10.0 补的是另一个方向的同一句话：委托签发侧原先没有有界性守卫，ttl<=0 或 now+ttl==0 会落到「expires_at=0」——而 0 在校验侧正好是「永不过期」哨兵，等于签出一张永久委托；现改为「算不出正的有效期即按已过期签发」，与断言侧 ttl<=0 直接拒绝同向。0.9.4 专门补了 6 类「只在拒绝时执行」的分支测试，0.9.5–0.9.9 把这类「写了没人查」的盲区从代码搬到文档门禁（DG10–DG19：版本声称、日志顶部、点数散文、路径可达、命令口径、缺陷计数、门禁范围自洽、条数散文、规则清单逐条对应、CI 必须调用本地门禁）——未注册主体、已吊销主体、验签失败、审计链截尾等，保证防线不是纸面上的。 0.11.0 继续补两处：**时间窗口只实现了一向**——`iat` 进了签名规范串却不进判定，于是「签发时刻在未来」的令牌被当作已生效（`exp` 管过期，没人管未生效），现按 `iat - skew > now` 拒绝（`NotYetValid` / `DelegationNotYetValid`）；**委托链跳数没有上界**——逐跳验签且重算覆盖串，构造长链不需要任何权限，现加 `max_hops~`（缺省 32）并在验签之前判 `ChainTooLong`。 0.12.0 再回头自查一处：0.10.0 在委托签发侧补的「算不出正的有效期不签无界」，断言签发侧当时只挡了 `ttl`、没挡 `now + ttl == 0`——而校验侧正把 `expires_at == 0` 读作「不限时」，且「无时钟即拒」的守卫在哨兵命中时整段跳过，两个缺口会叠加；现改为算不出正的有效期一律 `CredentialDenied`，并把签名适配层的失败路径（hex 大小写/奇长度/非法字符/空串、私钥非法退化为空串）全部钉成用例。 0.13.0 换了个审法：不再只问“结果对不对”，而问“依赖坏了会怎样”——SM2 的随机源是调用方注入的依赖，旧代码把它原样交给上游，上游连续抽到退化 nonce（全零或 ≥n）时**直接 panic**，调用方拿到的是不可捕获的进程中止而不是可捕获错误，而签名适配层（断言签发）正走这条路；现改为由本包自抽 nonce 并逐次校验，退化重抽至多 8 次后按“随机源失效”失败关闭，一次抖动后恢复仍可正常签出。同批把 SM4 两条边界写进 SECURITY.md：CBC 无认证且填充/形状错误可区分（生产用 GCM）、GCM 的 IV 唯一性由调用方保证。

0.13.1 再把 sm 包的错误分支逐条打亮：nonce 的形状/全零/等于曲线阶三种取值、公钥的压缩与混合编码（必须显式 InvalidPublicKey 而不是静默验不过）、SM4 的 key/iv 形状、以及内部 bytes_lt/bytes_nonzero 的白盒语义；sm 覆盖 169/181 → 180/181 = 99.4%，剩下的 1 个点是长度守卫之后不可达的防御臂，登记 GAP-41 并保留不删（覆盖率数字不如错误契约兜底）。

0.13.2 转向 wire 契约的「字段没给 vs 字段给了空值」：表 2–6 五类报文的 timestamp 省略必须写显式 null（不是省略键、不是 0）、表 6 结果项三个可选属性的全给/全缺/部分给三态互不顶替、表 4 子集项省略参数投影成空对象而非 panic、三个列表字段的非数组形状在逐项解码前判死；tooling 覆盖 95.0% → 99.3%，核心覆盖首次到 98.0%。

0.13.4 再打亮核心最弱包 `registry/registry`（95.4% → 97.0%）：四个访问器对未登记 URN 必须显式返回 `None`（配「已登记拿得到值」的正向对照）、`CredentialVerdict::issuer_urn` 这个从未被调用的访问器、无 CAI 且无期限的登记项必须可续期、世代墓碑到 `Int32` 上限必须停住而不回绕（回绕会让注销前签发的旧断言重新有效）；剩 3 个点核实不可达登记 GAP-43，覆盖率如实停在 97.0%，核心合计 2427/2468 = 98.3%。

0.13.5 把同包剩下的两块「绑定值只写不读」打亮：`assertion.mbt` 的凭证指纹绑定此前没有任何用例证明校验侧真的在比对（签发侧把指纹写进 v4 规范串、校验侧却没人验证「出示的凭证是不是当初那一张」）——现补「同指纹通过 / 异指纹必拒 / 六个访问器逐个读回 / 饱和世代一律 StaleEpoch」；`delegation.mbt` 的每跳重算串一致性与三个访问器同样没有用例——现补「只改 claims、mac 原样的一跳必须在验签之前按 DelegationBadSignature 拒掉」并配未篡改正向对照。两个文件均到 100.0%，`registry/registry` 502/505 = 99.4%（余 3 点为 GAP-43），核心覆盖 2427/2468 = 98.3% → **2439/2468 = 98.8%**，native 413 → **420**、便携 359 → **366**。

0.13.6 回到 AIP 域（当时覆盖最少的包）。这一轮一半是补测试、一半是清掉三处本不该存在的代码：`AipContentMessage::from_json` 先解字段后判形状，非对象输入抛的是 `BadType("artifact")`（真正原因是整条消息不是对象，排查方向被带偏）；`RouteTable::join` 调完 `add_group` 再查一次表，留下一个永远走不到的 `None => ()`；`generate_dispatch_envelopes` 用 `panic()` 兜 `dispatch` 的 `Registry`——库函数把一个可判断的前置条件变成了进程中止。三处分别改为入口守卫、先取后建、`raise AipError` 上抛（唯一调用点同步），并补上信封 `kind` 的类型判死、两个响应报文的往返、`add_group` 幂等与「未注册协议必须抛 Registry」四组用例。结果 `aip` **568/568 = 100.0%**，核心 **2450/2465 = 99.4%**；核心口径分母从 2468 缩到 2465 是删代码换来的，不是删测试。

0.13.7 收掉核心口径里最后 4 个「可达」未覆盖点，全部在「零状态 / 边界状态」上：`control` 的燃烧率有两条零状态路径（新预算没花时间没出错、允许额度被整除抹平到 0），此前没人测——这两条若错了，审计看到的是「1000‰ 恰好按预算」，而真实情况是「什么都没发生」，凭空的满速读数比没有读数更危险；`discovery` 的过滤器描述维度漏了「有描述但不含过滤词」（子串语义是包含，不是存在即通过）；`wire` 的可选字符串助手漏了非对象负载（必须报 `BadType(...,"object")`，不能把类型错误说成字段缺失返回 `None`）；`identity` 的 AIC 尾点判定原本写成「点数 == 段数」，只在 `split` 丢弃尾部空段的实现下成立，已改成直接判尾点（`rest.has_suffix(".")`）并删掉计数循环。四包全部到 **100.0%**，核心 **2456/2463 = 99.7%**；12 包里 8 个 100%，余 7 点全部是已登记不可达（`registry` 3、`tooling` 2、`sm` 1、`signer` 1，后者本轮新登记 GAP-44）。

0.13.3 补的是「文档与制品」这一层：自查表里散文已写新版本、安装命令却仍指向旧号（当时门禁只扫 README，所以全绿），现 DG10 扫描全部活文档的 `moon add` 指令并做双向负例；同时发现 0.13.2 的制品包误带了 7 个覆盖率 HTML 报告（`_coverage/` 虽在 .gitignore 里，但 `moon publish` 打包的是工作树），已删除、把「发布前清空工作树」写进 AGENTS.md，0.13.3 制品经 `moon add` 探针核对不再含该目录。

四、工程证据（本机与 CI 实跑，2026-12-16）
native 测试 433/433；便携目标（js/wasm/wasm-gc）379/379；变异矩阵 103/103 KILLED（survived=0）；核心覆盖率 2456/2463 = 99.7%；CI 10 项门禁全绿（提交 `eb37791`，CI #143）；许可检查 27/27；展示页自检 163 项通过；文档治理 DG1–DG20 全绿。

五、发布与复现
mooncakes 已发布 walkzzz/gbz185.mbt@0.13.7（build_status=success），仓库 tag v0.13.7；tag `v0.13.7` 指向钉号提交（其 CI 可在 run 清单核对）；0.13.7 代码提交 `eb37791`（CI #143 success），0.13.6 为 `ff5bdc0`（#141），0.13.5 为 `03775f8`（#139）、0.13.4 为 `817b17c`（#137）；0.13.2 的 tag 提交 `ff616ea` 为 #132 success，其间两次红（#128 页面徽章、#130 变异中间态）的成因与处置记在 [CHANGELOG](../CHANGELOG.md)。
复验：moon add walkzzz/gbz185.mbt@0.13.7；git clone 后 moon test --target native 期望 433/433，moon run scripts/mutation_test.mbtx 期望 103/103 KILLED。

六、未兑现的边界（主动登记，不掩饰）
macOS 原生 job 因托管 runner 连续未分配改为按需触发，不纳入常绿承诺；transport_async 与 sm 为 native-only，不进便携目标；这些均记在 docs/known-gaps.md（GAP 台账），未在 README 写成已实现能力。

详细整改过程见仓库 docs/response-to-committee-202612.md（本信）、docs/review-checklist-202612.md（逐条自查表）、docs/test-audit-20261214.md（按测试系统理论做的审计：缺陷台账、攻击面矩阵、门禁表、残余风险）。若仍有不满足之处，请指出具体条目，我按条整改并在同一仓库留痕，谢谢。
```
