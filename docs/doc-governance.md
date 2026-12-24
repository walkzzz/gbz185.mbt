# 文档治理（gbz185.mbt）

> 状态：【现行 · 0.15.2】｜责任：walkzzz｜数字口径：docs/metrics.json（`node scripts/check_docs.mjs` 校验）

本文把「测试系统理论」的四层结构与反馈闭环，用到开源文档上。结论只有一句：**文档里的每个数字都必须能追到一次可复跑的命令，且同一事实只允许有一个副本。** 其余规则都是这句话的推论。

## 1. 文档系统 DS

与测试系统同构：文档不是一组文件，而是一个把「代码事实」压缩成「可引用陈述」的闭环装置。

| 要素 | 含义 | 本项目落点 |
| --- | --- | --- |
| O 对象 | 被描述的事实：代码、门禁输出、发布状态 | 仓库源码 + `moon test` / `moon coverage` / 变异矩阵的实际输出 |
| R 规则 | 写什么、写在哪、怎么标状态 | 本文 §3、§10；`docs/README.md` 的维护段 |
| M 度量 | 把文档状态变成数字 | `docs/metrics.json`；`check_docs.mjs --stats` |
| G 门禁 | 不合格文档不得进主干 | `scripts/check_docs.mjs`（DG1–DG36）+ PR 模板 |
| F 反馈 | 每次漂移回流成规则 | 缺陷 → 规则 → 门禁，见 §7 |
| θ 策略 | 阈值与豁免 | 数字偏差 0、断链 0、状态标注 100%、索引覆盖 100% |

## 2. 三条公理

| 公理 | 文档版表述 | 直接推论 |
| --- | --- | --- |
| A1 可观测 | 追不到命令的数字，就是噪声 | 数字只许放在 `metrics.json`；正文引用而不复述 |
| A2 不完备 | 文档永远落后于代码，全文同步不可维护 | 唯一可持续形态是「单一事实源 + 冻结快照 + 索引」，不是逐句校对 |
| A3 闭合 | 没有回写机制的文档会腐烂 | 发版必须同时改 `metrics.json`、`CHANGELOG.md`、索引状态 |

由 A1–A3 得到目标函数：**最小化「副本数 × 漂移概率 × 发现延迟」**，而不是追求「文档写得多」。

## 3. 四层结构

| 层 | 职责 | 文件 |
| --- | --- | --- |
| L1 规范层 | 定义门面、读者路径、写作与命名规则 | `README.md`、`CONTRIBUTING.md`、`docs/README.md`、本文 |
| L2 事实层 | 承载可引用事实，且只承载一次 | `docs/metrics.json`、`docs/known-gaps.md`、`docs/TEST_REPORT.md` |
| L3 门禁层 | 拦截漂移与断链 | `scripts/check_docs.mjs`、PR 模板勾选、CI |
| L4 演进层 | 把问题沉淀为规则，保留时点证据 | `CHANGELOG.md`、`docs/roadmap.md`、`docs/archive/`、快照类文档 |

任一层缺失都会降级：缺 L1 则每份文档各写一套口径；缺 L2 则数字散落散文；缺 L3 则规则形同建议；缺 L4 则同类漂移反复出现。

## 4. 双环

- **内环（每次提交，分钟级）**：改文档 → `node scripts/check_docs.mjs` → 失败即修 → 提交。门禁必须 1 秒内给出「文件:行号 + 期望值」，否则会被绕过。
- **外环（每次发版，周级）**：跑全量门禁 → 更新 `metrics.json` → 更新 `CHANGELOG.md` → 更新 `docs/README.md` 状态与索引 → 把过期文档降级为快照。
- **耦合接口**：内环产出的「本轮数字」写进 `metrics.json`；外环用它校准所有正文与徽章。内环慢于外环，就会出现「发版公告与 README 各说一个测试数」这类事故。

## 5. 七条定律（文档版）

