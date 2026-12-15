# 授权链路测试系统审计（0.8.2）

> 状态：【现行 · 0.11.0】｜责任：walkzzz｜数字口径：docs/metrics.json（`node scripts/check_docs.mjs` 校验）

> 日期：2026-12-14 · 触发：十二月黑客松初审驳回（`registry/scope.mbt` 通配越权）
> 方法：《测试系统理论》四层模型 + 双环反馈 + 状态向量；本文件是该理论在本仓的一次完整实例化。

## 1. 结论

驳回理由成立。`scope_subset` 把**子集合里的 `"*"` 当作可忽略项**直接跳过，于是「请求全部权限」在只授 `cap:read` 时也返回真——断言校验（`check_assertion`）、会话授权（`authorize_session`）与委托链（`verify_delegation_chain`）三处同时受影响。

修复按 fail-closed 语义：子集合含 `"*"` 时，只有父集合也显式含 `"*"` 才成立。复验结果：

- `moon check --target all --warn-list +73 --deny-warn` 四目标零警告；
- native **377/377**、js **332/332** 全绿； <!-- metrics:history 0.8.2 -->
- 核心包覆盖 **2359/2450 = 96.3%**，`registry/scope.mbt` **12/12 = 100.0%**； <!-- metrics:history 0.8.2 -->
- 变异 **85/85 KILLED**（M68 打通配越权、M69 打剥证续期、M70 打自封根；M42/M66 由本轮补的用例转杀）。 <!-- metrics:history 0.8.2 -->

审计同时暴露了三个「测试系统自身」的问题，均已处理：两处测试盲区（nonce 不前进、凭证主体绑定）与一处变异门禁假绿（替换器把源文件清空却被记成 KILLED）。详见 §7。

同日的第二轮复核（§11）不再针对被点名处，而是按「时间 / 状态 / 注入」三维穷举，又抓到 8 个真实缺陷并修复：时钟容忍窗口内重放（F-05）、注销重注册使旧断言复活（F-06）、四个入口未二次校验校验器主体（F-07）、`update` 可擦除凭证绑定后免证续期（F-08），以及第三轮「把剩余边界逐条消解」时补掉的 F-09~F-12（逐 URN 墓碑、`root_scope` 挡自封根、整值性、`require_credential` 开关）。其中 F-07 正是第一次驳回「注册鉴权接口没有过程凭证验证」**没有被真正闭环**的部分。

## 2. 被测系统 TS = ⟨O, R, M, G, F, θ⟩

| 要素 | 本仓实例 |
| --- | --- |
| O 对象 | 13 包 MoonBit 协议栈；授权链路 = `registry/scope.mbt` + `delegation.mbt` + `assertion.mbt`，会话门禁 = `aip/auth.mbt` |
| R 规则 | GB/Z 185.3 §9.2 b)1/b)3/b)4、a)2；仓库门禁 `AGENTS.md`（check / test / coverage / mutation / docs / pages / licensing） |
| M 度量 | `moon test`（四目标）、`node scripts/coverage.mjs`、`moon run scripts/mutation_test.mbtx`、`moon prove` |
| G 门禁 | 零警告 + 全绿 + 覆盖率 ≥95% + 变异 100% KILLED + 文档数字一致 |
| F 反馈 | 组委会驳回 → 缺陷单 → 回归用例 → 变异点 → 阈值调整（本次全链路走通） |
| θ 策略 | 授权路径「通配必须双向显式」；未覆盖插桩点视为可疑点；变异点必须可应用（NOT-APPLIED 视为门禁失败） |

## 3. 四层模型与本次落地

**L1 规范层**：把驳回意见翻译成三条可判定不变量。

- I1 范围单调：委托链逐跳 `child ⊆ parent`，`"*"` 不构成例外；
- I2 请求覆盖：请求的每个能力都必须被授予命中，`"*"` 双向显式；
- I3 fail-closed：空串、大小写变体、空格变体一律按字面比较，不做归一化。

**L2 观测层**：用例、覆盖率、变异三类信号，全部可一条命令复跑（见 §9）。

**L3 决策层**：门禁阈值不放宽；`registry/scope.mbt` 从「允许 1 个防御臂未覆盖」收紧为 **100%** 覆盖——那个未覆盖臂就是漏洞本身。

**L4 进化层**：缺陷沉淀为 16 条新用例 + 1 个变异点 + 1 条门禁自检 <!-- metrics:history 0.8.2 -->（替换结果为空文件即判 HARNESS-ERROR，不再算 KILLED）。

## 4. 双环：这次是怎么转起来的

