## [0.15.3] - 2026-12-27

> 验收冻结版：不改协议行为，只把「仓库 = 制品」对齐。0.15.2 发布之后仍有第七轮加固的
> 四处源码修复（`3ee244c`）没进制品，加上设计过程与验收自查两份文档，本次一并发布；
> 版本位推到 0.15.3 后冻结到 12 月 31 日 23:59 的仓库快照。

### Release — 冻结与升版（2026-12-27）

- **冻结口径**：自本版起 `main` 不再改代码，直到 12 月 31 日快照；之后只允许文档与验收材料的口径同步，任何代码改动都要重走四目标测试、门禁、提交、CI 与发布。
- **版本位**：`moon.mod` / `docs/metrics.json` / README 徽章与落地页（`scripts/render_metrics.mjs` 反向渲染）同步到 0.15.3；tag `v0.15.3` 指向发布提交；mooncakes `latest_version=0.15.3`（发布证据写回 `metrics.published_note` 与 `metrics.ci`）。
- **相对 0.15.2 的实际内容**：`registry/assertion.mbt`、`registry/challenge.mbt`、`registry/publication.mbt`、`control/evidence.mbt` 的第七轮加固修复（挑战与断言缺时钟 fail-closed、Republish 原版本在线判据、证据包空白接受人），外加 README 复现性修补与验收自查文档。
- **已上架核对（2026-12-27）**：`moon publish` 返回 `Server status: 200 OK`，`GET https://mooncakes.io/api/v0/modules/walkzzz/gbz185.mbt` 得 `latest_version=0.15.3`；独立探针模块 `moon add walkzzz/gbz185.mbt@0.15.3` 后 `moon run . --target native` 输出 `seq=1 to=urn:agent:group:ops id=urn:agent:probe:node-1#1` 与完整信封 JSON，与 README 快速开始写的期望输出一致。
- **CI 取证方式（照实记）**：发布提交 `7587ff5` 那一轮 run 的 `check` 作业红在 DG31——tag 当时只在本机、还没推；tag 推送后其直接后继 `e558534` 的 run 转绿，发布证据取这一轮（10 个作业 success，macOS 按需 job 按设计跳过）。教训：先打并推 tag，再让 CI 取证。
- **发布证据换成公开可复核的三件事（2026-12-27）**：公开模块接口只返回 `latest_version` 与每个版本的 `version` / `yanked`，**不返回 `build_status`**（`/<版本>`、`/latest`、`/versions` 均 404），此前多份材料拿 `build_status=success` 当证据，评审照命令复跑是看不到的。现行材料改用「`moon publish` 返回 200 OK + 接口 `latest_version` 且 `yanked=false` + 独立探针模块能装能跑」，并登记 GAP-52；0.7.3 等历史时点的 `build_status` 记录按史保留。
- **起因**：`git diff v0.15.2..HEAD -- '*.mbt'` 显示四处源码修改在发布之后才入库——「仓库比制品新」是「声称与实况不一致」的另一种形态，验收前必须对齐；只改文档的话这次发布就是空转版本，故先确认内容差异再发。

### Added — 版本设计过程概要（docs/design-history.md，2026-12-26）

- 新增 `docs/design-history.md`：把 0.1.0 起的五十余个版本按七个阶段归并，每版给「设计问题 → 决策 → 代价 / 留下的边界」，另附五条贯穿主线（注入而非内置、缺省 fail-closed、sans-I/O、数字单一事实源、历史与现行分治）、七条「走偏与回头」表，以及「今天还成立 / 已被取代 / 仍是边界」三分类。
- 来由：`CHANGELOG.md` 记「改了什么」，`docs/roadmap.md` 记「做到哪」，评审反复追问的却是「当时为什么这样定、为什么后来又改」——这类判断只散在 6 份加固记录与 18 条缺陷台账里。本文只做编年与归因，不重抄任何测试数（数字仍只活在 `metrics.json`）。
- 免踩坑写进读法：历史版本号只出现在正文，标题与索引行不带版本串（DG37）；反序「已发布」句式一律回避（DG38）。

### Added — 验收前自查与 README 复现性修补（2026-12-27）

- 新增 `docs/acceptance-20261231.md`：把 12 月验收指南九条逐条落成「判据 → 可重跑命令 → 本轮实测」，附平台口径（Linux 538 / Windows 535）、CI 十作业证据、与参照项目（abc2midi 约 70 分档）的完成度/代码质量对照与五条主动认的短板。
- README 补四块：**环境要求**（`moonc` ≥ 1.0.0-rc3，实测 `v1.0.0-rc3+59b6157b9`）、**可运行的快速开始**、**可运行示例**（四条命令与期望输出）、**从零复现**（热缓存 38 秒 / 冷缓存十余分钟）。
- **修掉一处真实的复现缺陷**：旧快速开始用 `@identity.NoIdentity` 调 `dispatch`，照抄会中止（"dispatch requires active identity (register first)"）。现改为 `@identity.Active` 的可跑通片段，并写明「身份须 Active 才能收发」「`timestamp` 由调用方给」。
- Windows 测试数口径写进 README 与验收文档：538 是 Linux/macOS 值，Windows 535，差额为 3 条 `#cfg(not(platform="windows"))` 的 TLS 用例——此前只说 538，本地复验会读到 535 而以为文档漂移。
- 制品探针复跑：干净模块 `moon add walkzzz/gbz185.mbt@0.15.3` 后按 README 片段运行成功，信封 JSON 与序号符合预期。

## [0.15.2] - 2026-12-23

> 闭环版（**数字反向渲染 + 工具链适配**）：0.15.1 之后连续补了 DG23–DG28 六条门禁，
> 把「文档声称 vs 仓库实况」这一类反复被驳回的根因逐项钉住；徽章与落地页统计改成从
> `docs/metrics.json` 反向渲染（L4 构件）；同期上游工具链 0.1.20261218 让 CI 一夜转红，
> 一并适配并登记 GAP-49。

### Added — 立项评审版回复正文（response §8，2026-12-25）

- `docs/response-to-committee-202612.md` 新增 §8「立项评审版回复正文（复制即用）」：五段——五次驳回是同一类问题且已变成 39 条门禁 / 当前状态（0.15.2、13 包、538、480×3、174/174、99.6%、29/29、163、27/27、47 份文档）/ 十五分钟自验路径 / 立项后三个月三张里程碑与「三个月内不做」五项 / 主动承认的三条边界。与 §7（12-21 初审回复，讲 AIC 怎么改）分版并存，不再让「发给组委会的话」只活在对话里。
- `proposal` §0 第 1 条与 `docs/README.md` 索引同步指路。

### Changed — 快照正文加免责抬头（docs/proposal.md，2026-12-25）

- `docs/proposal.md` 在状态行下加一行醒目标注：正文（§1 起）是 2026-12-10 报名原件、冻结在 0.7.3，里面的 352 例 / 84.2% / 65 个变异点是当时值，评审要看的是 §0 的十项对照与里程碑表。
- 来由：上一轮审计记下的风险——正文靠 §0 兜着，但评审若从 §1 读起就会撞见 0.7.3 的数字；门禁对此保持沉默是**对的**（快照就该是快照），能做的只是让人在第一屏就知道该往哪看。

### Added — DG39 派生数字同源（metrics.derived，2026-12-24）

- `docs/metrics.json` 新增 `derived` 块：单文件覆盖率（`registry/publication.mbt` 465/465）、`-p registry` 用例数（181）、冷读总耗时（887 秒 = 14 分 47 秒）与变异耗时（857 秒），各带 `source` 复算命令与 `verified_at` 核对日。
- **DG39**：全仓出现处必须等于 `metrics.derived`；`verified_at` 不得晚于 `metrics.date`。来由：这些数字是「跑一次、抄进五六份文档」的派生值，DG2–DG5 只认 metrics 已有字段、DG35 只回填 pages / packages / mutation.total，重测后没有任何门禁知道哪句话要改。
- 负例演练：把答辩十问里的 `465/465` 改成 `464/465` → `FAIL DG39 0/1`，还原转绿。首跑替两条边界收口：跑全仓那行的 `Total tests: 535` 不算本项口径（只认带 `-p registry` 的行）；`14 分 47 秒` 里的秒段不能被截成变异耗时（数字前须非数字边界）。
- 边界登记为 GAP-51：CI 不重跑插桩与冷读，DG39 保证「全仓同源」，不保证「与时点一致」——重测后人工更新 `derived` 并前推 `verified_at`。
- 判据夹具 75 → **91**（抽取 6 条 + 判定 8 条 + 未来核对日 + 缺块）；范围串 14 处 DG1–DG38 → DG1–DG39，DG17 条数、§8 表与 DG39 演练段同步。

### Added — DG38 反序版本声称（受审材料，2026-12-24）

- **DG38**：受审材料（`proposal` / `submission` / `response` / `review-checklist`）里「X 已发布」「X 已上架」这类**反序**版本声称，X 必须等于 `metrics.version`。来由：立项材料复查发现 `submission` §8 写着「计划（0.8.1 已发布，以下是剩余项）」而抬头是【现行 · 0.15.3】——DG23 的六种句式全是正序写法，DG37 只管 H1 标题与索引行，这句话一直全绿放着。
- 负例演练：往 `submission` §8 注入「0.9.0 已发布」→ `FAIL DG38 0/1`，还原转绿；边界是逐条带日期的历史台账（`acceptance` / `GATE_REPORT` / 加固记录 / 快照文档）不参与——「0.7.3 已发布（2026-12-10）」是记录不是现况。
- 判据夹具 65 → **75**（抽取层 5 条句式 + 判定层 5 种组合）；范围串 14 处 DG1–DG37 → DG1–DG38，DG17 条数、§8 表与 DG38 演练段同步；`proposal` §0、`review-checklist` §5.9、`AGENTS`、`ci.yml` 步名与 `doc-governance` 夹具数一并回写。

### Added — 立项后三个月里程碑（可验收，2026-12-24）

- `docs/roadmap.md` 新增「立项后三个月里程碑（T0 = 立项通过日，可验收）」：M1 跨版本并存升级与回滚（T0+4 周）、M2 一轮外部互操作一致性（T0+8 周）、M3 `transport_async` 契约 + 覆盖率整仓口径（T0+12 周）、1.0 出口评审，每行给交付物、时间盒、**评审可自行执行的验收判据**与台账指针。
- 同节写明「三个月内不做」五项（SM2 常量时间自研、mTLS 双向证书、185.1 组织内流程、控制层组织侧、通用 X.509 解析库），到期不必解释。
- `docs/proposal.md` §0 加第 5 条指向该节，并点明正文「1.0 前」几条不再是**无判据**的承诺；`docs/submission-202612.md` §8 计划段同步指向。修的是上一轮审计里「立项书没有立项之后的计划」这一条——原计划项一条已完成（GAP-16）、三条无日期无判据。

### Fixed — 立项材料事实复查（2026-12-24）

- `docs/proposal.md` §0 对照表两处事实错：包数差额的真因是「`signer` 早于 0.7.3 就已存在、旧口径漏计」，不是「新增 `signer`」；「初审驳回 1 次（12-11）」改为「0 次（2026-12-10 报名，12-11 才首次驳回）」。
- 「十二批整改」这一计数无据：`docs/submission-202612.md` 正文只显式编号到第十一批（0.8.1），0.8.2 之后的工作未编号。proposal 状态行与 `docs/README.md` 索引改为「逐批整改」，不再声明一个可被逐条数出来的数字。
- `docs/submission-202612.md` §8 仍以 0.8.1 为基准：「计划（0.8.1 已发布，以下是剩余项）」→ 0.15.2；「96.0% 覆盖率不是正确性证明」→ 99.6%（核心 12 包口径）。这两句在现行主申报材料里，是评审最容易读成「材料停在 0.8.1」的地方，而 DG1–DG37 都不看这种句子。
- `docs/committee-qa-20261224.md` 的「0.13.x–0.15.2 的十五轮加固」虚高：`docs/roadmap.md` 与 6 份 `hardening-*` 只支持「0.15.0 起第一～第七轮」，改为该表述。

### Changed — 第七轮加固（0.15.2 之后主线）

- R7-1 `DescriptionPublisher::apply_change(Republish)` 判据改为「在线版本 == `base_version`」（原先只查 live 槽位非空，新版本上线后旧版本的 Republish 仍被判生效）。
- R7-2 `EvidencePack::residual_risk_accepted` 改 `evidence_blank` 口径，纯空白残余风险/接受人不再算已被接受（与 `missing()` 同口径）。
- R7-3 `ChallengeBook::consume` 缺时钟（`now <= 0`）按过期拒绝并回收条目（与凭证/会话/断言缺时钟守卫同向）。
- R7-4 `AuthAssertion::is_expired` 缺时钟不放行带到期时刻的断言，与 `check_assertion` 同向。
- 证据：新增 4 例回归测试与 M171–M174（**174/174 KILLED**）；native **538/538**（便携 **480/480**）、核心覆盖 **3168/3180 = 99.6%**；细节见 `docs/hardening-20261224-r7.md`，前一轮 `hardening-20261221-r6.md` 转快照。

### Added — 文档治理门禁（DG23–DG36）

- DG23 内联版本声称：「mooncakes @X」「mooncakes 上架 X」「`moon.mod` = X」「已发布版本为 X」「最新发布 X」「最新版本 X」必须等于 `metrics.version`。
- DG24 驳回次数：「N 次初审驳回」的 N 必须等于 `metrics.rejections.total`（相对序数豁免）。
- DG25 落地页版本徽章：`docs/index.html` 的 `brand-ver` 必须等于 `metrics.version`——**首跑即抓出徽章停在 `v0.13.4`（落后四个版本）**。
- DG26 变异矩阵自洽：`mutation_test.mbtx` 的 `M##` 数量与编号连续性必须与 `metrics.mutation` 一致。
- DG27 协议包数：根包 + 12 子包的 `moon.pkg` 数必须等于 `metrics.packages`。
- DG28 证明义务数：`verify/*.mbt` 的 `pub fn` 数与 `proof_ensure` 数必须等于 `metrics.prove.obligations`。
- DG29 CI 证据：活文档里的 `actions/runs/<id>` / `CI run <id>` / `run `<id>`` 与 `main` @ `<sha>` / 发布证据提交 `<sha>` 必须等于 `metrics.ci`（历史证据行加 `metrics:history` 豁免；日期类声称仍人工）。
- DG30 日期声称：「（YYYY-MM-DD，tag `vX`」的发布日、`YYYY-MM-DD 复核/复测` 的复核日必须等于 `metrics.published_at` / `metrics.date`，且「复核/复测/已发布/已上架」的行不得出现晚于 `metrics.date` 的日期（计划类日期放行）。
- DG31 发布三件套：`metrics.version == metrics.published`、`tag v{published}` 存在、tag 树内 `moon.mod` 版本一致、tag 在 HEAD 历史内——第一条直接向 git 要证据的门禁（CI checkout 需 `fetch-depth: 0`）。
- DG32 known-gaps 台账：`GAP-N` 定义行自 1 起连续无重号，活文档与根目录文档里的每个 `GAP-N` 引用都必须有定义（代码注释不在范围内）。
- DG33 控制字符：受版本管理的文本文件只允许 `\t` `\n` `\r`，出现 BEL / ESC / DEL 直接报文件与行号（含 NUL 的按二进制跳过）。
- DG34 文档命令行：文档里每个 `node scripts/…` 命令的 `--flag` 必须是该脚本源码真认的（剥掉注释后按词边界比对；一行多命令按字符位置归因）。
- DG35 页面项数：`metrics.pages.checks` 必须等于 `check_pages.mjs` 实测（`PASS · N checks`），读不到项数也算失败。
- DG36 受审材料章节引用：三份材料互指时「`xxx.md` §N」的目标必须是这三份之一、§N 必须在目标标题集合里（`## 3.` / `## 三、` 都认），且同一处点名的 `F-NN`（含区间展开）必须真在目标正文里——回应信重排后申报书那句「F-05~F-12 见 §3」就地悬空，节号还在、内容换了，这是首跑红出来的真实缺陷。

### Added — 立项答辩问题预判十问十答（docs/committee-qa-20261224.md）

- 旧的 `committee-qa-202612.md` 是【快照 · 0.6.2】，回答的是「实现有没有」；立项答辩问的是「凭什么信 / 够不够用 / 还差什么 / 出了事怎么办」。新建现行版本，十条各给「一句答 / 证据 / 边界 / 若被追问」，并在顶部放一张可扫读的强度表（强 7 / 中 3）。
- 十条覆盖：五次驳回的同一根因与 37 条门禁的对应关系；覆盖率 84.2% → 99.6% 为何是换口径（GAP-19 与 `coverage.scope`，并点名 4 个低于 100% 的核心文件）；变异 174 点为何不冲量（等价变异体会把击杀率做成假 100%）；1.0 剩的三件库外事项（跨版本升级、外部互操作、GAP-7 契约缺口）；185.4 §7/§8 从「不做」到库内实现的转向；库定位与 sans-I/O 边界；许可 27/27 与依赖面；GAP-49 工具链浮动时「先看红在哪个 job」；AI 使用边界（能证明什么、不能证明什么）；复审者 15 分钟自跑路径与三个已知坑。
- 结尾「主动承认的三件事」单列：SM2 非常量时间且未过认证（GAP-20）、无第三方互操作实证、99.6% 仅为核心 12 包口径。

### Added — DG37 标题/索引版本口径 + 申报书立项现状页

- **DG37**：文档 H1 标题括号里的版本、`docs/README.md` 索引行描述/用途列里的版本串，必须与目标文件状态抬头同口径——现行文档只能写当前版本，快照只能写不高于冻结时点的轮次。首跑 `FAIL DG37 0/8`：七份【现行 · 0.15.3】的标题还写着 0.4.0 / 0.7.3 / 0.8.2 / 0.15.0 / 0.15.1（architecture / comparison / migration / performance / security / standard-conformance / test-audit），索引把现行申报材料标成「0.14.2 口径」。DG10 只查抬头与 install 指令、DG23 只认四种内联句式，这两处「评审第一眼看到的版本」此前无人看管。
- 判据夹具 58 → **65**（现行同版 / 现行旧版 / 现行混旧版 / 快照同版 / 快照低轮次 / 快照超前 / 无版本）；范围串 14 处 DG1–DG36 → DG1–DG37，DG17 条数、§8 表与演练段同步。
- `performance.md` 是唯一动正文的：标题从 0.4.0 改到 0.15.2 后，基准仍是 2026-12-03 采集的，实测环境行补一句「基准采集于 0.4.0 代代码，此后未随版本重测，复跑 `moon bench --target native` 可自行核对」——改标题不能顺手把旧数据洗成现状。
- `proposal.md` 加 §0「立项评审请先看这一页」：0.7.3（报名原件，冻结不改）与 0.15.2 的十项对照表（包 12→13、native 352→538、便携 311×3→480×3、变异 65→174、覆盖 84.2%→99.6%、证明 20/29→29/29、文档门禁 无→37 条、页面 162→163、驳回 1→5 全闭环、已发布 0.7.3→0.15.2），并修掉状态行里「submission 是 0.8.0 重报版」这句过期指路。
- `review-checklist` 新增 §八「复审者自己跑（15 分钟，不依赖 CI）」：clone → 消费模块 → `moon add` → registry 181 例 → native 535 → 变异 174（857 s）→ docs gate，逐步实测耗时 + 三条副作用说明（不要浅克隆、`moon add` 必须在消费模块里跑、变异是唯一长尾）；顺带修 5.2 与 §六.7 里过期的本机数 531 → 535。

