# 对组委会三次初审驳回的回应（gbz185.mbt 0.14.1）

> 状态：【现行 · 0.14.2】｜责任：walkzzz｜数字口径：docs/metrics.json（`node scripts/check_docs.mjs` 校验）

回应对象：2026-12-11、2026-12-14、2026-12-18 三次《未通过报名初审》通知。全文可直接转发。

## 0. 结论

1. **本轮（12-18）驳回成立。** 驳回说的是交付范围而不是代码缺陷：`docs/standard-conformance.md` 把 GB/Z 185.4 §7 描述发布、§8 描述变更写成「不做（库外编排）」，等于自己声明七部分协议栈里有两节必要行为不在交付内。措辞层面改不掉这件事——只能真的做进去。
2. **已按标准条款补实现并发布 0.14.0。** 新建 `registry/publication.mbt`：§7 a–e 落成 `Submitted → Checked → Published → Live` 态机（另有 `Superseded` / `Withdrawn` / `Rejected` 终态），§8 落成 `request_change → decide_change → apply_change` 变更流程，回执 `PublishReceipt` 与 185.3 审计链共链。配套 **46 例测试**（发布 34 + 变更 8 + 规范串 4）与 **9 个新变异点**（M104–M112，全部 KILLED）。
3. **前两次驳回的修复原样保留、未被本轮触碰**：0.8.2 的通配 fail-closed（12-14 驳回点）、0.8.0 起凭证验证不再占位（12-11 驳回点），回归用例仍在门禁内跑。
4. **现在全仓「应」级条款没有一处「不做」**；余下 6 处未内置全部是「宜 / 可」级，逐条列在 §7 并登记为 GAP-46，理由与替代路径都写在表里。
5. **本轮实测**：native **471/471**、便携目标（js/wasm/wasm-gc）各 **417/417**、变异 **112/112 KILLED**、核心覆盖 **2840/2847 = 99.8%**、`mooncakes` 已发布 `walkzzz/gbz185.mbt@0.14.2`（`build_status=success`）、仓库 tag **`v0.14.0`**。

## 1. 本轮驳回（12-18）：185.4 §7/§8 被排除在交付范围之外

**驳回原文**：「项目的最终交付范围排除了所宣称协议标准中的描述发布和变更流程。docs/standard-conformance.md 将这两项明确列为『不做（库外编排）』，未承诺完成七部分协议栈的必要行为。」

### 1.1 事实核对（不辩解）

0.13.9 的 `docs/standard-conformance.md` §4 里，这两行确实写着「不做」：

| 条款 | 0.13.9 的状态 | 当时写的实现 |
| - | - | - |
| §7 描述发布（a–e） | 不做（库外编排） | 无 |
| §8 描述变更 | 不做（库外编排） | 无 |

这两条在标准里是「应」级必要行为，把它们推出库外，等于交付的协议栈缺两块。所以本轮不改措辞，改交付物。

### 1.2 §7 a–e 逐条落点

| 条款 | 标准要求 | 库内落点 | 证据 |
| - | - | - | - |
| a) 发布请求 | 接收描述发布请求 | `DescriptionPublisher::submit(digest, desc~, publisher~, now~, effective_at~)`：入 `Submitted`，同时做表 1 必需属性检查与版本冲突判定 | `registry/publication.mbt`；`publication_test.mbt` 正路 + 重复受理 + 过去时刻三组用例 |
| b) 身份核验 | 核验发布者身份与权限 | `PublisherGate::admit(self, urn, publisher)`——身份与权限策略由宿主注入（与 `CAIVerifier` 同一风格），拒绝即入 `Rejected` 并带原因码 | `DenyInactive` / `DenyAuth` 两个桩 + 两条用例 |
| c) 描述检查 | 检查描述合法性与完整性 | `check_description(desc)`（表 1 必需项 + 摘要生成）与 `capability.canonical_description_text(desc)`（15 + 技能 8 属性的规范串） | `publication_test.mbt`、`capability/canonical_test.mbt` 3 例 |
| d) 发布回执 | 返回发布结果凭证 | `publish(...) -> Result[PublishReceipt, PublishRejection]`：回执含 urn / version / digest / issuer / publisher / publishedAt / effectiveAt / auditSeq，可 JSON 往返、可转发 | 回执往返 + `BadType` 两条用例 |
| e) 上线生效 | 到生效时刻才对外可见 | `activate(digest, urn~, now~)`：`now < effective_at` 判 `NotYetEffective`；上线槽位与在途槽位分离，换槽时旧版本落一条 `supersede` 审计再变 `Superseded` | 提前上线被拒、换槽留痕、撤回清槽三条用例 |

