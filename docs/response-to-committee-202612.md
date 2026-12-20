# 对组委会四次初审驳回的回应（gbz185.mbt 0.15.0）

> 状态：【现行 · 0.15.0】｜责任：walkzzz｜数字口径：docs/metrics.json（`node scripts/check_docs.mjs` 校验）

回应对象：2026-12-11、2026-12-14、2026-12-18（两次）《未通过报名初审》通知。全文可直接转发。

## 0. 结论

1. **最近一次驳回（交付范围排除 185.4 §7/§8）成立，且上一轮的改法本身也不够。** 0.14.0 建了发布态机，但把原文 §7 a)「申请发布证书」与 §7 d)「发布成功响应」当成一件事，用回执顶替了证书——这仍是改写条款，只是换了个方向。这一轮不补措辞，按 `standard/aip/GBZ+185.4-2026.md` 逐条重读后补齐。
2. **0.15.0 补的是四处字面缺口 + 一处类型承载约定**：§7 a) 发布证书（`PublishWarrant` + `request_warrant` + 发布时强校验）、§7 b) 已注册信息完整性（证书摘要须等于在途描述摘要）、§7 c) 六类发布附加信息（`PublishRequest`）、§8 a) 变更申请载荷（`registered_info` + 可选发布信息）、§8 d) 变更成功后新版本上线（`Modify`/`Republish` 需 live 版本真的换掉才算 `Applied`）。
3. **前三次驳回的修复原样保留**：0.8.2 通配 fail-closed（12-14）、0.8.0 起凭证不再占位（12-11）、0.14.0 的发布/变更态机，回归用例仍在门禁内跑。
4. **全仓「应」级条款没有一处「不做」**；余下 6 处「宜 / 可」级逐条列在 §7（GAP-46），类型承载约定登记为 GAP-47。
5. **本轮实测**：native **519/519**、便携目标（js/wasm/wasm-gc）各 **461/461**、变异 **158/158 KILLED**、核心覆盖 **3111/3118 = 99.8%**（`registry/publication.mbt` **464/464 = 100.0%**）、`mooncakes` 将发布 `walkzzz/gbz185.mbt@0.15.0`、仓库 tag **`v0.15.0`**。

## 1. 最近一次驳回：185.4 §7/§8 被排除在交付范围之外

**驳回原文**：「项目的最终交付范围排除了所宣称协议标准中的描述发布和变更流程。docs/standard-conformance.md 将这两项明确列为『不做（库外编排）』，未承诺完成七部分协议栈的必要行为。」

### 1.1 事实核对（不辩解）

0.13.9 的 `docs/standard-conformance.md` §4 里，这两行确实写着「不做」：

| 条款 | 0.13.9 的状态 | 当时写的实现 |
| - | - | - |
| §7 描述发布（a–e） | 不做（库外编排） | 无 |
| §8 描述变更 | 不做（库外编排） | 无 |

0.14.0 把这两节做成了态机，但对照原文后又发现三处偏差，0.15.0 一并改掉：

| 原文条款 | 0.14.x 的做法 | 0.15.0 的做法 |
| - | - | - |
| §7 a) 应申请发布证书（证明已注册信息完整 + 发布者真实，宜含公钥或证书摘要） | 只做发布请求受理，`PublishReceipt` 兼作凭证 | 新增 `PublishWarrant`（urn / version / 已注册摘要 / 发布者 / 签发方 / 签发时刻 / 公钥摘要）与 `request_warrant`；`publish` 默认要求持证，缺证 `WarrantRequired`，证书与在途摘要不符 `WarrantMismatch`，签发方非本管理方 `WarrantIssuerMismatch` |
| §7 c) 可索取六类附加信息（发布国家和地区 / 是否开放测试 / 付费要求 / 权限要求与说明 / 电子版权证书 / 其他） | 无载体 | 新增 `PublishRequest`（`regions` / `open_beta` / `paid` / `permissions` / `copyright` / `extra`），随发布记录存证并可 JSON 往返 |
| §8 a) 变更申请应含第 6 章 a) 的信息、如需发布应含第 7 章 c) 的信息 | `ChangeRequest` 只有 kind/summary/requester | `request_change` 增必填 `registered_info`（空白 `RegistrationInfoRequired`）与可选 `publish_request`，两者随变更单存证 |
| §8 d) 变更成功后宜对新版本提供发现服务 | 批准即 `Applied`，新版不上线 | `apply_change` 要求 `Modify` 的 live 版本真的换掉、`Republish` 的 live 版本仍在线，否则 `ChangeNotEffective` 且停在 `Approved` |