| 定律 | 表述 | 本项目证据（2026-12-11 审计） |
| --- | --- | --- |
| D1 复制衰减 | 同一事实每多一个副本，漂移概率线性上升 | 旧测试数出现 54 处、旧覆盖率三元组 45 处；一次审计查出 251 项不一致 |
| D2 快照混同 | 未标注时点的历史文档会被当作现状引用 | `acceptance.md` / `assessment.md` / `GATE_REPORT.md` 以 0.7.3 抬头，正文数字停在 0.6.x |
| D3 门禁适配 | 门禁强度超过维护成本就会被绕过 | 文档门禁必须在 1 秒内完成、只报可操作项；否则不如没有 |
| D4 信噪比 | 读者信任度 ∝ 文档准确率 | README 的测试与变异徽章停在两个更早的版本，正文却已更新，同屏三套数字 |
| D5 索引缺失 | 无索引的文档树，可发现性随文件数递减 | 24 份 docs 文档此前没有任何入口 |
| D6 口径分裂 | 中英双语各自维护数字，必然分裂 | 同一句里中文写「352 例插桩」、英文写「349 instrumented tests」 | <!-- metrics:history 0.7.3 -->
| D7 闭环增值 | 每条漂移沉淀为一条门禁规则，能力单调递增 | 本轮 5 类失效 → 8 条规则，后续三轮扩到 16 条，全部可执行 |

## 6. 状态向量与健康度

```
S(d) = ( 数字一致率, 断链数, 状态标注率, 索引覆盖率, 陈旧文档数, 口径分裂数 )
```

| 分量 | 审计基线 | 治理后 | 门禁 |
| --- | --- | --- | --- |
| 数字一致率 | 251 项不一致 / 19 个文件 | 0 | DG2–DG5 |
| 断链数 | 0（相对链接均可达） | 0 | DG6 |
| 状态标注率 | 0 / 31 | 31 / 31 | DG7 |
| 索引覆盖率 | 0 / 30 | 30 / 30 | DG8 |
| 陈旧文档数 | 12 份未标时点 | 12 份已标快照版本 | DG7 |
| 口径分裂数 | 1（README 中英） | 0 | DG2 |

健康度按「任一分量越界即不合格」判定，不做加权求和——文档不像覆盖率可以权衡，写错一个数就是写错。

## 7. 失效模式台账

| 失效模式 | 症状 | 根因 | 对策 | 状态 |
| --- | --- | --- | --- | --- |
| 复制漂移 | 同一测试数在 4 个文件里各写一个值 | 数字进了散文，没有单一事实源 | `metrics.json` + DG2–DG5 | 已关闭 |
| 快照混同 | 0.6.x 的数字被当作 0.7 现状引用 | 历史文档无时点标注 | 强制 `> 状态：【快照 · 版本】`，退出数字校验 | 已关闭 |
| 索引缺失 | 读者靠 `ls` 找文档 | 没有入口文件 | `docs/README.md` + DG8 | 已关闭 |
| 门禁缺位 | 徽章与正文矛盾无人发现 | 数字靠手写徽章 | DG1 校验版本徽章；DG2 校验测试徽章 | 已关闭 |
| 根目录堆积 | 根目录 100+ 个 `_*.cjs`、`_*.json` 临时产物 | 会话产物无归档约定 | 移入 `.scratch/2026-12/`（已 gitignore），根目录白名单 | 已关闭 |
| 口径分裂 | 中英文同一句两个数 | 双语独立维护 | 英文改为引用同一 `metrics.json`，DG2 同规则 | 已关闭 |

反脆弱设计：每发现一类漂移，就补一条规则与一个负例（例如 DG5 用「退役值黑名单」把所有旧口径变成永不复发的断言）。

## 8. 门禁 DG1–DG36