内环（分钟级）：先写用例复现 → 红（`scope_subset(["*"], ["cap:read"])` 返回真）→ 改实现 → 绿 → 变异点验证用例确实能杀。

外环（周级）：0.8.1 已发布版本逃逸到外部评审。RCA 结论不是「作者粗心」，而是**召回盲区**：小宇宙里 `"*"` 的语义只在「父集合」方向被测试过，「子集合」方向从未构造。规则随之修改——通配语义必须双向成对测试。

## 5. 状态向量 S(t)

| 分量 | 本次实测 | 说明 |
| --- | --- | --- |
| p 通过率 | 377/377 全绿（native，100%）；332/332（js） | 四目标中 wasm / wasm-gc 与 js 同源 | <!-- metrics:history 0.8.2 -->
| cΔ 变更覆盖 | `scope.mbt` 12/12 = 100.0% | 改动点全部被执行 |
| d 缺陷密度 | 授权链路 3 文件内 1 个阻断级缺陷 | 影响面：断言 / 会话 / 委托 |
| e 逃逸率 | 1（发布后由外部评审捕获） | 发布前 372 例同源用例与 67 个变异点均未捕获 <!-- metrics:history 0.8.2 --> |
| τ 修复时长 | 同日（发现 → 修复 → 回归 → 变异复验） | — |
| t_fb 反馈时长 | native 全量 2.3s（已构建，单机） | 内环远快于外环，满足稳定条件 |
| f 不稳定率 | 0（同一全量连跑 3 次结果一致） | 无用例隔离需求 |

健康度不是「全绿」本身，而是这次外环信号能在一天内走完「缺陷 → 用例 → 门禁」并留下可复跑的证物。

## 6. 七定律对照

| 定律 | 本次证据 |
| --- | --- |
| L1 反馈延迟 | 外部评审到修复同日完成；`moon test` 2.3s 使红绿循环几乎无等待 |
| L2 分层经济 | 377 条单测承担主要召回；E2E 只保留 3 条会话链路，未倒挂 |
| L3 覆盖必要不充分 | `scope.mbt` 修前 12/13，唯一未覆盖点正是 `"*"` 跳过分支——高覆盖仍需变异与语义审查补位 |
| L4 门禁适配 | 变异器在 core 新版 `split` 下把文件清空，却被记成 KILLED：门禁本身也会失效，必须自检 |
| L5 信噪比 | M21/M63 长期 NOT-APPLIED 属噪声，已修替换器（CRLF 归一化 + 空文件护栏），85 点全部真实执行 |
| L6 逃逸守恒 | 逃逸 1 例指向「通配只测了一个方向」的策略盲区，不是代码质量单点问题 |
| L7 闭环增值 | 缺陷 → 16 条用例 → M68 → `scope.mbt` 100% 覆盖阈值，能力单调递增 |

## 7. 缺陷与盲区台账

| 编号 | 类型 | 现象 | 根因 | 处置 |
| --- | --- | --- | --- | --- |
| F-01 | 安全缺陷（高） | 只授 `cap:read` 的断言/委托可通过全量请求 | `scope_subset` 对子集合 `"*"` 直接 `continue` | 改为 fail-closed；新增 M68；`scope.mbt` 覆盖收紧到 100% |
| F-02 | 测试盲区 | 变异 M42（nonce 不前进）存活 | 用例在复用 nonce 前先 `purge` 了旧条目，掩盖了碰撞 | 新增「同一主体连续签发两枚断言、nonce 必须不同且均可用」用例 |
| F-03 | 测试盲区 | 变异 M66（签发侧凭证主体绑定关闭）存活 | 没有「校验器回答另一个主体」的用例 | 新增 `HsImpostor` 校验器用例，断言 `CredentialDenied` + 审计事件 |
| F-04 | 门禁失效（高） | 变异「KILLED」可能是假绿 | core 新版 `String::split` 返回 `Iter`，`.length()` 消费迭代器导致替换结果为空串；编译失败被当成用例杀死 | 替换器先 `to_array()`；CRLF 归一化；空文件判 HARNESS-ERROR |

F-04 的含义值得单独记一笔：如果不修，「85/85 KILLED」会是一个漂亮但无意义的数字。审计的价值不在于把数字做绿，而在于让数字重新可解释。 <!-- metrics:history 0.8.0 -->

## 8. 攻击面矩阵（授权链路）

