# 路线图（gbz185.mbt）

> 状态：【现行 · 0.15.2】｜责任：walkzzz｜数字口径：docs/metrics.json（`node scripts/check_docs.mjs` 校验）


> 维护者：walkzzz。状态以仓库实测为准；每轮完成回写本文与 CHANGELOG。

## 立项后三个月里程碑（T0 = 立项通过日，可验收）

> 每一行都写「谁来验、怎么验」，不写「持续完善」这类无法判定的目标。时间盒自 T0 起算；若上游工具链再变（GAP-49），在本节登记顺延原因，**不顺延判据**。

| 里程碑 | 时间盒 | 交付物 | 验收判据（评审可自行执行） | 现状 → 台账 |
| - | - | - | - | - |
| **M1 跨版本并存升级与回滚** | T0 + 4 周 | `docs/upgrade-rehearsal.md` + `scripts/upgrade_rehearsal.mbtx`：两版并存消费同一注册表数据 → 升级 → 回滚三段的可复跑记录 | 一条命令跑完，末尾打印 `upgrades=N rollbacks=M rejects=0`；回滚后旧版本 `moon test --target native` 仍 **538/538** | 未开始；GAP-16 已随 0.8.1 关闭，本项是 proposal 正文剩下第一条 |
| **M2 一轮外部互操作一致性** | T0 + 8 周 | `docs/interop-2026.md`：与至少一个非本仓实现的四类报文（注册 / 能力发现 / 工具调用 / 错误）互认记录 + 原始抓包 | 每类各 1 例双向通过；不符处逐条登记为 GAP 编号，不用「基本一致」结案 | 未开始，当前全部为自测口径 |
| **M3 `transport_async` 契约 + 覆盖率整仓口径** | T0 + 12 周 | 上游修复后补齐 `.mbti`（关 GAP-7）；覆盖率由「核心 12 包」扩为整仓可复跑的单一数字 | `moon info` 对 native-only 包产出版本化契约且 CI 逐行比对通过；`scripts/coverage.mjs --all` 一个数字写回 `metrics.json` 并由门禁守护 | GAP-7 挂账中 |
| **1.0 出口评审** | T0 + 12 周后 | 1.0 发布 + 上述三项证据齐 | 三项判据全绿；SM2 常量时间（GAP-20）给出「外协实现 / 明确不做」二选一的书面结论 | GAP-20 挂账中 |

**三个月内不做**（现在说清，免得到期解释）：SM2/SM3 常量时间自研、mTLS 双向证书、185.1 组织内流程、控制层组织侧、通用 X.509 解析库——理由与替代手段见 [known-gaps.md](known-gaps.md) 与 [proposal.md](proposal.md) §8 的「未做」。

## 0.15.2 第七轮加固 — 重发布判据、空白接受人与缺时钟（2026-12-24）

接续 0.15.2 文档门禁，细节见 [hardening-20261224-r7.md](hardening-20261224-r7.md)。

- **Republish 生效判据**：在线版本必须正是变更的 `base_version`；新版本上线后旧版本的 Republish 判 `ChangeNotEffective`。
- **证据包空白接受人**：`residual_risk_accepted` 改 `evidence_blank` 口径，纯空白残余风险/接受人不再算「已被接受」。
- **挑战与断言缺时钟**：`ChallengeBook::consume` 与 `AuthAssertion::is_expired` 在 `now <= 0` 时一律按过期拒绝，与凭证/会话/断言校验的缺时钟守卫同向。
- **证据**：新增 4 例回归测试与变异点 M171–M174；测试 **538/538**（便携 **480/480**）、变异 **174/174 KILLED**、核心覆盖 **3168/3180 = 99.6%**，口径回写 `docs/metrics.json`。

## 0.15.1 第六轮加固 — 注册序列、凭证时钟与空白声明（2026-12-21）

接续 0.15.1 标准身份码接线，细节见 [hardening-20261221-r6.md](hardening-20261221-r6.md)。

- **注册序列号**：先做分配区间耗尽预检，再递增序号；分配后任何拒绝经 `errdefer` 回退序号，失败注册不再泄漏序列号。
- **断言序列饱和**：`assertion_seq` 到 `Int32` 上限后拒绝 `CredentialDenied`，不回绕复用 nonce 空间。
- **凭证缺时钟**：`expiry_clock_rejected` 统一 `authenticate` / `renew` / `issue_assertion` 三处的缺时钟语义（`now <= 0` 视为过期）。
- **空白声明与空边界**：控制卡与工具描述符拒绝仅空白字段；空会话/负到期不写入授权表；裸群组前缀派发拒绝。
- **证据**：新增回归测试与变异点 M163–M170；测试 **538/538**（便携 **480/480**）、变异 **174/174 KILLED**、核心覆盖 **3168/3180 = 99.6%**，口径回写 `docs/metrics.json`。

## 0.15.0 第五轮加固 — 挑战时效、空会话授权与空标识边界（2026-12-20）

接续测试系统审计，细节见 [hardening-20261220-r5.md](hardening-20261220-r5.md)。

- **挑战 TTL**：`ChallengeBook::issue` 将非正 TTL 与短随机材料同口径标记不可用，避免时钟回拨放开负 TTL 挑战。
- **空会话授权**：`AuthorizedSessions` 忽略空会话键并让 `is_granted("")` 恒 false。
- **审计快照**：`AuditChain::entries` 返回副本；篡改定位测试迁到白盒直接改写内部数组。
- **空标识边界**：路由表/扇出忽略空 URN/endpoint/成员；委托链拒绝空 root/subject。
- **证据**：新增 5 例回归测试与变异点 M151–M158；测试 **519/519**（便携 **461/461**）、变异 **158/158 KILLED**、核心覆盖 **3111/3118 = 99.8%**，回写 `docs/metrics.json`。 <!-- metrics:history 0.15.0 -->

## 0.15.0 第四轮测试系统加固 — 全仓库快照隔离与度量可信（2026-12-20）

按《测试系统理论》对全仓库做 L1–L4 审计，细节见 [test-system-audit-20261220.md](test-system-audit-20261220.md)。

- **L1 契约与快照隔离**：注册表存入/读取时拷贝 `AgentNode.acs` 数组；`AuthAssertion::scope`、`DelegationLink::scope`、`DescriptionPublisher::changes` 返回副本，堵住绕过审计与世代推进的直接改写；会话空标识与 MCP 空 server 一律 fail-closed。
- **L2 度量可信**：证据包拒绝空白标量、空白条目与重复替代方案（防止 Goodhart 刷满）；`ErrorBudget` 乘除/累加饱和，`burn_per_mille` 不再回绕成负数。
- **L3/L4 门禁与反馈**：变异矩阵纳入 `aip/session.mbt` 与 `control/evidence.mbt`，新增 M136–M150；变异器对未加载源文件显式报 HARNESS-ERROR；补齐 6 个核心公开函数直接断言。
- **证据**：新增 10 例回归用例；累计测试 **519/519**（便携 **461/461**）、变异 **158/158 KILLED**、核心覆盖 **3111/3118 = 99.8%**，口径回写 `docs/metrics.json`。 <!-- metrics:history 0.15.0 -->

## 0.15.0 第三轮加固 — 注册身份与队列边界（2026-12-20）