| 编号 | 检查 | 失败示例 |
| --- | --- | --- |
| DG1 | `moon.mod` 版本 == `metrics.version`；README `version-` 徽章一致 | 版本 0.8.0，徽章 0.6.0 |
| DG2 | 活文档的 native / 便携 / 插桩用例数 == `metrics.tests`（扫描面含 `docs/index.html`） | 写旧测试数，实际 351 |
| DG3 | `X/Y KILLED`、`mutation-X%2FY` == `metrics.mutation` | 写 65/65，实际 67/67 |
| DG4 | `a/b = c%` 必须属于 `metrics.coverage`（整包 + 逐文件，扫描面含 `docs/index.html`） | 写整仓旧口径，而非核心包现行口径 |
| DG5 | 不得出现 `metrics.retired` 中的退役值 | 残留已退役的测试数、覆盖率或变异值 |
| DG6 | 相对 Markdown 链接指向的文件必须存在 | 链接指向已删除或改名的文件 |
| DG7 | docs 每份文档前 10 行有状态行与责任行；快照必须带版本 | 缺 `> 状态：` |
| DG8 | `docs/README.md` 必须列出 docs 下每一份文档 | 新增文档未登记 |
| DG9 | 带 `metrics:history` 标记的行不得自述「当前有效/现行/最新」 | 用历史标记盖住过期数字 |
| DG10 | 状态抬头 `【现行 · X】`、全部活文档的 `moon add` 安装指令、`latest_version=X` == `metrics.version` | 抬头停在 0.8.0；自查表命令停在 0.12.0 |
| DG11 | `CHANGELOG.md` 顶部小节 == `metrics.version` | 发版忘留条目 |
| DG12 | 散文里的变异点数（「X 个变异点」「变异矩阵（X 点）」）== `metrics.mutation.total` | 仍写 29 点 |
| DG13 | 文档引用的代码路径（`pkg/x.mbt`、`scripts/x.mjs`）必须存在 | 脚本改名后文档仍指旧名 |
| DG14 | `moon check ... --deny-warn` 必须带 `--warn-list +73` | 读者本机全绿、CI 同码报红 |
| DG15 | 「N 项缺陷（F-a~F-b）」的 N == 范围长度；裸「N 项缺陷」== `metrics.defects.total` | 台账 13 条却写 15 项 |
| DG16 | 「门禁 DG1–DGn」的 n == `check_docs.mjs` 实测最大编号（脚本头注释与 `.github/workflows/*.yml` 同受检） | 索引把「到 8 条」挂了七个版本 |
| DG17 | 「N 条门禁」的 N == 实测条数 | 加到 16 条时正文仍写 15 条 |
| DG18 | `doc-governance` §8 的门禁表与脚本实现逐条对应（双向） | DG15 曾「实现了但未入表」 |
| DG19 | CI 必须调用四个本地门禁脚本（docs / pages / licensing / license_banner） | `license_banner` 本地一直在跑、ci.yml 从未调用 |
| DG20 | `docs/index.html` 的 stat-grid 四项（native 测试 / 便携 × 3 / 核心覆盖率三元组 / 变异 KILLED）== `metrics.json` | 该块停在 372（实测已 413），三轮无人发现 |
| DG22 | 含「页面门禁」或 `check_pages` 的行里每个「N 项 PASS」== `metrics.pages.checks` | 四份文档 5 处停在 162，脚本实测已 163（0.13.7 抓到；该号当时已被表格门禁占用，顺延为 DG22） |
| DG21 | 活文档里表格块被空行截断（上一行空、上上行以 `\|` 开头）即报错；代码块内不参与 | 回应信 §3 的 F-17/F-18 脱表，渲染成裸文本，文字门禁全绿也照样丢表头 |
| DG23 | 同一行里「mooncakes @X」「mooncakes 上架 X」「`moon.mod` = X」「已发布版本为 X」「最新发布 X」「最新版本 X」的 X == `metrics.version`（版本史文件与 `metrics:history` 行豁免） | 一次远端「同步」把自查表整份覆盖回 0.15.0，DG1/DG10 只看抬头与安装指令，最后是 DG14 为另一处命令缺 `--warn-list +73` 才碰巧报红；同批还揪出申报书「上架版本 0.15.0」 |
| DG24 | 「N 次初审驳回」「N 次驳回」的 N（阿拉伯或中文数字）== `metrics.rejections.total`；「前 / 第 / 此 / 上 / 该」打头的相对序数不参与 | 12-21 第五次驳回后回应信写「五次」、自查表仍写「四次」，同仓两套口径并存 |
| DG25 | `docs/index.html` 的 `brand-ver` 徽章 == `metrics.version` | 徽章停在 `v0.13.4`（已 0.15.1，落后四个版本）：`check_pages` 的 `includes(published)` 被安装命令满足，DG20 只管 stat-grid 四个数字 |
| DG26 | `mutation_test.mbtx` 的 `id: "M##"` 数量 == `metrics.mutation.total`，且自 M01 起连续、无重号无缺号 | DG12 只校验散文与 `metrics`，脚本删点或 `metrics` 改数都能各自漂移而门禁全绿 |
| DG27 | 根包 + 12 个协议子包（排除 `playground` / `examples`）的 `moon.pkg` 数 == `metrics.packages` | 「13 包」散在 README / 申报书 / 自查表 / 架构文档，此前没有一条门禁对着仓里真数；拆包或并入子包时最先漂的就是这个数 |
| DG28 | `verify/*.mbt`（不含测试）的 `pub fn` 数 == `proof_ensure:` 数 == `metrics.prove.obligations`，且 `proved == obligations` | 「29 个函数 / 29 条义务已证明」是评审最容易抽查的数字，此前只写在文档里；新增证明函数而 metrics 未同步会先红 |
| DG29 | 活文档里 `actions/runs/<id>`、`CI run <id>`、`run ``<id>`` 的 id 与 `main` @ `<sha>` 的 sha == `metrics.ci`（历史证据行加 `metrics:history` 豁免） | 0.15.2 发版后三份受审材料仍写着 0.15.1 的 run 50945548102 与旧 head，DG10/DG23 只校验版本串，这类发布证据全靠人工逐行核对 |
| DG30 | 「（YYYY-MM-DD，tag `vX`」的发布日 == `metrics.published_at`（X 须为 `metrics.version`）；`YYYY-MM-DD 复核/复测` 的复核日 == `metrics.date`；含「复核/复测/已发布/已上架」的行不得出现晚于 `metrics.date` 的日期 | DG29 只钉 run id 与 head，日期仍靠人核——0.15.2 发版那次是「日期对了、run 是旧的」，反向的「run 对了、日期停在旧的一天」同样没人管 |
| DG31 | `metrics.version == metrics.published`；`tag v{published}` 必须存在、其树内 `moon.mod` 版本 == `published`、且 tag 在 HEAD 历史内（git 读证据，CI 需 `fetch-depth: 0`） | 五次驳回里三次是「声称的发布状态与制品不一致」；DG10/DG23 只校验文档里的版本串，没有一条门禁去问 git：tag 在不在、tag 那棵树是什么版本、发布状态有没有真合进 main |
| DG32 | `docs/known-gaps.md` 的 `GAP-N` 定义行必须自 1 起连续、无重号；活文档与根目录文档里出现的每个 `GAP-N` 都必须有对应定义（代码注释不在范围内） | known-gaps 是「真话台账」，49 条编号被 AGENTS / 架构 / 回应信引用，但没有门禁：删一条定义、跳号、或引用一个从未定义的编号（如把编号写成三位数）全都静默通过 |
| DG33 | 受版本管理的文本文件（含 NUL 者按二进制跳过）只允许 `\t` `\n` `\r` 三种控制字符；出现 BEL / ESC / DEL 等报出文件与行号 | CHANGELOG 的 DG29 条目曾被 PowerShell 反引号转义吃成 BEL + CR，整条截断；渲染出来只是「少了个字母、多了个换行」，全仓没有任何检查能发现 |
| DG34 | 文档里 `node scripts/` 下的脚本命令，其每个 `--flag` 必须在该脚本源码里出现过（词边界精确，`--write-metric` 不算命中 `--write-metrics`）；一行多命令先按 `；` / `;` / ` / ` 切段再判 | DG13 只查「那个脚本文件在不在」、DG14 只查 `moon check` 的 `--warn-list +73`；评审照文档敲 `--write-metric`（少个 s），脚本把未知参数当没传、静默跑默认路径——文档说跑了 A，实际跑的是 B |
| DG35 | `metrics.pages.checks` 必须等于 `node scripts/check_pages.mjs` 输出里的 `PASS · N checks`（读不到项数也算失败） | 页面自检项数是手抄的：`check_pages` 从 163 变 164 后，除重跑没人知道；DG20/DG22 只校验文档之间一致，从不问这个数字从哪来 |
| DG36 | 三份受审材料（回应信 / 自查表 / 申报书）互指时写「`xxx.md` §N」：目标文件必须是这三份之一、§N 必须在目标文件标题集合里（`## 3.` 与 `## 三、` 两种写法都认）、同一处点名的 `F-NN`（含 `F-05~F-07` 区间）必须真的出现在目标文件正文 | 回应信重排后 §3 从「修法二」变成「前四次驳回」，申报书那句「F-05~F-12 见 response §3」就地悬空——节号还在、内容换了；DG6 只管链接指向的文件在不在，没人问过「你引的那一节，还是你以为的那一节吗」 |