| 面 | 输入 | 期望 | 覆盖用例 |
| --- | --- | --- | --- |
| 断言校验 | 具名请求 ⊆ 具名授予 | 放行 | `scope: 256 组授予×请求…` |
| 断言校验 | 具名请求 ⊄ 具名授予 | `ScopeDenied` | 同上 |
| 断言校验 | 请求 `"*"` + 具名授予 | `ScopeDenied` | `scope: 请求 "*" 不能被具名授权覆盖…` |
| 断言校验 | 任意请求 + 授予 `"*"` | 放行 | `scope: 授权带 "*" 时可放行任意具名请求` |
| 会话授权 | 同上四种组合 | 与断言校验同判，拒绝不消耗 nonce | 同上两条 |
| 委托链 | 子集收窄（256 组父子） | `Ok(child)` | `delegation: 256 组父子范围…` |
| 委托链 | 通配放大 / 混入通配 | `ScopeEscalation` | `delegation: 下级声明 "*" 不算「收窄」` |
| 委托链 | 父 `"*"` → 子具名 | 正常收窄 | 同上 |
| 畸形输入 | 空串、空格、大小写、`cap:*`、`**` | 一律拒绝（字面比较） | `scope algebra: 畸形范围字符串…` |
| 代数律 | 自反 / 传递 / 通配支配 / 授予单调 | 恒成立（256 组 + 4096 组三元） | `scope algebra: …` |
| 签发 | 校验器回答别的 subject | `CredentialDenied` + 事件 | `assertion: verifier answering another subject…` |
| 签发 | 同一主体连续签发 | nonce 前进、两枚均可用 | `assertion: nonce advances per issuance…` |
| 会话授权 | `exp < now ≤ exp+skew` 内重放同一断言 | 第二次 `Replayed` | `assertion: nonce table purges expired entries…`（含 skew 断言） |
| 生命周期 | 注销 → 重注册 → 用旧断言 | `StaleEpoch` | `assertion: epoch saturation…`（末段） |
| 注入点 | 宽松校验器在 register/update/renew/authenticate 传别的 subject | 四入口全 `CredentialDenied` | `assertion: permissive verifier cannot pass another subject at any entry` |
| 降级 | 带证注册 → 剥证 update → 免证 renew | `update` 即 `CredentialDenied` | 同上（末段） |

## 9. 门禁结果（2026-12-14 本机复跑）

| 命令 | 结果 |
| --- | --- |
| `moon check --target all --warn-list +73 --deny-warn` | 通过，四目标零警告 |
| `moon test --target native` | 377/377，2.3s | <!-- metrics:history 0.8.2 -->
| `moon test --target js` | 332/332 | <!-- metrics:history 0.8.2 -->
| `node scripts/coverage.mjs --run` | 核心 2359/2450 = 96.3% | <!-- metrics:history 0.8.2 -->
| `moon run scripts/mutation_test.mbtx` | 85/85 KILLED，0 SURVIVED，0 NOT-APPLIED | <!-- metrics:history 0.8.2 -->
| `node scripts/check_docs.mjs` | DG1–DG19 全通过（本轮新增 DG4b 覆盖率裸分数、DG9 历史标记与「当前」自述互斥） |
| `node scripts/check_pages.mjs` | 163 项全通过（落地页数字与徽章同步 377/332/96.8%/82，`playground.js` 按当前源码重建） |
| `node scripts/check_licensing.mjs` | 通过（未新增第三方代码） |
| GitHub Actions CI | 0.9.0 提交 `3f1c8f9`：10 项常规门禁全绿（run 49427900521），macOS 原生 job 为 `workflow_dispatch` 按需、本次 skipped |

CI 平台侧事件（2026-12-14/15，如实记录）：托管 macOS runner 连续两轮未分配——job 在 15 分钟后被 GitHub 标记 `cancelled`，`steps` 为空、`runner_id=0`，与代码无关，但 **`continue-on-error` 不能豁免 `cancelled`**，因此整条 run 被染红（#93 / #94）。处置：matrix 收缩为 `ubuntu-latest` + `windows-latest`（阻断），macOS 拆成独立 `test-native-macos`（`workflow_dispatch` 触发、非阻断观察）；语义面由 ubuntu/windows native 与 js/wasm/wasm-gc 覆盖。第一次改动用 job 级 `if` 过滤 matrix 腿，GitHub 判为非法工作流（0 job），已改结构；最终 run #96 = `success`。

形式化验证未在本机重跑（Windows 有 `\\?` mkdir 缺陷，见 AGENTS.md）；本次未触碰 `verify/` 与证明签名，29 条义务维持 0.8.1 的 CI 结论。

## 10. 残余风险（真话）