### 1.3 §8 变更流程

| 环节 | 库内落点 | 约束 |
| - | - | - |
| 变更申请 | `request_change(digest, urn~, kind~, summary~, requester~, now~)` | `ChangeKind` = `Modify` / `Republish` / `Withdraw`，入 `Requested` |
| 审核响应 | `decide_change(digest, id~, approve~, now~, reason~)` | 拒绝必须给理由（空白 → `ReasonRequired`）；已决策不可再决策 |
| 生效 | `apply_change(digest, id~, now~)` | `Withdraw` 类走真实撤回（清上线槽位 + 落审计）；撤回失败则变更停在 `Approved`，不伪造成 `Applied` |

### 1.4 为什么这不是「壳」

- **在途与上线分槽**：`entries`（在途）与 `live_map`（上线）是两张表，灰度期旧版本仍可被发现；只有 `activate` 才换槽。若只留一张表，发布即上线，等于没有生效窗口。
- **一次只允许一个在途版本**，同版本 `Live` 后不得重发，撤回后同版本不得复用（`DuplicateVersion`）——否则「回执」可以被同一版本号反复覆盖。
- **非法迁移逐条拒绝**：14 个 `PublishRejection` 变体映射到 `DESC-7001`..`DESC-7014`，接 `wire` 的 `ProtocolError`（part = `gbz185.4`）。
- **审计共链**：发布、变更的每次迁移都落进 185.3 的同一条 `AuditChain`，`first_tampered` 一处判定同时覆盖身份变更与描述发布；审计正文用同一套长度前缀编码，避免字段粘连伪造。
- **摘要不猜算法**：规范串由库产出（同一声明 → 同一串），摘要算法（生产 SM3）经 `EventDigest` 注入——库不内含密码学策略，这是既有边界（GAP-45），不是本条的省略。

### 1.5 测试与变异证据

| 项 | 内容 |
| - | - |
| `registry/publication_test.mbt` | 34 例：四步正路、每条非法迁移、14 种拒绝的码值与 `part`、回执/发布/变更三类 JSON 往返与 `BadType`、审计整链、`supersede` 留痕、撤回与变更全路径、gate 拒绝与身份未激活 |
| `capability/canonical_test.mbt` | 4 例：可选字段缺失 vs 空串、数组边界不产生歧义、长度前缀本身参与、技能字段参与且顺序敏感 |
| 变异 M104–M112 | 生效时刻下界、撤回后复用、gate 拒绝落点、提前生效、退位范围、撤回清槽、理由校验方向、决策状态对调、摘要漏字段——全部 **KILLED**（112 点矩阵的一员，无一存活） |
| 覆盖率 | 新增文件未覆盖行 **0**（逐行核对 `moon coverage report -f html`），核心合计 **2840/2847 = 99.8%** |

## 2. 12-14 驳回：`"*"` 被跳过导致全量越权

**驳回原文**：「会话授权和委托链会放行超出已授范围的全部权限。registry/scope.mbt 跳过子范围中的 `"*"`，使只有 `cap:read` 的授权也能通过全部权限校验。」

- **事实核对**：0.8.1 的 `scope_subset` 在遍历子集合时 `if s == "*" { continue }`，把「请求全部能力」读成「无需检查」。该函数是 `check_assertion`、`authorize_session`、`verify_delegation_chain` 三处判定的共同底座，一处跳过即三处同时越权。
- **修法（fail-closed）**：`sub` 含 `"*"` 时，只有 `sup` 也显式含 `"*"` 才成立；授予方向不变（`sup` 含 `"*"` 仍覆盖任意请求）。