**数字扫描面**：`docs/` 全树 Markdown + 根目录文档 + `docs/index.html`。落地页的徽章（测试 / 变异 / 覆盖率）与正文里的口径是对现状的同一句断言，不能只由 `check_pages.mjs` 的三个断言兜着——0.10.0 把落地页纳入 DG2–DG5/DG12 时，首跑就抓到它停在 384 / 339×3 / 90/90 / 96.7% 四组旧值，外加一条漏 `--warn-list +73` 的门禁命令。

**豁免只有一种**：行内写 `<!-- metrics:history 0.7.3 -->`，或整份文档标 `> 状态：【快照 · 0.7.3】`。两者都要求显式时点，门禁不认「看起来像历史」的行文。

**DG23 / DG24 的负例演练（2026-12-23 实测）**：把自查表第 12 行的 `mooncakes @0.15.1` 改回 `@0.15.0`，门禁立刻报 `FAIL DG23 … mooncakes @X 写作 0.15.0，metrics.version=0.15.1`；把第 8 行驳回首句的次数由五改回四，报 `FAIL DG24 … 次数 4 ≠ metrics.rejections.total=5`；两处还原后均 `PASS`，`docs gate: green`。同一批还让 DG16/DG17 把范围写到 DG22、收尾仍写 21 条的 14 处旧编号全部翻出来——规则自己也要被规则管。 <!-- metrics:history 0.15.1 -->