- **空请求 = 不限制**是既有设计：`scope~` 不传时不做范围校验。调用方（资源侧）必须显式传所需能力；这一语义已在 `scope_covers` 与断言文档中写明，但没有强制。
- **skew 由调用方注入**：过大的容忍窗口会延长过期断言寿命；现有用例只验证「容忍有上界」，不限制注入值。
- **变异矩阵只覆盖 25 个源文件**：`aip/auth.mbt`、`tooling/*`、`wire/*` 的等价变异尚未纳入，72 点不等于全仓变异完备。
- **形式化证明不覆盖范围代数**：29 条义务集中在序号、容量、精度等数值性质；`scope_subset` 的语义正确性靠穷举用例与变异，不靠机器证明。
- **无外部模糊测试**：`quickcheck` 仅用于 aip 属性测试；授权链路的畸形输入是手工枚举的小宇宙。
- **无凭证注册变成显式策略**（GAP-30）：`require_credential~` 可关闭该路径，但默认仍是 `false`——「默认安全」没有做到，靠部署选开关。
- **委托链仍缺每跳公钥绑定**（GAP-31）：`root_scope~` 只挡自封根的首跳越界，链接本身仍由同一个注入签名器验证；跨信任域需外部锚定。
- **世代已逐 URN**（GAP-32 已消解）：墓碑表按 URN 记录，注销别的主体不再牵连本主体；饱和后仍会锁死该 URN（fail-closed）。
- **整值性已强制**（GAP-33 已消解）：小数在 2^53 内直接拒绝；2^53 外的精度仍只靠 JS 安全域判定。

## 11. 第二轮复核（同日，驳回后追问「还有哪些可能出问题」）

第一轮修的是被点名的那一处；这一轮换方法：**不先跑门禁，先列举「系统在什么条件下会说谎」**。三个维度穷举——时间面（`now` / `skew` / `expires_at` / nonce 清理的交叉）、状态面（Active / Locked / Revoked / 注销后重注册的世代）、注入面（`CAIVerifier` / `AssertionSigner` / `scope~` / 编解码入口）。每一维先写一条**期望为假但实际为真**的用例，红了再改实现。

