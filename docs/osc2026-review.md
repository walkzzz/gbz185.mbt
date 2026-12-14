# OSC 2026 自查报告（gbz185.mbt 0.6.0，2026-12-10 按 0.7.3 更新）

> 状态：【快照 · 0.7.3】｜责任：walkzzz｜本文数字为 0.7.3 时点实测值，不随版本回写；当前口径见 docs/metrics.json


> 0.7.3 时点更新：测试 352/352（Windows 349）、便携 311×3；覆盖率整仓 2439/2895 = 84.2%（排除 `playground` 92.4%，取代旧「11 包 96.8%」口径）；变异 65/65；远端 `main` = `f81d440`（tag `v0.7.3`），CI 11/11。下文保留原数字处即 0.6.0 时点记录。


> 依据：`osc2026-guide`（OSC2026 章程 + 参赛指南），检查本地仓库 `E:\AA_WP\forMoonHankson\gbz185.mbt`。
> 检查时间：2026-12-08；检查方式：本地命令 + 仓库文件，不依赖线上章程页面。
> 事实与推断分开标注：**[事实]** 为命令/文件直接结果，**[推断]** 为依据章程的判断，**[待确认]** 为本地无法判定。

## 0. 状态更新（2026-12-08）

| 原问题 | 现状 | 证据 |
|---|---|---|
| P1 未发布到 mooncakes.io | **已关闭** | registry `latest_version` 已到 `0.7.3`（2026-12-10） |
| P2 无 Gitlink remote | **仍缺**，但不构成 2026 黑客松阻塞（官网验收六条只要求公开仓库，Gitlink 是 OSC2026 口径） | `git remote -v` 仅 origin（GitHub） |
| P3 0.6.0 未提交 | **已关闭** | 0.6.0 commit `21dd5ea`、0.7.3 代码 commit `f81d440` 均已 push，tag `v0.7.3` 已推（其后仅文档提交） |
| P4 申报书超长 | **已关闭** | `docs/proposal-osc2026.md` 28 行 |

> 下文 §1–§3 为 2026-12-08 白天的原始判定，保留作过程记录；与本节冲突处以本节为准。

## 1. 总体判断

**[推断]** 工程质量已明显超过 OSC2026 的验收线，**但当前状态“不能直接提交验收”**：4 项提交前问题里有 3 项是材料/流程硬伤（未发布、无 Gitlink、0.6.0 未提交），不是代码问题。代码侧只有 1 项（格式）在本轮被发现并已修好。

- 代码与工程质量：**达标且超出**（四目标零警告、352/311×3、覆盖率 84.2%、65/65、162 页检、LOC 6416 非测试行）。
- 验收硬标准第 8 条「发布到 mooncakes.io」：**未满足**（已发布最新为 0.4.1）。
- 验收硬标准第 2 条「GitHub 和 Gitlink 公开可访问」：**未满足**（本地仅配置 GitHub remote）。
- 「提交记录清晰」：**存在风险**（0.6.0 全部改动仍在工作区，未提交）。

## 2. 提交前需要处理的问题（硬阻塞）

| # | 问题 | 证据 | 影响 | 处理 |
|---|---|---|---|---|
| P1 | **未发布到 mooncakes.io** | `moon search gbz185` 返回 `walkzzz/gbz185.mbt@0.4.1`；`moon.mod` 已是 0.6.0 [事实] | 直接卡验收第 8 条；且审核若以已发布版本为准，`sm`/`control` 不在其中 | 维护者执行 `moon publish --dry-run` → `moon publish`（需账号授权，本轮未执行） |
| P2 | **Gitlink 仓库缺失** | `git remote -v` 仅 `origin git@github.com:...` [事实] | 卡验收第 2 条（GitHub 与 Gitlink 需同步公开） | 建 Gitlink 仓库并 `git remote add gitlink <url>` + `git push gitlink main`（Gitlink 账号由你操作） |
| P3 | **0.6.0 未提交** | `git status`：72 个已改 + 6 个未跟踪（`control/`、4 篇新文档、30 行申报书）[事实] | 远端仓库缺控制层与新文档，与申报书「已交付」不一致；提交记录不清晰 | 分批提交（建议：control 实现 → 测试/变异 → 文档 → CI），不要空提交或拆分凑数 |
| P4 | **申报书超长** | 原 `docs/proposal.md` 131 行 > 章程「Markdown ≤30 行」[事实+章程] | 形式审查可能退回 | 已产出 `docs/proposal-osc2026.md`（28 行，含仓库链接） |

> P1 需你的 mooncakes 账号；P2 需 Gitlink 账号；P3 涉及提交历史，均未擅自执行。

## 3. 需要进一步确认的问题

- **[待确认] 赛事轮次**：章程「阶段三：项目验收」写的是 7 月 11–17 日，当前为 12 月 8 日。请确认本轮属于 OSC2026 的哪一轮，还是季度黑客松（后者适用另一份章程，验收口径不同）。
- **[待确认] Gitlink 是否已建仓**：本地无 remote，无法判断线上是否已有同名仓库。
- **[待确认] 已发布 0.4.1 与申报书口径**：审核方若只看 mooncakes 已发布版本，会看不到 MQ/国密/控制层；建议 P1 完成后再提交验收。
- **[待确认] 仓库可见性**：验收要求公开可访问，本地无法判断远端是否 public。

## 4. 建议改进