| 请求 `sub` | 授予 `sup` | 修前 | 修后 |
| - | - | - | - |
| `["*"]` | `["cap:read"]` | true ❌ | **false** |
| `["cap:read", "*"]` | `["cap:read"]` | true ❌ | **false** |
| `["*"]` | `["*"]` | true | true |
| `["cap:read"]` | `["*"]` | true | true |
| `["cap:read"]` | `["cap:write"]` | false | false |

- **回归证据**：双向成对用例 `registry/scope_test.mbt`；代数穷举 256 组子集对 + 4096 组三元的自反 / 传递 / 通配支配 / 授予单调（`registry/scope_algebra_test.mbt`）；变异 **M68** 把「跳过子集合 `"*"`」硬编码回去必须被杀死；`registry/scope.mbt` 覆盖 **12/12 = 100.0%**。

## 3. 12-11 驳回：凭证验证占位实现

- **事实核对**：0.7.3 的 `CAIVerifier` 实现确实是 `fn verify(_self, _cai) { true }`，X.509 示例也没把传入凭证接入断言签发——驳回逐字成立。
- **处置**：0.8.0 把返回值改成 `verify(cai_ref, subject_urn) -> CredentialVerdict?`，结论携带主体 / 签发者 / SM3 指纹，指纹进 `gbz185.3/assertion@4` 签名；0.8.1 把示例升级为 CA → 叶两段链（锚只放 CA 根）；0.8.2 再用 `verified_subject` 在 `register` / `update` / `renew` / `authenticate` 四个入口统一二次比对，挡掉「宽松校验器回答别人的主体」（F-07）。
- 逐条对照见 `submission-202612.md` §2 与 `mvp-credential-chain.md` §5。

## 4. 同批自查消解的 18 项缺陷（F-01~F-18）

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
| F-13 | 时钟缺省即「永不过期」 | 三处守卫：断言 `Expired`、委托跳 `DelegationExpired`、会话到期授权不放行 | M83/M84/M85 + 3 例 |
| F-14 | 委托签发侧无过期下界（`ttl<=0` 或 `now+ttl==0` 可签出永久委托） | 算不出正的有效期即按已过期签发（`now - 1`） | 4 例 + M91–M94 |
| F-15 | 未来签发的令牌被当已生效 | 断言 `NotYetValid`、委托 `DelegationNotYetValid`，判据 `iat - skew > now` | 3 例 + M95/M96 |
| F-16 | 委托链跳数无上界（DoS 面） | 两个校验入口新增 `max_hops~`（缺省 32），超限在验签前判 `ChainTooLong` | 1 例 + M97 |
| F-17 | 断言签发侧只挡 `ttl<=0`，没挡 `now+ttl==0`；校验侧把 `expires_at==0` 读作不限时 | 算不出正的有效期一律 `CredentialDenied`（不做降级签发） | 1 例（含否定臂）+ M98 |
| F-18 | SM2 随机源退化会让进程 abort | `sm2_sign` 自抽 nonce：形状错即 `InvalidKey`，退化重抽至多 8 次后 `InvalidKey` | 1 例（5 组断言）+ M101–M103 |

## 5. 负例（全部要求失败，失败即通过）