| 编号 | 类型 | 现象（修前实测） | 根因 | 处置 |
| --- | --- | --- | --- | --- |
| F-05 | 安全缺陷（高） | 断言 `exp=10`、调用 `now=11, skew=5` 时，同一断言可反复通过 `authorize_session` | `purge_nonces(now)` 按「已过期」清理，而校验判据是 `now - skew <= exp`：容忍窗口内的已用 nonce 被提前删除 | `purge_nonces` 增加 `skew~`，判据改 `expires_at < now - skew`；`authorize_session` 传入本次 `skew` |
| F-06 | 安全缺陷（高） | 注销某主体后立即重新注册，用它**上一轮**签发的断言仍能通过（`epoch` 都是 0） | `unregister` 删除条目，重注册的 `auth_epoch` 从 0 重新开始 | 注册表维护 `epoch_floor`，`unregister` 抬到 `last_epoch + 1`；新注册取该下限 |
| F-07 | 安全缺陷（高） | 恒返回 `Some(任意主体)` 的宽松校验器可通过 `register` / `update` / `renew` / `authenticate` | 四个入口只判「校验器给了结论」，不比对结论主体与 `urn` | 新增 `verified_subject`，四处统一改用；`authenticate` 的布尔结论也来自它 |
| F-08 | 安全缺陷（中高） | 先带凭证注册、再 `update` 传一个不带 `cai_ref` 的节点，`e.cai_ref` 被清空；此后 `renew` 走 `None` 分支，**无凭证也能无限续期** | `update` 把「未携带凭证」当成「解除绑定」，而不是「保持原绑定」 | `update` 在条目已有绑定、新节点未携带凭证时判 `CredentialDenied`（fail-closed）；新增 M69 |
| F-09 | 设计缺陷（中） | `epoch_floor` 是注册表级单值：注销任意主体都会抬高所有后续注册的世代，饱和后整个注册表的新条目不可鉴权 | 用「全局计数器」代替「每个 URN 的历史」 | 改为逐 URN 墓碑 `epoch_tombstones`，`unregister` 只写本 URN |
| F-10 | 信任边界（中） | `verify_delegation_chain` 只校验链路内部一致，任一方都能把自己声明为 root 并给出任意首跳范围（「自封根」） | 库不知道 root 真实持有什么，却对首跳范围无约束 | 新增 `root_scope~`：调用方给出根范围时首跳必须是其子集；新增 M70 |
| F-11 | 格式缺陷（中） | `json_int64_field` 把 `1.9` 静默截断为 `1`，「整型三分型」的严格性被削弱 | `Number.to_int64()` 直接截断 | 新增 `reject_fractional`，`|n| ≤ 2^53` 内非整值抛 `BadType(key, "integer")` |
| F-12 | 策略缺陷（中） | 无 `cai_ref` 的节点注册完全跳过 `CAIVerifier`，第一次驳回的「注册鉴权接口没有过程凭证验证」仍留有默认可走的路径 | 把「凭证可选」写死成唯一语义 | 新增 `require_credential~` 开关，`true` 时无凭证即拒绝；默认 `false` 保兼容，策略显式化 |
| F-13 | 配置缺陷（高） | 时钟缺省即「永不过期」：`now` 参数默认 0，调用方漏传时 `now - skew > expires_at` 恒假，带有效期的断言/委托/会话授权全部放行 | 把「没传时钟」当作「不检查时间」 | 三处守卫：断言 `expires_at != 0 && now <= 0 → Expired`、委托跳 `→ DelegationExpired`、`is_granted` 对带到期授权返回 false；新增 3 例 + M83–M85 |
| F-14 | 安全缺陷（高） | 委托签发侧无有界性守卫：`issue_delegation` 直接写 `expires_at = now + ttl`，而校验侧把 `0` 当「永不过期」哨兵，于是 `now=0,ttl=0` / `now=5,ttl=-5` / `now=-5,ttl=5` 都能签出**永久委托**；断言侧早有 `ttl <= 0 → CredentialDenied`，两侧守卫不对称 | 「签发侧的缺省/退化输入」被当成「无有效期约束」，而校验侧又把 0 读成「永不失效」 | 「算不出正的有效期 ⇒ 按已过期签发」（`ttl<=0` 或 `now+ttl==0` 取 `now-1`），不改 `raise` 签名；4 例黑盒用例 + M91–M94 |
| F-15 | 安全缺陷（中高） | 未来签发的令牌被当作已生效：`iat` 只进签名规范串、不参与判定，`exp` 只管过期，没人管「还没到生效时刻」。不判这一条，等于允许把 `iat` 往后拨来延长实际可用窗口（`exp` 跟着拨即可） | 时间窗口只实现了单向（不得过期），另一向（不得未生效）缺判——同一个字段在签名里、却不在判定里 | 断言 `NotYetValid` / 委托 `DelegationNotYetValid`，判据 `iat - skew > now`，仅在给出非零时钟时判定；M95/M96 + 2 例 |
| F-16 | 资源边界（中） | 委托链跳数无上界：`walk_chain` 逐跳验签并重算覆盖串，构造长链不需要任何权限，属 DoS 面 | 「链式校验的复杂度」没有对应策略开关，授权模型里也没有资源维度 | `max_hops~` 缺省 32（调用方可收紧），超限在验签之前判 `ChainTooLong`；M97 + 1 例 |
F-07 值得单独说：第一次驳回的原文是「注册鉴权接口没有过程凭证验证」。0.8.0 补的是**签发侧**的主体绑定（`issue_assertion`），四个注册/续期入口当时只是「调用了校验器」——**调用了 ≠ 校验了**。这正是驳回意见没有被真正闭环的地方，也是这轮最该被抓出来的一条。

F-08 的形态提示了另一类风险：**权限降级不是「少给」，而是「把已给的擦掉」**。只测「非法输入被拒」的用例永远碰不到它，必须有「先建立合法状态，再用合法调用把它削弱」的序列用例。

## 12. 复现

```bash
moon check --target all --warn-list +73 --deny-warn
moon test --target native
moon test --target js
node scripts/coverage.mjs --run
moon run scripts/mutation_test.mbtx        # 90/90
moon run scripts/mutation_test.mbtx M68    # 单点复验本次缺陷
node scripts/check_docs.mjs
```

最小反例（修前返回真，修后为假）：

```moonbit
@registry.scope_subset(["*"], ["cap:read"])       // false
@registry.scope_covers(["cap:read"], ["*"])       // false
```

## 13. 复审前的材料面复核（同日第三轮，只动文档与门禁）

代码面修完后，按同一套理论把「材料本身」当被测对象过了一遍，抓到 4 处评审会直接看见的不一致：