**DG25 / DG26 的负例演练（2026-12-23 实测）**：DG25 首跑就是红的——落地页品牌徽章停在 `v0.13.4`，而安装命令里的 `@0.15.1` 让 `check_pages` 的「shows published version」一路绿灯，DG20 又只管 stat-grid 四个数字，徽章成了唯一没人看管的版本副本；改成 `v0.15.1` 后转绿。为确认不是靠「刚好写对」，把徽章临时改回 `v0.13.4`，报 `FAIL DG25 docs/index.html:33 品牌徽章 v0.13.4，metrics.version=0.15.1`，还原后 `PASS`。DG26 同理：把 `metrics.mutation.total` 临时改成 171，报 `FAIL DG26 scripts/mutation_test.mbtx 实测 170 个变异点，metrics.mutation.total=171`，还原后 `PASS`。

**DG27 / DG28 的负例演练（2026-12-23 实测）**：DG27 首跑即绿（13 个 `moon.pkg` == `metrics.packages`），为确认不是碰巧，把 `metrics.packages` 临时改成 12，报 `FAIL DG27 … 实测 13 个包，metrics.packages=12`；DG28 同理，把 `metrics.prove.obligations` 临时改成 30，报 `FAIL DG28 0/3 … proved=29 与 obligations=30 不等`（`pub fn` 数与 `proof_ensure` 数也一并报出）；还原后均 `PASS`。这两条的共同点：数字本来就在 `metrics.json` 里，缺的只是「有人拿仓里的真数去对」。