### Added — 冷读复现记录（docs/coldread-20261224.md）

- 空目录按回应信 §6 从零敲一遍（浅克隆 → 建消费模块拉制品 → registry 用例 → 全量 → 变异 → 文档门禁），逐步计时：5.1 s / 8.8 s / 3.9 s（181 例）/ 9.9 s（`Total tests: 535`）/ **857 s**（`killed=172 survived=0 run=174`，baseline 已还原）/ 1.5 s，合计 14 分 47 秒。
- 三个发现：① §6 的 `moon add` 不能紧跟 `git clone` 直接抄——库仓库自己不需要该依赖，须先 `moon new --user --name` 建消费模块（这两个参数必填，`--lib` 写法会打印用法退出）；② `--depth 1` 克隆会让 DG31 变红（无 tag），门禁报错本身是可操作的，§6 已注明「完整克隆，浅克隆则 `git fetch --tags`」；③ 「十分钟」是低报，已改为「十五分钟」并注明变异矩阵占 96%。
- 与登记口径对照：CI Linux 538 / 本机 Windows 535（差 3 条 tls_loopback，GAP-50）/ 便携 480 / 变异 174 — 干净机器上可独立复现同一组数，不只靠 CI 绿。
### Added — L4 数字闭环

- `scripts/render_metrics.mjs`：从 `docs/metrics.json` 渲染 README 四个数字徽章与 `docs/index.html` 的品牌徽章 / 安装命令 / stat-grid 四项；`--check` 接入 CI（DG19 已覆盖），过期即红。
- 判据夹具 `node scripts/check_docs.mjs --self-check` 从 16 条扩到 58 条（DG23/DG24/DG26/DG29/DG30/DG32/DG33/DG34/DG35 的正负例），CI 第一步执行。
- `scripts/collect_metrics.mjs`：把 `metrics.json` 里可静态复算的三个字段（`pages.checks` / `packages` / `mutation.total`）从仓库实况回填，`--check` 只比对不写；刻意**不写 tests**——本机 Windows 531 vs CI Linux 534（GAP-50）。

### Changed — 行尾统一（0.15.2 之后主线）

- 新增 `.gitattributes`：`* text=auto eol=lf`，库内与检出统一 LF；`*.ps1` / `*.bat` / `*.cmd` 保留 CRLF（Windows PowerShell 5.1 容错），图片与 Office 产物标 `binary`。
- `git add --renormalize .` 一次性抹平历史：实际改动只有 CHANGELOG（CRLF→LF）与新增的 attributes，其余工作树 CRLF 文件的库内内容本就是 LF，零语义变化。两次行尾噪音提交（`2f85309` 修回、DG32 那轮 amend）的根因由此消除。

### Changed — 回应信重写（docs/response-to-committee-202612.md）

- 原结构停在 0.14.0（先讲 AIC 修法，前四次驳回压成一张尾表），三轮增量补丁叠出「只回答了最后一次」的观感。重排为三段：**一页结论（现状五件套表）→ 五次驳回一览（每条都可指到行）→ 逐条证据索引**（声称 → 文件 → 哪条 DG 在盯），AIC 细节下沉为 §2 四小节，前四次驳回各自展开为 §3，七部分落点表与边界（GAP-48 / GAP-50）保留原文，末尾「可直接发送的回复正文」同步为 0.15.2 口径。

### Changed — 工具链适配（GAP-49）

- 五个句柄类型（`AuthorizedSessions` / `ChallengeBook` / `DescriptionPublisher` / `TokenRegistry` / `ToolRegistry`）改 `pub(all) struct`，字段仍 `priv`：.mbti 只差关键字，契约不放松。
- `.mbti` 契约检查改为逐行比对跳过生成器首行（0.1.20261218 起文案由「Generated using `moon info`」改为「Generated file」）。
- `NOTICE` 按上游 `main` 重新同步（正文 12,072 B，覆盖工具链新增的 musl 段 `builtin/double_fma_soft.mbt`），`notice-source.json` 与第三方声明同步。
## [0.15.1] - 2026-12-21

> 身份码接线版（**注册流程接入标准形态**）：0.15.0 的注册入口生成 `1.2.156.185.2.1.{序号}` 示意段，
> 本栈自己的 `aic_parse` 不接受——组委会 2026-12-21 初审驳回点即此事。本轮把分配路径改成标准形态，
> 并补上「外部正式码原样接入」的入口，两条入口同一收口。

### Added — 标准形态 AIC 分配（GB/Z 185.2 §5.2–5.6）

- `registry.aic_serial_arc`：序号转「1~Z」35 进制段（第 10 个 `A`、第 35 个 `Z`、第 36 个 `11`）——十进制到 10 必含 `0`，而 `0` 不在段字符集内，这是示意段的成因。
- `TokenRegistry::mint_aic`：`1.2.156.3088.1.{服务方}.{请求方}.{本体序列}`；`TokenRegistry::new` 增 `aic_provider~` / `aic_requester~`（默认 `"1"`）。
- `register_with_validity`：生成后立即 `aic_parse` 自检，不通过即回退序号（`self.seq -= 1`）并抛 `InvalidAic`——自定义段含 `0`/\`.` 时失败关闭，注册表不留本栈解析不了的标识。

### Added — 外部正式码接入

- `TokenRegistry::register_with_aic(node, verifier, aic~, now~, validity~, require_credential~)`：码由 ACPs 注册服务分配，本栈只做形态校验与绑定；**不消耗本段序号、不改写调用方给出的码**。
- `TokenRegistry::admit`（包内收口）：URN 唯一 → 容量 → **AIC 唯一**（同一码绑第二个 URN → `InvalidAic("AIC already bound to …")`）→ 凭证主体（`verified_subject`）→ 写条目并落 `Registered` 审计事件；`register` 与 `register_with_aic` 共用，避免两条路径在「先验凭证还是先占号」上分叉。

### Changed — 同类缺口收口

- `aip/protocol.mbt` 的 `handle_register_response`：注册响应 AIC 由 `aic_validate`（点分即可）改为 `aic_parse`（标准形态），历史示意段不再能把身份置成 `Active`。
- `identity/identity.mbt`：`aic_parse` doc 里「本栈内生成 AIC 使用示意段，不通过本解析」改写为现状说明；`aic_has_stack_prefix` 标注为「历史示意段，仅为识别旧夹具保留」。
- 夹具与断言同步：`registry_test.mbt` 两处旧示意码期望值改为 `1.2.156.3088.1.1.1.1` / `…1.1.1.3`；`aip/*_test.mbt` 与 `playground.mbt` 的注册响应 AIC 换成标准形态码。

### Added — 测试与变异

- `registry/registry_aic_test.mbt`（新文件，7 例）：生成码逐段断言、35 进制边界（第 10 个 `A`）、附录 C 外部码原样落表、示意段与尾点码拒收、一码不得绑两主体、外部码不消耗序号、自定义段生效与非法段失败关闭。
- `aip/protocol_deep_test.mbt` 增 1 例：注册响应回历史示意段必须 `Registry` 拒绝且身份不进 `Active`。
- 变异矩阵 158 → **162 点**：M159（`admit` AIC 唯一性比对反转）、M160（35 进制偏移 `(n-1)` 丢失）、M161（`register_with_aic` 形态守卫移除）、M162（分配路径自检移除），全 KILLED；M132 的击杀模式随源码更新。

### Verified

- `moon check --target all --warn-list +73 --deny-warn` 干净；`moon test --target native` **524/524**；`js` / `wasm` / `wasm-gc` 各 **469/469**。
- `moon run scripts/mutation_test.mbtx`：**162/162 KILLED**；`node scripts/check_docs.mjs` DG1–DG22 全绿。

## [0.15.0] - 2026-12-18

> 条款对齐版（**协议行为补齐**）：按 GB/Z 185.4 原文逐条复核后，补上 §7 a) 发布证书、
> §7 b) 已注册信息完整性核对、§7 c) 发布请求附加信息、§8 a) 变更申请载荷、§8 d) 变更生效判据。
> 起因：上一版把 §7 a) 的「发布证书」当成 §7 d) 的「发布回执」解释掉了——那不是措辞问题，是把条款换成了别的东西。

### Added — 185.4 §7 a) 发布证书

- `PublishWarrant`（`registry/publication.mbt`）：`urn / version / registeredDigest / publisher / issuer / issuedAt / keyDigest`，可 JSON 往返。
- `DescriptionPublisher::request_warrant`：只能对在途版本（`Submitted`/`Checked`）签发；签发方为空 → `IdentityNotActive`；发布者与在途记录不符 → `NotAuthorized`；已发布后再签发 → `InvalidTransition(Published, Warrant)`。
- `publish` 增 `warrant~` 参数：`require_warrant` 为真（默认）时缺证即 `WarrantRequired`；证书 urn/version 不符或 `registeredDigest` 与在途摘要不符 → `WarrantMismatch`；签发方非本管理方 → `WarrantIssuerMismatch`；证书发布者不符 → `NotAuthorized`。
- `DescriptionPublisher::new(require_warrant~ = false)` 供原文允许的「提供方自行发布」路径；`warrant_required()` 暴露当前策略，`warrant_of(urn, version)` 供复核。

### Added — 185.4 §7 c) 发布请求附加信息

- `PublishRequest`：`regions / openBeta / paid / permissions / copyright / extra`（原文 c)1)–c)6) 六类），随 `submit(request~)` 存进 `Publication.request`，可 JSON 往返、可随记录整体读回。

### Added — 185.4 §8 a) 变更申请载荷、§8 d) 生效判据

- `ChangeRequest` 增 `registeredInfo`（第 6 章 a) 的注册信息）与 `publishRequest`（第 7 章 c) 的信息）；`request_change` 的 `registered_info~` 为必填，空白即 `RegistrationInfoRequired`。
- `apply_change`：`Modify` 要求 live 槽位已是新版本、`Republish` 要求原版本仍在线，否则 `ChangeNotEffective` 且变更单停在 `Approved`——「审核通过」不再等于「已生效」。

### Added — 观测与错误契约

- 新增拒绝码 `DESC-7015`（RegistrationInfoRequired）/ `DESC-7016`（WarrantRequired）/ `DESC-7017`（WarrantMismatch）/ `DESC-7018`（WarrantIssuerMismatch）/ `DESC-7019`（ChangeNotEffective）。
- `PublishAction` 增 `Warrant`；证书签发与其余迁移一样落进同一条 `AuditChain`，`first_tampered` 一处判定覆盖。
- 测试：`registry/publication_test.mbt` 由 34 例增至 **50 例**（证书 8、附加信息 1、变更载荷与生效判据 4、审计与拒绝契约 3）；变异矩阵由 112 点增至 **118 点**（M113–M118），全 KILLED。native 由 471 增至 **487**，便携三目标由 417 增至 **433**，核心覆盖 **2955/2962 = 99.8%**（`registry/publication.mbt` 455/455）。

### Fixed — 文档口径

- `docs/standard-conformance.md` §4 按原文 §5–§8 重排为逐条对照（不再一行概括一段）；新增「自定义数据类型承载约定」注 1，状态标为「符合（承载约定）」而非无条件符合；§6 a)1)/b)/c) 如实标「部分」。
- `docs/known-gaps.md`：GAP-45 收窄（只留传输/调度/策略三件），新增 GAP-47 登记承载约定。

### Verified

- `moon check --target all --warn-list +73 --deny-warn` 干净；`moon test --target native` 482/482；`js` / `wasm` / `wasm-gc` 各 428/428。
- `moon run scripts/mutation_test.mbtx`：118 点全 KILLED。

## [0.14.2] - 2026-12-18

> 证据补强版（**代码零改动**）：新增一条「发布物可用性」证据，并把 0.14.1 漏掉的测试口径数字改对。

### Added — 制品探针 `docs/artifact-probe.md`

- 从 mooncakes 拉 `walkzzz/gbz185.mbt@0.14.1`（升版后同源 0.14.2），在**独立模块**里只经公开 API 跑通 185.4 §7/§8：`submit → verify(gate) → publish → activate → withdraw` + §8 的 `request_change → decide_change → apply_change`。
- 实测输出固定在文内：`canonical: stable=true sensitive=true`、`gate denies: urn:agent:probe`、`receipt: … digest=d213 audit_seq=2`、`live: true … audit=4`、`change: chg:0 state=applied`、`after withdraw live: false`。
- 说明为什么探针不进仓库：它是独立模块，放进主模块会把嵌套 `moon.mod` 打进制品。

### Fixed — 口径数字

- `docs/TEST_REPORT.md` §1：便携目标写成「416/416」，实际 471 − 54 = **417/417**（js / wasm / wasm-gc 三目标 2026-12-18 实跑）。
- `AGENTS.md`：形式化命令的仓库路径由旧机器路径改为 `/mnt/d/forMoonbit/gbz185.mbt`，并记上「29 goals proved / 1 of 1 packages proved」的实测结果。
- `docs/response-to-committee-202612.md` §6 / §11、`docs/review-checklist-202612.md` 4.12：把制品探针列为独立证据行。

### Verified

- WSL 复跑 `moon prove`：**29 goals proved / 1 of 1 packages proved**（与 CI 结论一致）。
- `moon fmt --check` 无差异；docs gate green（38 份文档 / 29 份活文档）；pages 163；licensing 27/27。

## [0.14.1] - 2026-12-18

> 文档自洽版（**代码零改动**）：把三处「现行文档里还留着旧口径」的地方改掉，并给两份 0.7.3 快照加补注，避免评审按关键词搜到过期数字后判定材料自相矛盾。

### Fixed — 现行文档的过期数字

- `docs/control-loop.md` §10 门禁表：`356/356`、`311/311 × 3`、`65 点`、`GAP-1` 四项改为 0.14.0 实况（native 471、便携 417×3、变异 112 点、证明 29/29 已全证）。
- `AGENTS.md`：命令块里的 `433/433`、`379/379`、覆盖率 `2456/2463 = 99.7%`、变异基线 `103 变异点` 全部对齐到 471 / 417 / 2840/2847 = 99.8% / 112。

### Fixed — 快照文档加「0.14.0 补注」，堵住误读

- `docs/production-readiness.md`：表头补一段，明确 B2/B3/B4/B5 是 0.7.3 旧值不再代表当前，并说明 B8 的 ❌ 只指 A/C 侧审核编排，不含 185.4 §7/§8 库内流程。
- `docs/acceptance.md`：D1（9 条待 CI → 29/29 已全证）、D4（185.3 §9 已关闭、§7/§8 已实现）两行加补注，保留历史口径但不再冒充现状。

### Verified

- `moon test --target native` 471/471；`js` / `wasm` / `wasm-gc` 各 417/417（三目标本轮实跑，非沿用旧值）。
- `node scripts/check_docs.mjs`、`check_pages.mjs`（163）、`check_licensing.mjs`（27/27）、`license_banner.mjs` 全绿；变异矩阵未改动，仍 112/112 KILLED。

## [0.14.0] - 2026-12-18

> 语义新增版：把 GB/Z 185.4 §7（描述发布）与 §8（描述变更）从「不做（库外编排）」变成库内真实实现——落库态机、回执、变更流程与审计留痕，并配套 46 例测试与 9 个新变异点。不改既有 API 语义，只新增。

### Added — 185.4 §7 描述发布（`registry/publication.mbt`）

- 状态机 `PublishState { Submitted, Checked, Published, Live, Superseded, Withdrawn, Rejected }` + 动作 `PublishAction { Submit, Verify, Publish, Reject, Activate, Supersede, Withdraw }`：非法迁移一律返回 `PublishRejection`，不静默改状态。
- `submit → verify(gate) → publish → activate` 四步：一次只允许一个在途版本；未生效时刻不许提前上线；同版本上线后不得重复发布；撤回后同版本不得复用。
- `pub(open) trait PublisherGate { fn admit(Self, String, String) -> Result[Unit, PublishRejection] }`：谁能发布（身份 + 权限）由宿主注入，与 `CAIVerifier` 同一注入风格；库内不猜策略。
- `PublishReceipt`（urn / version / digest / issuer / publisher / publishedAt / effectiveAt / auditSeq）可 JSON 往返，回执即证据：摘要 + 发布者 + 时刻 + 审计位次。
- **在途与上线分槽**（`entries` vs `live_map`）：灰度期旧版本仍可发现，`activate` 换槽时若旧版不同则先落一条 `supersede` 审计再替换；`withdraw` 立即清空上线槽位（撤回即不可发现）。
- 拒绝面 14 个变体 → `ProtocolError`（part `gbz185.4`，码 `DESC-7001`..`DESC-7014`），接 wire 统一错误契约。

### Added — 185.4 §8 描述变更（同文件）

- `ChangeKind { Modify, Republish, Withdraw }` + `ChangeState { Requested, Approved, Rejected, Applied }`：`request_change → decide_change → apply_change` 三段，决策后不可再决策；拒绝必须给理由（空白 → `ReasonRequired`）。
- 撤回型变更走真实撤回（清槽 + 审计）；撤回失败时变更停在 `Approved`，不伪造成 `Applied`。
- 变更序号 `change_seq` 与审计链共链（复用 185.3 的 `AuditChain`），审计正文前缀 `gbz185.4/publication@1|`。

### Added — 描述摘要的规范串（`capability/capability.mbt`）

- `canonical_description_text(desc)`：覆盖表 1 的 15 个属性 + 每条技能的 8 个属性，用**长度前缀编码**（`len:payload`）而不是裸分隔符——`["a|b"]` 与 `["a","b"]` 用 `|` 拼接会撞成同一摘要，长度前缀不会。
- 可选字段用 `-`（None）/ `+`（Some）显式区分，缺失与空串不再等价；数组元素按声明顺序参与，顺序敏感写在 doc 里。
- 摘要算法本身仍由调用方注入（`EventDigest`），库只给「同一声明 → 同一规范串」。

### Tests

- `registry/publication_test.mbt` **34 例**：四步正路、每条非法迁移、14 种拒绝的码值与 `part`、回执/发布/变更三类 JSON 往返与 `BadType`、审计整链校验、supersede 留痕、撤回与变更全路径、gate 拒绝与身份未激活。
- `capability/canonical_test.mbt` **4 例**：可选字段缺失 vs 空串、数组边界歧义、长度前缀本身参与（拆段 vs 拼段、同长异内容）、技能字段与顺序敏感。
- 合计 **native 471/471**、**js/wasm/wasm-gc 417/417**（差额 54 仍全部来自 native-only 包）。

### Mutation

- 新增 **M104–M112**（生效时刻下界、撤回后复用、gate 拒绝落点、提前生效、退位范围、撤回清槽、理由校验方向、决策状态对调、摘要漏字段），矩阵 103 → **112 点，112/112 KILLED**。

### Coverage

- 核心 12 包 **2840/2847 = 99.8%**（新增 `registry/publication.mbt` 未覆盖行 0、`capability` 122/122 = 100%）。