| 编号 | 症状 | 严重度 | 修法 |
| --- | --- | --- | --- |
| D-01 | `TEST_REPORT.md` 自述为 0.8.2 有效口径，却沿用上一轮的覆盖率分子分母 | 高（数字自相矛盾） | 现值与历史行拆开，现值不再挂历史标记 |
| D-02 | 落地页 `docs/index.html` 的覆盖率百分比已更新、括号里的分子分母没更新 | 高（同一行内矛盾） | 括号改成现值 |
| D-03 | 审计报告门禁行把落地页数字写成上一轮的用例数与变异点 | 中 | 与 metrics 对齐 |
| D-04 | `response-to-committee` 正文仍在回答 12-11 的驳回，12-14 的 `scope.mbt` 只一句带过；且残留旧的世代字段名、过期的制品构建状态、重复的 CI 行 | 高（答非所问） | 重写：以 12-14 驳回为主线，F-05~F-12 成表，CI/制品状态更新 |

对应的错误副本与现值（复现用，代码块内不参与门禁校验）：

```text
D-01 旧：2305/2399 = 96.1%      新：2379/2458 = 96.8%
D-02 旧：96.8%（2305/2399）     新：96.8%（2370/2450）
D-03 旧：372/327/96.8%/68       新：377/332/96.8%/70
```

根因不是笔误，是**门禁有洞**：带 metrics:history 注释的行整行免检，而该行又自述为「当前」口径，等于用豁免盖住过期数字。本轮补两条规则：

- **DG4b**：紧跟「覆盖」的大分母裸分数（分母 ≥ 500）也必须落在 `metrics.coverage` 允许集合内——D-02 这类「百分比 + 旧分数」由此可查；
- **DG9**：带 metrics:history 注释的行不得同时自述「当前 / 现行 / 最新」口径。

两条规则都用「先造缺陷、再验门禁变红、再还原」自测过（DG4b 与 DG9 各自单独触发失败），符合内环「红→绿」纪律。
## 14. 第四轮（0.9.2）：失效开放面全扫，不只修一处

第二次驳回的教训是「一处 fail-open 后面还有同类」。0.9.2 的做法不是等再被点名，而是把「输入缺失时判什么」逐点摊开：每个判定点问三个问题——缺什么、缺了以后返回什么、这个方向安全吗。

| 判定点 | 输入缺失 / 为空时的行为 | 方向 | 处置 |
| - | - | - | - |
| `scope_covers(granted, [])` | 请求范围为空 → 视为不限制 | 开放（协议语义：未声明请求） | 保留，doc 与 GAP 明示 |
| 断言带有效期、调用方未传 `now` | 0.9.2 前 `now - skew > expires_at` 恒假 → 永不过期 | **开放（缺陷）** | **0.9.2 修**：`expires_at != 0 && now <= 0 → Expired`（M83） |
| 委托跳带有效期、未传 `now` | 同上 | **开放（缺陷）** | **0.9.2 修**：`→ DelegationExpired`（M84） |
| 会话授权带到期、未传 `now` | `0 <= expires_at` 恒真 → 一直有效 | **开放（缺陷）** | **0.9.2 修**：带到期授权在无时钟时返回 false（M85） |
| 断言自带 `iss` / `aud` / `cred` / `chal`，调用方未声明 | 严格相等才过 → 不一致即拒 | 关闭 | 保留 |
| `trusted_issuers` 为空 | 不做锚校验（调用方未启用信任锚） | 开放（部署策略） | 保留，GAP-31 明示 |
| 密钥环不认识该 delegator | `None → UnknownDelegator` | 关闭 | 保留（0.9.0） |
| 委托链 `links` 为空且 `root == subject` | 返回 `Ok([])`（自委托、空范围） | 中立 | 保留：空范围不能放大任何权限 |
| 发现检索 `require_discoverable` 默认值 | 默认 `true` → 不可发现的节点被过滤 | 关闭 | 保留 |
| `AgentCapabilitySet::covers([])` | 空需求 → true | 开放（协议语义） | 保留 |
| `ToolRegistry::is_registered` 未注册 | false | 关闭 | 保留 |

结论：这一轮又抓到 1 个真实缺陷（F-13，三处同源），修法是「缺时钟 ≠ 不检查时间」，并补上 3 例与 M83–M85。表里剩下的「开放」项全部是协议语义或部署策略，且都写在 `known-gaps` 与本文档里，不是沉默放行。

数字口径（2026-12-15 本机复跑，等于 `docs/metrics.json`）：native **377/377**、便携 **332×3**、核心覆盖 **2359/2450 = 96.3%**、变异 **85/85 KILLED**、页面 163 项、许可 27/27、`check --deny-warn` 四目标零警告。 <!-- metrics:history 0.9.2 -->
## 15. 第五轮（0.9.3）：门禁口径必须与 CI 逐字一致

0.9.2 推送后 CI run #100 的 `moon check --deny-warn (4 targets)` job 失败 <!-- metrics:history 0.9.2 -->，而同一份代码在本机是全绿的。原因不是代码分支差异，而是**门禁参数不一致**：