**DG29 的负例演练（2026-12-23 实测）**：DG29 不是「先绿再演练」——它上线时先红了：`response-to-committee` 第 13、90 行与自查表 5.11 还写着 0.15.1 那次发布的 `run 50945548102` 与 `main @ e565d3a`，`docs gate` 全绿放行了整整一轮，是人工逐行核对才发现的。把这三处改成 `run 51293754249` / 发布证据提交 `8f96525` 后转绿。为避免「刚好写对」，把 `metrics.ci.run` 临时改成 `50000000000`，报 `FAIL DG29 0/3 … run 51293754249，metrics.ci.run=50000000000`；把 `metrics.ci.head` 改成 `1234567`，报 `FAIL DG29 0/1 … head 8f96525，metrics.ci.head=1234567`；还原后 `PASS`。同一批把 `TEST_REPORT` 里 0.7.2 / 0.7.3 的历史 run 行、申报书里 0.8.1 的旧 run 行加了 `metrics:history` 标记——它们是**历史证据**，不是现值，标记是本仓区分两者的唯一合法方式。DG29 的两条边界写在判据旁：不联网验证 run 是否真存在（门禁必须离线可跑，只保证「声称 == 单一事实源」）；日期类声称（复核日 / 上架日）仍无门禁，属人工核对范围。 <!-- metrics:history 0.15.2 -->
**DG30 的负例演练（2026-12-23 实测）**：DG29 落地后剩下的那条人工边界就是日期。DG30 首跑是绿的（3 处日期声称正好都对），所以三项判据逐一打坏验证：把 `metrics.published_at` 临时改成 `2026-12-22`，报 `FAIL DG30 docs/submission-202612.md:21 发布日 2026-12-23，metrics.published_at=2026-12-22`；把 `metrics.date` 改成 `2026-12-22`，自查表三处复核日同时报红（33 / 128 / 143 行）；再在文档里临时写一句 `2026-12-25 已发布` 验证未来日期守卫（报「晚于 metrics.date」）。还原后 `PASS`。这条门禁刻意只管三类句式，不管散文里的一切日期——`2027-01-15 计划提交` 这种未来计划不是「既成事实」，守卫只看含「复核/复测/已发布/已上架」的句子。 <!-- metrics:history 0.15.2 -->
**DG23 句式扩容（2026-12-23 实测）**：DG23 原只认四种写法，「mooncakes 最新发布 0.15.0」这类同样把旧版本当现状的句子能整句漏过（上一轮已把它写进已知边界）。本轮补两条正则：「最新发布 X」「最新版本 X」，夹具 27 → 29。演练方式与上一批不同——现在没有真漏网可抓，所以往自查表临时注入一行 `mooncakes 最新发布 0.15.0`，门禁立刻报 `FAIL DG23 docs/review-checklist-202612.md:160 最新发布 X 写作 0.15.0，metrics.version=0.15.2`，删掉后转绿。仍未覆盖的是「最新一次发布是 X」这种中间插词的写法——正则要求「最新发布」紧邻，刻意不去追散文语序。 <!-- metrics:history 0.15.2 -->
**DG31 的负例演练（2026-12-23 实测）**：这是第一条去问 git 要证据的门禁——前三十条全在比对「文档之间」与「文档和脚本之间」的一致性，没人问过 tag 那棵树到底是什么版本。首跑是绿的（`tag v0.15.2` 指向版本号提交、`moon.mod` 为 0.15.2、且在 HEAD 历史内），所以逐条打坏：把 `metrics.published` 改成 0.15.1，报「`metrics.version=0.15.2` 与 `published=0.15.1` 不等：当前树不是已发布状态」；改成 0.15.3，报「tag v0.15.3 不存在」+「`git tag --list` 为空」；再叠一个假的 `.git/shallow` 模拟浅克隆，第三行报错变成可操作的「把 docs gate job 的 checkout 改成 `fetch-depth: 0`」。测试环境也据此改了：ci.yml 的 check job 换成 `fetch-depth: 0`，否则这条门禁在 CI 里只会报「浅克隆没 tag」而永远不会真的校验。

**DG32 的负例演练（2026-12-24 实测）**：known-gaps 是本仓唯一一份「自己承认做不到什么」的台账，49 条编号被 AGENTS、架构文档、三份受审材料反复引用，此前没有任何门禁——删一条定义、把 `GAP-48` 写丢、或者正文引用一个从未定义的编号，全都静默通过。首跑绿（49 条定义、GAP-1…GAP-49 连续无缺号，活文档 + 根目录文档共 58 处引用全部有定义），随后三项逐一打坏：删掉 `GAP-48` 的定义行，报 `FAIL DG32 0/2 … 缺号：GAP-48` + `悬空引用：GAP-48（response-to-committee / review-checklist / submission 三处）`；在 §9 前临时插入一句引用一个从未定义的编号，报 `FAIL DG32 … 悬空引用：（docs/doc-governance.md）`；把 `GAP-49` 定义行复制一份，报 `FAIL DG32 … 重复定义：GAP-49`。三项还原后均 `PASS`、`docs gate: green`。演练本身还抓到一次自伤：§8 表里为解释判据写了一个具体的三位数编号，被自己的门禁判成悬空引用——说明这条规则连描述它的文字都管，改成不提具体数字的措辞后转绿。边界：只扫活文档与根目录文档，`src/**/*.mbt` 注释里的 `GAP-N` 不在范围内（代码注释是局部说明，不是对外承诺），若将来要纳入，需先清一遍注释里的旧编号。

**DG33 的负例演练（2026-12-24 实测）**：这条门禁的来由不是构想，是 DG32 那轮顺手扫出来的旧伤——CHANGELOG 的 DG29 条目被 PowerShell 反引号转义吃成 BEL（`a）与 CR（`r），整条截断成两行，渲染出来只是「少了个字母、多了个换行」，人眼和已有的一整套门禁都发现不了。首跑绿（241 份受管文本文件，只有 `\t \n \r`），随后两次注入：在 `known-gaps` 顶部写入 BEL，报 `FAIL DG33 0/1 … 第 9 行 控制字符 0x07`；换成 DEL（0x7f），报 `… 控制字符 0x7f`；还原后 `PASS`、`docs gate: green`。判据只看受版本管理的文件，含 NUL 的按二进制跳过——因此 PNG / PDF / 制品不会被误伤。夹具 39 → 44（含一条专门的「行号必须指对第 2 行」）。