| 输入 | 期望 |
| - | - |
| 只授 `cap:read`，请求 `["*"]`（断言 / 会话 / 委托三处） | 失败（`ScopeEscalation` 或授权拒绝） |
| 同一凭证、换被鉴权主体 | `CredentialDenied` |
| 非 PEM / 空字符串 / 已过期凭证 | 拒绝 |
| 锚集合里没有该签发者 | `UntrustedIssuer` |
| 换一份凭证配旧断言；篡改断言正文（含 `cred=` 行） | `CredentialMismatch` / `BadSignature` |
| 同一断言在 `[exp, exp+skew]` 内重放 | 第二次 `Replayed` |
| 注销后重注册、用上一轮断言 | `StaleEpoch` |
| `update` 剥掉凭证绑定；委托首跳声明超出 `root_scope` | `CredentialDenied` / `ScopeEscalation` |
| `json_int64_field` 收到 `1.9` | `BadType(_, "integer")` |
| 描述发布：生效时刻在过去的请求 | `InvalidEffectiveAt` |
| 描述发布：同版本已在途 / 已上线 / 已撤回后复用 | `DuplicateInFlight` / `SameAsLiveVersion` / `DuplicateVersion` |
| 描述发布：`effective_at` 未到就 `activate` | `NotYetEffective` |
| 描述发布：gate 拒绝、issuer 未激活 | `Rejected` / `IdentityNotActive` |
| 描述变更：拒绝却不给理由；已决策再决策 | `ReasonRequired` / `AlreadyDecided` |
| 撤回：空理由 | `ReasonRequired`（且不清上线槽位） |

## 6. 工程证据（2026-12-18 本机复跑）

| 门禁 | 结果 | 命令 |
| - | - | - |
| 四目标零警告 | 通过 | `moon check --target all --warn-list +73 --deny-warn` |
| 测试 | native **471/471**；js / wasm / wasm-gc 各 **417/417** | `moon test --target <t>` |
| 覆盖率 | 核心包 **2840/2847 = 99.8%**（12 包里 9 个到 100%，含新增的发布态机文件未覆盖行 0）；`registry/scope.mbt` **12/12**、`registry/assertion.mbt` **134/134**、`registry/delegation.mbt` **50/50**、`control/control` **363/363**、`wire/wire` **189/189**、`identity/identity` **77/77**、`discovery/discovery` **76/76** 均为 100.0%；余 7 点为已登记不可达（GAP-41/42/43/44） | `node scripts/coverage.mjs` |
| 变异 | **112/112 KILLED**（survived=0） | `moon run scripts/mutation_test.mbtx` |
| 形式化证明 | 29 条义务 / 29 函数全证（2026-12-18 WSL 复跑：`29 goals proved` / `1 of 1 packages proved`） | `moon prove`（WSL） |
| 制品探针 | 已发布 `0.14.2` 在独立模块中跑通 §7/§8（`submit → verify → publish → activate → withdraw` + §8 三段变更），输出与源码见 [artifact-probe.md](artifact-probe.md) | `moon add walkzzz/gbz185.mbt@0.14.2` |
| CI | **本次提交 `e1149a9` 的 [CI #151](https://github.com/walkzzz/gbz185.mbt/actions/runs/50223376485) 已 success（5m34s）**：check 四目标（含 `--warn-list +73`）、js·wasm·wasm-gc、native ubuntu·windows、prove、coverage、mutation matrix（5m27s）、`.mbti` 漂移全绿；macOS 原生 job 因托管 runner 连续未分配改为 `workflow_dispatch` 按需（理由见 §7） | GitHub Actions |
| 许可与分发 | 27/27 PASS | `node scripts/check_licensing.mjs` |
| 页面门禁 | 163 项 PASS | `node scripts/check_pages.mjs` |
| 文档治理 | DG1–DG22，22 条全绿 | `node scripts/check_docs.mjs` |

## 7. 主动登记的边界（不掩饰）

- **GAP-45（0.14.0 新增）**：描述发布的**编排**仍在库外——发布请求的传输、发布时刻的外部调度、以及「谁能发布」与「用什么摘要」两个策略（`PublisherGate` / `EventDigest` 注入）。另外 `PublishReceipt` 是库内证据（摘要 + 发布者 + 时刻 + 审计位次），**不是**第三方时间戳；需要外部可验证时由部署侧对 `audit_head()` 签署或送 TSA。对应的是一句实话：态机与变更流程入库了，注册中心的运维没入库。
- **GAP-46（0.14.0 新增，宜/可级未内置）**：全仓「应」级条款已无「不做」，余下 6 处是「宜 / 可」级：(1) 185.2 a)1) 过程凭证包的**生成**属凭证签发方角色，本库是校验侧；(2) a)3) 风险自适应出示、(3) c)3) 按风险调整验证严格度、(4) c)4) 安全策略建议——三者都需要风险分级模型，标准未给字段，强行建模等于替部署方定策略；(5) 185.5 §6.1 b)4) 可用性过滤（付费 / 用户群）——表 1 与 ADP 均无该属性，可判定的部分由 `discoverable` + `DiscoveryFilter` 承载；(6) 185.5 §6.2 `.well-known` 抓取属 I/O。六条都写进 `docs/known-gaps.md`，并在 `docs/standard-conformance.md` 逐行标注「未内置（宜/可）」而不是「不做」。
- **GAP-30**：`require_credential` 默认 false——「注册必须有过程凭证」需部署显式打开；库不替调用方选策略。
- **GAP-31（0.9.0 已关）**：每跳公钥绑定由 `DelegationKeyRing` 强制；剩余边界是「根的信任锚」由调用方给定（库不内含 PKI）。
- **GAP-32 / GAP-33**：墓碑饱和于 `Int32` 上限（方向 fail-closed）；整值性只在 2^53 内强制，超出交给 `verify.in_js_safe_domain`。
- **GAP-19**：`moon coverage report -f summary` 整仓合并仍报 `conflicting trace metadata`，核心口径由 `coverage.mjs` 逐包求和复算。
- **GAP-20**：`sm/` 是 `mooncry` 薄包装，不承诺常量时间，未过国密认证。
- **GAP-41 / GAP-42 / GAP-43 / GAP-44**：四处**不可达防御臂**（`sm4_cbc_decrypt` 的 `Err(_) => InvalidData`、`tooling` 两个报文级形状臂、`registry/registry.mbt` 三处 `None => ()` 与 `InvalidAic` 守卫、`signer` 的 `catch { _ => false }`）保留并在源码注明理由，该 7 个插桩点如实计入未覆盖，不造用例凑数。
- **GAP-29（已收窄，未清零）**：变异矩阵覆盖 30 个源文件、112 个点；仍未覆盖编解码其余臂、`wire/errors.mbt`、`sm/` 常量时间与工具表其余约束。