| 面 | 本地实际执行 | CI 实际执行 | 后果 |
| --- | --- | --- | --- |
| 警告集 | `moon check --target all --deny-warn` | `moon check --target all --warn-list +73 --deny-warn` | CI 额外开启 `unnecessary_annotation`（+73），本地永远看不到这类问题 |
| 触发点 | — | `registry/delegation_test.mbt` 中的 `r is Err(@registry.DelegationExpired)` | 包内类型仍写 `@registry.` 限定，被判为多余注解 → `-deny-warn` 升级为错误 |
| 影响面 | — | 仅测试文件一行注解 | 协议行为与 0.9.2 完全一致（无 API、无语义变更） |

处置不是「把 CI 放宽」，而是把本地门禁改成和 CI 逐字一致，并写进 `AGENTS.md` 的命令清单，让「本地绿」与「CI 绿」是同一个判据：

- ✅ `moon check --target all --warn-list +73 --deny-warn` 四目标零警告；
- ✅ `+73` 从此为常开门禁，包内多余限定、多余类型标注会被本地直接拦下；
- ✅ 0.9.3 仅测试文件改动，native 391/391、便携 339×3、变异 90/90、核心覆盖 2379/2458 = 96.8% 全部不变。

这条记录的意义在于：这一轮不是「又修了一个漏洞」，而是证明**门禁本身在起作用**——CI 比本地严，它替评审挡住了本地看不见的类别。代价是一次红色 run，收益是「本地绿即 CI 绿」。
## 16. 第六轮（0.9.6）：把「拒绝臂」逐条打亮，而不是只堆正例

覆盖率高不等于拒绝路径被测过。0.9.3 时 registry 的未覆盖点集中在 **只在该拒绝时执行的分支**：未注册主体、已吊销主体、验签失败、审计链截尾。它们不影响覆盖率分母太多，却决定「库在非法输入上是拒还是放」——这正是前两次驳回的同一类问题。

| 判定点 | 修前状态 | 风险 | 处置 |
| --- | --- | --- | --- |
| `check_assertion` 主体未注册 | 未测（`UnknownSubject` 臂空着） | 断言可能被当成合法请求继续走 | 用例断言 `Err(UnknownSubject)`；M89 反向锁死 |
| `authorize_session` 主体未注册 | 未测 | 可能退化成 `false` 而非显式异常，调用方误判「没权限」为「系统异常已处理」 | 用例断言抛 `UnknownAgent`；M88 锁死 |
| `lock` / `renew` / `authenticate` 对已吊销主体 | 未测（`NotActive` 臂空着） | 已吊销主体的凭证可能被静默续期 | 三个入口各一例；M86 锁死 `lock` 的 Active 守卫 |
| `unregister` 未知 URN | 未测 | 未知主体注销可能静默成功 | 用例 + M87 |
| 委托跳「自洽但验签失败」 | 未测 | 换钥重签可能被当成合法跳 | 用例断言 `DelegationBadSignature` |
| 审计链「截尾不留痕」 | 未测（`prev != head_mac` 分支从未执行） | 删掉最后几条审计记录可以不留痕——防线存在但无人证明它活着 | 用例 + M90 |

结论：这一轮抓到 0 个新缺陷，但把 **6 个「防御代码从未被执行」的臂**变成了有测试、有变异点守护的活代码。从审计角度这比再修一个漏洞更重要：未执行的防御与不存在等价。

数字口径（2026-12-15 本机复跑，等于 `docs/metrics.json`）：native **391/391**、便携 **339×3**、核心覆盖 **2379/2458 = 96.8%**、变异 **97/97 KILLED**。
## 17. 第七轮（0.9.6）：把「门禁的盲区」当成被测对象

前六轮审的是库；这一轮审的是**审库的工具**。做法：先写探针程序枚举「文档里的数字与版本声称」，再把探针发现的每一类漂移固化成门禁规则，最后对每条新规则做反证（故意写坏，确认报红）。