### Governance

- 版本位全仓对齐 0.14.0：`moon.mod`、`README.md` 徽章、`docs/index.html` 安装指令、`docs/metrics.json`（`version`/`published`/`date`/`tests`/`mutation`/`coverage`/`retired`）、活文档抬头 19 份。
- `docs/standard-conformance.md` §4 三行从「部分 / 不做（库外编排）」改为「符合」，并补回执结构、摘要注入、长度前缀三段说明；编排边界登记为 GAP-45（传输、时刻调度、策略注入、回执非第三方时间戳）。
- 回应信改为三次驳回结构（新增 §1 12-18 驳回与 a–e 映射），`docs/review-checklist-202612.md`、`docs/submission-202612.md` 同步到 0.14.0 口径。
## [0.13.9] - 2026-12-16

> 纯文档与门禁版本，不改库行为、不改 API、不改测试数：把 DG22（页面自检项数）连同其口径修正同步进制品，并补掉「范围改了、条数没改」这一类文字漂移。

### Added — DG17 扩展：门禁范围同句的条数

- DG16 只认 `DG1–DGn` 范围写法，DG17 只认「N 条门禁」计数写法，两者之间留了一条缝：一行写「DG1–DG22，21 条全绿」时，只改范围、不改条数不会被任何门禁看见。回应信 §7 正是这个状态。
- 扩法：**同一行**同时出现 `DG1–DGn` 范围与「N 条全绿」时，N 必须等于实测门禁条数；只在同行出现范围时判，避免误伤「29 条全证」这类别的计数。
- 负例自检：改前跑门禁 → `FAIL DG17 docs/response-to-committee-202612.md:133 「21 条全绿」出现在门禁范围同句，应为 22 条`；改成 22 条 → `PASS DG17 3 处门禁条数`。

### Changed — 制品同步 DG22 与页面项数口径

- 承接 `c541891`/`5a77d67`（DG22 页面自检项数门禁、`docs/metrics.json` 新增 `pages.checks=163`、两处口径漂移修正）。这两笔提交自己写明「未升版，要同步制品需 0.13.9 重新发布」，本轮即该次发布。
- 页面项数散文（162 → 163）与申报书 CI 表述（「11 job 全绿」→「10 项常规门禁 + macOS 按需抽查」）随制品一并落库。

### Governance

- 门禁条数口径不变（DG1–DG22，22 条）；活文档状态抬头 19 份 + `docs/licenses/README.md` 同步到 0.13.9，`README.md` 徽章、`docs/index.html` 安装指令、`docs/metrics.json` 的 `version`/`published` 一并对齐（DG10）。
- 回应信 §7 补 0.13.8 这一发布点的说明（纯文档门禁版，提交 `3f26ecd`），版本流水不再从 0.13.9 直接跳到 0.13.7。

## [0.13.8] - 2026-12-16

> 纯文档与门禁版本，不改库行为、不改 API、不改测试数：新增 **DG21 表格断裂**门禁，修掉 7 处「表格被空行劈成两张、后半截丢表头」的渲染降级，并把回应信的版本流水改成可扫读结构。

### Added — DG21 表格断裂门禁

- 文字门禁一直只管数字，管不了排版：表格块中间被空行劈开时，Markdown 会静默渲染成两张表，后半截丢表头。回应信 §3 的 F-17/F-18 就是这样脱表的——`docs gate: green` 也照样让评审看到一段裸文本。
- 判据：活文档中某行以 `|` 开头、其上一行为空、上上行也以 `|` 开头即报错；围栏代码块内不参与。
- 负例自检：在回应信 §3 的 F-16 行前插一个空行 → `FAIL DG21`，复原 → `PASS DG21`（新增规则必须带负例，这条已写进 `docs/doc-governance.md`）。

### Fixed — 7 处表格断裂

- `docs/TEST_REPORT.md`：变异矩阵 M72/M73、M97/M98 之间各断一处（M68–M103 的清单被切成三张表）。
- `docs/known-gaps.md`：GAP-20/GAP-35、GAP-40/GAP-41 之间各断一处。
- `docs/test-audit-20261214.md`：条目 19/20、20/21 之间各断一处。
- `docs/response-to-committee-202612.md`：F-16/F-17 之间断一处——同时发现 §4 的标题在这一段里丢了，已补回。

### Changed — 回应信结构

- §3 由 2500 字的连续散文改为「按方向归并的 6 行表 + 按版本的 14 条短句」，事实一条不减，评审可 3 分钟读完主干。
- §0 的版本位与 §7 对齐：原文一处写 `tag v0.13.4`、另一处写 `v0.13.7`，现统一为当前发布点。

### Governance

- 门禁范围 DG1–DG20 → **DG1–DG21**，同步 `AGENTS.md`、`docs/README.md`、`docs/doc-governance.md`（§8 补 DG21 行、§9 条数）、`.github/workflows/ci.yml` 步骤名与全部活文档（DG16/DG17/DG18 双向校验）。
- 活文档状态抬头 19 份 + `docs/licenses/README.md` 同步到 0.13.8。

## [0.13.7] - 2026-12-16

> 收掉核心口径里最后 4 个「可达」未覆盖点：`control`（零状态燃烧率、最短窗口）、`identity`（AIC 尾点）、`wire`（非对象分型）、`discovery`（描述不子串）。这一轮一半是补测试，一半是把一处「靠两个量相等来推断」的守卫改成直接判断。

### Tests

- 零状态燃烧率：新建预算（未花时间、未出错）必须是 `0` 而不是 `1000`——「按预算速度消耗」要真的动过才成立；同一预算出错 1s 后必须立刻偏离 0。
- 整除边缘：`total=1s / window=1000s`、`elapsed=1s` 时允许额度下取整为 0，零消耗报 `0`、有消耗报 `2000`（不能因为额度被抹平就把超额掩盖成 0）。
- 学习项累积：`ControlCard::add_learning` 必须按序留在卡上（这轮学到了什么，是下一轮不重复踩坑的唯一凭据）。
- 回路层级取**最短**窗口：先声明 1 天、再声明 10 秒必须是 `Fast`，再追加 30 天不得被拉回 `Delivery`（声明顺序与语义无关）。
- AIC 尾点：`1.2.156.3088.1.1.34C2.478BDF.` 必须拒（`split` 会丢尾部空段，靠点计数推断在部分后端靠不住），配「去掉尾点的同一串合法」对照。
- 可选字符串助手对非对象：必须报 `BadType(..., "object")`，不得因为「取不到键」就当成字段缺失返回 `None`（把类型错误说成缺省是最难查的一类静默）。
- 发现过滤器子串语义：有描述但不含过滤词必须 `false`（「包含」不是「存在即通过」），配对同一节点换命中词为 `true`。

### Changed

- `Identity::aic_parse` 的尾点判定从「点数 == 段数」改为 `rest.has_suffix(".")`，删掉点数计数循环。原写法只在 `split` 丢弃尾部空段的实现下成立，是可读性差且在当前工具链上永远不触发的推断；新写法直陈语义、可被用例直接钉住。`identity` 分母 79 → 77 是删循环换来的。

### Coverage

- `control/control` 358/363 → **363/363 = 100.0%**；`wire/wire` 188/189 → **189/189 = 100.0%**；`identity/identity` 78/79 → **77/77 = 100.0%**；`discovery/discovery` 75/76 → **76/76 = 100.0%**。
- 核心覆盖 2450/2465 = 99.4% → **2456/2463 = 99.7%**；native **426 → 433**、便携（js/wasm/wasm-gc）**372 → 379**（差额 54 不变）。
- 12 包里 8 个已到 100%；余 7 点全部是**已登记不可达**：`registry` 3（GAP-43）、`tooling` 2（GAP-42）、`sm` 1（GAP-41）、`signer` 1（GAP-44）。

### Gaps

- **GAP-44（新登记，不修）**：`signer/sm2_signer.mbt` 里 `sm2_verify(...) catch { _ => false }` 的 `catch` 臂。`verify_claims` 是 `@registry.AssertionSigner` 的 trait 方法、契约是返回 `Bool` 而不是上抛；能抛的两条前置（公钥 65 字节、`0x04` 前缀）由 `@sm.sm2_public_key(self.sk)` 从 32 字节私钥派生时已恒成立。保留它，是为了上游验签器契约收紧（新增抛出条件）时降级成「验签不通过」而不是把异常漏给调用方。

## [0.13.6] - 2026-12-16

> 打亮 AIP 域（`aip` 包 556/571 = 97.4%，核心最弱）。这一轮有一半不是「缺测试」，而是**三处本不该存在的代码**：两处永远走不到的分支、一处库里不该出现的 `panic()`。

### Tests

- 信封 `kind` 的类型判死：`bogus` / `Event` / 空串 / `task-request` 四种写法必须按 `BadValue("kind")` 拒绝（枚举之外不得静默落到某个成员，否则一条伪造报文就能改变接收方分支），配合法 `event` 的正向对照。
- `DiscoverResponse` 往返：节点与顺序保留、`nodes` 必须编码成数组（不是省略键、不是单值），空响应也必须编码成空数组。
- `RegisterResponse` 两个可空字段按显式 `null` 编码，`aic` 与 `reason` 互不顶替（接受侧有 aic 无 reason、拒绝侧无 aic 有 reason 各一例）。
- `AipContentMessage` 非对象负载：必须在解字段**之前**按 `BadType("message")` 判死——此前首个字段助手先抛 `BadType("artifact")`，调用方看到的是「字段类型错」，排查方向被带偏（本仓自己的用例曾把这条死臂当「覆盖率余量」记下）。
- `RouteTable::add_group` 幂等：重复注册同一群组不得把成员表重置成空数组。
- `generate_dispatch_envelopes` 未注册协议：必须抛 `Registry`，**不得 `panic()`**（库函数不该把可判断的前置条件变成进程中止）。

### Changed

- `RouteTable::join` 改为「先取后建」，删掉 `add_group` 之后那个永远走不到的 `None => ()`；
- `AipContentMessage::from_json` 的负载形状判断提到入口，删掉外层死臂并修正错误分型；
- `generate_dispatch_envelopes` 的返回值改为 `raise AipError`，把 panic 换成上抛（唯一调用点同步）。
- 三处死臂删除后核心口径分母 **2468 → 2465**：这是删代码换来的，不是删测试。

### Coverage

- `aip` 556/571 → **568/568 = 100%**；核心覆盖 2439/2468 = 98.8% → **2450/2465 = 99.4%**；native **420 → 426**、便携（js/wasm/wasm-gc）**366 → 372**（差额 54 不变）。

## [0.13.5] - 2026-12-16

> 把 `registry` 包里最后两块「读得到但没人读过」的面打亮：`assertion.mbt` 与 `delegation.mbt` 双双到 100%，协议行为零改动，只加测试。

### Tests

- 断言侧凭证绑定（黑盒 3 例）：`issue_assertion` 带凭证指纹时规范串必须是 v4，`claims_version()` / `credential_fingerprint()` 必须与签发入参一致；六个访问器（`aic` / `issued_at` / `epoch` / `scope` / `challenge` / `mac`）逐个读回，配「同指纹出示必须通过」的正向对照。
- 断言侧负例：出示的凭证指纹与签发时的绑定值不同必须 `CredentialMismatch`，不得因为 mac 仍对得上旧 claims 而放行；`assertion_epoch_of` 对未知 URN 返回 `None`、对已登记主体返回当前世代。
- 断言侧饱和世代（白盒）：墓碑停在 `Int32` 上限后签出的任何断言一律 `StaleEpoch`——饱和世代下「新断言」与「回绕后复用旧断言」不能同时成立。
- 委托侧访问器（黑盒 2 例）：`delegator` / `delegatee` / `scope` / `expires_at` / `claims` / `mac` 与签发入参一致；缺省 `ttl` 必须走 300 而不是 0（0 在校验侧表示「永不过期」，缺省不得等于放行）。
- 委托侧负例（白盒）：只改 `claims`、`mac` 保持原样的一跳必须在体校验处按 `DelegationBadSignature` 拒绝（验签之前），并配「同一跳未篡改时通过」的正向对照。

### Coverage

- `registry/assertion.mbt` 127/134 → **134/134 = 100%**；`registry/delegation.mbt` **50/50 = 100%**；`registry/registry` 490/505 → **502/505 = 99.4%**（余 3 点为 GAP-43 不可达防御臂）。
- 核心覆盖 2427/2468 = 98.3% → **2439/2468 = 98.8%**；native **413 → 420**、便携（js/wasm/wasm-gc）**359 → 366**（差额 54 不变）。

### Docs

- **DG20（新门禁）**：`docs/index.html` 的 stat-grid 四项必须等于 `metrics.json`。该块曾停在 **372**（当时实测已 413）三轮无人发现——徽章失步（#128）与统计块失步是同一类「落地页没人校验」，现由 DG20 双向负例覆盖（改成 413 立即红并指到行号，复原即绿）。
- 门禁范围随之 DG1–DG19 → **DG1–DG20**（头注释、`doc-governance` §8 表、`.github/workflows/*.yml` 与全部活文档同步，DG16/DG17/DG18 三方交叉校验）。

## [0.13.4] - 2026-12-16

> 把核心最弱包 `registry/registry`（95.4%，23 个插桩点没走过）打亮：只加测试与三条注释，协议行为零改动。

### Tests

- 访问器缺省分支：`state` / `registered_at_of` / `last_seen_of` / `aic_of` 对未登记 URN 必须显式返回 `None`（不是空串或 0），并配「已登记 URN 必须拿得到值」的正向对照，防止四个 `None` 其实来自「全都查不到」。
- `CredentialVerdict::issuer_urn` 访问器：此前从未被任何用例调用（签发方 URN 由验证器给出，属于「上游给了但没人读」的字段）。
- 续期缺省分支：`renew` 在「无 CAI（`cai_ref=None`）+ 无期限（`expires_at=None`）」的登记项上必须正常续期并落 `CredentialRenewed` 事件，不得把缺省当成拒绝。
- 世代墓碑（白盒）：墓碑为 `Int32` 上限时重新注册必须停在上限且 `epoch_exhausted` 恒真（回绕会让注销前签发的旧断言重新有效）；下一档 `7 → 8` 作正向对照；并断言墓碑逐 URN 记录、注销 A 不影响 B 的世代。

### Coverage

- `registry/registry` 482/505 → **490/505 = 97.0%**；核心覆盖 2419/2468 = 98.0% → **2427/2468 = 98.3%**。
- native **407 → 413**、便携（js/wasm/wasm-gc）**353 → 359**。
- 0.13.4 定树后复跑变异矩阵：**killed=103 / survived=0 / total=103**，基线恢复后 413/413 绿（`.gitignore` 同时补上 `_coverage/`——上一轮只删了目录、忽略规则被写坏成 `tls_lo_*.pem_coverage/` 一行）。

### Gaps

- **GAP-43**：`list_active` / `find_by_capability` 里「键在收集与读取之间消失」的 `None => ()`、以及 `register` 中「钳制后的序号仍生成非法 AIC」的 `InvalidAic` 兜底，三处均已核实不可达（单线程、遍历期间不改表；`clamp_i64` 下界为 1 且 `aic_validate` 只要求分段非空），保留并加中英双语注释，覆盖率数字如实停在 97.0%。
## [0.13.3] - 2026-12-16

> 门禁在 0.13.2 定树后又抓到两件真实失步（一份旧安装指令、一个打进制品的报告目录），本轮只补门禁与打包卫生，协议行为零改动。

### Gates

- **DG10 扩到全部活文档的安装指令**：原先只扫 `README.md`，于是自查表里「散文写 `0.13.2`、命令却是 `moon add walkzzz/gbz185.mbt@0.12.0`」能一路全绿——读者照抄第一条命令就装到旧版。现扫描全部活文档的 `moon add` 指令，版本必须等于 `metrics.version`；`CHANGELOG.md` 与 `docs/migration.md` 记录的是版本史，按内容豁免。
- 负例（双向）：把自查表命令改回 `@0.12.0` → `DG10` 报红并指到行号；复原 → 全绿。

### Packaging

- **`_coverage/` 曾随制品发布**：覆盖率 HTML 报告落在仓库根目录（`_coverage/`，7 个文件 / 310 KB），已在 `.gitignore` 里却在 `moon publish` 时一起打包——0.13.2 的制品包里就带着它。本轮删除该目录，并把「发布前清空工作树里的报告与临时文件」写进 `AGENTS.md`。
- 发布后按 `moon add` 探针复核：`.mooncakes/walkzzz/gbz185.mbt` 目录下不再出现 `_coverage`。

### Tests

- 协议与测试零改动：native **407/407**、便携 **353/353**、核心覆盖 2419/2468 = 98.0%、变异 103/103 KILLED 全部沿用 0.13.2 定树结果。
## [0.13.2] - 2026-12-16

> 待发布：**把 `tooling` 包（95.0%，核心第二薄弱）的可选字段边界打亮**——只动测试、两条注释与台账，不改协议行为。

### Tests

- 表 2–6 五类报文的 `timestamp` 缺省：省略时必须写出显式 JSON null（不是省略键、不是 0），读回必须还原成 `None`；同时覆盖「有值时不得被降级为 null」。
- 表 6 结果项三个可选属性（`outputParam`/`code`/`message`）的「全给 / 全缺 / 部分给」三态：缺省与有值必须两侧可区分，不能互相顶替。
- 表 4 的 4 字段子集项（省略输入/输出参数）投影到单源模型时落成空对象而非 panic，且 `to_description` 回投后可通过 `validate_full`。
- 三个列表字段的非数组形状（`toolSyncList` / `toolUpdateList` / `toolResultList`）必须在逐项解码之前判死（`BadType(field,"array")`），并补 `ToolUpdate` 的未知 `syncType` 用例。
- 发布链：`e552e3e`（本轮首个提交）因落地页徽章仍写 `347 × 3` 被判红（**CI #128 failure**，页面门禁照章生效），修正提交 `6b0c826` 全绿（**CI #129 success**）。随后 `8314d40` 又红（**CI #130**）：变异矩阵在跑，钉号提交把矩阵的中间态（`aip/protocol.mbt` 的一个变异）一并提交了，`1fb14b2` 还原后转绿（**CI #131 success**）——流程纪律因此收紧为「矩阵运行期间禁止任何提交」。两次红都是门禁/流程抓到的真实失步，不是脚本误报。0.13.2 定树后复跑变异矩阵：**103/103 KILLED、survived=0、baseline restored tests green**（日志与本节同批提交留痕）。
- native **407/407**、便携 **353/353**；`tooling` 285/300 → **298/300 = 99.3%**，核心 2419/2468 = **98.0%**（首次到 98%）；变异矩阵维持 103 点（本轮无行为改动）。

### Docs

- `docs/known-gaps.md` 新增 GAP-42：`ToolSync`/`ToolUpdate` 的报文级 `BadType("sync"/"update")` 臂被前置字段守卫挡成不可达，**保留并注明**；用例改为断言实际错误分型 `syncType/object`，覆盖率的 2 个点如实计入不可达。

## [0.13.1] - 2026-12-15

> 待发布：**把上一轮没打亮的 SM4/SM2 边界逐条打亮**，并如实登记唯一一个「不可达但保留」的防御臂（只动测试、注释与台账，不改协议行为）。