### 1.2 §7 a–e 逐条落点（0.15.0 现状）

| 条款 | 标准要求 | 库内落点 | 证据 |
| - | - | - | - |
| a) 发布证书 / 发布请求 | 申请发布证书；证书应证明已注册信息完整性与发布者真实性 | `request_warrant(digest, urn~, version~, publisher~, now~, key_digest~)` 签发证书（仅 `Submitted`/`Checked` 可签，版本不符 `VersionMismatch`、发布者不符 `NotAuthorized`、签发方空白 `IdentityNotActive`、已发布再签 `InvalidTransition`），签发送一条 `Warrant` 审计；`DescriptionPublisher::submit(...)` 受理发布请求 | `registry/publication.mbt`；`publication_test.mbt` 证书 9 例 + 审计 1 例 |
| b) 身份与完整性核验 | 核验发布者身份与权限，并检查已注册信息完整性、实时性 | `verify` 走 `PublisherGate::admit`（策略注入）；`publish` 比对 `warrant.registered_digest` 与在途描述摘要，不符即 `WarrantMismatch(expected, actual)` | `DenyInactive` / `DenyAuth` 桩；证书摘要不符 1 例 |
| c) 描述与附加信息检查 | 检查描述合法性与完整性；可索取六类附加信息 | `check_description`（表 1 必需项）+ `capability.canonical_description_text`（15 属性 + 技能 8 属性规范串）；`PublishRequest` 承载六类附加信息 | `publication_test.mbt`、`capability/canonical_test.mbt` 4 例 |
| d) 发布响应 | 返回发布结果凭证（通过 / 不通过 / 异常三路） | `publish(...) -> Result[PublishReceipt, PublishRejection]`：回执含 urn / version / digest / issuer / publisher / publishedAt / effectiveAt / auditSeq；回执**不是**证书，两者分工在文件头注明 | 回执往返 + `BadType` 两条用例 |
| e) 上线生效 | 到生效时刻才对外可见，并支持发现 | `activate(digest, urn~, now~)`：`now < effective_at` 判 `NotYetEffective`；在途与上线分槽，换槽落 `supersede` 审计；`withdraw` 立即清上线槽位 | 提前上线被拒、换槽留痕、撤回清槽三条用例 |

### 1.3 §8 变更流程

| 环节 | 库内落点 | 约束 |
| - | - | - |
| a) 变更申请 | `request_change(digest, urn~, kind~, summary~, requester~, registered_info~, publish_request~, now~)` | `ChangeKind` = `Modify` / `Republish` / `Withdraw`；`registered_info` 必须非空，发布信息可选，二者随变更单存证 |
| b) 审核响应 | `decide_change(digest, id~, approve~, now~, reason~)` | 拒绝必须给理由（空白 → `ReasonRequired`）；已决策不可再决策 |
| c) 生效执行 | `apply_change(digest, id~, now~)` | `Withdraw` 类走真实撤回（清上线槽位 + 落审计）；`Modify` 需 live 版本已换、`Republish` 需 live 版本仍在线，否则 `ChangeNotEffective` 停在 `Approved`，不伪造成 `Applied` |
| d) 新版可发现 | 上线槽位即发现入口 | `activate` 之后 `live()` / `entry()` 指向新版；旧版落 `Superseded` 不进发现结果 |

### 1.4 为什么这不是「壳」