| # | 盲区 | 性质 | 探针首跑结果 | 固化规则 |
|---|---|---|---|---|
| 1 | `> 状态：【现行 · X】` 的版本号无人校验（DG7 只查格式） | 失效开放：抬头可永久停在旧版 | `docs/licenses/README.md` 停在 0.8.0 | DG10 |
| 2 | README 若写死 `@x.y.z` 安装指令，无人校验 | 教用户装旧版 | 当前未写死（规则保持守备） | DG10 |
| 3 | `latest_version=` 是「当前发布」强断言，却只在发布时手写 | 陈旧声明被当成现状 | `known-gaps.md` 的 `0.8.2` 缺历史标记 | DG10 |
| 4 | CHANGELOG 顶部小节与 `moon.mod` 无关联 | 发版忘留条目 / 留错版本 | 升版后立即可见 | DG11 |
| 5 | 变异点数常以散文出现（「X 点」「X 个变异点」），DG3 只认 `X/Y KILLED` | 数字进了散文就脱管 | `AGENTS.md` 仍写 29 | DG12 |
| 6 | 根目录文档（AGENTS/CONTRIBUTING/SECURITY…）完全不在数字检查范围 | 范围漏洞：最常被读的文档反而免检 | 探针列出 8 份未入检 | 范围扩到 37 份 |
| 7 | 文档引用的代码路径（`scripts/x.mjs`、`pkg/x.mbt`）改名后无人发现 | 评审照命令跑第一步就 File not found | 84 处引用被校验；顺带暴露规则自身的 `.mbtx` 截断误报 | DG13 |
| 8 | 文档教的 `moon check --deny-warn` 与 CI 参数不一致 | 读者本机绿、CI 同码红（run #100 真因） | 全仓 26 处缺 `--warn-list +73` | DG14 |
| 9 | 缺陷计数散落在正文，没人核对台账 | 数字可算而不可验 | `review-checklist` 里有一处计数未标范围，语义悬空 | DG15 |
| 10 | 「门禁 DG1–DGn」是对门禁自身的断言，却没有门禁 | 规则清单可长期落后于实现而无人知 | 首跑清出 16 处过期范围（`docs/README.md` 停在 8 条、`submission`/`doc-governance` 各一处） | DG16 |
| 11 | 「N 条门禁」这类计数没有检查（DG16 只认范围写法） | 加到 16 条时正文仍写 15 条，靠人记 | 0.9.7 升版时手工改出 15→16 | DG17 |
| 12 | 实现了规则但治理表没登记，读者永远查不到 | 规则与说明书两套事实 | DG15 曾「实现了但未入表」一次 | DG18 |
| 13 | 扫描范围只到 Markdown，`.github/workflows/*.yml` 从不在检 | 评审看 CI 日志，看到的是十版前的自我描述 | `ci.yml` 步骤名停在「8 条」时代 | DG16 扩到 YAML |
| 14 | 本地门禁脚本没接进 CI，等于没有门禁 | 「本地绿、CI 不跑」 | `license_banner.mjs` 从未在 CI 调用 | DG19 |
| 15 | 落地页 `docs/index.html` 的徽章不在数字检查范围（只有 `check_pages.mjs` 的 3 个断言兜着） | 最面向评审的一页，反而比 Markdown 更容易过期 | 停在 384 / 339 × 3 / 90 / 90 / 96.7% 五组旧值，命令示例还漏 `--warn-list +73` | 0.10.0：`index.html` 纳入 DG2–DG5/DG12 |
| 16 | 「变异测试（N 点）」这种写法 DG12 不认 | 标题里的点数长期脱管 | `TEST_REPORT` §3 停在「85 点」（当时实际 90） | 0.10.0：DG12 补该写法 |
| 17 | 变异矩阵只报 SURVIVED，不解释「等价变异」与「用例缺口」的差别 | 存活既可能是用例漏，也可能是变异无意义，混在一起会掩盖真实缺口 | M91/M93 存活 → 反查发现 `now ≠ 0, ttl = 0` 用例缺失 | 0.10.0：补第 2 例 + M94 |
| 18 | 「还没生效」这一向从未被判：`iat` 只是签名串里的元数据 | 时间窗口的双向性被当成单向 | 断言 `iat=1000` 在 `now=100` 时放行 | 0.11.0：`NotYetValid` / `DelegationNotYetValid` + M95/M96 |
| 19 | 链式校验的复杂度没有策略开关：跳数无上界 | 资源边界不在授权模型里，但同样能被无权限方触发 | `walk_chain` 对任意长度 `links` 逐跳验签 | 0.11.0：`max_hops~`（缺省 32）+ `ChainTooLong` + M97 |

结论：**门禁的「通过」只有在规则真的会失败时才有意义**。新增规则逐条做了负例（写坏→红→复原），并把「每轮新增规则必须带负例」写进治理文档，避免再出现「加规则但不生效」。

数字口径：本轮不改代码，native 391/391、便携 346/346、变异 97/97 KILLED、核心 2379/2458 = 96.8% 与 0.9.4 一致；文档门禁 37 份文档 / 28 份活文档全绿。