### Tests

- `sm2_sign_with_k` 的 nonce 边界补负例：31 字节形状、全零取值、`k = n`（等于曲线阶）三种都必须 `InvalidKey`；`check_sm2_id` 的 8191/8192 字节上下界一并钉住（8191 可签、8192 判 `InvalidId`）。
- `sm2_verify` 补公钥编码负例：压缩（`0x02`/`0x03`）与混合（`0x06`/`0x07`）编码以及前缀 `0x00` 都必须显式 `InvalidPublicKey`（本包只接受未压缩 65 字节），不能退化成「验不过返回 false」——形状错误与签名错误必须可区分。
- `sm4_gcm_decrypt` / `sm4_cbc_decrypt` 的 key/iv 形状负例补齐（15/17 字节密钥、11/15 字节 IV），并配正向对照证明「形状校验不是一律拒绝」。
- 新增白盒用例 `sm/sm_wbtest.mbt`：把内部 `bytes_lt` 的长度不等语义（短串恒小于长串）与首个不同字节决定结果、`bytes_nonzero` 的边界一并钉住——这两个原语是所有 nonce/私钥范围判定的底座。
- native **401/401**、便携 **353/353**；`sm` 包覆盖率 169/181 → **180/181 = 99.4%**，核心 **2406/2468 = 97.5%**；变异矩阵维持 103 点。

### Docs

- `docs/known-gaps.md` 新增 GAP-41：`sm4_cbc_decrypt` 里 `Err(_) => InvalidData` 是长度守卫之后的不可达防御臂，**保留并在源码注明理由**（上游错误契约一变就漏半截明文，比覆盖率数字重要）；该 1 个插桩点如实计入「不可达」，不造用例凑数。

## [0.13.0] - 2026-12-15

> 待发布：**随机源失效不得把进程打死**（缺陷：底层 `panic` 而非可捕获错误），并把 SM 原语层的错误分支与「CBC/GCM 边界」写清楚（覆盖 + 台账）。

### Fixed

- **SM2 随机源退化会让整个进程 abort（F-18 / GAP-39）**：`sm2_sign` 把随机源原样交给上游，上游在连续抽到退化 nonce（全零或 `≥ n`）时**直接 `panic`**（`sm2_sign: too many degenerate k draws`），调用方拿到的是不可捕获的进程中止，不是 `SmError`。这与本包「前置边界校验防 abort」的自我承诺相反；`signer/sm2_signer.mbt` 正是走这条路（断言签发），即熵源故障会把宿主进程打死，而正确行为应当是「这一次签名失败」。
- 修法：`sm2_sign` 自己抽 nonce 并逐次校验形状（必须 32 字节，否则立即 `InvalidKey`）与取值（必须非零且 `< n`），合法即交给 `sm2_sign_with_k` 完成签名；连续 `sm2_k_draws`（= 8）次全退化才 `InvalidKey` 失败。退化概率约 2^-128，8 次全退化即视为随机源失效——**失败关闭，而不是循环重试或中止进程**；一次退化后恢复的随机源仍在预算内正常签出（保留原重试语义）。
- 行为边界：随机路径与确定性路径共用同一条判据与同一个底层实现，故固定合法 `k` 时两条路径的签名逐字节一致（KAT 可复现）。

### Docs

- `docs/known-gaps.md` 新增 GAP-39（随机源失效的失败方式）与 GAP-40（CBC 无认证 / 错误可区分，GCM 的 IV 唯一性责任在调用方）；`SECURITY.md` 同步「熵源故障 → 可捕获失败」与「CBC 仅供兼容、生产用 GCM」两条边界。

### Tests

- 新增 1 例黑盒用例（5 个断言组）：全零随机源 8 次重抽后必须 `InvalidKey`（且恰好消耗 8 次抽取）；31 字节随机源必须立即 `InvalidKey`（只消耗 1 次，不占重抽预算）；一次退化后恢复必须签出且可验签；固定合法 `k` 时随机路径与确定性路径逐字节一致；`k = n` 必须拒绝。
- 变异矩阵 100 → **103 点**（M101 重抽预算砍到 1 次 / M102 形状守卫放宽成「非空」 / M103 去掉非零重抽判据），**103/103 KILLED、survived 0**；三条均先单点跑验证必被杀死再入矩阵。

## [0.12.0] - 2026-12-15

> 待发布：**把 0.10.0 在委托侧补的那条判据，补到断言签发侧**（缺陷），并把签名适配层的失败路径钉成测试（覆盖率）。

### Fixed

- **断言签发侧同样会把有效期落在哨兵 0 上（F-17 / GAP-38）**：`issue_assertion` 只挡 `ttl <= 0`，没有挡 `now + ttl == 0`。而校验侧把 `expires_at == 0` 读作「不限时」，于是 `now=-300, ttl=300` 能签出一张不设上限的断言——更糟的是「无时钟即拒」那条守卫（`expires_at != 0 && now <= 0`）在 `expires_at == 0` 时整段被跳过，两个缺口会叠在一起。0.10.0 已在委托签发侧补了同型守卫（`now - 1` 降级），断言侧当时只挡了 `ttl` 没挡哨兵，本轮补齐：算不出正的有效期一律 `CredentialDenied`，不签「不限时」的断言。
- 断言侧选择「拒绝」而不是委托侧的「按已过期签发」，因为断言本来就不允许无界（`ttl <= 0` 直接拒绝），降级签发只会让调用方拿到一份假成功的产物。

### Tests

- 新增 1 例黑盒用例：`now=-300, ttl=300` 必须抛 `CredentialDenied`（并记 `AuthenticationDenied`）；否定臂 `now=-299` 必须签出，且 `expires_at == 1`、在正时钟下立即 `Expired`——证明它没退化成「不限时」。native **395/395**、便携 **353/353**。<!-- metrics:history 0.12.0 -->
- 签名适配层（`signer`，核心包里覆盖率最低的一个）补 3 例：hex 解析的大小写等价 / 奇长度整串拒绝 / 任意位置非法字符拒绝 / 空串合法；`signing_id` 与 65 字节未压缩公钥；私钥非法时签名退化为空串且空签名永不通过（底层错误不得抛穿到 registry，也不得被当成「无签名」放行）。
- 变异矩阵 97 → **100 点**（M98 断言哨兵守卫移除 / M99 大写十六进制按 0–5 解码 / M100 奇长度 hex 当成空签名），**100/100 KILLED、survived 0**<!-- metrics:history 0.12.0 -->；三条均在入矩阵前手工逐个验证必被杀死。

## [0.11.0] - 2026-12-15

> 待发布：**时间窗口补上「还没生效」这一向**，并给链式校验加资源上界（含两处行为变更：新增拒绝变体、新增可选参数）。

### Fixed

- **未来签发的令牌被当作已生效（F-15 / GAP-36）**：`iat` 一直只进签名规范串、不参与判定，`exp` 只管「不得过期」，没有人管「还没到生效时刻」。于是把 `iat` 往后拨、`exp` 跟着拨，就能延长实际可用窗口。现在断言侧判 `NotYetValid`、委托侧判 `DelegationNotYetValid`，判据统一为 `iat - skew > now`。
- 判据只在调用方给出**非零时钟**时生效：无时钟路径已由 0.9.2 的守卫整段拒绝，不再叠一层同向判断。
- **委托链跳数无上界（F-16 / GAP-37）**：`walk_chain` 逐跳验签并重算覆盖串，链越长越慢，而构造长链不需要任何权限——这是 DoS 面，不是能力。两个校验入口新增 `max_hops~`（缺省 32，调用方可收紧），超限在**验签之前**判 `ChainTooLong`。

### API

- 新增拒绝变体：`AssertionRejection::NotYetValid`、`DelegationRejection::DelegationNotYetValid`、`DelegationRejection::ChainTooLong`。对下游是「新增分支」，穷举 `match` 的实现需要补臂（0.x 内的已知变更）。
- 新增可选参数 `max_hops~`：`verify_delegation_chain` / `verify_delegation_chain_bound`，缺省 32，不传即保持旧行为。

### Tests

- 3 例黑盒用例：断言 `iat` 在未来（`now=100` vs `iat=1000`）判 `NotYetValid`、给足 skew 放行、到点生效；委托同型；三跳链在 `max_hops=2` 判 `ChainTooLong`、`max_hops=3` 放行。native **391/391**、便携 **346/346**。<!-- metrics:history 0.11.0 -->
- 变异矩阵 94 → **97 点**（M95 断言 iat 判定移除 / M96 委托 iat 判定移除 / M97 跳数上限移除），**97/97 KILLED、survived 0**。<!-- metrics:history 0.11.0 -->

# Changelog