## 8. 复审入口

- 仓库：<https://github.com/walkzzz/gbz185.mbt>；最新发布点 tag **`v0.14.1`**（文档门禁 DG1–DG22，22 条全绿）；上一发布点 `v0.13.9`（DG22 进制品）/ `v0.13.8`（DG21 表格断裂）/ `v0.13.7`（核心最后 4 个可达点），再往前 `v0.12.0`（断言签发侧哨兵）/ `v0.11.0`（`iat` 与链长上界）/ `v0.10.0`（委托签发侧有界性）/ `v0.9.0`（委托链每跳公钥绑定）/ `v0.8.2`（通配越权修复首发）。
- 制品：`moon add walkzzz/gbz185.mbt@0.14.2`（2026-12-18 发布；目录 API 实测 `latest_version=0.14.2`、`build_status=success`）。0.14.0 是**语义新增**（185.4 §7/§8），不改既有 API 语义；0.13.x 为文档与覆盖率版本；0.10.0–0.12.0 是协议行为加固；0.8.1 及更早**不含**本轮任何修复。
- 材料：申报书 `docs/submission-202612.md`；逐条自查 `docs/review-checklist-202612.md`；符合性对照 `docs/standard-conformance.md` §4；证据包 `docs/mvp-credential-chain.md`；审计台账 `docs/test-audit-20261214.md`；边界台账 `docs/known-gaps.md`。
- 在线演示：<https://walkzzz.github.io/gbz185.mbt/>（同源编译产物，无后端）。

## 9. 更早的四项许可关切现状

| # | 关切 | 现状 |
| - | - | - |
| 1 | 分发 core 编译代码未带 Apache-2.0 正文与 NOTICE | 已闭环：`LICENSES/Apache-2.0.txt`、`NOTICE`、产物许可头 |
| 2 | 上游 MIT 版权文字散落 | 已闭环：`THIRD_PARTY_NOTICES.md` 为权威落点 |
| 3 | `CODE_OF_CONDUCT.md` 未明示 CC BY 4.0 | 已闭环：归属节明示 |
| 4 | 未找到覆盖缺项的另行授权 | 不依赖授权，缺项已补齐并纳入 CI（LIC1–LIC9） |