- **在途与上线分槽**：`entries`（在途）与 `live_map`（上线）是两张表，灰度期旧版本仍可被发现；只有 `activate` 才换槽。若只留一张表，发布即上线，等于没有生效窗口。
- **证书不是自签自认**：证书由管理方按在途摘要签发，发布时必须回比摘要与签发方，缺一即拒；同时保留 `require_warrant=false` 的「提供方自行发布」路径（原文允许），但该路径需显式关闭，默认关的是「无证书也能发布」。
- **一次只允许一个在途版本**，同版本 `Live` 后不得重发，撤回后同版本不得复用（`DuplicateVersion`）。
- **非法迁移逐条拒绝**：19 个 `PublishRejection` 变体映射到 `DESC-7001`..`DESC-7019`，接 `wire` 的 `ProtocolError`（part = `gbz185.4`）。
- **审计共链**：发布、证书签发、变更的每次迁移都落进 185.3 的同一条 `AuditChain`，`first_tampered` 一处判定同时覆盖身份变更与描述发布。
- **摘要不猜算法**：规范串由库产出（同一声明 → 同一串），摘要算法（生产 SM3）经 `EventDigest` 注入——库不内含密码学策略，这是既有边界（GAP-45），不是本条的省略。

### 1.5 测试与变异证据

| 项 | 内容 |
| - | - |
| `registry/publication_test.mbt` | 52 例：四步正路、每条非法迁移、19 种拒绝的码值与 `part`、证书签发与三条拒绝路径、证书/回执/发布记录/变更单四类 JSON 往返、审计整链、`supersede` 留痕、撤回与变更全路径、§7 c) 附加信息存证、§8 a) 载荷必填、§8 d) 生效判据 |
| `capability/canonical_test.mbt` | 4 例：可选字段缺失 vs 空串、数组边界不产生歧义、长度前缀本身参与、技能字段参与且顺序敏感 |
| 变异 M104–M118 | 0.14.0 的九点（生效时刻下界、撤回后复用、gate 拒绝落点、提前生效、退位范围、撤回清槽、理由校验方向、决策状态对调、摘要漏字段）+ 0.15.0 的六点（证书必填短路、证书摘要比对短路、签发方校验短路、变更载荷空判短路、`Modify` 生效判据短路、`Republish` 无 live 也放行）——全部 **KILLED**（158 点矩阵无一存活） |
| 覆盖率 | `registry/publication.mbt` **464/464 = 100.0%**；核心合计 **3111/3118 = 99.8%**，余 7 点为已登记不可达防御臂（GAP-41/42/43/44） |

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

- **回归证据**：双向成对用例 `registry/scope_test.mbt`；代数穷举 256 组子集对 + 4096 组三元的自反 / 传递 / 通配支配 / 授予单调（`registry/scope_algebra_test.mbt`）；变异 **M68** 把「跳过子集合 `"*"`」硬编码回去必须被杀死；`registry/scope.mbt` 覆盖 **42/42 = 100.0%**。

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
| 描述发布：默认配置下不带证书发布 | `WarrantRequired` |
| 描述发布：证书摘要与在途描述不符 / 签发方非本管理方 | `WarrantMismatch` / `WarrantIssuerMismatch` |
| 描述发布：给非在途版本签发证书、已发布后再签发 | `VersionMismatch` / `InvalidTransition` |
| 描述发布：`effective_at` 未到就 `activate` | `NotYetEffective` |
| 描述发布：gate 拒绝、issuer 未激活 | `Rejected` / `IdentityNotActive` |
| 描述变更：不带注册信息 / 拒绝却无理由 / 已决策再决策 | `RegistrationInfoRequired` / `ReasonRequired` / `AlreadyDecided` |
| 描述变更：`Modify` 而 live 版本未换、`Republish` 而 live 版本已不在 | `ChangeNotEffective`（停在 `Approved`） |
| 撤回：空理由 | `ReasonRequired`（且不清上线槽位） |

## 6. 工程证据（2026-12-18 本机复跑）