在第二轮数值域与协议容量之后，第三轮聚焦「注册响应可信度、接收空发送者与 MQ 队列表容量」，细节见 [hardening-20261220.md](hardening-20261220.md)。

- **注册响应 AIC 校验**：`handle_register_response` 对分配或沿用的 AIC 做结构校验，畸形/空串 AIC 抛 `Registry` 且不激活身份（含 `aic: None` 且现有 AIC 为空的 fail-closed 路径）。
- **接收空发送者拒绝**：`AipProtocol::receive` 在防重放查表前拒绝空 `sender_urn`，避免空 URN 占用水位表。
- **MQ 队列表容量**：`MqBroker` 新增 `max_queues`（默认 1024；`publish` / `requeue` 拒绝新收件人、`publish_fanout` 原子预检），防止任意 recipient 扩张队列映射。
- **证据**：新增 3 例回归用例与变异点 M132–M135（全部 KILLED）；重算测试/覆盖/变异口径并回写 `docs/metrics.json`。

## 0.15.0 第二轮加固 — 数值域、空种子与协议容量（2026-12-19）

在第一轮规范串/边界加固之后，第二轮聚焦「解码数值域与无界状态」，细节见 [hardening-20261219.md](hardening-20261219.md)。

- **wire 安全整数域**：`json_int64_field` / `json_optional_int64` 在窄化前拒绝 NaN、±Inf 与 `|n| ≥ 2^53`；旧实现会把 NaN 变成 0、把极大值饱和成 Int64 边界，畸形 JSON 可静默伪装成合法整数。
- **空种子进程中止**：`seed32_bytes("")` 显式返回 32 个 0 字节，不再因空数组取模触发 SIGFPE。
- **协议状态容量**：`AipProtocol` 的对端目录与发送者防重放水位表各设 1024 上限；发现响应忽略空 URN 与超限新对端，`receive` 拒绝超限新发送者但不影响已有发送者。
- **证据**：新增 4 例回归用例与变异点 M127–M131（全部 KILLED）；测试/覆盖/变异口径重算并回写 `docs/metrics.json`。

## 0.15.0 加固 — 规范串与边界（2026-12-18）

不改协议语义、不新增公开 API 的一轮加固，细节见 [hardening-20261218.md](hardening-20261218.md)。

- **授权规范串单射化**：断言/委托的自由文本字段转义换行/回车/反斜杠，`scope_text` 再转义逗号；普通值逐字节不变（历史 `@1`–`@4` / `delegation@1` 兼容），但 `["a,b"]` 与 `["a","b"]`、字段内换行伪造后续 `key=value` 行不再可能撞串。
- **wire 三分型校正**：`json_string_field` 类型错从 `MissingField` 改为 `BadType(_, "string")`；`json_bool_field` 缺失从 `BadType` 改为 `MissingField`。
- **发布模块边界**：回执/发布记录的 Int32 字段做范围校验（越界报 `BadValue`，不再静默截断）；证书存储键改为长度前缀，`("urn:a","b@v")` 与 `("urn:a@b","v")` 不再碰撞。
- **挑战熵下限**：随机材料不足 16 字节时条目标记不可用，`consume` fail-closed 返回 `ChallengeExpired`、`purge` 直接回收。
- **测试与证据**：新增 7 例回归用例 + 变异点 M119–M126（全部 KILLED）；口径按 `moon test --target native`、便携目标、覆盖率逐包重算回写 `docs/metrics.json`。

## 0.14.2 — 证据补强：证明发布物能用（2026-12-18）

0.14.1 解决了「文档说两个数」，还有一个更根本的漏洞没堵：材料写「复验：`moon add walkzzz/gbz185.mbt@0.15.2`」，但从没人真跑过——`Server status: 200 OK` 只说明上传成功、构建通过，不说明别人拉下来能用。

- **新增 [artifact-probe.md](artifact-probe.md)**：从 mooncakes 拉已发布版本，在独立模块里只经公开 API 跑通 185.4 §7/§8，输出固定在文内（回执 `digest=d213 audit_seq=2`、撤回后 `live=false`、§8 终态 `applied`）。这是「可复现」从口号变成一次真跑。
- **修一处口径错**：`TEST_REPORT.md` §1 便携目标曾写 416/416，实际 471 − 54 = **433/433**（本轮 js / wasm / wasm-gc 三目标实跑）。<!-- metrics:history 0.14.2 -->
- **`AGENTS.md`** 的形式化命令指向旧机器路径，改为本机 WSL 实际路径，并记上 `29 goals proved` 的结果——下一轮照着敲不会空跑。

## 0.14.1 — 文档自洽：现行文档不再留旧口径（2026-12-18）

代码零改动，只修「同一件事在两份文档里说成两个数」这类会被评审抓的硬伤：

- `docs/control-loop.md` §10 门禁表还写着 `356/356`、`311/311 × 3`、`65 点`、`GAP-1`，已按 0.14.0 实况改为 native 471、便携 417×3、变异 112、证明 29/29。 <!-- metrics:history 0.14.1 -->
- `AGENTS.md` 命令块仍是 0.10 时代数字（433 / 379 / 2456-2463 / 103），已对齐 471 / 417 / 2840-2847 / 112——这份文件是给后续 AI 与协作者读的门禁纪律，写错等于把下一轮带偏。 <!-- metrics:history 0.14.1 -->
- `docs/production-readiness.md`、`docs/acceptance.md` 保留 0.7.3 快照，但各加一段「0.14.0 补注」：前者说明 B2–B5 旧值不再代表当前、B8 只指 A/C 侧编排；后者说明 D1 证明义务已 29/29、D4 的 §9 与 §7/§8 均已落地。**快照可以旧，但不能冒充现状。**

## 0.14.0 — 185.4 §7/§8 不再是「不做」：把描述发布与变更做进库（2026-12-18）

第三次驳回指的不是代码缺陷，而是**交付范围声明**：`docs/standard-conformance.md` 把 185.4 §7 描述发布、§8 描述变更写成「不做（库外编排）」，等于宣称七部分协议栈里有两节必要行为不在交付内。声明层面无法靠改写措辞解决——要么真的做，要么承认不完整。

于是本轮补实现（新增，不改既有语义）：

- **发布态机**：`Submitted → Checked → Published → Live`，另有 `Superseded / Withdrawn / Rejected` 终态；`submit / verify(gate) / publish / activate / withdraw` 五步，非法迁移逐条拒绝（14 个 `PublishRejection` 变体 → `DESC-7001..7014`）。
- **在途与上线分槽**：`entries`（在途）与 `live_map`（上线）分开，灰度期旧版仍可发现；`activate` 换槽先落 `supersede` 审计；`withdraw` 清空上线槽位——撤回即不可发现。
- **回执**：`PublishReceipt` 记录 urn / version / digest / issuer / publisher / publishedAt / effectiveAt / auditSeq，可 JSON 往返，能作为「谁在何时发布了什么摘要」的证据。
- **变更流程**：`request_change → decide_change → apply_change`，拒绝须给理由、决策后不可再决策、撤回型变更走真实撤回（失败则停在 `Approved`，不伪造 `Applied`）。
- **规范串**：`canonical_description_text` 用长度前缀编码覆盖表 1 的 15 属性 + 技能 8 属性，缺失与空串不等价、`["a|b"]` 与 `["a","b"]` 不再撞摘要；摘要算法仍由宿主注入。