**DG34 的负例演练（2026-12-24 实测）**：DG13 只查「那个脚本文件在不在」，DG14 只查 `moon check` 那一行的 `--warn-list +73`；没有任何门禁管过「文档写的 flag 脚本认不认」。评审照着 README 敲一条少个字母的开关，脚本会把未知参数当没传、静默跑默认路径——文档说跑的是 A，实际跑的是 B。首跑直接抓出两处**解析器自己的误报**，而非文档缺陷：README 第 204 行把 `check_licensing.mjs` 与 `license_banner.mjs --check` 写在同一句、TEST_REPORT 第 7 行把 `moon check --warn-list +73` 与 `scripts/check_pages.mjs` 并排写，按「整行归第一个脚本」的粗解析就会把隔壁命令的 flag 算错人。改成按字符位置把每个 flag 归给它前面最近的 `node scripts/…`，两处误报消失。随后两次真演练：注 `--write-metric`（少 s）与 `--selfcheck`（少连字符），报 `FAIL DG34 0/2 … scripts/coverage.mjs 不认 --write-metric` / `… scripts/check_docs.mjs 不认 --selfcheck`，归因各自正确；还原后 `PASS`。演练还暴露第二个问题：判据读的是脚本源码，而我在 DG34 的注释里举了 `--selfcheck` 这个反例，等于门禁被自己的说明文字说服——先剥掉块注释与整行注释再判，才真的抓到。夹具 44 → 49（含一条「只写在注释里的 flag 不算」）。

**DG35 与 `collect_metrics.mjs` 的负例演练（2026-12-24 实测）**：L4 的上一轮只做到「改 `metrics.json` 之后徽章自动重渲染」，数字本身仍是手抄。`pages.checks` 就是典型：`check_pages` 从 163 变 164 之后，除了重跑没人会知道，DG20/DG22 只校验文档之间一致。先写回填器 `scripts/collect_metrics.mjs`（pages.checks / packages / mutation.total 三个字段从仓库实况复算，`--check` 只比对不写），再加 DG35 把「`metrics.pages.checks` == `check_pages` 实测项数」钉进 CI。演练：把 `pages.checks` 改成 162，报 `FAIL DG35 … 实测 163 项，metrics.pages.checks=162`；`collect_metrics.mjs` 一次回填（`pages.checks: 162 → 163`）后绿。

这一轮真正的教训来自回填器自己：第一版数 `moon.pkg` 没排除 `examples/`，把 19 个包写进 `metrics.packages`，随即 `check_pages` 报 `FAIL package count 19`——自动回填也能制造新错，而且比手抄更隐蔽，因为它自称「从仓库实况复算」。改成与 DG27 同口径（根包 + 12 子包，排除 `playground` / `examples`）后才一致。第二条边界是平台：本机 `moon test --target native` 实测 531，而 metrics 记的是 CI 的 534，差 3 条是 `examples/tls_loopback`（GAP-50）。所以采集器**刻意不写 tests**——在 Windows 上自动回填 531 会把口径差异洗成「事实」。夹具 49 → 52。

**DG36 的负例演练（2026-12-24 实测）**：这条门禁不是设想出来的，是重排回应信时**自己踩出来的**——回应信从 9 章改成「一页结论 / 五次驳回一览 / 前四次驳回 / 逐条证据索引」后 §3 换了内容，而申报书里那句「同批消解的另外 8 项缺陷（F-05~F-12）见 response §3」还在原地：节号**存在**，讲的事**没了**，所有数字门禁全绿。DG6 只问「链接指向的文件在不在」，从没人问过「你引的那一节还是你以为的那一节吗」。首跑即红（`FAIL DG36 0/8`，8 条正是 F-05…F-12 逐个落空），把该句改指到 `test-audit-20261214.md` §11（F-05~F-12 的真出处）后转绿。判据分三层：目标必须是三份受审材料之一；§N 必须在目标标题集合里（`## 3.` 与 `## 三、` 两种写法都认，中文数字折成阿拉伯）；同一处点名的 `F-NN`（含 `F-05~F-07` 区间展开）必须真的出现在目标正文——前两层只保证「节在」，第三层才保证「节里真有这件事」。边界两条：只扫三份材料互指，其它文档对历史版本章节的追述不参与（历史不是承诺）；围栏代码块内的示例引用不参与。夹具新增 6 条（节存在 / 节不存在 / 目标不是受审材料 / F 编号在目标里 / F 编号不在目标里 / 区间端点缺一），52 → 58。