| 门禁 | 结果 | 命令 |
| - | - | - |
| 四目标零警告 | 通过 | `moon check --target all --warn-list +73 --deny-warn` |
| 测试 | native **519/519**；js / wasm / wasm-gc 各 **461/461** | `moon test --target <t>` |
| 覆盖率 | 核心包 **3111/3118 = 99.8%**（`registry/publication.mbt` **464/464**）；`registry/scope.mbt` **42/42**、`registry/assertion.mbt` **143/143**、`registry/delegation.mbt` **62/62**、`registry/audit.mbt` **23/23**、`control/control` **402/402**、`wire/wire` **201/201**、`identity/identity` **77/77**、`discovery/discovery` **76/76**、`aip/aip` **603/603** 均 100.0%；余 7 点为已登记不可达（GAP-41/42/43/44） | `node scripts/coverage.mjs` |
| 变异 | **158/158 KILLED**（survived=0） | `moon run scripts/mutation_test.mbtx` |
| 形式化证明 | 29 条义务 / 29 函数全证 | `moon prove`（WSL） |
| 制品探针 | 从 mooncakes 拉 `0.15.0` 在独立模块中跑通 §7（证书 → 发布 → 上线）/ §8（变更 → 生效）路径，输出与源码见 [artifact-probe.md](artifact-probe.md) | `moon add walkzzz/gbz185.mbt@0.15.0` |
| CI | 本次提交在 GitHub Actions 跑同一套门禁（check 四目标、js·wasm·wasm-gc、native ubuntu·windows、prove、coverage、mutation matrix、`.mbti` 漂移）；macOS 原生 job 因托管 runner 连续未分配改为 `workflow_dispatch` 按需（理由见 §7） | GitHub Actions |
| 许可与分发 | 27/27 PASS | `node scripts/check_licensing.mjs` |
| 页面门禁 | 163 项 PASS | `node scripts/check_pages.mjs` |
| 文档治理 | DG1–DG22，22 条全绿 | `node scripts/check_docs.mjs` |

## 7. 主动登记的边界（不掩饰）

- **GAP-45（0.14.0 登记、0.15.0 收窄）**：库内实现 185.4 §6–§8 的全部协议行为（发布证书、身份与已注册信息核验、附加信息存证、态机、变更载荷与生效判据），但三件事仍归接入方——发布请求的传输、发布时刻的外部调度、以及「谁能发布」「用什么摘要」两个策略（`PublisherGate` / `EventDigest` 注入）。`PublishReceipt` 与 `PublishWarrant` 都是**库内证据**，不是第三方时间戳；需要外部可验证时由部署侧对 `audit_head()` 签署或送 TSA。
- **GAP-46（0.14.0 新增，宜/可级未内置）**：全仓「应」级条款已无「不做」，余下 6 处是「宜 / 可」级：(1) 185.2 a)1) 过程凭证包的**生成**属凭证签发方角色，本库是校验侧；(2) a)3) 风险自适应出示、(3) c)3) 按风险调整验证严格度、(4) c)4) 安全策略建议——三者都需要风险分级模型，标准未给字段；(5) 185.5 §6.1 b)4) 可用性过滤（付费 / 用户群）——表 1 与 ADP 均无该属性，可判定部分由 `discoverable` + `DiscoveryFilter` 承载；(6) 185.5 §6.2 `.well-known` 抓取属 I/O。六条写进 `docs/known-gaps.md`，并在 `docs/standard-conformance.md` 逐行标注「未内置（宜/可）」而不是「不做」。
- **GAP-47（0.15.0 新增）**：表 1 的 `capabilities` / `accessMethod` / `servingArea` / `authentication` 原文是「自定义数据类型」，本库用字符串（数组）承载其 JSON 文本，语义由调用方约定（同族实现 agentskills-runtime 亦以 JSON 文本存 `capabilities`）。这是「类型保真」与「零依赖、可跨 target 编译」的取舍，状态标为「符合（承载约定）」而非无条件「符合」。
- **GAP-30**：`require_credential` 默认 false——「注册必须有过程凭证」需部署显式打开；库不替调用方选策略。
- **GAP-31（0.9.0 已关）**：每跳公钥绑定由 `DelegationKeyRing` 强制；剩余边界是「根的信任锚」由调用方给定（库不内含 PKI）。
- **GAP-32 / GAP-33**：墓碑饱和于 `Int32` 上限（方向 fail-closed）；整值性只在 2^53 内强制，超出交给 `verify.in_js_safe_domain`。
- **GAP-19**：`moon coverage report -f summary` 整仓合并仍报 `conflicting trace metadata`，核心口径由 `coverage.mjs` 逐包求和复算。
- **GAP-20**：`sm/` 是 `mooncry` 薄包装，不承诺常量时间，未过国密认证。
- **GAP-41 / GAP-42 / GAP-43 / GAP-44**：四处**不可达防御臂**（`sm4_cbc_decrypt` 的 `Err(_) => InvalidData`、`tooling` 两个报文级形状臂、`registry/registry.mbt` 三处 `None => ()` 与 `InvalidAic` 守卫、`signer` 的 `catch { _ => false }`）保留并在源码注明理由，该 7 个插桩点如实计入未覆盖，不造用例凑数。
- **GAP-29（已收窄，未清零）**：变异矩阵覆盖 31 个源文件、158 个点；仍未覆盖编解码其余臂、`wire/errors.mbt`、`sm/` 常量时间与工具表其余约束。