配套 46 例测试（发布 34 + 变更 8 + 规范串 4）、变异 M104–M112、`registry/publication.mbt` 覆盖率 100%；编排边界（传输、时刻调度、发布授权、摘要算法、回执非第三方时间戳）登记为 GAP-45，不再写成「不做」。

## 0.10.0 — 协议语义：委托签发侧的边界（2026-12-15）
## 0.11.0 — 时间窗口的另一向 + 链的资源上界（2026-12-15）
## 0.13.9 — 把 DG22 送进制品，并堵上「范围改了、条数没改」（2026-12-16）

DG22（页面自检项数）由协作者提交进仓库，但两笔提交都写明「未升版，要同步制品需 0.13.9 重新发布」——于是 0.13.8 的制品停在 DG22 上线之前（只到第 21 条），而仓库已是 22 条。评审若按制品复验，看到的门禁条数与仓库对不上。

顺带发现一个更细的缝：DG16 只管 `DG1–DGn` 范围、DG17 只管「N 条门禁」，一行把范围改到新的 DGn、却仍写「旧条数全绿」时两者都不响。于是把 DG17 扩展到「同一行出现范围时，N 条全绿 的 N 也必须等于实测条数」，并要求只在同行出现范围时判，避免误伤「29 条全证」这类别的计数。

本轮同样不改库行为：只对齐版本位（抬头 19 份 + 徽章 + 安装指令 + metrics）、补 CHANGELOG 与本文，然后重新发布。

## 0.13.8 — 门禁补排版这一层：表格断裂（DG21）（2026-12-16）

0.13.7 把数字类门禁做到了 20 条，但**门禁只管数字，不管渲染**。自查时发现回应信、变异矩阵清单、缺陷台账、已知边界台账共 7 处表格被空行劈开——Markdown 会静默渲染成两张表，后半截丢表头，而 `docs gate: green` 照样全绿。评审看到的是裸文本，我们看到的是一张表。

本轮不改库行为，只补这一层：新增 **DG21 表格断裂**（活文档中某行以 `|` 开头、上一行空、上上行也以 `|` 开头即报错；围栏代码块内不参与），并带负例自检。同时修掉 7 处断裂、补回回应信 §4 丢失的标题、把 §3 的 2500 字连续散文改成「按方向归并的表 + 按版本的短句」，事实一条不减。

教训与 DG15/DG16 同源：**规则覆盖不到的维度，写错了也不会有任何信号**。

## 0.13.7 — 核心口径最后 4 个可达点：零状态语义与两处「推断式守卫」（2026-12-16）

0.13.6 之后核心停在 99.4%，剩 7 个点里有 3 个是已登记的不可达防御臂（GAP-41/42/43）。另外 4 个点逐一看过，都是**真实可达**、只是没人测：

1. `control` 的 `ErrorBudget::burn_per_mille` 有两条「零状态」返回 0 的路径：新预算既没花时间也没出错、以及允许额度被整除抹平到 0 而消耗也是 0。这两条如果错了，审计看到的会是「1000‰ 恰好按预算」，而不是「什么都没发生」——一个凭空的满速读数比没有读数更危险。同时补了 `ControlCard::add_learning`（学习项累积）与 `loop_tier` 取**最短**窗口（先声明 1 天、再声明 10 秒必须是 `Fast`）。
2. `discovery` 的过滤器描述维度只测了「含词命中」和「节点无描述」，漏了「有描述但不含词」——子串语义是「包含」，不是「存在即通过」。
3. `wire` 的 `json_optional_string` 只测了 null 与缺键，没测非对象负载：它必须报 `BadType(...,"object")`，否则类型错误会被说成「字段缺失」，返回一个看着合法的 `None`。
4. `identity` 的 `aic_parse` 尾点判定写的是「点数 == 段数」——只有在 `split` 丢弃尾部空段的实现下才成立。这条在当前工具链上永远不触发（所以是 0 覆盖），但删掉它就等于赌上游 `split` 的行为。改成 `rest.has_suffix(".")` 直陈语义，删掉点数计数循环，用例可直接钉住。

结果：`control`/`wire`/`identity`/`discovery` 四包全部 **100.0%**，核心 **2456/2463 = 99.7%**；12 包里 8 个到 100%，余 7 点全部是已登记不可达（`registry` 3、`tooling` 2、`sm` 1、`signer` 1）。`signer` 那 1 点本轮新登记为 **GAP-44**：`verify_claims` 是 trait 的 `Bool` 契约，不能为了覆盖率改成 `raise`。 <!-- metrics:history 0.13.7 -->

## 0.13.6 — AIP 域：三处死代码与一处不该有的 panic（2026-12-16）

0.13.5 之后最弱的是 `aip`（12 个核心包里覆盖最少的那个）。查下去发现剩下的点分两类，性质完全不同：

1. **缺测试的**：信封 `kind` 的类型判死（枚举之外的字符串若被静默映射成某成员，一条伪造报文就能改变接收方分支）、两个响应报文的往返（`DiscoverResponse` 的 `nodes` 必须是数组、空响应不得省略键；`RegisterResponse` 的 `aic`/`reason` 两个可空字段互不顶替）、`add_group` 的幂等（重复注册不得清空成员表）。这些补了用例。
2. **缺代码质量的**：`AipContentMessage::from_json` 先解字段、后判负载形状，于是非对象输入抛的是 `BadType("artifact")`——调用方会朝「字段类型」去查，真正原因是「整条消息不是一个对象」；`RouteTable::join` 调完 `add_group` 再查一次表，那个 `None => ()` 永远走不到；`generate_dispatch_envelopes` 用 `panic()` 兜住 `dispatch` 的 `Registry`——库函数不该把可判断的前置条件变成进程中止。

处置：前两处删掉死臂并把判断改成入口守卫（错误分型随之修正），第三处改成 `raise AipError` 上抛，唯一的调用点同步；再加一条用例断言「未注册协议必须抛 Registry」。结果 `aip` **568/568 = 100.0%**，核心 **2450/2465 = 99.4%**。**分母从 2468 缩到 2465 是删代码换来的，不是删测试**——这条口径差异在 CHANGELOG 里单独写明。 <!-- metrics:history 0.13.6 -->

## 0.13.5 — 断言的凭证绑定与委托的体校验（2026-12-16）

0.13.4 之后核心覆盖到 98.3%，剩下最薄的是 `registry` 包里的 `assertion.mbt`（94.8%）与 `delegation.mbt`（90.0%）：前者是「签发时把凭证指纹写进规范串、校验时核对出示的凭证」，后者是「委托链每跳的重算串必须与 claims 一致」。两者共有的风险是**绑定值只写不读**——签发侧算得很漂亮，校验侧却没有任何用例证明它真的在比对。

这一轮把这两条绑定关系钉成用例：