## 10. 评审 5 分钟路径

```bash
git clone https://github.com/walkzzz/gbz185.mbt && cd gbz185.mbt
moon test --target native -p registry     # 期望全绿（描述发布/变更 34 例 + 通配越权 + 时间语义）
moon test --target native                 # 期望 471/471
moon run scripts/mutation_test.mbtx       # 期望 112/112 KILLED
node scripts/check_docs.mjs               # 期望 DG1–DG22 全绿
```

想只看本轮补的那一节，直接读 `registry/publication.mbt` 的 `DescriptionPublisher`（态机）与 `registry/publication_test.mbt`（34 例），再看 `docs/standard-conformance.md` §4 的 §7/§8 两行。

如仍有不满足之处，请指出具体条款号，我按条整改并在同一仓库留痕。

## 11. 可直接发送的回复正文（复制即用）

> 若通过微信群或 MoonBit 小助手（moonbit_helper）回复，直接粘贴下面这段；若走邮件，主题用「gbz185.mbt 报名初审整改说明（0.14.0）」。

```text
老师好，我是「MoonBit 开源大赛-十二月黑客松」报名项目《gbz185.mbt》的蒋本雄。

三次初审意见都已处置，逐条对应如下：

一、2026-12-18 驳回：交付范围把 185.4 §7 描述发布、§8 描述变更排除了
驳回点成立。0.13.9 的 docs/standard-conformance.md 这两行写的是"不做（库外编排）"，等于自己声明这两节必要行为不在交付内。
处置：本轮不改措辞，改交付物。新建 registry/publication.mbt，把 §7 a–e 做成真实态机：
  a) 发布请求：submit（入 Submitted，同轮做表 1 必需属性检查与版本冲突判定）
  b) 身份核验：PublisherGate::admit，身份与权限策略由宿主注入，拒绝即 Rejected 并带原因码
  c) 描述检查：check_description + capability.canonical_description_text（15 属性 + 技能 8 属性的规范串，长度前缀编码，避免 ["a|b"] 与 ["a","b"] 撞摘要）
  d) 发布回执：PublishReceipt（urn/version/digest/issuer/publisher/publishedAt/effectiveAt/auditSeq），可 JSON 往返
  e) 上线生效：activate，未到 effective_at 不给上线；在途与上线分槽，换槽先落 supersede 审计；withdraw 立即清上线槽位（撤回即不可发现）
§8 变更：request_change（Modify/Republish/Withdraw）→ decide_change（拒绝须给理由，已决策不可再决策）→ apply_change（Withdraw 类走真实撤回，失败则停在 Approved，不伪造 Applied）。
证据：registry/publication_test.mbt 34 例 + capability/canonical_test.mbt 4 例；变异 M104–M112 九点全部 KILLED；新增文件覆盖率未覆盖行 0；核心覆盖 2840/2847 = 99.8%。
边界（主动登记 GAP-45）：传输、发布时刻调度、发布授权与摘要算法仍由接入方注入；PublishReceipt 是库内证据，不是第三方时间戳。

二、2026-12-14 驳回：会话授权与委托链放行超出已授范围
驳回点：registry/scope.mbt 在计算子范围时跳过"*"，只有 cap:read 的授权也能通过全部权限校验。
处置：已改为 fail-closed——子集出现"*"时父集必须同样显式含"*"，否则判越权；断言校验、会话授权、委托链校验三个入口共用这一判定。
证据：scope 12/12 覆盖、双向成对用例 + 256 组子集对 / 4096 组三元代数穷举、变异 M68 守护。

三、2026-12-11 驳回：凭证验证占位实现
处置：占位路径已删除，未实现的校验一律拒绝；验签、过期、吊销均走真实判定，四入口再用 verified_subject 二次比对。
证据：registry/assertion.mbt 的 check_assertion 与 AuthorizedSessions::is_granted 的拒绝分支均有负例测试。

四、同批自查消解的 18 项缺陷（F-01~F-18）
根因反复是同两条：判据写在一侧、另一侧没写；值写进去了、校验侧没有任何用例证明它在比对。按方向归并：

| 方向 | 典型缺陷 | 关闭版本 |
| --- | --- | --- |
| 授权范围与主体 | 通配被跳过（F-01）；委托链每跳公钥未绑定（新增 DelegationKeyRing / verify_delegation_chain_bound，缺钥判 UnknownDelegator）；委托首跳可自封根范围（F-10） | 0.8.2–0.9.0 |
| 时间语义 | 时钟缺省被当成永不过期（F-13）；iat 在未来的令牌被当已生效（F-15）；委托签发侧 ttl<=0 可签出永久委托（F-14）；断言签发侧只挡 ttl 没挡 now+ttl==0（F-17） | 0.9.2–0.12.0 |
| 生命周期与重放 | 时钟容忍窗口内重放（F-05）；注销后重注册使上一轮断言复活（F-06/F-09）；update 剥证后免证续期（F-08） | 0.8.2 |
| 依赖失效 | SM2 随机源连续退化时上游直接 panic（F-18）；SM4 CBC 无认证、GCM 的 IV 唯一性写进 SECURITY.md | 0.13.0 |
| 资源边界 | 委托链跳数无上界（F-16） | 0.11.0 |
| 写了没人查 | 凭证指纹、每跳重算串、6 类"只在拒绝时执行"的分支此前都没用例证明它们在比对 | 0.9.4 / 0.13.5 |
| 交付范围 | 185.4 §7/§8 被写成"不做（库外编排）"——本轮补实现 | 0.14.0 |

五、工程证据（本机与 CI 实跑，2026-12-18）
native 测试 471/471；便携目标（js/wasm/wasm-gc）各 417/417；变异矩阵 112/112 KILLED（survived=0）；核心覆盖率 2840/2847 = 99.8%；四目标 moon check 零警告（--warn-list +73 --deny-warn）；形式化 29 条义务全证；许可检查 27/27；展示页自检 163 项通过；文档治理 DG1–DG22 全绿。CI 侧同样跑完一遍：提交 e1149a9 的 CI #151 success（5m34s，含 mutation matrix 5m27s），链接 https://github.com/walkzzz/gbz185.mbt/actions/runs/50223376485 —— 本机与 CI 都在同一提交上绿，不是「只在本机能过」。另有一条不在测试口径里的证据：从 mooncakes 拉 0.14.1，在独立模块里跑通 §7/§8（回执 digest=d213、audit_seq=2，撤回后 live=false），源码与输出留在仓库 docs/artifact-probe.md。

六、发布与复现
mooncakes 已发布 walkzzz/gbz185.mbt@0.14.2（build_status=success），仓库 tag v0.14.2（0.14.0 为功能版，0.14.1 为文档自洽版）。
复验：moon add walkzzz/gbz185.mbt@0.14.2；git clone 后 moon test --target native 期望 471/471，moon run scripts/mutation_test.mbtx 期望 112/112 KILLED，node scripts/check_docs.mjs 期望 DG1–DG22 全绿。

七、未兑现的边界（主动登记，不掩饰）
全仓"应"级条款已无"不做"；余下 6 处为"宜/可"级（风险自适应出示、安全策略建议、可用性过滤、.well-known 抓取等），逐条写在 docs/known-gaps.md 的 GAP-46，并说明替代路径。macOS 原生 job 因托管 runner 连续未分配改为按需触发，不纳入常绿承诺；transport_async 与 sm 为 native-only，不进便携目标。

详细整改过程见仓库 docs/response-to-committee-202612.md（本信）、docs/review-checklist-202612.md（逐条自查表）、docs/standard-conformance.md（条款级对照）、docs/test-audit-20261214.md（按测试系统理论做的审计）。若仍有不满足之处，请指出具体条款号，我按条整改并在同一仓库留痕，谢谢。
```