本项目的所有显著变更记录于此文件。格式遵循 [Keep a Changelog](https://keepachangelog.com/zh-CN/1.1.0/)，版本遵循 [语义化版本 2.0.0](https://semver.org/spec/v2.0.0.html)。

## [0.10.0] - 2026-12-15

> 待发布：本次为**协议语义层**修复（首个 0.10.x，含行为变更）。

### Fixed

- **委托签发侧的有界性（F-14 / GAP-35，失效开放）**：`issue_delegation` 直接把 `expires_at` 写成 `now + ttl`，而校验侧把 `expires_at == 0` 当作「永不过期」哨兵。于是三种平凡输入都能签出**永久委托**：`now=0, ttl=0`、`now=5, ttl=-5`（负 ttl 精确抵消 now，更隐蔽）、`now=-5, ttl=5`。断言侧早在 0.8.x 就有 `ttl <= 0 → CredentialDenied`，两侧守卫不对称——驳回意见修的是「范围放大」，这一类是「时间放大」，同属「缺省值等于放行」。
- 修法不加 `raise`（0.x 内不改公开签名）：**算不出正的有效期 ⇒ 按已过期签发**（`ttl <= 0` 或 `now + ttl == 0` 时取 `now - 1`），失败方向始终是 fail-closed。

### Docs

- **数字口径的扫描面补上落地页**：`docs/index.html` 此前不在 DG2–DG5/DG12 的扫描范围内，只有 `check_pages.mjs` 顺带比了三个数。纳入后首跑抓到落地页停在 `384` / `339 × 3` / `90 / 90` / `96.7%` 四组旧值，覆盖率段落里的 `registry/assertion.mbt` 还写着 92.4%（现口径 94.8%），门禁命令示例漏了 `--warn-list +73`。
- DG12 补「变异测试（N 点）」写法：首跑抓到 `docs/TEST_REPORT.md` 的 §3 标题仍写「85 点」——比当时实际少 5 个，已挂五个版本。
- 两条新检查各做负例（写坏 `388 例插桩` → DG2 报红；CI 步骤名/脚本调用回退 → DG16/DG19 报红），复原即绿。

### Tests

- 新增 4 例黑盒用例：`now=0, ttl=0`（哨兵碰撞）、`now=100, ttl=0`（零寿命，**不落在哨兵上也要立即过期**）、`now=5, ttl=-5`（负 ttl 抵消 now）、`now=-5, ttl=5`（负 now 凑 0）。每例同时断言 `expires_at` 取值与链校验判 `DelegationExpired`。native **388/388**、便携 **343/343**。<!-- metrics:history 0.10.0 -->
- 变异矩阵 90 → **94 点**（M91 守卫移除 / M92 哨兵碰撞不修正 / M93 边界收紧成 `ttl < 0` / M94 哨兵分支取 `now` 而非 `now - 1`），**94/94 KILLED、survived 0**。<!-- metrics:history 0.10.0 -->
- 这里有个值得记的坑：初版 M91/M93 是**等价变异**（内层哨兵修正已覆盖 `ttl = 0`），矩阵报 SURVIVED 才发现用例漏了 `now ≠ 0, ttl = 0` 这一支——由「变异存活」反推出「用例缺口」正是变异测试该干的事，补例后四条全部被杀死。

## [0.9.9] - 2026-12-15

> 已发布：2026-12-15 上架 mooncakes.io（`walkzzz/gbz185.mbt@0.9.9`），tag `v0.9.9`。

### Docs

- **把门禁的扫描范围从 Markdown 扩到 CI 定义**（代码与测试零变更）：
  - DG16 门禁范围自洽现在同时扫 `.github/workflows/*.yml`。首跑立刻抓到 `ci.yml` 的步骤名仍写着「DG1–DG8」——评审打开 CI 日志第一眼看到的就是这行，而它已经在仓库里挂了十个版本。
  - DG19 CI 覆盖本地门禁：`ci.yml` 必须调用四个本地门禁脚本（docs / pages / licensing / license_banner）。首跑抓到 `license_banner.mjs --check docs/playground.js` 本地一直在跑、**CI 从未调用**——这类「本地绿、CI 不跑」的门禁等于不存在。
- `ci.yml` 的 `check` 任务补上「License banner present in shipped assets」一步，门禁由「本地习惯」变成「合并前强制」。
- 两条新行为各做负例：把 CI 步骤名改回旧范围 → DG16 报红；删掉 CI 里的 `license_banner` 调用 → DG19 报红。复原即绿。
- DG 范围与条数同步到 DG1–DG20（`README`、`docs/README.md`、`doc-governance` §8/§9、`AGENTS.md`、回应信、自查表、申报书、审计报告）。

### Tests

- 代码与测试零变更：native 384/384、便携 339/339、变异 90/90 KILLED、核心覆盖 2370/2450 = 96.7% 与 0.9.8 一致；CI 多出的一步是 JS 脚本自检，不影响编译产物。

## [0.9.8] - 2026-12-15

> 已发布：2026-12-15 上架 mooncakes.io（`walkzzz/gbz185.mbt@0.9.8`），tag `v0.9.8`。

### Docs

- **继续审门禁本身：把「门禁的数量」和「门禁清单本身」也纳入检查**（代码与测试零变更）：
  - DG17 门禁条数散文：DG16 只认「DG1–DGn」这种范围写法，拦不住「18 条可执行门禁」这种计数写法——上一轮升到 16 条时正文仍写 15 条，是手工找出来改的。现在条数与范围共用同一事实源（脚本实测条数）。
  - DG18 规则清单完备：`docs/doc-governance.md` §8 的门禁表必须与脚本实现逐条对应，缺行（实现了但读者查不到，DG15 曾如此）与虚行（表里有但代码没有）都报。
- **规则实现里踩到的两个坑，都按「不留假阳性」处理**：DG18 首版用 `\s*` 解析表格行，`\s` 会吃换行导致跨行拼出假编号；改用 `[^\S\n]*` 并改为捕获组取号（用 `replace` 剥字符会把 `DG15` 剥成 `G15`）。
- 两条新规则均做负例：把「18 条」改回「16 条」→ DG17 报红；删掉 §8 的 DG17 行 → DG18 报红（「已实现但未入门禁表」）。复原即绿。
- DG 范围与条数同步到 DG1–DG20：`README`、`docs/README.md`、`doc-governance`（§8 补 DG15–DG18 四行、§9 改为 18 条）、`AGENTS.md`、回应信、自查表、申报书、审计报告。

### Tests

- 代码与测试零变更：native 384/384、便携 339/339、变异 90/90 KILLED、核心覆盖 2370/2450 = 96.7% 与 0.9.7 一致。

## [0.9.7] - 2026-12-15

> 已发布：2026-12-15 上架 mooncakes.io（`walkzzz/gbz185.mbt@0.9.7`），tag `v0.9.7`。

### Docs

- **门禁自检：给「描述数字的方式」本身加门禁**（代码与测试零变更）：
  - DG15 缺陷计数：范围式「N 项缺陷（F-a~F-b）」的 N 必须等于范围长度（`b-a+1`）；不带宽度的「N 项缺陷」必须等于新增的 `metrics.defects.total`。首跑抓到 `docs/review-checklist-202612.md` 一处计数漏标范围、语义悬空。
  - DG16 门禁范围自洽：「门禁 DG1–DGn」是对门禁自身的断言，此前没有任何检查。`docs/README.md` 的索引把「到 8 条」的旧范围挂了七个版本，`doc-governance` 与 `submission` 也各有一处停在旧范围；现在以 `scripts/check_docs.mjs` 实测的最大编号为唯一事实源，首跑清出 **16 处**过期范围声称。
- **`docs/metrics.json` 新增 `defects` 块**（`total` / `ledger` / `note`）：13 项审计缺陷的条数第一次有了单一事实源，新增缺陷须先登记进 `docs/test-audit-20261214.md` 台账再改这个数。
- **修掉 `docs/roadmap.md` 自身的版本错位**：0.9.4 的小节标题曾写成 0.9.6（与真正的 0.9.6 小节重名）、0.9.2 排在 0.9.1 之前、0.9.5 整节缺失；现已按 0.9.7 → 0.9.0 降序重排。
- **规则自身也做了负例**：把「9 项缺陷（F-05~F-13）」写成 8 项、把台账总数写成 15 项、把门禁范围写成「到 12 条」，门禁分别报红，复原即绿。
- DG 范围声称与规则清单同步到 DG1–DG20：`README`、`docs/README.md`、`docs/doc-governance.md`（§8 表格 + §9 条数）、`AGENTS.md`、回应信、自查表、审计报告。

### Tests

- 代码与测试零变更：native 384/384、便携 339/339、变异 90/90 KILLED、核心覆盖 2370/2450 = 96.7% 与 0.9.6 一致。

## [0.9.6] - 2026-12-15

> 已发布：2026-12-15 上架 mooncakes.io（`walkzzz/gbz185.mbt@0.9.6`），tag `v0.9.6`。

### Docs

- **门禁再补两条，专治「文档教人跑错的命令 / 指向不存在的文件」**：
  - DG13 代码路径引用可达：文档里写成路径的 `registry/*.mbt`、`scripts/*.mjs`、`tests/*` 之类（含代码块里未加反引号的），首段是真实目录时文件必须存在。首跑校验 84 处引用——其中暴露了 DG13 自身的扩展名截断误报（`mutation_test.mbtx` 被截成 `.mbt`），已按「长扩展名在前 + 两侧反引号」修正，避免用假阳性换假安心。
  - DG14 门禁命令口径：文档里的 `moon check ... --deny-warn` 必须带 `--warn-list +73`，否则读者本机全绿、CI 红在同一份代码（0.9.2 的 run #100 即此因）。全仓 26 处旧写法统一补齐，`CONTRIBUTING.md` 一条也改了。
- 数字检查范围与规则清单同步：`docs/doc-governance.md`、`README`、`AGENTS` 的「DG1–DG12」全部更新为「DG1–DG14」。
- 两条新规则均做负例验证（把 `scripts/check_docs.mjs` 写成 `check_doc.mjs`、把命令里的 `--warn-list +73` 删掉，门禁均报红）。

### Tests

- 代码与测试零变更：native 384/384、便携 339/339、变异 90/90 KILLED、核心覆盖 2370/2450 = 96.7% 与 0.9.5 一致。
## [0.9.5] - 2026-12-15

> 已发布：2026-12-15 上架 mooncakes.io（`walkzzz/gbz185.mbt@0.9.5`），tag `v0.9.5`。

### Docs

- **文档门禁从 DG1–DG9 扩到 DG1–DG12**，把三类此前「写了没人查」的漂移变成可复验断言：
  - DG10：`> 状态：【现行 · X】` 的 X、README 若写死的安装版本、活文档里的 `latest_version=X` 必须等于 `metrics.version`；
  - DG11：`CHANGELOG.md` 顶部小节必须等于 `metrics.version`（发版必须留条目）；
  - DG12：变异点数的散文写法（「X 个变异点」「变异矩阵（X 点）」）必须等于 `metrics.mutation.total`。
- **数字检查范围扩到根目录文档**：`README` / `AGENTS` / `CONTRIBUTING` / `SECURITY` / `CODE_OF_CONDUCT` / `THIRD_PARTY_NOTICES` / `aip/aip.mbt.md` 与 `docs/licenses/` 一并入检（CHANGELOG 只受 DG11 约束，历史数字不被误判）。
- 修掉四处实际漂移：`docs/licenses/README.md` 状态抬头停在 0.8.0；`AGENTS.md` 把变异点数写成 29；`docs/test-audit-20261214.md` 两处轮次数字缺历史标记；`docs/known-gaps.md` 的 `latest_version=0.8.2` 缺历史标记。
- 五条新规则均做了负例验证（故意写坏 → 门禁报红 → 复原），不是「加规则但不生效」。

### Tests

- 代码与测试零变更：native 384/384、便携 339/339、变异 90/90 KILLED、核心覆盖 2370/2450 = 96.7% 与 0.9.4 一致。
## [0.9.4] - 2026-12-15

> 已发布：2026-12-15 上架 mooncakes.io（`walkzzz/gbz185.mbt@0.9.4`），tag `v0.9.4`。

### Tests

- **补测「拒绝臂」而不是只补正例**：按覆盖率逐行清点，把 registry 里长期只在纸面上存在的拒绝分支逐个打到，新增 7 例：
  - `check_assertion` 对未注册主体判 `UnknownSubject`（M89）；
  - `authorize_session` 对未注册主体直接抛 `UnknownAgent`，不退化为 `false`（M88）；
  - `lock` / `renew` / `authenticate` 对已吊销主体判 `NotActive`，对未知主体判 `UnknownAgent`（M86/M87）；
  - 委托跳「字段与 claims 自洽但验签失败」判 `DelegationBadSignature`；
  - 审计链「截尾不留痕」（entries 被删、链头未回退）必须被 `first_tampered` 发现（M90）。
- native 377 → **384**，便携 332 → **339**（js / wasm / wasm-gc 同值）。

### Security

- 审计链截尾检测（`AuditChain::first_tampered` 的 head/prev 对比）此前从未被测试触发——这类「防御代码存在但没人证明它活着」的臂，与没有代码等价。现已由用例与 M90 双向锁死。

### Docs

- 变异矩阵 85 → **90** 点（新增 M86–M90，全 KILLED）；核心覆盖 2359/2450 = 96.3% → **2370/2450 = 96.7%**（`registry/registry.mbt` 471/495 = 95.2%）。

## [0.9.3] - 2026-12-15

> 已发布：2026-12-15 上架 mooncakes.io（`walkzzz/gbz185.mbt@0.9.3`），tag `v0.9.3`。

### Fixed

- `registry/delegation_test.mbt`：测试里的 `r is Err(@registry.DelegationExpired)` 去掉包内冗余的 `@registry.` 限定。CI 的 `moon check --target all --warn-list +73 --deny-warn` 把 `unnecessary_annotation` 判为错误，而本地门禁未开 `+73`，导致 0.9.2 推送后 CI run #100 的 check job 失败（其余 10 项绿）。
- 协议行为与 0.9.2 完全一致：仅测试文件一行注解，无 API、无语义变更；native 377/377、便携 332×3、变异 85/85、核心覆盖 2359/2450 = 96.3% 全部不变。

### Docs

- `AGENTS.md` 的 check 门禁命令改为与 CI 完全一致（含 `--warn-list +73`），避免同类「本地绿、CI 红」；
- 版本、回应信、自查表、申报书同步到 0.9.3。

## [0.9.2] - 2026-12-15

> 已发布：2026-12-15 上架 mooncakes.io（`walkzzz/gbz185.mbt@0.9.2`），tag `v0.9.2`。

### Security

- **时钟缺省不得等价于「永不过期」**（F-13，三处同源）：`now~` 的默认值是 0，调用方漏传时
  `now - skew > expires_at` 恒假，带有效期的对象全部放行——过期检查被静默关闭。三处改为 fail-closed：
  - `registry/assertion.mbt`：断言带有效期而 `now <= 0` → `Expired`；
  - `registry/delegation.mbt`：委托跳带有效期而 `now <= 0` → `DelegationExpired`；
  - `aip/auth.mbt`：`is_granted` 对「带到期时刻」的授权在无时钟时返回 `false`（不带到期的授权不受影响）。
- 新增 3 例（断言 / 委托链 / 会话授权）与变异点 M83–M85；native 374 → 377，便携 329 → 332。

### Docs

- `test-audit` 新增 §14「失效开放面全扫」：把每个判定点在「输入缺失时判什么」摊开，区分协议语义、部署策略与真实缺陷；
- 回应信、自查表、申报书、TEST_REPORT 同步到 377/332/2359-2450/85 与 F-13。

## [0.9.1] - 2026-12-15

> 已发布：2026-12-15 上架 mooncakes.io（`walkzzz/gbz185.mbt@0.9.1`），tag `v0.9.1`。代码零改动，只扩变异矩阵与同步文档。

### Changed

- **变异矩阵扩容（GAP-29 收窄）**：`scripts/mutation_test.mbtx` 纳入 `tooling/toolcall.mbt`、`wire/helpers.mbt`，
  覆盖源文件 25 → 28；新增 M73–M82 共 10 点：
  - wire：`reject_fractional` 整值性守卫、必需字符串数组缺失即报错、可选对象非对象即报错；
  - `aip/auth`：会话授权范围门禁、`revoke` 生效、到期判定；
  - `tooling/toolcall`：表 1 输出参数完备性、表 4 `validate` 判定、未知 `requestType` 拒绝、表 5 输入形状。
- 实测 **82/82 KILLED、survived=0**；10 个新点全部由既有用例杀死，测试计数不变（native 374 / portable 329）。

### Docs

- 全部活文档数字同步到 82 点；`TEST_REPORT` §3 补齐 M73–M82 行；`known-gaps` GAP-29 改写为「0.9.1 收窄」，
  并列出仍未覆盖的边界（编解码其余臂、`wire/errors.mbt`、`sm/` 常量时间、工具表其余约束）。

## [0.9.0] - 2026-12-14

> 已发布：2026-12-14 上架 mooncakes.io（`walkzzz/gbz185.mbt@0.9.0`），tag `v0.9.0`。驳回意见的同一方向（授权与委托链不得放行超出已授范围）从**范围代数**延伸到**签名主体**。

### Security

- **新增委托链每跳公钥绑定**：`registry/delegation.mbt` 新增 `DelegationKeyRing` trait 与 `verify_delegation_chain_bound`。
  旧路径只接受一个 `&AssertionSigner` 验所有跳，等价「一把钥匙验全链」——持有该密钥的一方可以替任意主体签发委托，
  库内无法判定「这一跳是谁签的」。新路径逐跳按 `delegator` 的 URN 取验签器：
  `Some(true)` 通过、`Some(false)` 判 `DelegationBadSignature`、`None`（调用方没有该主体的可信密钥）判新增的
  `UnknownDelegator`。缺钥不放行，是 fail-closed。
- 旧 `verify_delegation_chain` 保留为兼容路径（语义边界：单钥验全链，不做主体绑定），`security.md` 与 known-gaps GAP-31 写明。

### CI

- 托管 macOS runner 自 12-14 起连续两轮未分配（job 15 分钟后被取消、`steps` 空），且 `continue-on-error`
  不能豁免 `cancelled`，两次把整条 run 染红。#95 曾用 job 级 `if` 过滤 matrix 腿，被 GitHub 判为非法工作流
  （0 job），已改结构：matrix 收缩为 `ubuntu-latest` + `windows-latest`（阻断），macOS 拆为独立
  `test-native-macos`（`workflow_dispatch` 按需、非阻断）。对应 run #96 `success`（10 绿 + macOS skipped），
  边界记入 `known-gaps` GAP-34。

### Tests

- `registry/delegation_test.mbt` 增补「每跳按 delegator 绑定密钥」用例：正例（root 用 A、mid 用 B）、
  伪造例（mid 用 root 的钥匙签——旧 API 放行、绑定后必须拒）、缺钥例（`UnknownDelegator`）、
  以及绑定后范围收窄仍生效；native 374/374、portable 329/329。
- 覆盖率：核心 2353/2444 = 96.3%；`registry/delegation.mbt` 由 26/32 升到 45/52。

### Gates

- 变异矩阵 70 → 72：**M71** 缺钥分支降级为放行（`None => Ok(())`）、**M72** 每跳绑定塌缩为根钥
  （`keys.verify_hop(root, …)`）——两条均 KILLED，72/72 全击杀。

## [0.8.3] - 2026-12-14

> 已发布：2026-12-14 上架 mooncakes.io（`walkzzz/gbz185.mbt@0.8.3`），tag `v0.8.3`。**代码与 0.8.2 完全相同**，本版只同步受审材料与门禁——制品是整棵源码树打包，包含 `docs/`，不升版会让「制品内文档」停在旧版回应。

### Docs

- `response-to-committee-202612.md` 重写：以 2026-12-14 驳回（`scope.mbt` 通配越权）为主线，含行为对照表、13 条负例、F-05~F-12；12-11 的凭证占位驳回压缩为历史背景。
- `submission-202612.md` §2 新增「最新一条：2026-12-14 初审驳回」，自查表新增「零、驳回意见 0」。
- 数字口径对齐 `metrics.json`：`TEST_REPORT.md` 的 0.8.2 覆盖口径、落地页括号内分子分母、审计报告落地页数字（2337/2427 = 96.3%、120/130 = 92.3%、373/328、70/70）。

### Gates

- 文档门禁新增 **DG4b**（紧跟「覆盖」的大分母裸分数必须等于 `metrics.coverage`）与 **DG9**（history 标记行不得自述「当前/现行/最新」），堵住「用历史豁免盖住过期数字」这一洞；两条规则均以「造缺陷 → 门禁变红 → 还原」自测。
- `AGENTS.md` 同步 DG1–DG9 与页面项数 163。

## [0.8.2] - 2026-12-14

> 已发布：2026-12-14 上架 mooncakes.io（`walkzzz/gbz185.mbt@0.8.2`），tag `v0.8.2`；触发来源为十二月黑客松初审驳回意见。

### Docs & Gates（复审收口，2026-12-14）

- 文档门禁新增 **DG4b**（紧跟「覆盖」的大分母裸分数必须等于 `metrics.coverage`）与 **DG9**（带 history 标记的行不得自述「当前/现行/最新」口径），用于堵住「用历史豁免盖住过期数字」这一洞；两条规则均以「造缺陷 → 门禁变红 → 还原」自测。
- `TEST_REPORT.md` 的 0.8.2 覆盖口径、落地页括号内分子分母、审计报告落地页数字与 metrics 对齐（2337/2427 = 96.3%、120/130 = 92.3%、373/328、70/70）。
- `response-to-committee-202612.md` 重写：以 2026-12-14 驳回（`scope.mbt` 通配越权）为主线，前一轮驳回压缩为历史背景，F-05~F-12 成表，CI/制品状态更新为 `be8cdfe` / `build_status=success`。

### Security

- **修复授权范围通配越权**：`registry/scope.mbt` 的 `scope_subset` 原先把子集合里的 `"*"`
  直接跳过，使「请求全部权限」在只授予 `cap:read` 时也判定通过。现在 `"*"` 按 fail-closed
  处理——子集合含 `"*"` 时，父集合必须也显式含 `"*"`。影响面为断言校验（`check_assertion`）、
  会话授权（`authorize_session`）与委托链收窄（`verify_delegation_chain`）三处。
- **行为变化（迁移提示）**：依赖旧行为「请求 `"*"` 可被任意具名授权放行」的调用方，需要把
  授予侧改为显式 `["*"]`；具名请求 + 具名授予、具名请求 + 通配授予均不受影响。
- **修复时钟容忍窗口内的断言重放**：`authorize_session` 先 `purge_nonces(now)`，而校验判据是
  `now - skew <= expires_at`，于是过期但仍在容忍窗口内的已用 nonce 被提前清掉，同一断言在
  `[exp, exp+skew]` 内可无限重放。`purge_nonces` 现接受 `skew~` 并按 `expires_at < now - skew`
  清理；手工调用清理逻辑必须传入「本服务会接受的最大容忍值」。
- **修复注销后重新注册使旧断言复活**：`unregister` 只删条目，重注册的 `auth_epoch` 又从 0 起算，
  旧断言（epoch 0）因世代相等而重新可用。注册表现在维护 `epoch_floor`，`unregister` 把它抬到
  `last_epoch + 1`（饱和于 `2147483647`），新注册一律使用该下限。
- **修复校验器主体未二次校验**：`register` / `update` / `renew` / `authenticate` 原先只判
  「校验器返回了结论」，宽松实现返回 `Some(别人主体)` 即被放行。四处统一改走
  `verified_subject`（`Some(v)` 且 `v.subject_urn() == urn`），与 `issue_assertion` 的双保险对齐。
- **修复「更新可擦除凭证绑定」**：`update` 原先接受不带 `cai_ref` 的节点并把条目的凭证绑定清空，
  之后 `renew` 走「无绑定」分支，**不需要任何凭证即可续期**。现在已有绑定而新节点未携带凭证时
  判 `CredentialDenied`（fail-closed），绑定只能换、不能擦。
- **`epoch_floor` 改为逐 URN 墓碑**：原实现是注册表级单值，注销任一主体都会抬高所有后续注册的世代，且饱和到 `2147483647` 后整个注册表的新条目无法鉴权。现改为 `epoch_tombstones: Map[String, Int32]`，`unregister` 只写本 URN，别的主体不受影响（语义不变的安全性质：同一 URN 世代不重复）。
- **`register` 增 `require_credential~` 开关**：为 `true` 时未携带 `cai_ref` 的节点直接 `CredentialDenied`，把「必须有过程凭证」变成部署可强制的策略；默认 `false` 保持向后兼容。
- **`verify_delegation_chain` 增 `root_scope~`**：调用方给出「根自身授权范围」时，首跳必须是它的子集，用于挡住「自封根」（库本身不知道 root 真实持有什么）；不传则维持原有「链路内部一致性」校验。
- **`json_int64_field` / `json_optional_int64` 拒绝非整值**：JSON 的 `1.9` 原先被 `to_int64()` 静默截断为 `1`，现在 `|n| ≤ 2^53` 内抛 `BadType(key, "integer")`；超出部分精度由 `verify.in_js_safe_domain` 负责。**行为变化**：对端若用小数表示整型字段（如 `"seq": 1.5`）将从「静默接受」变为「字段级拒绝」。

### Added

- 授权范围回归：`registry/scope_test.mbt`、`registry/scope_algebra_test.mbt`（小宇宙 16 子集
  两两 256 组 + 三元 4096 组穷举）、`registry/delegation_test.mbt` 父子 256 组矩阵、
  `registry/assertion_scope_test.mbt` 授予×请求 256 组组合。
- 变异点 **M68**：把「请求侧 `"*"` 被跳过」重新注入，专防本缺陷回归。
- `docs/test-audit-20261214.md`：按《测试系统理论》四层模型 / 双环 / 状态向量 / 七定律的
  授权链路审计报告（含缺陷与盲区台账）。

### Fixed

- **变异门禁假绿**：core 新版 `String::split` 返回 `Iter[StringView]`，替换器里的
  `.length()` 会消费迭代器，替换结果变成空串；文件被清空导致编译失败，却被记成 KILLED。
  现改为 `to_array()` 后判长度、按 CRLF 归一化多行模式串、替换结果为空即判 HARNESS-ERROR。
  M21 / M63 由此从长期 NOT-APPLIED 转为真实执行。
- **两处测试盲区**：M42（nonce 不前进）与 M66（签发侧凭证主体绑定关闭）此前存活；新增
  「同一主体连续签发两枚断言 nonce 必须前进且均可用」与「校验器回答另一主体必须
  `CredentialDenied`」两条用例后转杀。

## [0.8.1] - 2026-12-11

> 发布：2026-12-11 已上架 mooncakes.io（`walkzzz/gbz185.mbt@0.8.1`）。0.8.0 版本号已被占用（`moon publish` 返回 409），故以补丁版本重发；打包校验、解包 `moon check` 通过，服务器返回 200；tag `v0.8.1`。

### Added

- `examples/x509_anchor/chain.mbt`：CA → 叶**两段链**。`mooncred@0.9.0` 没有「CA 私钥签发叶证书」的 API，
  但 `mooncrypt/asn1` 的 DER 编码与 `x509` 的 `signature_algorithm` / `signature_value` / `Spki::encode`
  都是公开的，于是手组 TBS（`explicit(0)` 版本号、序列号、签名算法、issuer、有效期、subject、SPKI）后交 CA 私钥签名。
  CA 根带 BasicConstraints `cA=TRUE`；`demo_run` 的锚集合只放 CA 根，凭证必须自己走通链验（GAP-28 关闭）。
- `scripts/coverage.mjs`：逐包跑 `moon coverage report -f full_summary` 后求和，按 sha256 去重
  `.internal_test` / `.whitebox_test` 副本；支持 `--all` / `--json` / `--run` / `--write-metrics`（GAP-19 绕开）。

### Fixed

- 文档口径漂移：`verify/` 的证明义务自 0.6.0 起已是 **29/29**（CI `moon prove` 全绿），文档仍写「20 条已证、
  9 条待 CI」（GAP-16）；覆盖率漏计 native-only 的 `signer` 包（2261/2349 → **2305/2400 = 96.0%**）；
  `sm` 的自述从「纯 MoonBit 自实现」改为**薄包装 `cc06b/mooncry`**（GAP-20）。

## [0.8.0] - 2026-12-11

> 发布：2026-12-11 已上架 mooncakes.io（`walkzzz/gbz185.mbt@0.8.0`）。`moon publish` 的打包校验、解包后 `moon check` 均通过，服务器返回 200；tag `v0.8.0` 对应提交 `848735e`。

### Changed（破坏性）

- **`CAIVerifier` 不再返回布尔放行**：`verify(cai_ref: String) -> Bool` →
  `verify(cai_ref: String, subject_urn: String) -> CredentialVerdict?`。
  校验器必须回答「这份凭证证明了谁」：`CredentialVerdict{subject_urn, issuer_urn, fingerprint}`
  （`issuer_urn` / `fingerprint` 可空）。`register` / `update` / `renew` / `authenticate` /
  `issue_assertion` 五处都按本条目 URN 校验，主体不符一律拒绝。
- `issue_assertion` 校验器返回的主体与 `urn` 不一致时视同校验失败（`CredentialDenied` +
  `AuthenticationDenied`），即使校验器实现宽松也无法为别的身份签发。
- 断言规范串新增 `gbz185.3/assertion@4`：凭证指纹非空时在 `chal` 后追加 `cred=` 行并进签名，
  断言与**签发时通过校验的那一份**过程凭证绑定。`claims_version()` 返回 1/2/3/4。
- `check_assertion` / `authorize_session` / `diagnose_assertion` 新增 `credential~`：
  断言带指纹而本次出示的凭证不同则 `CredentialMismatch`（fail-closed）。

### Fixed

- `examples/x509_anchor`：`XaAccept::verify(_) -> true` 占位校验器删除，改为
  `X509CredentialVerifier`（mooncred 验链 → 叶证书 CN == 主体 → 返回主体/签发者/SM3 指纹）；
  `demo_run` 的断言 `iss` 取自凭证 issuer，不再硬编码；新增「换凭证 → `CredentialMismatch`」
  与「过期 / 非 PEM / 锚外 → 拒绝」负例。
- `examples/sm2_assertion`、`examples/echo_demo_lib`：校验器同口径（CN 绑定 + 指纹），
  演示输出打印 `Assertion credential: SM3(cai_ref)=…`；修正原测试拿 `urn:agent:walkzzz:demo`
  的证书签发 `urn:agent:sm2` 断言却通过的问题。

### Tests

- native **351/351**、js/wasm/wasm-gc 各 **311/311**、四目标 `--deny-warn` 零警告。
- 变异 **67/67 KILLED**（新增 M66 凭证主体绑定关闭、M67 断言凭证指纹校验关闭；M10 的
  `old_sub` 随契约更新），`survived=0`，基线自动还原。
- 核心包行覆盖 **2261/2349 = 96.3%**（显式 trace；整仓 `-f summary` 复现 GAP-19，见台账）。

### Docs

- 新增 `docs/mvp-credential-chain.md`：驳回三点逐条对应 + 复验命令 + 演示输出 + 边界（GAP-28）。
- 新增文档治理：`docs/metrics.json`（单一事实源）、`docs/README.md`（索引与读序）、`docs/doc-governance.md`（分层/双环/七定律/DG1–DG8）、`scripts/check_docs.mjs`（可执行门禁，已接入 CI 与 PR 模板）。
- 全部 `docs/` 文档加状态抬头（现行 / 快照 + 版本）；12 份过期文档降级为快照，历史数字改带 `metrics:history` 标记。
- README 徽章与正文数字对齐到 0.8.0（native 351、变异 67、覆盖率核心包 96.3%），中英文口径统一。
- 根目录清理：100 个会话临时产物移入 `.scratch/2026-12/`（已 gitignore）；首轮页面测试报告归档到 `docs/archive/`。

## [0.7.3] - 2026-12-10

### Added

- `examples/tls_loopback`：三条 TLS 错误路径用例 —— 对端不是 TLS（纯 TCP 回 400 后关闭，握手失败）、对端握手后直接关闭（不发 close_notify）、对端收帧不读就硬关（RST/FIN 收敛）。

### Fixed

- `examples/tls_loopback` 夹具竞态：`moon test` 并行跑同一文件的多个用例时共写同一对 PEM 文件，
  读方可能读到半写文件导致服务端握手失败、客户端永久等握手（CI 上表现为 job 挂住）。
  改为每个用例独立文件名（`lo_cert(tag)` / `lo_key(tag)`），并给客户端握手加 8s 硬超时。
### Changed

- `transport_async/mtls.mbt` 行覆盖 **23/33 → 30/33**：`tls.shutdown` 与 `write`/`read` 失败臂、`recv` 的 `None => None` 分支、`close()` 与 `shutdown()` 的 catch 臂均由真实 TLS 失败路径命中。
- 全仓 native 行覆盖 **2428/2891 = 84.0% → 2439/2895 = 84.2%**（排除 `playground` 后 92.4%）；native 测试 **349 → 352**（Windows 348 → 349，握手类用例进 `#cfg(not(platform="windows"))`）。

### Tests

- Linux native **352/352**、Windows native **349/349**、js/wasm/wasm-gc 各 **311**；变异矩阵维持 **65/65 KILLED**（错误臂不改变可选变异点）。
- `docs/review-checklist-202612.md`：新增「驳回意见 → 整改 → 代码位置 → 复现命令 → 证据」自查表。

## [0.7.2] - 2026-12-10

### Added

- `transport_async/transport_e2e_test.mbt`：`async test` 块（新工具链支持）驱动 `TcpChannel`
  做真实 TCP 回环 —— 帧往返、对端不发帧直接 close → `None`、非法地址报错，3 条。
  这填掉了「`async fn` 内的行在旧测试块里无法执行」造成的采集空洞。
- `examples/tls_loopback`：TLS 回环端到端示例包。用 `mooncred` 生成自签 P-256 证书 PEM，
  起本地 TLS 服务端，驱动 `TlsTcpChannel::connect_tls` → `send_env`/`recv_env` →
  `peer_cert_fingerprint`（SHA-256 hex 64 字符）→ 优雅关闭，3 条 `async test`
  （Windows 下跳过握手用例，见 Changed）。

### Fixed

- `TlsTcpChannel::close` 是硬关闭：最后一帧若还在 TLS 写缓冲里会被丢弃，对端 `recv_env` 永久阻塞
  （0.7.2 用 TLS 回环复现）。新增 `TlsTcpChannel::shutdown`（先 `Tls::shutdown` 刷出 close_notify 再释放），
  文档标注「发完最后一帧就断开」应走 `shutdown`。

### Changed

- Windows 的 `moonbitlang/async/tls` 走 schannel 后端，服务端只接受 PKCS#12（`pfx_file~`），
  本仓不落盘私钥容器，故 TLS 回环的握手用例用 `#cfg(not(platform="windows"))` 限定；
  Windows 只跑地址解析与连接失败两条错误路径。CI 的 ubuntu/macos 任务覆盖握手。

### Tests / Quality

- native 343 → **349**（Windows 348，差 1 为跳过的 TLS 握手用例）；js / wasm / wasm-gc 仍 311×3。
- 覆盖率（Ubuntu 24.04，与 CI runner 同构）：2371/2862 = 82.8% → **2428/2891 = 84.0%**；
  排除 `playground` 后 **2428/2635 = 92.1%**（旧口径还要排除 `transport_async`，0.7.2 起不再需要）。
  `transport_async/mtls.mbt` 0/29 → **23/33**、`transport_async/transport.mbt` 13/53 → **28/53**、
  `examples/tls_loopback` **19/25**。

## [0.7.1] - 2026-12-10

### Added

- `registry/challenge.mbt`：挑战**签发侧**入库。`trait ChallengeSource` 注入随机材料（库不内置 CSPRNG），
  `ChallengeBook::issue` 生成 `chal:<hex>-<seq>`，`consume` 一次性消耗 + 过期 + 会话绑定三重校验，
  `purge` 回收过期项，`len` / `issued_count` / `consumed_count` 可观测；
  `ChallengeRejection` 三值：`ChallengeUnknown` / `ChallengeExpired` / `ChallengeSessionMismatch`。
- `examples/x509_anchor`：用 `moonbitstack/mooncred` 真生成并验证 X.509 自签根证书（P-256，
  `moonseed::Replay` 确定性种子），`x509::verify` 验链后把证书 CN（`urn:agent:root:ca`）注入
  `check_assertion(trusted_issuers~)`，并以 `urn:agent:root:other` 复现 `UntrustedIssuer`。

### Changed

- `examples/echo_demo` 拆分为 `examples/echo_demo_lib`（`pub fn run()`，库）+ `examples/echo_demo`
  （仅 `fn main` 的薄壳），消除可执行主包在插桩构建下重复 file id 的覆盖率冲突（GAP-19）。
- `moon.mod` 引入 `moonbitstack/mooncred@0.9.0`（含 `moonseed@0.2.2`、`mooncrypt@0.5.3` 传递依赖），
  仅被 `examples/x509_anchor`（native-only）使用，核心库依赖面不变。

### Tests / Quality

- 新增 `registry/challenge_test.mbt` 5 条（一次性、会话绑定、过期与清理、序号唯一、未知值）；
  `examples/x509_anchor/anchor_test.mbt` 2 条（链验通过/过期拒绝、信任锚命中与未命中）。
- 变异矩阵 62 → **65**（M63 挑战成功后不删除 / M64 TTL 不检 / M65 会话绑定不检）。

## [0.7.0] - 2026-12-10

### Added

- **授权范围（185.3 §9.1 c)4)、§9.2 b)3)）**：`AuthAssertion` 携带 `scope: Array[String]`，规范串升 `gbz185.3/assertion@3`（在 `@2` 的 `iss`/`aud` 之后追加 `scope=`/`chal=` 两行，仍以 `result=success` 结尾）；`scope_covers` / `scope_subset` / `scope_text`（`registry/scope.mbt`）做集合判定，`"*"` 为全量；`check_assertion(scope~)` 越界返回 `ScopeDenied`。
- **委托链（§9.1 c)5)、§9.2 b)4)）**：`registry/delegation.mbt` —— `issue_delegation`（逐跳签名覆盖 `delegator/delegatee/scope/iat/exp`）+ `verify_delegation_chain`（根匹配 / 链路连续 / 逐跳验签与自洽 / 时效 / 范围只能收窄），成功返回有效范围，失败返回 `DelegationRejection` 六种原因（`RootMismatch`、`BrokenChain`、`DelegationBadSignature`、`DelegationExpired`、`ScopeEscalation`、`SubjectMismatch`）。
- **挑战-应答绑定（§9.2 a)2)）**：断言可绑定 `chal`，`check_assertion(challenge~)` 逐字比对，未提供或不匹配即 `ChallengeMismatch`（fail-closed，不允许"不声明就跳过"）。
- **信任锚（§9.2 b)1)）**：`check_assertion(trusted_issuers~)` —— 给出可信签发方集合时断言 `iss` 必须命中其一，否则 `UntrustedIssuer`。
- **审计日志防篡改（§7.2 c)）**：`registry/audit.mbt` 哈希链（`mac = H(prev ‖ seq ‖ body)`，创世锚固定），`first_tampered` 定位被改/换序位置，`head()` 可对外锚定；摘要以 `EventDigest` trait 注入，SM3 实现 `signer/Sm3EventDigest`（GB/T 32905 `abc` 向量对齐）。
- 测试新增 11 条：`registry/assertion_scope_test.mbt`（4）、`registry/audit_test.mbt`（3）、`registry/delegation_test.mbt`（4），另 `signer/sm3_digest_test.mbt`（1，native）。
- 变异矩阵新增 M56–M62（范围覆盖关闭 / 挑战绑定关闭 / 信任锚关闭 / 审计链重算关闭 / 委托范围单调性关闭 / 委托链路连续性关闭 / 委托时效关闭）。