1. **指纹是凭证的指纹，不是随便一个串**：带凭证签发时规范串版本必须是 v4，`credential_fingerprint()` 必须等于签发入参；出示同指纹通过、异指纹 `CredentialMismatch`，而 mac 仍对得上旧 claims。
2. **访问器不是装饰**：`aic` / `issued_at` / `epoch` / `scope` / `challenge` / `mac`、`delegator` / `delegatee` / `scope` / `expires_at` / `claims` 全部读回签发入参，缺省 `ttl` 必须走 300（0 在校验侧表示永不过期，缺省不得等于放行）。
3. **体校验必须先于验签**：只改 `claims`、`mac` 原样的一跳必须在 `check_link_body` 处按 `DelegationBadSignature` 拒掉；饱和世代（墓碑停在 `Int32` 上限）下签出的断言一律 `StaleEpoch`。

结果：`registry/assertion.mbt` **134/134 = 100.0%**、`registry/delegation.mbt` **50/50 = 100.0%**、`registry/registry` **502/505 = 99.4%**（余 3 点为 GAP-43）；核心覆盖 **2439/2468 = 98.8%**；native **420**、便携 **366**。 <!-- metrics:history 0.13.5 -->

## 0.13.4 — 注册表访问器与世代饱和度（2026-12-16）

0.13.3 之后核心最弱包是 `registry/registry`（95.4%，23 个插桩点没走过，且全是「缺省/防御」这类最难靠随机用例碰到的分支）。这一轮问三个问题：

1. **查不到的 URN 返回什么**：`state` / `registered_at_of` / `last_seen_of` / `aic_of` 四个访问器在未登记时是不是显式 `None`——返回空串或 0 会让调用方把「查不到」当成「有值为空」。
2. **缺省的登记项能不能续期**：`cai_ref=None`（无 CAI 注册）与 `expires_at=None`（`validity<=0`）两条缺省路径若被当成拒绝，无凭证的本地智能体就永远续不了期。
3. **世代墓碑到顶会怎样**：墓碑是本 URN 上次注销时的 epoch，重新注册从墓碑 +1 起算；到 `Int32` 上限若回绕，注销前签发的旧断言会重新有效。

处置：新增 3 个黑盒用例（访问器 None + 正向对照 / `issuer_urn` 访问器 / 无凭证无期限续期）与 3 个白盒用例（墓碑饱和 / 下一档 +1 / 墓碑逐 URN 隔离）；剩 3 个点（遍历期键消失 ×2、钳制后仍非法 AIC ×1）核实不可达，登记 **GAP-43** 并加注释，覆盖率如实停在 97.0%。
## 0.13.3 — 版本声称与打包卫生（2026-12-16）

0.13.2 定树之后门禁又抓到两件真实失步，都不是协议问题，而是「文档与制品」这一层：

1. **安装指令的旧版本号**。自查表里散文已写 0.13.2，同一段的命令却仍指向 `@0.12.0`；DG10 当时只扫 `README.md`，所以全绿。评审照抄第一条命令就装到旧版——这类「散文新、命令旧」以往只能靠人眼。
2. **覆盖率报告随包发布**。`_coverage/` 在 `.gitignore` 里，但 `moon publish` 打包的是工作树，不看 gitignore：0.13.2 的制品里带着 7 个 HTML 报告（310 KB）。

处置：DG10 的扫描面从 README 扩到全部活文档的 `moon add` 指令（CHANGELOG 与 migration 按版本史豁免），双向负例各做一次；删除仓库根的报告目录，并把「发布前清空工作树」写进 AGENTS.md；发布后用 `moon add` 探针核对制品里不再出现 `_coverage`。
## 0.13.2 — 可选字段的缺省边界（2026-12-16）

0.13.1 之后核心覆盖已过 97%，`tooling` 是第二薄弱（95.0%，15 个插桩点没走过）。这一轮只问：**「字段没给」和「字段给了空值」在线上能不能被区分**——wire 契约最常翻车的地方就在这里。

- ✅ 表 2–6 五类报文的 `timestamp` 缺省：省略必须写成显式 `null`（不是省略键、不是 `0`），读回必须是 `None`；有值时不得被降级成 `null`。
- ✅ 表 6 结果项三个可选属性「全给 / 全缺 / 部分给」三态：`outputParam` 缺、`code` 有值这种半缺状态不能互相顶替。
- ✅ 表 4 的 4 字段子集项省略参数时，投影到单源模型落成 `{}` 而不是 panic；回投后 `validate_full` 判真。
- ✅ 三个列表字段的非数组形状在逐项解码之前判死；`ToolUpdate` 的未知 `syncType` 补用例。
- ✅ 结果：`tooling` 285/300 → **298/300 = 99.3%**，核心覆盖 **2419/2468 = 98.0%**（首次到 98%，比上一轮多 13 个插桩点），native 401 → **407**。<!-- metrics:history 0.13.2 -->
- ✅ 剩下 2 个点是 GAP-42（报文级形状臂被字段守卫挡住，不可达）。**保留不删**，用例断言的是实际错误分型而不是理想分型。
## 0.13.1 — 把上一轮没打亮的边界逐条打亮（2026-12-15）

0.13.0 修的是「依赖坏了会不会把进程打死」，这一轮只问一件事：**那条路径上的每个错误分支，是否都被用例真的走过一遍**。只动测试、注释与台账，不改协议行为、不改签名格式。

- ✅ `sm2_sign_with_k` 的 nonce 三守卫（形状必须 32 字节 / 非零 / `< n`）与 `check_sm2_id` 的 1..8191 上界全部补上负例：`k = n` 不能再靠上游替我们拒。
- ✅ `sm2_verify` 的公钥编码负例（压缩 `0x02`/`0x03`、混合 `0x06`/`0x07`、前缀 `0x00`）必须显式 `InvalidPublicKey`——形状错误与签名错误对调用方必须是两件不同的事。
- ✅ `sm4_gcm_decrypt` / `sm4_cbc_decrypt` 的 key/iv 形状负例补齐，并配正向对照，防止「一律拒绝」也能让用例变绿。
- ✅ 新增白盒用例文件 `sm/sm_wbtest.mbt`：内部的 `bytes_lt` / `bytes_nonzero` 是所有 nonce 与私钥范围判定的底座，长度不等时「短串恒小」这条语义必须钉住。
- ✅ 结果：`sm` 169/181 → **180/181 = 99.4%**，核心覆盖 **2406/2468 = 97.5%**（比上一轮多 11 个插桩点）；native 396 → **401**，便携 353/353；变异矩阵维持 103 点（本轮无新增变异点，代码行为未变）。 <!-- metrics:history 0.13.1 -->
- ✅ 剩下的 1 个点如实登记 GAP-41（长度守卫之后的不可达防御臂），**不删**。

## 0.13.0 — 依赖失效时的行为：SM2 随机源（2026-12-15）

这一轮换了个审法：前几轮都在问「**结果对不对**」，这一轮问「**依赖坏了会怎样**」。