1. **申报/验收材料分层**：`proposal-osc2026.md`（28 行，提交用）↔ `proposal.md`（完整版，仓库内备查），避免“申报书太长、文档太薄”两头不讨好。
2. **CI 已满足**「覆盖检查、构建、测试」：`ci.yml` 含 check / contract / prove / test-native×3 OS / test-portable×3 / coverage / mutation。建议 P3 提交时把 `mutation` job 一起推上去，让远端首次跑出绿。
3. **发布前跑一次**：`moon publish --dry-run`，确认 12 包全部进入分发包（尤其 `sm` native-only、`control`），并核对 `moon.mod` 的 `name` 与 GitHub 账号一致（已一致：`walkzzz/gbz185.mbt`）。
4. **敏感信息**：`docs/proposal.md` 第 7 行含手机号与邮箱（此处不重复内容）。对外公开仓库建议改为邮箱或 GitHub 主页，避免公开 PII。
5. **提交信息**：40 个 commit 已满足「10–20 个有效 commits」，不需要再补；关键是让 0.6.0 的改动以 4–6 个有意义的提交落地。

## 5. 已检查的证据

| 检查 | 命令 / 文件 | 结果 |
|---|---|---|
| 工具链 | `moon version --all` | `moon 0.1.20261126`、`moonc v1.0.0-rc1`、`moonrun 0.1.20261126`（新于 0.10.7 要求） |
| 模块配置 | `moon.mod` | `walkzzz/gbz185.mbt`、`0.6.0`、MIT、repository 指向 GitHub |
| 提交历史 | `git log --oneline` | **40 commits**，分支 `main`，满足 10–20 有效提交 |
| 远端 | `git remote -v` | 仅 GitHub；**无 Gitlink** |
| 已发布版本 | `moon search gbz185 --limit 5` | **0.4.1（403 downloads）**，非 0.6.0 |
| 构建门禁 | `moon check --deny-warn --target all` | 退出码 0，零警告 |
| 测试 | `moon test --target native` | 352/352（Linux，2026-12-10 复跑；Windows 349/349） |
| 格式 | `moon fmt --check` | **首次失败**（`control/control_test.mbt` 长行未折行）→ 已 `moon fmt` 修复 → 复检退出码 0 |
| 可运行示例 | `moon run examples/echo_demo --target native` | 正常输出（注册/发送/接收/扇出/会话计数） |
| 代码规模 | `.mbt` 行数统计 | 13135 行（含测试），**6416 行非测试**，远超 4k 参考线 |
| 仓库洁净 | `git ls-files` | 构建产物/缓存被跟踪数 **0**；`.gitignore` 覆盖 `_build`、`.mooncakes`、`*.coverage` |
| 许可证 | `LICENSE` + `moon.mod` | MIT，与上游兼容，`THIRD_PARTY_NOTICES.md` 有披露 |

## 6. 可选环境建议

- 工具链满足要求，无需升级；`moonbitlang/skills` 相关技能已在本机可用（`moonbit-*` 系列）。
- 若要让本地与 CI 完全一致，建议核对 `ci.yml` 里 `MOONBIT_VERSION: latest` 与本地 `0.1.20261126` 的差异，并在 release 记录 `moon version`（对应 `production-readiness.md` E5）。

## 7. 下一步（按依赖顺序）

1. 你确认赛事轮次与 Gitlink 状态（§3）。
2. 提交 0.6.0（P3）→ 推送 GitHub。
3. 建/同步 Gitlink（P2）→ 推送。
4. `moon publish` 0.6.0（P1）→ 用 `moon search` 复验。
5. 提交 `proposal-osc2026.md`（P4）与验收材料 `acceptance.md`。
## 8. 附：若本轮实际走「2026 黑客松（十一月赛）」

> 依据官网快照（https://moonbitlang.github.io/Hackathon2026/，2026-12-08）：黑客松与 OSC2026 是两套规则，本报告 §2 的 P1/P2 在黑客松口径下**不是门槛**。

| 本报告原判断 | 黑客松口径下的修正 |
|---|---|
| P1 未发布 mooncakes = 硬阻塞 | **不适用**：官网六条验收未要求发布，属加分项 |
| P2 无 Gitlink = 硬阻塞 | **不适用**：只要公开 GitHub 仓库 |
| P3 0.6.0 未提交 = 风险 | **仍然成立**：要求“公开仓库 + 连续可追踪提交记录”，且已有项目须有本期实质新增 |
| P4 申报书 131 行超长 | **不适用**：只需“一页项目说明”，`proposal-osc2026.md`（28 行）可直接用 |

黑客松六条对本项目的对照：MoonBit 为主 ✅；仓库公开（待 P3 提交后成立）；能运行 ✅（`moon run examples/echo_demo --target native`）；工作有效 ✅（0.6.0 控制层为本期新增，需在说明中写明）；开源合规 ✅（MIT + 移植来源）；AI 可解释 ✅（AI 使用章节 + 实测门禁）。

季度评分四维的现有证据：工程深度（352/311×3、65/65 变异、84.2% 整仓覆盖）、技术贡献（12 包 sans-I/O + 29 条证明义务 + 控制卡四档判据）、生态增量（国标七分部映射；**缺外部基线对比数据，是当前最弱一维**）、开发与验证（变异/覆盖/CI/证明闭环 + 复算命令）。

剩余动作：提交并推送 0.6.0 → 在报名表填公开仓库 + 一页项目说明 → 加入赛事群并把昵称改为 GitHub ID。