## 8. 复审入口

- 仓库：<https://github.com/walkzzz/gbz185.mbt>；最新发布点 tag **`v0.15.0`**（文档门禁 DG1–DG22，22 条全绿）；上一发布点 `v0.14.2`（发布/变更态机）/ `v0.13.9`（DG22 进制品）/ `v0.12.0`（断言签发侧哨兵）/ `v0.11.0`（`iat` 与链长上界）/ `v0.9.0`（委托链每跳公钥绑定）/ `v0.8.2`（通配越权修复首发）。
- 制品：`moon add walkzzz/gbz185.mbt@0.15.0`（2026-12-18 发布）。0.15.0 相对 0.14.2 只增不改：`PublishRequest` / `PublishWarrant` / `request_warrant` 为新增，`publish`、`request_change` 只加了带缺省值的可选参数，既有调用点语义不变（`require_warrant=false` 保留「提供方自行发布」原路径）。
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
moon test --target native -p registry     # 期望全绿（描述发布/变更 52 例 + 通配越权 + 时间语义）
moon test --target native                 # 期望 519/519
moon run scripts/mutation_test.mbtx       # 期望 158/158 KILLED
node scripts/check_docs.mjs               # 期望 DG1–DG22 全绿
```

想只看本轮补的那一节，直接读 `registry/publication.mbt` 的 `request_warrant` 与 `publish`（证书签发与回比）、`request_change`（§8 a) 载荷）、`apply_change`（§8 d) 生效判据），再看 `registry/publication_test.mbt`（52 例）与 `docs/standard-conformance.md` §4 的 §7/§8 逐条表。

如仍有不满足之处，请指出具体条款号，我按条整改并在同一仓库留痕。

## 11. 可直接发送的回复正文（复制即用）

> 若通过微信群或 MoonBit 小助手（moonbit_helper）回复，直接粘贴下面这段；若走邮件，主题用「gbz185.mbt 报名初审整改说明（0.15.0）」。

```text
老师好，我是「MoonBit 开源大赛-十二月黑客松」报名项目《gbz185.mbt》的蒋本雄。

四次初审意见都已处置。最近一次（12-18）驳回的是"交付范围排除了 185.4 描述发布和变更流程"，这一轮我按标准原文逐条重读，又发现自己上一版改得还不够：原文 §7 a) 是"申请发布证书"，§7 d) 才是"发布成功响应"，而 0.14.x 把两者当成一件事、用回执顶替了证书；另外 §7 c) 的六类附加信息、§8 a) 的变更申请载荷、§8 d) 的"变更成功后新版本提供发现服务"也都没落。0.15.0 把这些补齐：

一、185.4 §7 a) 发布证书
新增 PublishWarrant（urn/version/已注册摘要/发布者/签发方/签发时刻/公钥摘要）与 request_warrant 签发接口；publish 默认要求持证：
  - 缺证 → WarrantRequired
  - 证书摘要与在途描述不符 → WarrantMismatch（这就是 §7 b) 的"已注册信息完整性"）
  - 签发方不是本管理方 → WarrantIssuerMismatch
  - 给非在途版本签发 / 已发布后再签发 → VersionMismatch / InvalidTransition