- ✅ F-18：`sm2_sign` 把调用方注入的随机源原样交给上游，上游连续抽到退化 nonce（全零 / `≥ n`）时**直接 `panic`**（`sm2_sign: too many degenerate k draws`）。调用方拿到的是不可捕获的进程中止，不是 `SmError`——而 `signer`（断言签发）走的正是这条路，一次熵源故障就能打死宿主进程。这与 `sm/sm2.mbt` 自己那句「前置边界校验防 abort」正好相反。
- ✅ 修法：`sm2_sign` 自抽 nonce 并逐次校验——形状（必须 32 字节，否则立即 `InvalidKey`）与取值（非零且 `< n`，退化则重抽，至多 8 次），合法即转 `sm2_sign_with_k`。退化概率约 2^-128，8 次全退化按随机源失效处理：**失败关闭**，不循环、不 panic。一次抖动后恢复的随机源仍在预算内正常签出（保留原重试语义）。
- ✅ 顺带把 `sm` 包的错误分支与两种模式的边界写清楚：GAP-40 明示「CBC 无认证、填充错误与形状错误可区分（padding oracle 面）、GCM 的 IV 唯一性在调用方」，`SECURITY.md` 同步；不改 API，不静默吞错误差异。
- ✅ 变异矩阵 100 → 103 点（M101 重抽预算砍到 1 次 / M102 形状守卫放宽成「非空」 / M103 去掉非零重抽判据）；三条先单点验证必被杀死再入矩阵。

下一轮的候选：`sm` 本轮把随机路径的全部分支补上（距 100% 还差 12 个插桩点，逐包明细见 `node scripts/coverage.mjs`），剩下的是 CBC 解密 `InvalidData` 双分支与 `pkcs7_unpad` 的边界；再往后是 `verify` 的形式化义务与外部的模糊测试（GAP-29）。

## 0.12.0 — 同一条判据的另一侧 + 适配层失败路径（2026-12-15）

这一轮不是新方向，而是**拿 0.10.0 的修法回头自查**：同一条判据在一侧补了，另一侧有没有补？

- ✅ F-17：0.10.0 在委托签发侧补了「算不出正的有效期不签无界」，断言签发侧当时只挡了 `ttl <= 0`，没挡 `now + ttl == 0`。而校验侧把 `expires_at == 0` 读作「不限时」，`now=-300, ttl=300` 就能签出一张不设上限的断言；更隐蔽的是「无时钟即拒」那条守卫写的是 `expires_at != 0 && now <= 0`，哨兵一旦命中就整段跳过——两个缺口叠在一起。
- ✅ 修法与委托侧**不同向但同理**：委托侧是「按已过期签发」（它允许无界），断言侧直接拒绝（断言本来就要求有界）。判断依据不是「哪边代码短」，而是「这个产物还可用吗」——降级签发只会让调用方拿到一份假成功的产物。
- ✅ 顺带把核心包里覆盖率最低的 `signer`（41/48）失败路径钉住：hex 大小写等价、奇长度整串拒绝、任意位置非法字符拒绝、空串合法、自定义 id 与 65 字节未压缩公钥、私钥非法时退化为空串且空签名永不通过。
- ✅ 变异矩阵 97 → 100 点（M98 哨兵守卫移除 / M99 大写 hex 按 0–5 解码 / M100 奇长度 hex 当成空签名）；三条入矩阵前手工逐个验证必被杀死。

下一轮的候选：`signer` 本轮从 86.3% 补到 98.0%，剩下 1 个插桩点；`sm` 包（93.1%）的错误分支仍只靠少量用例撑着，是核心包里第二个薄弱环节。


前一轮把「算不出有效期就按已过期签发」钉在签发侧，这一轮翻同一枚硬币的另一面：**时间窗口是双向的**，而实现里只装了「不得过期」一向。

- ✅ F-15：`iat` 此前只进签名规范串、不参与任何判定——`exp` 管的是过期，没有人管「还没到生效时刻」。把 `iat` 往后拨、`exp` 跟着拨，实际可用窗口就被拉长，而签名仍然合法。断言侧补 `NotYetValid`、委托侧补 `DelegationNotYetValid`，判据统一 `iat - skew > now`。
- ✅ 判据只在调用方给出非零时钟时生效：无时钟路径已由 0.9.2 的守卫整段拒绝，再叠一层同向判断既不增加安全，又会让「没时钟」这件事长出第二条语义。
- ✅ F-16：`walk_chain` 逐跳验签并重算覆盖串，跳数没有上界——链越长越慢，而构造长链不需要任何权限。这不在授权模型里，但同样是边界：两个校验入口新增 `max_hops~`（缺省 32，调用方可收紧），超限在**验签之前**判 `ChainTooLong`。
- ✅ 3 例黑盒用例（断言 iat 未来 / skew 放行 / 到点生效，委托同型，三跳链 `max_hops=2` 拒绝、`=3` 放行）；变异矩阵 94 → 97 点（M95–M97）。<!-- metrics:history 0.11.0 -->
- ✅ 两处行为变更写进 CHANGELOG：新增拒绝变体（下游穷举 `match` 需补臂）、新增可选参数（不传即旧行为）。

下一轮的候选：`max_hops` 的缺省值是否该由调用方显式给出、拒绝原因是否需要携带「还剩多远」的诊断信息（当前只给变体，不给数值）。


前九轮扫的都是「门禁能不能拦住文档漂移」，这一轮回到**协议语义**：签发侧与校验侧对同一个字段的读法不一致，就是失效开放的入口。

- ✅ F-14：`issue_delegation` 无有界性守卫，`expires_at = now + ttl` 落到 0 即成「永久委托」（`now=0,ttl=0`、`now=5,ttl=-5`、`now=-5,ttl=5` 三例），而断言侧早有 `ttl <= 0 → CredentialDenied`。
- ✅ 修法不改签名：算不出正的有效期 ⇒ 按已过期签发（`now - 1`），失败方向恒为 fail-closed。
- ✅ 4 例黑盒用例 + M91–M94；DG12 补「变异测试（N 点）」写法，首跑抓到 `TEST_REPORT` §3 标题停在「85 点」。
## 0.9.9 — 门禁自检：CI 定义也入检（2026-12-15）

第五轮「审门禁本身」：前几轮扫的都是 Markdown，这一轮把 `.github/workflows/` 也拉进扫描范围。

- ✅ DG16 扩展到 YAML：首跑抓到 `ci.yml` 的步骤名仍停在「8 条」时代的范围写法——评审打开 CI 日志第一眼就是这行，已挂十个版本。
- ✅ DG19 CI 覆盖本地门禁：`ci.yml` 必须调用 docs / pages / licensing / license_banner 四个脚本。首跑抓到 `license_banner.mjs` 本地一直在跑、CI 从未调用（「本地绿、CI 不跑」等于没有门禁）。
- ✅ `check` 任务补上 banner 自检一步，门禁由本地习惯变成合并前强制。
- ✅ 负例：CI 步骤名改回旧范围 → 报红；删掉 banner 调用 → 报红。

## 0.9.8 — 门禁自检：条数散文与规则清单（2026-12-15）

第四轮「审门禁本身」：0.9.7 管住了数字的写法，这一轮管住**门禁自己的数量与清单**。

- ✅ DG17 门禁条数散文：门禁条数这类计数与「DG1–DGn」共用一个事实源。此前没有检查——0.9.7 加到 16 条时正文还写着 15 条，是手工找出来的。
- ✅ DG18 规则清单完备：`docs/doc-governance.md` §8 表必须与脚本实现逐条对应，缺行（DG15 曾「实现了但未入表」）与虚行都报。
- ✅ 两条规则各做负例：条数改回 16 → 报红；删掉表里 DG17 一行 → 报「已实现但未入门禁表」。复原即绿。
- ✅ 实现细节两个坑按「不留假阳性」修：表格行解析不能用 `\s*`（会吃换行跨行拼号），取号不能用 `replace` 剥字符（会把 `DG15` 剥成 `G15`）。