### Changed

- `AssertionRejection` 9 → **12 种**（+ `UntrustedIssuer`、`ScopeDenied`、`ChallengeMismatch`）；`claims_version()` 返回 `1/2/3`。
- 测试总数：native 324 → **336**；js / wasm / wasm-gc 295 → **306**（差额 29 不变）。
- 变异：55 → **62 点，62/62 KILLED**。
- `examples/echo_demo` 断言改带 `scope=["cap:echo"]` 与 `challenge="chal:demo-1"`，新增 `Assertion scope` 与 `Audit chain` 两行输出（实测 `v3`、SM3 链头 16 位、`verify=true`）。
- `docs/known-gaps.md` GAP-21 / GAP-22 关闭；`docs/standard-conformance.md` §3/§8 对应条目由「不做/部分」改为「符合」，并记录 X.509 与挑战生成侧的归属。

### Notes

- 断言规范串三形态并存：无绑定 → `@1`（字节与 0.6.2 一致）；只带 `iss`/`aud` → `@2`（字节与 0.6.4 一致）；带 `scope`/`chal` → `@3`。旧调用方行为不变。
- 审计链不解决"整链被重写后重建"：需把 `head()` 周期性外锚到库外（时间戳/另一系统），属部署侧动作。
- X.509 证书链解析不在库内：MoonBit 生态已有 `moonbitstack/mooncred@0.9.0`（Apache-2.0；`x509::verify(chain, roots, now~, host?, policy~)` 实测可拉取，`roots::mozilla()` 自带 Mozilla CA 锚），部署层解析后把命中的 `iss` 注入 `trusted_issuers~` 即可；本库不引入该依赖，避免把 DER/ASN.1 解析耦合进 `registry` 的可移植面。

## [0.6.4] - 2026-12-10

### Added

- 断言规范串 `gbz185.3/assertion@2`：声明绑定字段时追加 `iss=` / `aud=`（位于 `aic` 之后）与末行 `result=success`（GB/Z 185.3 §9.2 b)3) 受众匹配、§9.2 c)2) 显式鉴别结果），两字段与结果都进签名范围。
- `AuthAssertion::issuer / audience / claims_version` getter；`issue_assertion` 新增 `issuer~` / `audience~`，`check_assertion` / `authorize_session` / `diagnose_assertion` 新增同名参数并 fail-closed 校验（断言自带绑定即必须显式声明且逐字相等）。
- `AssertionRejection` 增加 `IssuerMismatch` / `AudienceMismatch`（7 → 9 种拒绝原因）。
- `check_assertion` 增加字段/claims 自洽校验：用断言字段重算规范串并与签名覆盖串逐字比对，不一致即 `BadSignature`（堵住"字段被改、claims 未变仍验签通过"）。
- `docs/standard-conformance.md`：GB/Z 185.1–185.7 逐条（`应`/`宜`）符合性对照，含差距汇总。
- 测试：`registry/assertion_hardening_test.mbt` 增补 2 条（@2 绑定、@1 字节不变）+ `registry/assertion_selfcheck_wbtest.mbt` 1 条（白盒字段伪造）。
- 变异矩阵新增 M52–M55（绑定校验关闭 / 不升 @2 / 自洽校验关闭 / 鉴别结果值被改）。

### Changed

- 测试总数：native 321 → **336**；js / wasm / wasm-gc 292 → **306**（差额 29 不变）。
- 变异：51/51 → **55/55 KILLED**。
- `moon.mod` 0.6.3 → 0.6.4；`docs/index.html` 版本与徽章数字、`scripts/check_pages.mjs` 断言同步。
- `examples/echo_demo` 断言签发/授权改传 `issuer`/`audience`，新增输出 `Assertion binding: v2 iss=… aud=…`。
- `docs/assertion-spec-map.md`：规范串两形态、`iss`/`aud` 两行与"九种拒绝原因"同步。

### Notes

- 未声明 `iss`/`aud` 的调用方仍生成 `@1`，字节与 0.6.2 完全一致；`@2` 为推荐形态。

## [0.6.3] - 2026-12-10

### Added

- `aip/auth.mbt`：`SessionAuthorizer` 注入点 + `AuthorizedSessions`（`grant / revoke / is_granted / purge / count`）+ `AipSession::recv_authorized` —— 把 GB/Z 185.3 §9 的会话授权结论接到 185.6 收包路径上，未授权即拒收且不推进水位。
- `AipError::Authorization`（`AIP-6007`，错误域 `gbz185.3`）。
- `TokenRegistry::purge_nonces` / `nonce_count`：nonce 表按断言到期清理，表大小上界 = 未过期断言数。
- `TokenRegistry::epoch_exhausted`：`auth_epoch` 达 `Int32` 上限后饱和并 fail-closed（不再回绕）。
- `check_assertion` / `authorize_session` / `diagnose_assertion` 新增 `skew` 参数：时钟偏移容忍，只放宽过期判定且有上界。
- `examples/sm2_assertion/guarded_chain.mbt`：§9 断言结论 → aip 会话门禁端到端链路（授权前拒收 / 授权后放行 / 撤销即失效）。
- 测试：`aip/auth_test.mbt` 3 条、`registry/assertion_hardening_test.mbt` 3 条、`guarded_chain` 端到端 1 条。
- 变异矩阵新增 M48–M51（会话门禁移除 / 授权到期边界 / skew 丢弃 / nonce 清理空转），M45 跟随 nonce 记忆语义更新。

### Changed

- 测试总数：native 314 → **321**；js / wasm / wasm-gc 286 → **292**（差额 29，仍全部为 native-only 包）。
- 变异：47/47 → **51/51 KILLED**。
- `moon.mod` 0.6.2 → 0.6.3；`docs/index.html` 版本与徽章数字、`scripts/check_pages.mjs` 断言同步。
- `examples/echo_demo` 增加一行 `Guarded chain: authorized=true recv=true revoked_rejects=true`。

### Notes

- 侧信道/常量时间未做，登记 GAP-20：`sm` 为纯 MoonBit 实现，生产密钥需 KMS/HSM + CSPRNG。
## [0.6.2] - 2026-12-10

> 初审驳回整改加强版：把 §9 断言从「只有注入点」补成「库内自带真实国密签名实现」，
> 并补齐要素/条文对照与端到端证据。

### Added — SM2 真签名（回应「签名与凭证验证谁在做」）

- `signer/sm2_signer.mbt`（native-only）：`Sm2AssertionSigner` 实现 `@registry.AssertionSigner`——
  `mac = hex(SM2(sk, claims, ID))`（64 字节 `r‖s` → 128 字符 hex），`verify` 解 hex、校验长度、
  用导出公钥 `sm2_verify` 验签；底层异常一律退化为 `""` / `false`（契约不抛）。
  私钥与随机数 `k` 均为参数注入（sans-I/O），默认用户标识 `sm2_default_id = "1234567812345678"`。
- `examples/sm2_assertion`（native-only）：把「过程凭证验证 → 断言签发 → 会话授权」封装为可复用范例
  （`demo_signer` / `demo_registry` / `run_section9_demo`），公钥为 GB/T 32918 公开发布向量；演示 `k`
  由 `SM3` 派生仅为可复现，注释明示不具生产安全性。
- `docs/assertion-spec-map.md`：§9 要素 → 规范串字段 → 实现函数 → 测试 → 拒绝原因 对照表，
  并显式声明不臆造 §9 以下的条款编号。

### Changed

- `examples/echo_demo`：§9 段从 `DemoSigner`（`"demo-mac:" + claims` 字符串拼接）换成
  `Sm2AssertionSigner` 真签名，新增输出 `Assertion MAC: SM2 id=16B len=128` 与
  `Tampered claims rejected: true`；包因依赖 `sm` 而限定 `native`，
  运行命令改为 `moon run examples/echo_demo --target native`。
- 测试 native 308 → **314**（`signer` 3 条 + `examples/sm2_assertion` 3 条），
  js / wasm / wasm-gc 保持 **286/286**（新增包均 native-only，差额 22 → 28）。
- `moon.mod` 0.6.1 → 0.6.2；README 质量门禁表补 SM2 一行，标出 `signer/` 包。

## [0.6.1] - 2026-12-09

### Added — 185.3 §9 身份鉴别断言（回应十二月黑客松初审驳回）