**判据自己的夹具**：这几条规则的正则与判定函数不再只靠人手改文档演练。`node scripts/check_docs.mjs --self-check` 内置 58 条夹具（dg23 六种版本句式各一条正例、`tag v0.15.1` 不应命中；dg24 三种驳回句式、「前四次 / 第三次」相对序数必须不命中、阿拉伯数字写法；dg26 矩阵完好 / 少一个 / 重号必伴缺号 / 编号跳号；dg32 台账完好 / 悬空引用 / 缺号 / 重号 / 从 GAP-2 起缺首条；dg33 干净文本 / BEL / ESC / DEL / 行号必须指对；dg34 flag 存在 / 拼错 / 脚本不存在 / 非 node 命令 / 只写在注释里不算；dg35 项数一致 / 差一项 / 输出读不到项数；dg36 节存在 / 节不存在 / 目标非材料 / 缺陷编号在不在 / 区间缺端点），CI 第一步就跑；判据被改坏会先在那里红，而不是等到评审看到旧数字。

## 9. 成熟度

| 级别 | 状态 | 依据 |
| --- | --- | --- |
| L1 随机型 | 已越过 | 曾有分层与模板，但数字靠手写 |
| L2 规范型 | 已越过 | 有 `known-gaps`、`TEST_REPORT`、复验清单 |
| L3 度量型 | 已越过 | 有单一事实源与 36 条可执行门禁（DG1–DG36），CI 已强制（DG19） |
| L4 闭环型 | **当前（部分达成，2026-12-23）** | 徽章 / 落地页统计 / 安装版本已由 `node scripts/render_metrics.mjs` 从 `docs/metrics.json` 反向渲染（`--check` 接入 CI，过期即红）；仍手写：`metrics.json` 本身的采集（测试、覆盖率、变异的输出由人汇总回填） |
| L5 自适应型 | 远期 | 由 `moon info` / 测试输出自动生成 `metrics.json`，文档数字零手写 |

跃迁条件：先把「改 `metrics.json`」这一步交给发版脚本（L3→L4），再谈由 `moon info` / 测试输出自动生成。跳过闭环直接上自动生成，只会得到「自动写错的数字」。

L4 的边界（写清以免自我表扬）：`render_metrics.mjs` 只吃「结构固定」的位置——README 的四个数字徽章、`docs/index.html` 的品牌徽章 / 安装命令 / stat-grid 四项。散文里的数字结构各异（一句话里可能同时有测试数、覆盖率、日期），机器改写风险高于收益，仍走「人写 + DG2–DG5 / DG12 / DG15 / DG22 / DG27 / DG28 单向校验」。所以本轮是 L4 的**构件级**达成，不是全量。

## 10. 落地顺序

1. **建事实层**：`docs/metrics.json` 收口全部数字；正文只引用。
2. **建索引层**：`docs/README.md` 登记每份文档的状态、作用、读序。
3. **建门禁层**：`node scripts/check_docs.mjs` 本地可跑；PR 模板加一行「文档门禁已过」。
4. **降级历史**：给过期文档加快照抬头，停止回写；历史数字加 `metrics:history` 标记。
5. **接外环**：发版清单固定为「`metrics.json` → `CHANGELOG.md` → 索引状态 → 全量门禁」。
6. **接 CI**：`check_docs.mjs` 与 `check_pages.mjs`、`check_licensing.mjs` 并列，失败阻断合并。

## 11. 命名与放置

- 根目录只允许七份 Markdown：`README.md`、`CHANGELOG.md`、`CONTRIBUTING.md`、`CODE_OF_CONDUCT.md`、`SECURITY.md`、`AGENTS.md`、`THIRD_PARTY_NOTICES.md`。
- 评审/申报类文档进 `docs/`，文件名带年月（`*-202612.md`）；冻结后不再改名，靠抬头标快照。
- 一次性产物进 `.scratch/<YYYY-MM>/`（已 gitignore），不得留在根目录。
- 归档文档进 `docs/archive/`，索引里单列，不与现行文档混排。
- 许可正文的重复是**有意设计**（`docs/licenses/` 必须与根文件字节一致），由 licensing 门禁 LIC4 守护，不适用「单一副本」规则。