## 0.9.7 — 门禁自检：缺陷计数与门禁范围（2026-12-15）

第三轮「审门禁本身」：前两轮补的是「数字有没有被查」，这一轮补的是「数字的描述方式本身有没有被查」。

- ✅ DG15 缺陷计数：范围式「N 项缺陷（F-a~F-b）」的 N 必须等于范围长度；不带宽度的「N 项缺陷」必须等于 `metrics.defects.total`（13，台账 `docs/test-audit-20261214.md`）。首跑抓到 `review-checklist` 一处漏标范围的计数。
- ✅ DG16 门禁范围自洽：「门禁 DG1–DGn」是对门禁自身的断言，此前无任何检查——`docs/README.md` 的索引把「实现到 8 条」的旧范围挂了七个版本、`doc-governance` 与 `submission` 也各有一处停在旧范围。现在以 `check_docs.mjs` 实测的最大编号为唯一事实源，首跑清出 **16 处**过期范围声称。
- ✅ 新增 `metrics.defects` 块（total / ledger / note），缺陷总数第一次有了单一事实源。
- ✅ 两条新规则均做负例：把「9 项缺陷（F-05~F-13）」写成 8 项、把台账数写成 15 项、把门禁范围写成「到 12 条」，门禁分别报红后复原。
- ✅ 顺带修掉 `docs/roadmap.md` 自身的版本错位：0.9.4 的小节标题曾写成 0.9.6（与真正的 0.9.6 小节重名），0.9.2 排在 0.9.1 之前，0.9.5 整节缺失。

## 0.9.6 — 文档门禁扩到 14 条（2026-12-15）

同一套办法再补两条，专治「文档教人跑错的命令 / 指向不存在的文件」。

- ✅ DG13 代码路径引用可达：文档写成路径的 `pkg/x.mbt`、`scripts/x.mjs`（含代码块内未加反引号的）必须存在，首跑校验 84 处；规则自身先踩了扩展名截断（`mutation_test.mbtx` → `.mbt`）的误报并修正——不用假阳性换假安心。
- ✅ DG14 门禁命令口径：`moon check ... --deny-warn` 必须带 `--warn-list +73`，全仓 26 处旧写法补齐（run #100 即此因）。
- ✅ `docs/doc-governance.md` §8 补齐 DG9–DG14 六行、§9 改为 14 条。

## 0.9.5 — 文档门禁从 9 条扩到 12 条（2026-12-15）

同轮做的是「审计门禁本身」，不动协议语义：把三类此前写了没人查的漂移变成可复验断言。

- ✅ DG10 版本声称：`> 状态：【现行 · X】`、README 写死的安装版本、`latest_version=X` 必须等于 `metrics.version`。首跑即抓到 `docs/licenses/README.md` 抬头停在 0.8.0。
- ✅ DG11 变更日志顶部：`CHANGELOG.md` 顶部小节必须等于 `metrics.version`。
- ✅ DG12 变异点数散文：「X 个变异点」「变异矩阵（X 点）」必须等于 `metrics.mutation.total`。首跑即抓到 `AGENTS.md` 仍写 29。
- ✅ 数字检查范围扩到根目录文档（`README` / `AGENTS` / `CONTRIBUTING` / `SECURITY` / `CODE_OF_CONDUCT` / `THIRD_PARTY_NOTICES` / `aip/aip.mbt.md`）与 `docs/licenses/`；CHANGELOG 只受 DG11 约束。
- ✅ 五条新规则各做了负例验证（写坏即红、复原即绿），口径 37 份文档 / 27 份活文档（0.10.0 起加入 `docs/index.html`，为 28 份）。

## 0.2.0 — 立项级增强（2026-11-24，已完成）

- ✅ API 扩充 11 项：身份状态谓词、能力 `count/covers_any/missing`、`AgentNode::matches`、
  注册表 `is_registered/urn_list`、协议状态 `is_registered/outbox_seq/inbox_watermark/peer_urns`、
  `AipEnvelope::message_id`、会话 getter、`RouteTable::is_member`、工具 `is_registered/names`。
- ✅ 能力检索剪枝（需求去重 + 长度剪枝，语义等价，含白盒/属性测试）。
- ✅ 测试 124（native）/ 117 × 3 便携；覆盖率 811/883 = 91.8%（插桩点口径）。<!-- metrics:history 0.5.0 -->
- ✅ 变异矩阵 12 → 19，全部 KILLED。
- ✅ `playground` 导出 4 → 11；Pages 页面改为库首页范式并保留旧钩子。
- ✅ `check_pages.mjs` 18 → 131 项；七篇立项文档。
- ✅ 修正排序声明（MoonBit String Compare = shortlex）。

## 0.2.1 — 页面测试报告整改（2026-11-24，已完成）

- ✅ F1 窄屏（≤960px）汉堡菜单与抽屉导航（`#nav-toggle` / `.nav.open`）。
- ✅ F2 演示层移除 `|0` 截断，改 `Number.isSafeInteger` + int32 范围前置校验（越界报错不回绕）。
- ✅ F3 编码/校验双侧拒绝空 URN、seq ≤ 0、timestamp < 0。
- ✅ F4 扇出 0 成员返回 `-2`，页面与路由卡「空群组拒绝」同口径。
- ✅ 页检 131 → **141**；E2E 17 → **26**（含 939px 窄屏导航与边界输入）。

## 0.2.2 — 第二轮页面测试报告整改（2026-11-24，已完成）

- ✅ R1 元数据卡与校验卡同口径（合法 URN、seq > 0、timestamp ≥ 0；`seq:0` 拒绝）。
- ✅ R2 简化 URN 校验（`urn:` 前缀、≤256、`[A-Za-z0-9._:-]`），覆盖编码/校验/流程/元数据。
- ✅ R3 扇出按 URN 去重（与路由卡一致）+ `aip_fanout_detail`（raw/unique/duplicates/members）。
- ✅ R4 MCP 工具名 `[A-Za-z0-9_-]{1,64}`、description ≤1024。
- ✅ R5 移动菜单 z-index 60 + 展开时关闭顶栏 blur（截图合成缓解，真机目视待用户）。
- ✅ 页检 141 → **159**；E2E 26 → **30**（本地/线上）。

## 0.3.0 — 标准符合性完善（2026-12-03，已完成）