- `registry/assertion.mbt`：三段式落地 —— `CAIVerifier` 过程凭证验证 → `AuthAssertion` 签发（规范串 `gbz185.3/assertion@1` + 注入式 `AssertionSigner`，含主体/AIC/会话/nonce/iat/exp/epoch）→ `authorize_session` 会话授权衔接（签名 / 有效期 / 主体活性 / 世代 / 会话绑定 / nonce 单次）。
- `TokenRegistry` 增 `assertion_seq` / `used_nonces` / 条目 `auth_epoch`；`lock` / `unlock` / `update` / `revoke` / `renew` 推进 `auth_epoch`，**已签发断言立即失效**；新增审计事件 `Asserted` / `AuthorizationDenied`。
- 新查询面：`issue_assertion`、`check_assertion`、`authorize_session`、`diagnose_assertion`、`assertion_epoch_of`、`consumed_nonce_count`；`AuthAssertion` 提供 `subject_urn` / `aic` / `session_id` / `nonce` / `issued_at` / `expires_at` / `epoch` / `claims` / `mac` / `is_expired`。
- `registry/assertion_test.mbt`：10 条黑盒测试（正例、凭证拒绝、有效期边界、会话绑定、重放、篡改签名、锁定/注销后失效、未注册/未激活、非正 ttl、凭证过期）。
- `examples/echo_demo` 增端到端演示：`Assertion` → `Authorized session: true` → `Replay rejected: true`。

### Changed

- `moon.mod` 0.6.0 → 0.6.1；`docs/known-gaps.md` GAP-14 关闭（动态挑战边界保留）；申报书 §2.5 新增逐条回应，§5/§8 口径同步。
- 测试 native 298 → **308**，js/wasm/wasm-gc 276 → **286**。

## [未发布]

### Strict lint alignment — `--warn-list +73 --deny-warn` 归零（2026-12-09，语义未变）

- 工具链 0.1.20261126 的 0073 `unnecessary_annotation` 会在「类型已由上下文确定」处报重复限定符（`@pkg.Ctor`、`Type::Ctor`）。此前 README 与 `local_ci.sh` 一直声明 `--warn-list +73 --deny-warn` 零警告，而 CI 的 check job 只跑 `--deny-warn`（未启用 73）——两份口径不一致，等于「文档声称的严格度没有被任何流水线执行」。
- 处理：清除全部 0073 命中（49 个 `.mbt` + 2 个 `moon.pkg` 的未用依赖，`git diff --stat` 720 增 / 612 删），清完后 `moon fmt` 重排了随之缩短的换行。**无逻辑改动**。
- 回归：`moon test` native **298/298**、js / wasm / wasm-gc 各 **276/276**；`check_licensing.mjs` **27/27 PASS**；`fmt --check` 通过。
- 收口：`ci.yml` 与 `local_ci.sh` 的 check 命令统一为 `moon check --target all --warn-list +73 --deny-warn`，此后该 lint 由 CI 强制执行，不再依赖人工核对。

## [0.6.0] - 2026-12-08

> 发布日期与提交：2026-12-08 已发布至 mooncakes.io（`walkzzz/gbz185.mbt@0.6.0`）；仓库 `main` = commit `21dd5ea`。

> 已于 2026-12-08 发布至 mooncakes.io（`walkzzz/gbz185.mbt@0.6.0`），仓库 `main` = commit `21dd5ea`。

### License & distribution compliance — 许可与分发合规（2026-12-09，仓库侧补丁，库行为未变）

起因：MoonBit 开源大赛-十二月黑客松报名初审驳回，理由为 `docs/playground.js` 分发 core 编译代码而仓库未携带 Apache-2.0 正文与 IDEA NOTICE 归属（§4(a)/(d)）、`CODE_OF_CONDUCT.md` 未明示 CC BY 4.0。逐条回应见 [`docs/licensing-review.md`](docs/licensing-review.md)。

- 新增 `LICENSES/Apache-2.0.txt`：取自工具链 `~/.moon/lib/core/LICENSE` 的 Apache-2.0 逐字原文（11,367 字节）。
- 新增根 `NOTICE`：适用范围声明 + `moonbitlang/core` NOTICE 逐字原文（8,505 字节），保留 IDEA 归属行与 fdlibm/v8/Go/musl/Arm/FreeBSD 改编声明及各自许可全文。
- 新增 `docs/licenses/`（`Apache-2.0.txt` / `NOTICE` / `MIT-LICENSE.txt` / `THIRD_PARTY_NOTICES.md` / `README.md`）：站点即产物分发目录，随 `playground.js`、`playground.wasm` 同址分发正文与归属。
- 新增 `scripts/license_banner.mjs`：给编译产物注入可追溯许可头（幂等，`--check` / `--strip`）；`scripts/check_pages.mjs` 在 `copyFileSync` 之后调用，`pages.yml` 在复制到 `_site` 之后调用，产物重建不丢头。
- 新增 `scripts/check_licensing.mjs`（LIC1–LIC9）并接入 CI `check` job 与 Pages 部署前校验：正文完整性、NOTICE 与工具链原文 sha256 一致、§4 义务映射、站点副本字节一致、产物许可头、CC BY 4.0 声明、首页可见归属、`moon.mod`/`LICENSE` 自洽、上游版权行落点。
- 重写 `THIRD_PARTY_NOTICES.md`：组件表 + §4(a)–(d) 逐条落点 + 上游 `UCToo/agentskills-runtime` 的 Huawei MIT 版权行与许可全文（此前仅有一句“MIT”）。
- `CODE_OF_CONDUCT.md` 归属节明示改编文本适用 CC BY 4.0（附许可链接与“无额外限制”声明）。
- `docs/index.html` 页脚新增可见归属（Apache-2.0 正文 / NOTICE / 本项目 MIT / 第三方声明四个链接），`docs/style.css` 同步。
- `README.md` 许可段改为对象—许可—文件三列表，指向上述文件。
- `scripts/check_pages.mjs` 增加“产物许可头在位”断言（161 → **162 项**），并更新 `README.md` / `AGENTS.md` / `docs/*.md` 中的门禁计数。
- `scripts/local_ci.sh` 增加 licensing 步骤（`check_licensing.mjs` + 产物许可头）。

### Added — 控制回路增强层（`control/`，12 包，四目标，零新增依赖，非 GB/Z 185 条文）

依据 `软件工程本体方法论与控制论可靠性理论融合框架`（2026-12-08）：软件工程是本体，控制论仅为**受约束的增强层**——只有「对象可测量 + 模型假设可检验 + 控制动作可执行 + 副作用可限界」四条件同时成立才允许定量控制，否则只能启发式治理，且必须在类型上显式声明、不得伪装成精确控制。

- `ControlTier{Fast, Delivery, Slow}` + `of_window_seconds`（≤3600s 秒-分钟级 / ≤2592000s 天-周级 / 更长季度-年级；负窗口 raise `InvalidWindow`）；常量 `FAST_TIER_MAX_SECONDS` / `DELIVERY_TIER_MAX_SECONDS`。回路层级由观察窗口推导，不允许人工指定。
- `ControlCard`（§9.1 控制卡十三项字段 → 15 结构字段 + 可检验假设 + 定量声明位（共 17 字段））+ `Observable`（signal/unit/window/source/latency + `measurable()`）+ `ControlAction`（reversible / manual_only）+ `SafetyEnvelope`（max_change_ratio_per_mille 0..=1000 + budget + permission，`bounded()`）；`ControlDefect` 12 变体 + `name()` 稳定串。
- `ControlCard::audit() -> CardAudit{verdict, defects}`（**四档**）：结构缺失 → `Incomplete`；观察时延 > 观察窗口 → `HeuristicOnly`（数据到得比决策慢，闭环不成立）；无 `model_basis` 却声明定量 → `Incomplete + ClaimWithoutEvidence`；有可检验假设 `hypothesis` → `Verifiable`（只允许条件性实验，`allows_conditional_experiment()`）；其余 → `Quantitative`。`allows_quantitative_control()` 是唯一放行闸——**「不可测即不可控」写成类型，而非注释**。
- `SloSpec`（1..=999‰、窗口 > 0）+ `allowed_bad_seconds()` + `ErrorBudget`（consumed/elapsed/windows_spent → `policy()`）：`Proceed / ThrottleRisky / Freeze / Reassess / InvestInArchitecture` 五档，rank 单调（`budget_policy_monotone` 证明义务）；窗口连烧 → 升级为架构投入，避免「靠加班换 SLO」。
- `RetryBudget`（毫令牌记账，`capacity` 上限 1e6）：**非幂等请求不消耗令牌、直接拒绝并计 `denials`**——重试风暴的第一个受害者是幂等性假设，故闸门放在令牌之前。
- `CircuitBreaker{Closed, Open, HalfOpen}`：`min_samples` 前提 + 连续失败阈值 + 冷却 tick；HalfOpen 仅放行一个探测（`breaker_permits`）；成功清零连续失败（`breaker_trips`）。
- `ReplicaProfile` + `common_causes()` + `effective_redundancy()` + `claim_supported()`：把「N 模冗余 = 可靠」改写为「共享依赖先去重，再看有效冗余」；`claim_supported` 只承认被有效冗余支撑的副本数声明。
- `EvidencePack`（§9.4 最小证据包 11 位，`missing()` 固定顺序 + `complete_per_mille()`）：证据不全时 `residual_risk_accepted()` 强制显式承担残余风险，而不是默认「已可靠」。
- `ControlError` 5 变体 suberror（`CTL-1001`~`CTL-1005`，part `gbz185.control`），与既有错误族同构（Show + ToJson + ProtocolError + extend）；**纯加法**（新包，既有 API 零变更）。
- `verify` 第四档 8 个投影函数（`budget_remaining` / `budget_policy_rank` / `budget_policy_monotone` / `retry_after_charge` / `retry_refill` / `breaker_trips` / `breaker_permits` / `redundancy_effective`），全部由 `control/` 真实调用（「已证明 = 已使用」）：证明义务 21 → **29 / 验证函数 14 → 22**。

### Docs

- 新增 `docs/control-loop.md`：理论条款 → 代码映射、四档审计判定表、错误预算政策表、边界声明（不做组织治理 / 不做因果推断 / 不执行限流回滚）。
- `architecture.md`（0.6.0 标题、层级图增强层、依赖 `control → verify + wire`、§2 决策表控制回路行、§5 不变量 3 条）；`README.md`（徽章 / 协议栈图 / 包表 / 质量门禁 / API 速览 / 中英双语数字）；`TEST_REPORT.md` / `known-gaps.md`（GAP-16/GAP-17）/ `roadmap.md` / `AGENTS.md` / `comparison.md` 同步；`migration.md` §9 补纯加法升级与回滚；`docs/index.html` 版本与指标更新并新增控制回路特性卡（13 卡），`scripts/check_pages.mjs` 期望值同步（161 项 PASS）。
- 新增 `docs/fusion-review-0.6.0.md`：按 v1.3 框架做融合评审（四问闸门逐机制、偏差表、自评控制卡、17/20 评分、FCR 候选）；`known-gaps.md` 增 GAP-18。
- 新增 `docs/production-readiness.md`：五域（形态/协议/安全/运行时/发布）34 项生产就绪门禁，逐项标 ✅/⚠️/❌/⛔ 与责任方，给出试点与正式放行的判定规则及签字表；`docs/index.html` 增「上线就绪」文档卡，`check_pages.mjs` 文档链接检查扩至 161 项。
- 新增 `docs/proposal-osc2026.md`（28 行提交版申报书）与 `docs/osc2026-review.md`（按 osc2026-guide 自查：4 项提交前问题、证据表）；`moon fmt --check` 通过（`control/control_test.mbt` 长行折行）。
- 新增 `docs/acceptance.md`：验收材料（16 项申报承诺 ↔ 实测证据、复算命令、偏离 D1–D6、签署页）；`assessment.md` 复评至 0.6.0（93.6/100），`GATE_REPORT.md` 追加 §7（0.6.0，94/100，0/7 否决），`proposal.md` 同步 0.6.0 现状（12 包 / 298 / 276×3 / 97.0% / 39 / 29 条）。

### Quality

- 测试：native 246 → **298**；js / wasm / wasm-gc 各 224 → **276**（差额 22 = `transport_async` 7 + `sm` 15，native-only）。新增 `control/control_test.mbt` 42 例 + `control_prop_test.mbt` 5 属性例 + `control_errors_test.mbt` 4 错误契约例 + `verify/verify_cover_test.mbt` 1 例（2026-12-08 实测）。
- 覆盖率：96.4%（1631/1692）→ **97.0%（2010/2076）**（11 核心包含 `sm`/`control` 求和：`control/card` 109/112、`control/tier` 12/12、`control/retry` 23/23、`control/budget` 61/63、`control/errors` 34/34、`control/breaker` 43/43、`control/evidence` 53/53、`control/independence` 23/23；未覆盖 5 点为防御/不可达分支）。
- 变异矩阵 29 → **39 点**（M30–M39：控制卡 takeover 取反 / `too_slow` 短路 / freeze 阈值塌缩 / 预算边界 `>=` / 幂等闸取反 / 百份比上界放宽 / 成功不清零失败 / 冗余阈值 off-by-one / 假设不升级 Verifiable / 实验闸门恒假），全部 KILLED；判据继续固定 `--target native`；并纳入 CI `mutation` job 硬门禁（`survived=0` + `baseline restored` 双条件，`git diff --exit-code -- '*.mbt'` 防残留变异）。
- 四目标 `--deny-warn` 零警告维持；`moon info` 生成 `control/pkg.generated.mbti`（入库）。

## [0.5.0] - 2026-12-03

### Added — 185.6 互联面 MQ 分发模型（`aip/mq.mbt`，sans-I/O，四目标，零新增依赖）

- `MqBroker` / `MqQueue` / `DeadLetterEntry`：按收件人 FIFO 队列——`publish`（按 `recipient_urn` 寻址入队）/ `front`（窥视不消费）/ `pop_next`（投递点：pop 后信封移交调用方，sans-I/O 无隐式 ack）/ `pending_count` / `total_pending` / `queue_urns`（shortlex 确定性顺序，与 `peer_urns` 同口径）。
- 容量背压：每收件人容量 `max_queue_length~`（默认 1024，与注册表容量同量级）；满则显式 `Mq` 拒绝、不静默丢弃；容量裁决调用新证明函数 `verify.mq_publish_within_capacity`（「已证明 = 已使用」）。
- 重投与死信：`requeue`（插入队首，保持按发送者 seq 序；瞬态失败重投路径，重试预算由调用方管）；`dead_letter` + `dead_letter_count` / `dead_letters`（毒消息由调用方显式死信，broker 从不自动重投——毒消息不循环；死信为内存数组，持久化属上层，与审计事件同口径 GAP-8）。
- 群组扇出入队 `publish_fanout`：成员 URN 去重 → `fanout`（185.6 §8.3 排除发送者）→ 容量原子预检（任一成员队列满则整批拒绝、零入队）→ 逐成员入队；返回投递成员数。
- `AipError` 新增 `Mq(String)` 子错误变体（code `AIP-6006`，part / error_domain `gbz185.6`）——**破坏性**：对 `AipError` 的穷尽 `match` 需补 `Mq` 分支（先例：0.3.0 `RegistryEvent` 变体扩展）；`catch { _ => }` 通配不受影响。
- `verify` 新增证明函数 `mq_publish_within_capacity`（第二档 5，与 `register_within_capacity` 同构；证明义务 20 → 21 / 验证函数 13 → 14）。

### Added — 国密 sm 包（SM2/SM3/SM4，`sm/`，native-only，mooncry 0.95.0 薄包装，零新增依赖，2026-12-04）

- **SM3**（GB/T 32905）：`sm3(data) -> Bytes` / `sm3_hex(data) -> String`（小写 hex，复用 `@wire.bytes_hex`）。
- **SM4**（GB/T 32907）：GCM 认证加密 `sm4_gcm_encrypt`（16B key / 12B IV → `GcmResult{ciphertext, tag}` + 16B tag）/ `sm4_gcm_decrypt`（先验证 tag，验证失败 → `AuthFailed`）；CBC + PKCS7 `sm4_cbc_encrypt` / `sm4_cbc_decrypt`（填充非法 → `InvalidPadding`）。
- **SM2**（GB/T 32918）：`sm2_public_key`（未压缩 65B：`0x04 || x || y`）/ `sm2_sign`（`rand : (Int) -> Bytes` 注入 nonce，sans-I/O）/ `sm2_sign_with_k`（显式 k，国标/KAT 可复现）/ `sm2_verify`（输入形状错误 → raise，曲线点无效或签名无效 → `false`，绝不 abort）。
- mooncry 原语对非法输入一律 `abort`，包装层前置边界校验并统一转类型化错误：SM2 sk 32B（`d ∈ [1, n-2]`）/ k（`∈ [1, n-1]`）/ ID 1..8191B（ENTL 双字节编码上限，对齐 mooncry 验签契约）、SM4 key 16B、GCM IV 12B / tag 16B、CBC IV 16B / 密文 16 倍数非零。
- `SmError` 8 变体 suberror（code `SM-1001`~`SM-1008`，part / error_domain `gbz185.sm`），与 `AipError` / `JsonWireError` 同构（Show + ToJson + ProtocolError + extend）；**纯加法**（新包，既有 API 零变更）。
- `sm/moon.pkg` 声明 `supported_targets = "native"`（与 `transport_async` 同口径，mooncry 与便携目标隔离）；KAT 向量取 GB/T 32918 国标例（sk→pk、固定 k 签名）+ GB/T 32905「abc」/「abcd」×16 + GB/T 32907 单块向量，与 mooncry 自身 KAT 及 openssl 核对一致。

### Docs

- `architecture.md` §2 决策表补 MQ 行 + 新增 §3.5 MQ 分发数据流（投递语义钉扎）；`TEST_REPORT.md` 矩阵 0.5.0 行（MQ + sm）；`migration.md` §8 升级指南；`known-gaps.md` GAP-3 更新（MQ 与国密均已交付，生产传输接入属上层）；`roadmap.md` 0.5.0 国密 ✅。

### Quality

- 测试：native 217 → 231 → **246**；js / wasm / wasm-gc 各 210 → **224**（不变，sm 包 native-only）。新增 `aip/mq_test.mbt` 11 例 + `aip/mq_prop_test.mbt` 2 属性例（seed 2035/2036）+ `verify/verify_cover_test.mbt` 1 例 + `sm/sm_test.mbt` 15 例（国标 KAT / 往返 / 篡改 / 形状边界 / 错误契约；2026-12-04 实测）。
- 覆盖率：96.6%（1376/1425）→ 97.0%（1470/1519）→ **96.4%（1631/1692）**，维持 ≥95% 目标（sm 计入 10 核心包求和：161/173——`sm/errors.mbt` 50/50、`sm/sm3.mbt` 3/3、`sm/sm4.mbt` 57/62、`sm/sm2.mbt` 51/58；未覆盖 12 点全为防御分支：`bytes_lt` 长度不等臂（调用点均固定 32 字节）、前置校验后不可达的 `Err` 兜底臂等）。
- 变异矩阵 19 → 24 → **29 点**（M20–M24 MQ：pop 尾部 / 容量 off-by-one / requeue 尾部 / 扇出发送者排除 / 扇出去重；M25–M29 sm：PKCS7 pad off-by-one / unpad 上限放宽 / SM2 sk 范围放宽 / `bytes_lt` 取反 / code 值），**29/29 KILLED**；矩阵判据改显式 `--target native`（本工具链裸 `moon test` 默认便携目标 224 例、不含 native-only 包——M25–M29 曾全 SURVIVED，2026-12-04 修复）。
- 四目标 `--deny-warn` 零警告维持；页面门禁 159 项 PASS 复验（数字更新 246 / 96.4% / 29 / 29，2026-12-04）。
- 公开契约：加法 + 1 处破坏性加法（`AipError::Mq` 变体，AIP-6006）；sm 包纯加法新包；`.mbti` 同提交更新（维护纪律 §2）——sm 包无 `.mbti`（当前工具链 `moon info` 不覆盖 native-only 包，2026-12-04 实测，GAP-7 已更新为实测结论）。
- 形式化验证：证明义务 20 → 21（`verify.mq_publish_within_capacity`，与 `register_within_capacity` 同构，由 `publish`/`requeue`/`publish_fanout` 真实调用）；既有 20 条义务不受影响、结论维持；第 21 条待 CI prove job 证明（本地 WSL moon 工具链丢失，GAP-1）；sm 为薄包装、无新增证明义务。