证书签发本身进同一条审计链。原文允许"提供方自行发布"，所以保留 require_warrant=false 的关闭开关，但默认是关掉"无证发布"。

二、185.4 §7 c) 发布附加信息
新增 PublishRequest，承载原文列的六类：发布国家和地区、是否开放测试、付费要求、权限要求与说明、电子版权证书、其他；随发布记录存证，JSON 可往返。

三、185.4 §8 a) 变更申请载荷
request_change 现在要求必填 registered_info（第 6 章 a) 的已注册信息，空白 → RegistrationInfoRequired），并可选携带第 7 章 c) 的发布信息；两者随变更单存证。

四、185.4 §8 d) 变更生效
apply_change 不再"批准即 Applied"：Modify 必须真的换掉 live 版本、Republish 必须原版本仍在线，否则 ChangeNotEffective 并停在 Approved，不伪造成已生效。

五、§7 d) 回执与 §7 a) 证书分工
PublishReceipt 是发布结果回执，PublishWarrant 是发布证书，两者在类型、字段和用途上都分开，文件头写明"回执 ≠ 证书"，避免再把条款改写成自己的理解。

证据（2026-12-18 本机实跑）：
  registry/publication_test.mbt 52 例（含证书 9 例、附加信息 1 例、变更载荷 2 例、生效判据 2 例、19 种拒绝的码值与人读文本、加固 2 例）
  变异矩阵 158/158 KILLED（0.15.0 第五轮加固新增 M151–M158：挑战非正 TTL、空会话授权、审计链快照、路由/委托空标识；0.15.0 第四轮测试系统加固新增 M136–M150：快照隔离、会话空标识、MCP 空 server、证据包空值/重复项、预算数值饱和与变异器源文件守卫；0.15.0 第三轮加固新增 M132–M135：注册响应 AIC 校验、接收空发送者 URN、MQ 队列表容量与扇出原子预检；0.15.0 新增 M113–M118：证书必填短路、摘要比对短路、签发方校验短路、载荷空判短路、Modify 生效判据短路、Republish 无 live 也放行；加固新增 M119–M126：规范串转义、wire 三分型、Int32 范围、证书键、挑战熵下限）
  registry/publication.mbt 覆盖率 464/464 = 100.0%
  核心覆盖 3111/3118 = 99.8%（余 7 点为已登记不可达防御臂，台账 docs/known-gaps.md）
  native 519/519；js/wasm/wasm-gc 各 461/461；moon check 四目标零警告；文档治理 DG1–DG22 全绿
  mooncakes 已发布 0.15.0；仓库 tag v0.15.0；从 mooncakes 拉 0.15.0 在独立模块跑通证书→发布→上线与变更→生效，源码与输出在 docs/artifact-probe.md

前三次驳回的修复原样保留：
  12-14 通配越权：scope_subset 改 fail-closed，断言/会话/委托三处共用，变异 M68 守护，scope 覆盖 42/42
  12-11 凭证占位：占位路径删除，四入口 verified_subject 二次比对
  12-18 前一次（§7/§8 写成"不做"）：0.14.0 建态机，0.15.0 按原文补齐上述五处

仍未内置的边界（主动登记，不掩饰）：
  全仓"应"级条款已无"不做"；余 6 处"宜/可"级写在 docs/known-gaps.md 的 GAP-46 并给替代路径；表 1 的"自定义数据类型"以字符串承载，登记为 GAP-47，状态写"符合（承载约定）"；传输/发布时刻调度/发布授权/摘要算法仍由接入方注入（GAP-45）。

复验命令：git clone 后 moon test --target native 期望 519/519，moon run scripts/mutation_test.mbtx 期望 158/158 KILLED，node scripts/check_docs.mjs 期望 DG1–DG22 全绿；或 moon add walkzzz/gbz185.mbt@0.15.0 直接跑制品。

若仍有不满足之处，请指出具体条款号，我按条整改并在同一仓库留痕，谢谢。
```