- ✅ 2026-12-02 七部分条款级符合性审计（237 条）后的 A–G 批次整改：
  - **A 185.2**：`aic_validate` 字符集修正（0-9 + A~Z 大小写不敏感，§5.1）；新增 `AicComponents` + `aic_parse`（前缀 1.2.156.3088 + 五组件结构，§5.2-5.6）。
  - **B 185.4**：`AgentDescription`（表 1 全 15 属性）/ `AgentSkill`（表 2）+ 严格 wire codec（标准 camelCase 键）。
  - **C 185.3**：`update`（§7.2，AIC 不变）/ `unlock`（§7.3）；`lock`/`unlock` 原因代码（§8.4a）；`RegistryEvent` 扩 8 变体（Locked 加原因、新增 Unlocked/Updated）。
  - **D 185.6**：**`fanout` 排除发送者**（§8.3，行为修正）；内容平面 `AipDataItem`/`AipContentMessage`/`AipTask`/`AipSessionInfo`（表 2-5）+ wire codec。
  - **E 185.7**：`ToolDescriptor` += `version`/`output_schema`（表 1 六属性）；`toolcall.mbt` 表 2-6 消息格式类型 + wire codec（标准 camelCase 键 + 附录 A JSON 形态）。
  - **F 185.5**：`DiscoveryFilter` 三维可选发现条件（自然语言描述/名称/身份码，§6.1a2)）；`AgentNode` += `description`。
  - **G 185.1**：五概念域/FRAI 定性为「描述性架构、非协议构型」入台账（GAP-12）；描述管理侧/§9 断言模型/message_id 双口径补录（GAP-13/14/15）。
- ✅ 破坏性变更清单（并入本版本）：`ToolDescriptor` 字段扩展、`RegistryEvent` 变体签名（Locked 加参、6→8 变体）、`fanout` 发送者排除。
- ✅ 测试 124 → 185（native）/ 117 → 178 × 3（便携）；覆盖率回填后回升至 91.8% 门禁线以上（见 TEST_REPORT）。

## 0.4.0 — 全面加固（2026-12-03，已完成）

- ✅ 系统性审计 11 项可修发现（F1–F19）全部落码：
  - **wire 严格性**：`json_int64_field` 三分型（错型/缺失分报）；新增 `json_object_field_strict` / `json_optional_object` 并联动 185.7/185.6 标准字段对象校验。
  - **aip 接收面**：`AipSession::recv` 补信封版本校验；`AipEnvelope::from_json` 校验 seq≥1；`dispatch`/`send` 增加 `timestamp~` 注入（缺省 0，本地模式行为不变）。
  - **registry**：`list_active`/`find_by_capability` URN shortlex 确定性排序；AIC 序列空间耗尽改显式 `InvalidAic`（`aic_serial_max~` 默认 999999，185.2 唯一性）。
  - **route**：单播前缀走 `@wire.agent_urn_prefix()` 常量单源。
  - **文档口径**：message_id 双口径代码注释钉扎（GAP-15 收口）；`aip.mbt.md` doctest 围栏实测口径（当前工具链不执行 md 块，保留 `nocheck`）。
- ✅ 覆盖率回填达成 ≥95%：93.2% → **96.6%（1376/1425）**（协议状态机深度测试 + 8 文件错误分支回填）。
- ✅ 测试 185 → 217（native）/ 178 → 210 × 3（便携）；变异 19/19 KILLED<!-- metrics:history 0.6.2 -->；页检 159 项 PASS；契约纯加法（`.mbti` diff 已评审）。

## 0.5.0 — 已完成（2026-12-04 交付）

- ✅ MQ 分发（185.6 互联面）设计评审与实现：`aip/mq.mbt` sans-I/O 队列模型（`MqBroker` 按收件人 FIFO / 容量背压 / 死信 / 扇出原子入队）+ `AipError::Mq`（AIP-6006）+ `verify.mq_publish_within_capacity`（证明义务 20 → 21）；设计见 architecture §3.5；
- ✅ 国密 sm 包（`sm/`，2026-12-04）：SM3（GB/T 32905）/ SM4-GCM + CBC/PKCS7（GB/T 32907）/ SM2 公钥/签名/验签（GB/T 32918）——mooncry 0.95.0 薄包装 + 前置边界校验（abort → 类型化错误）+ `SmError`（SM-1001~1008，`gbz185.sm`）；native-only（与 transport_async 同口径）；15 黑盒用例（国标 KAT / 往返 / 篡改 / 形状边界 / 错误契约）；
- ⬜ `transport_async` mbti 契约缺口（async API 导出）跟踪工具链修复（GAP-7）。

## 0.6.0 — 控制回路增强层（2026-12-08，已完成）

依据融合框架（本体 + 受约束的增强层）：只在「可测量 + 可检验 + 可执行 + 可限界」时放行定量控制，否则降级为启发式并显式声明。

- ✅ `control/` 新包（12 包，纯加法，**非 GB/Z 185 条文**）：`ControlTier` 三档回路由观察窗口推导；`ControlCard` 17 字段 + `audit()` 三档判定（`Incomplete` / `HeuristicOnly` / `Quantitative`）+ 12 类缺陷；
- ✅ 错误预算：`SloSpec` + `ErrorBudget::policy()` 五档（Proceed / ThrottleRisky / Freeze / Reassess / InvestInArchitecture）+ 政策单调性证明义务；
- ✅ 可靠性构件：`RetryBudget`（非幂等先拒、令牌后扣）、`CircuitBreaker`（min_samples + 半开单探测）、`ReplicaProfile` 共因去重与有效冗余、`EvidencePack` 11 位证据；
- ✅ `verify` 第四档 8 函数（证明义务 21 → 29 / 验证函数 14 → 22，全部被真实调用）；
- ✅ 质量：native 246 → 298、便携 224 → 276×3、覆盖率 96.4% → 96.8%（2010/2076）<!-- metrics:history 0.6.2 -->、变异 29 → 39 全 KILLED、四目标零警告；文档 control-loop.md 新增 + README/architecture/TEST_REPORT/known-gaps/AGENTS 同步；
- ⬜ 第四档 8 条证明待 CI prove job（GAP-16）。

## 0.6.1–0.7.3 — 初审驳回整改（2026-12-09 ~ 12-10，已完成）

驳回意见：① 把必要的身份鉴别断言流程列为交付范围外；② 注册鉴权接口未完成「过程凭证验证 → 鉴别断言 → 会话授权」衔接。逐条对照见 [review-checklist-202612.md](review-checklist-202612.md)。

- ✅ 0.6.1 断言三段式入库（`registry/assertion.mbt`：`issue_assertion` / `check_assertion` / `authorize_session`）+ `aip/auth.mbt` 会话门禁（`AuthorizedSessions` / `recv_authorized`）；
- ✅ 0.6.2 SM2 真签名（`signer/Sm2AssertionSigner`，64B `r‖s`）+ `examples/sm2_assertion` 端到端；
- ✅ 0.6.3 时效与重放加固（skew / nonce 清理 / epoch 饱和 fail-closed）+ 门禁接管收包；
- ✅ 0.6.4 `iss`/`aud` 进签名（规范串 `@2`）+ 字段/claims 自洽重算；
- ✅ 0.7.0 四项「明示不做」入库：`scope` 收敛、挑战绑定、X.509 信任锚、委托链、审计 SM3 哈希链；变异 39 → 65 点；
- ✅ 0.7.1 挑战签发侧（`registry/challenge.mbt`）+ X.509 实机验链（`examples/x509_anchor`）+ GAP-19 覆盖率汇总修复；
- ✅ 0.7.2 异步传输路径覆盖：`async test` 驱动 TCP/TLS 回环（`transport_e2e_test.mbt`、`examples/tls_loopback`），修 `close` 丢写缓冲（新增 `shutdown`）；
- ✅ 0.7.3 TLS 失败路径（非 TLS 对端 / 握手后硬关 / 收帧不读就硬关）+ 夹具 PEM 竞态修复（GAP-27）+ 立项自查表；native 352/352、全仓覆盖 2439/2895 = 84.2%、变异 65/65、CI 11/11；<!-- metrics:history 0.7.3 -->
- ✅ 发布：`mooncakes` 已发 `0.7.3`（2026-12-10，`build_status=success`；0.6.1–0.7.2 未单独发布）；
- ⬜ GAP-16 的 9 条证明义务待 CI 全绿（`moon prove` job 已绿，义务计数口径见 known-gaps）。
## 0.8.0–0.8.3 — 十二月黑客松初审驳回整改（2026-12-11 ~ 12-14，已完成）