## [0.4.1] - 2026-12-03

### Fixed — 开源合规收口（黑客松初审复审）

- **LICENSE 入库**：新增 MIT `LICENSE` 文件（OSI 认可），含原项目版权保留（`Portions copyright (c) Huawei, Inc. and its affiliates.`）与来源链接——修复黑客松初审驳回「仓库根目录缺少项目级开源许可证文件」。README 许可证徽章死链随之生效。
- mooncakes 分发包自本版本起携带 LICENSE。

### Docs

- `docs/proposal.md` 补「AI 使用说明」段落（与 cann.mbt 申报书同款口径）。
- 版本号 bump 0.4.0 → 0.4.1（docs-only release，无接口变更，`.mbti` 无 diff）。



### Changed — 全面加固（2026-12-03 系统性审计 11 项可修发现 F1–F19）

- **F3（高）会话接收缺版本校验**：`AipSession::recv` 补 `envelope_version` guard（与 `AipProtocol::receive` 同口径，先于防重放裁决）。
- **F5（中）整型字段错型/缺失混报**：`json_int64_field` 改三分型——存在非数 → `BadType(key, "number")`，缺失 → `MissingField(key)`。
- **F6（高）标准字段对象校验洞**：新增 `json_object_field_strict`（缺失/非对象均拒）与 `json_optional_object`（缺失/null → None，存在必须为对象）；联动 185.7 `ToolDescriptor`（input_schema/toolOutputParam）、`ToolInvokeItem`（toolInputParam）、`ToolDescription`（toolInputParam/toolOutputParam）与 185.6 表 2 `AipDataItem`（metadata/payload）。
- **F7（中）信封序号非正可解码**：`AipEnvelope::from_json` 校验 `seq ≥ 1`（与 `next_seq` 分配域、页面取值语义同口径）。
- **F1（中）时间戳无注入口**：`AipProtocol::dispatch` / `AipSession::send` 增加可选 `timestamp~` 参数（缺省 0，本地模式行为不变；互联模式注入真实时间）。
- **F14（中）AIC 序列耗尽静默截断**：`TokenRegistry::new` 增加 `aic_serial_max~`（默认 999999，对应 185.2 六段序号位宽）；序列耗尽改显式抛 `InvalidAic`（截断会重复分配，违 185.2 AIC 唯一性），`clamp_i64` 保留段内兜底（证明调用点不断）。
- **F16（中）注册表输出非确定**：`list_active` / `find_by_capability` 改按 URN shortlex 排序输出（Map 迭代序非确定，原实现输出随迭代序漂移）。
- **F4（低）路由前缀硬编码**：`RouteTarget::classify` 单播前缀改走 `@wire.agent_urn_prefix()` 常量单源。
- **F2（低）message_id 双口径**：`AipSession::recv` 代码注释钉扎「会话域标识保留会话关联、协议层单源为 `AipEnvelope::message_id`」定性（GAP-15 文档化，有意不统一）。
- **F19（低）doctest 围栏口径**：实测当前工具链（moon 0.1.20261126）`moon check`/`moon test` 均不执行 `.mbt.md` 代码块（植入类型错误不报错、翻围栏后测试数不变），`aip/aip.mbt.md` 头注释改实测口径并保留 `nocheck`。
- 文档：TEST_REPORT 0.2.0/124 用例等陈旧数字核正；known-gaps GAP-9（49 点余量）/GAP-15 状态收口。

### Quality

- 测试：native 185 → **217**；js / wasm / wasm-gc 各 178 → **210**（新增协议状态机深度测试 `protocol_deep_test` + 覆盖率回填 8 文件错误分支）。
- 覆盖率：93.2% → **96.6%（1376/1425）**，达成 ≥95% 目标（剩余 49 点为 `toolcall`/`registry`/`codec` 深层错误渲染分支与 4 个已核实死分支，见 GAP-9）。
- 变异矩阵 19/19 KILLED、页检 159 项 PASS、四目标 `--deny-warn` 零警告均维持（2026-12-03 复跑）。
- 公开契约：纯加法（`timestamp~` / `aic_serial_max~` 可选参数 + 2 个 wire 助手），`.mbti` diff 已评审（维护纪律 §2）。

## [0.3.0] - 2026-12-03

### Added — 标准符合性完善（2026-12-02 七部分条款级审计 237 条后的 A–G 批次）

- **185.2 身份码**（A 批，加法式）：`aic_validate` 字符集修正为 0-9 + A~Z（大小写不敏感，§5.1——0.2.x 曾误拒字母段，连标准附录 C 官方示例都判非法）；新增 `AicComponents` + `aic_parse`（前缀 `1.2.156.3088` + 版本/服务方/请求方/本体序列号/可选实例序列号五组件结构校验，§5.2-5.6）。
- **185.4 智能体描述**（B 批，加法式）：新增 `AgentDescription`（表 1 全 15 属性）/ `AgentSkill`（表 2 技能模型）+ 严格 wire codec（标准 camelCase 键，必需属性缺失即报错）；既有 `AgentCapabilitySet` 匹配引擎不动。
- **185.3 身份管理**（C 批）：新增 `TokenRegistry::update`（§7.2 身份更新，AIC 不变）、`unlock`（§7.3）；`lock`/`unlock` 可选 `reason~` 原因代码（§8.4a）；`RegistryEvent` 扩 8 变体（`Locked` 加原因参数，新增 `Unlocked`/`Updated`）。
- **185.6 智能体交互**（D 批）：新增内容平面 `AipDataItem`（表 2）/ `AipContentMessage`（表 3）/ `AipTask`（表 4）/ `AipSessionInfo` + `AipSessionAgent`（表 5）+ wire codec（标准 camelCase 键）。
- **185.7 工具调用**（E 批）：新增 `toolcall.mbt`——`ToolDescription`（表 1 标准 wire 模型）/ `ToolRequest`（表 2）/ `ToolSync`（表 3）/ `ToolUpdate`（表 4）/ `ToolInvokeRequest` + `ToolInvokeItem`（表 5）/ `ToolInvokeResult` + `ToolResultItem`（表 6）+ wire codec（标准 camelCase 键 + 附录 A JSON 形态）；`ToolDescriptor ↔ ToolDescription` 双向转换。
- **185.5 智能体发现**（F 批，加法式）：新增 `DiscoveryFilter` 三维可选发现条件（自然语言描述/名称子串匹配、身份码精确匹配，§6.1a2)）；`AgentNode` += `description`（185.4 表 1 自然语言描述，可选 wire 属性）；`AgentNode::matches` / `match_nodes` 可选 `conditions~` 参数。
- **185.1 总体架构**（G 批，文档动作）：五概念域/FRAI-01~10 定性为「描述性架构、非协议构型」，known-gaps 补录（GAP-12~15）；不改 arch.mbt。

### Changed — 破坏性变更（并入 0.3.0）

- `ToolDescriptor` 结构增 2 字段：`version` / `output_schema`（表 1 必须属性 toolVersion/toolOutputParam）；wire JSON 增 `toolVersion`/`toolOutputParam` 必需键；`validate` 收紧为表 1 六属性。
- `RegistryEvent` 变体签名：`Locked(String)` → `Locked(String, String)`（加原因代码）；变体数 6 → 8。
- `RouteTable::fanout` 行为：结果**排除发送者**（§8.3：分发给群组中除信息发送者外的所有参与智能体）；0.2.x 行为（发送者也在群时会被分发给自己）属语义缺失。
- 文档：README FAQ「防重放契约」归因修正（GB/Z 185.6 条文无序号条款，属本栈工程设计）；AIC FAQ 补字符集与 `aic_parse`；MQ/国密路线图口径 0.2.0 → 0.4.0。

### Quality

- 测试：native 124 → **185**；js / wasm / wasm-gc 各 117 → **178**（差额为 `transport_async` 的 native-only 用例）。
- 覆盖率：回填新模块错误分支测试后 **1284/1378 = 93.2%**（基线 811/883 = 91.8%；2026-12-03 实测，见 TEST_REPORT）。
- 变异矩阵：19/19 KILLED 维持（内容锚定点全部命中）。

## [0.2.2] - 2026-11-24

### Fixed — 第二轮页面测试报告 R1–R4

- **R1 元数据卡取值口径**：`aip_envelope_meta` 与 `aip_validate` 同口径（合法 URN、`seq > 0`、`timestamp ≥ 0`）；`seq:0` 不再解析成功。
- **R2 URN 格式**：新增简化 URN 校验（`urn:` 前缀、≤256 字符、`[A-Za-z0-9._:-]`），应用于编码 / 校验 / 完整流程 / 元数据；非法 URN 返回明确错误。
- **R3 扇出去重**：`aip_fanout_count` 按 URN 去重（与路由卡同口径）；新增 `aip_fanout_detail`（`raw_count` / `fanout_count` / `duplicates_dropped` / `members`）。
- **R4 MCP 工具名规范**：`tool_descriptor_check` 校验 name `[A-Za-z0-9_-]{1,64}`、description 非空且 ≤1024。

### Changed

- 页面：扇出卡改用 `aip_fanout_detail`（显示原始/去重计数）；编码 / 校验 / 工具卡提示 URN 格式与 MCP 命名规范；移动菜单 `z-index: 60` 且展开时关闭顶栏 blur（R5 截图合成缓解，真机目视待用户）。

### Quality

- 演示导出 11 → **12**（`aip_fanout_detail`）；页面门禁 141 → **159**；CDP E2E 26 → **30**（非法 URN、meta seq=0、扇出去重、工具名规范）。
- 测试 / 变异 / 覆盖率口径不变（native 124、js 117×3；19/19；811/883）。

## [0.2.1] - 2026-11-24

### Fixed — 页面测试报告 F1–F4

- **F1 窄屏导航**：≤960px 新增汉堡按钮（`#nav-toggle`）+ 抽屉导航（`.nav.open`），含 `aria-expanded`、Escape/点链接/resize 关闭。
- **F2 演示层 int32 截断**：移除 `Number(x) | 0`，改为 `Number.isSafeInteger` + int32 范围前置校验；越界返回错误而非回绕；页面与 playground 文档标注「int32 演示范围」。
- **F3 空 URN / seq=0**：`aip_make_envelope` 拒绝空 sender/recipient、seq ≤ 0、timestamp < 0；`aip_validate` 增加取值语义校验（非空 URN、seq > 0、timestamp ≥ 0）。
- **F4 扇出 0 成员**：`aip_fanout_count` 返回 **-2**；页面提示「空群组拒绝（与路由卡同口径）」。

### Quality

- 页面门禁 131 → **141**；CDP E2E 17 → **26**（新增 939px 窄屏导航 5 项、边界输入 3 项、修复恢复 1 项）。
- 测试 / 变异 / 覆盖率口径不变（124 / 117×3；19/19；811/883）。

## [0.2.0] - 2026-11-24

### Added — API 扩充（纯增量，无破坏）

- `identity`：`IdentityStatus::is_active`、`AgentIdentity::is_active`（仅 Active 可用）
- `capability`：`AgentCapabilitySet::count` / `covers_any` / `missing`（缺失诊断，保持顺序并去重）
- `discovery`：`AgentNode::matches`（发现过滤原子判定）；`match_nodes` 复用同一判定
- `registry`：`TokenRegistry::is_registered` / `urn_list`（shortlex 确定性顺序）
- `aip`：`AipProtocol::is_registered` / `outbox_seq` / `inbox_watermark` / `peer_urns`；
  `AipEnvelope::message_id`（`sender#seq` 单源，接收侧复用）；
  `AipSession::session_id` / `local_urn` / `remote_urn` / `outbox_seq`；`RouteTable::is_member`
- `tooling`：`ToolRegistry::is_registered` / `names`（shortlex 确定性顺序）

### Changed

- `TokenRegistry::find_by_capability`：需求先去重 + 「能力条目数 < 需求数」长度剪枝（严格等价的性能优化，含等长/超集/短集测试）
- `AipProtocol::dispatch` 的身份门槛改用 `is_registered()`；`receive` 的消息标识改用 `envelope.message_id()`（单源）
- `tooling` 注销检查复用 `is_registered()`

### Added — 演示与页面

- `playground` 导出 4 → **11**：新增 `aip_envelope_meta`、`aip_protocol_flow`、`capability_report`、`discovery_match`、`identity_aic_check`、`route_resolve`、`tool_descriptor_check`
- `docs/index.html` / `app.js` / `style.css` 改为库首页范式（sticky 导航、Hero 实时流程、12 能力卡、10 演示卡、深浅主题、Open Graph、响应式），**保留既有 `id` 与 `data-*` 钩子**
- `scripts/check_pages.mjs` 18 → **131 项**（结构 / 旧钩子 / 新钩子 / 11 导出 / AIP 语义 / 版本口径）

### Added — 文档

- 七篇立项文档：`docs/architecture.md`、`performance.md`、`comparison.md`、`assessment.md`、`proposal.md`、`migration.md`、`security.md`；新增 `docs/roadmap.md`

### Quality（2026-11-24 实测）

- 测试：**native 124/124**；**js / wasm / wasm-gc 各 117/117**
- 覆盖率：**811/883 = 91.8%**（native 插桩点口径，排除 transport_async/playground/examples；旧 94.8% 分母不可复现，废弃）
- 变异：**19/19 KILLED**（12 → 19；修正 M01/M02/M10 失效的 old_sub）
- 基准：dispatch 122.98ns / registry_lookup 81.13ns / envelope 往返 1.56µs / find_by_capability 101.59µs（1000 节点 × 8 需求）
- 形式化：20 obligations / 13 verified functions（未改动证明函数）

### Fixed

- 明确并测试排序语义：MoonBit `Compare for String` 为 **shortlex**（长度优先），`names` 断言可区分「已排序」与「插入顺序」

## [0.1.0] - 2026-11-20

### Added — GB/Z 185-2026 协议栈（10 包）

- **GB/Z 185.1** `arch`（根包门面）：总体架构——双模式（本地/互联）、全局模型五实体（agents/agent_skills/agent_messages/agent_tasks/sessions）、互联角色五定义
- **GB/Z 185.2** `identity`：身份码 AIC 点分编码结构与校验（逐字符状态机）、唯一标识、CAI 凭证引用、`identity_status` 四态（none/active/locked/revoked）、wire 编解码
- **GB/Z 185.3** `registry`：ATR 内存注册表——注册（AIC 分配，`clamp_i64` 形式化防护）、凭证校验（CAIVerifier 注入）、鉴权（有效期判定 + last_seen 更新）、生命周期（lock/revoke）、注销、凭证续期（renew）、容量防护（CapacityExceeded）、审计事件（RegistryEvent 六型）、能力检索（find_by_capability）、运维观测（registered_at_of/last_seen_of/aic_of）
- **GB/Z 185.4** `capability`：ACS 能力元数据（capabilities/default_input_types/default_output_types/constraints）、匹配原语（covers）、wire 编解码
- **GB/Z 185.5** `discovery`：ADP 检索/匹配/`discoverable` 可见性过滤（match_nodes）、AgentNode wire 编解码、**小模型 mock 数据生成器**（fake LLM simulation，seed 化可复现）
- **GB/Z 185.6** `aip`：**AIP 交互协议**——报文信封（单调序号防重放，形式化证明）、群组 URN 直通、会话（AipSession：会话级序号空间/生命周期/peer 校验）、路由（RouteTable 群组管理/resolve 三分支/群组扇出 fanout）、FakeTransport（sans-I/O 直连）
- **GB/Z 185.7** `tooling`：工具调用——`ToolDescriptor` 单源模型（validate/编解码/**MCP tools/list 单源映射 to_mcp_entry**）、调用流程（ToolInvocation/ToolOutcome）、**ToolRegistry**（注册/容量防护/调用分发/审计日志/批量调用）、`ToolCallable` 绑定契约

### Added — 公共层与基础设施

- `wire`：`ProtocolError` 统一错误特征（pub(open) trait：part/code/message）、JSON 编解码工具 8 个、信封常量、`seed32_bytes`/`bytes_hex`
- `verify`：形式化验证——**moon prove 3 goals proved**（Z3 机器验证）：`clamp_i64`（ATR 序号防护）、`next_seq`（AIP 序号严格递增）、`inbox_advance`（防重放准入裁决）——均被主包真实调用（"已证明=已使用"）
- `transport_async`（native 限定）：TCP NDJSON 信封通道（TcpChannel：connect/send_env/recv_env/close）、**mTLS 安全通道**（TlsTcpChannel：trust 三模式 SystemRoot/NoVerification/CustomPemFile + 对端证书 SHA256 指纹钉扎）、信封回显服务（serve_echo）
- `aip/mock_data.mbt` + `discovery/mock_data.mbt`：小模型 AI mock 数据生成器（fake LLM simulation，seed 化 chacha8——每次调用不同数据）

### Added — 工程质量

- GitHub Actions CI：四目标 `moon check --deny-warn` + 三平台 native 测试 + 便携目标测试 + **moon prove**（Z3）+ .mbti 契约漂移门禁
- 中英双语 README（默认中文）+ 中英双语源码注释（17 文件头 + 26 API doc）
- mooncakes `moon publish` 与 GitHub Actions Release 工作流（workflow_dispatch 手动触发）

### Quality（0.1.0 历史口径，已被 0.2.0 取代）

- 77/77 测试全绿（native；黑盒/白盒/Fake/quickcheck 属性 seed 固定/小模型 mock 消费）
- 四目标 `moon check --deny-warn --target all` 零警告
- 覆盖率 94.8%（78/1503 未覆盖，集中于防御分支；该分母不可复现，0.2.0 起改用插桩点口径）
- 变异测试 12/12 KILLED（0.2.0 扩至 19/19）
- 基准实测（moon bench）：dispatch 90.51ns、registry_lookup 96.29ns、envelope_wire_roundtrip 1.69µs
- 形式化验证：3 goals proved（WSL Ubuntu + Z3 4.8.12；0.2.0 保持 20 obligations）

## [Unreleased]

### Planned — 0.5.0

- 互联模式 MQ 分发（185.6）设计评审与实现
- 国密套件（SM2/SM3/SM4）与 mooncry 集成评估
- `transport_async` async API 的 `.mbti` 契约缺口跟踪（GAP-7，待工具链修复）
- `transport_async` async API 的 `.mbti` 导出（跟踪工具链修复）
- 覆盖率补充至 ≥95%（错误渲染分支与 mock 防御路径）
- transport-async：mTLS 双向客户端证书（@tls API 支持后）