两轮驳回：① 12-11「凭证验证为占位实现」；② 12-14「`registry/scope.mbt` 通配越权」。逐条对照见 [response-to-committee-202612.md](response-to-committee-202612.md)。

- ✅ 0.8.0–0.8.1 凭证链落地（`CAIVerifier` 注入 + 占位判定 `reject_placeholder`）与断言三段式补全；
- ✅ 0.8.2 安全修复 8 项：通配 fail-closed（`scope_subset`）、容忍窗口内重放（`purge_nonces` 增 `skew~`）、注销后旧断言复活（逐 URN 墓碑）、四入口主体复验、`update` 禁剥证、自封根（`root_scope~`）、小数静默截断（`reject_fractional`）、`require_credential~`；变异 65 → 70；
- ✅ 0.8.3 制品与受审材料一致性（代码同 0.8.2，仅同步 `docs/` 与门禁）；<!-- metrics:history 0.8.3 -->
- ⬜ 默认关闭项：GAP-30 `require_credential` 默认 false（兼容旧调用方）。

## 0.9.4 — 拒绝臂补测与变异扩到 90 点（2026-12-15，已完成）

覆盖率高不等于拒绝路径被测过。这一轮按 `-f caret` 逐行清点 registry 的未覆盖行，专挑「只在该拒绝时执行」的臂：未注册主体、已吊销主体、验签失败、审计链截尾。

- ✅ 7 例新测试：`check_assertion` 未知主体 / `authorize_session` 未知主体抛错 / `lock`·`renew`·`authenticate` 的 `NotActive` 与 `UnknownAgent` / 委托验签失败 / 审计链截尾；
- ✅ 变异 85 → **90**：M86–M90 全部 KILLED（含「审计链尾被截断不再被发现」）；
- ✅ native **377/377**、便携 **332×3**；核心覆盖 **2370/2450 = 96.7%**（`registry/registry.mbt` 471/495）；<!-- metrics:history 0.9.4 -->
- ✅ `registry/audit.mbt` 22/22（截尾臂补上后满覆盖），`registry/registry.mbt` 236/247。 <!-- metrics:history 0.9.4 -->

## 0.9.3 — CI `+73` 注解门禁修正（2026-12-15，已完成）

0.9.2 推送后 CI run #100 的 check job 失败，暴露的是门禁口径不一致：CI 用 `moon check --target all --warn-list +73 --deny-warn`，本地只跑 `--deny-warn`，于是包内冗余类型注解（`unnecessary_annotation`）在本地永远看不见。

- ✅ 去掉 `registry/delegation_test.mbt` 里的 `@registry.` 冗余限定；
- ✅ 本地门禁命令改成与 CI 逐字一致，并写进 `AGENTS.md`；
- ✅ 四目标零警告复跑通过；数字不变：native 377、便携 332×3、变异 85/85、核心覆盖 2359/2450 = 96.3%。 <!-- metrics:history 0.9.3 -->

## 0.9.2 — 时钟缺省守卫（2026-12-15，已完成）

第二轮驳回的教训是「一处 fail-open 后面还有同类」，于是把「输入缺失时判什么」逐点扫了一遍（见 `test-audit` §14），抓到第 9 个真实缺陷：`now` 默认 0，调用方漏传时钟时过期检查被静默关闭。

- ✅ 断言：`expires_at != 0 && now <= 0 → Expired`（M83）；
- ✅ 委托跳：同判据 → `DelegationExpired`（M84）；
- ✅ 会话授权：带到期时刻的授权在无时钟时不放行（M85）；
- ✅ 3 例新测试；native 377、便携 332；变异 82 → 85 全 KILLED；核心覆盖 2359/2450 = 96.3%。 <!-- metrics:history 0.9.2 -->

## 0.9.1 — 变异矩阵扩容（2026-12-15，已完成）

GAP-29 的残留是「变异只打在 25 个源文件上」。本版把矩阵扩到会话授权、工具表约束与 wire 严格性三类最容易回归的地方，不新增测试、只补变异点。

- ✅ `scripts/mutation_test.mbtx` 纳入 `tooling/toolcall.mbt`、`wire/helpers.mbt`（`aip/auth.mbt` 原已在册），覆盖 28 个源文件；
- ✅ 新增 M73–M82：wire 整值性 / 必需数组 / 可选对象严格性；会话授权门禁 / 撤销 / 到期；表 1 输出完备性 / 表 4 `validate` / 未知 `requestType` / 表 5 输入形状；
- ✅ 实测 **85/85 KILLED、survived=0**，10 个新点全部由既有用例杀死（当时计数：native 374 / portable 329）。 <!-- metrics:history 0.9.1 -->

## 0.9.0 — 委托链每跳公钥绑定（2026-12-14，已完成）

驳回意见指向「授权与委托链会放行超出已授范围的权限」，范围代数已 fail-closed；本版把同一方向的薄弱面从**范围**推到**签名主体**：旧路径一把钥匙能验完整条链，库无法判定「这一跳究竟是谁签的」。

- ✅ 新增 `DelegationKeyRing` trait：按 delegator URN 取该跳的验签器，返回值 `Bool?`——`Some(true/false)` 为验签结论，`None` 表示调用方没有该主体的可信密钥；
- ✅ 新增 `verify_delegation_chain_bound`：逐跳问密钥环验签，缺钥即 `UnknownDelegator`（fail-closed，不退化为「用别人的钥匙也算过」）；
- ✅ 旧 `verify_delegation_chain` 保留为兼容路径（单钥验全链），语义边界写进 `security.md` 与 `known-gaps` GAP-31；
- ✅ 变异 70 → 72：M71（缺钥降级为放行）、M72（每跳绑定塌缩为根钥）——全 KILLED；
- ✅ 实测：native 377/377、portable 332/332、核心覆盖 2359/2450 = 96.3%（`registry/delegation.mbt` 26/32 → 45/52）。 <!-- metrics:history 0.9.0 -->

## 1.0 — 稳定化条件

- ⬜ 跨版本兼容实证（两版并存升级路径）；
- ⬜ 至少一个外部项目生产使用反馈；
- ⬜ 证明义务随 API 变更同步维护（禁止「证明与实现漂移」）。

## 维护纪律

1. 任何协议语义变更：先改 `docs/TEST_REPORT.md`，再改实现与测试；
2. 任何公开签名变更：同提交 `moon info` 的 `.mbti`；
3. 每轮收口：`moon fmt` / `check` 四目标 / `test` 四目标 / 覆盖率 / 变异 / `check_pages`；
4. 数字以实测为准，README、页面与报告三处口径一致。
