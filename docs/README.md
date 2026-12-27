# 文档索引（docs/）

> 状态：【现行 · 0.15.3】｜责任：walkzzz｜数字口径：docs/metrics.json（`node scripts/check_docs.mjs` 校验）

本目录是 gbz185.mbt 的全部工程文档入口。**唯一的数字来源是 [`metrics.json`](metrics.json)**；任何文档里出现的测试数、覆盖率、变异数都应与它一致，由 `node scripts/check_docs.mjs` 在提交前校验。治理规则见 [`doc-governance.md`](doc-governance.md)。

## 读序

| 你是 | 建议顺序 |
| --- | --- |
| 评审 / 组委会 | [mvp-credential-chain.md](mvp-credential-chain.md) → [review-checklist-202612.md](review-checklist-202612.md) → [TEST_REPORT.md](TEST_REPORT.md) → [known-gaps.md](known-gaps.md) |
| 下游使用者 | [architecture.md](architecture.md) → [assertion-spec-map.md](assertion-spec-map.md) → [migration.md](migration.md) → [comparison.md](comparison.md) |
| 维护者 | [doc-governance.md](doc-governance.md) → [metrics.json](metrics.json) → [roadmap.md](roadmap.md) → [known-gaps.md](known-gaps.md) |

## 现行文档

| 文档 | 作用 | 何时读 |
| --- | --- | --- |
| [doc-governance.md](doc-governance.md) | 文档治理规范：分层、状态、门禁 DG1–DG39、豁免机制 | 改文档前 |
| [metrics.json](metrics.json) | 单一事实源：版本、测试、覆盖、变异、页面、命令 | 写任何数字时 |
| [architecture.md](architecture.md) | 包结构、依赖方向、sans-I/O 边界 | 接入前 |
| [standard-conformance.md](standard-conformance.md) | GB/Z 185-2026 七分部逐条对照与缺口 | 对标标准时 |
| [assertion-spec-map.md](assertion-spec-map.md) | §9 断言要素 ↔ 字段 ↔ 规范串 `@1`–`@4` | 改 §9 时 |
| [mvp-credential-chain.md](mvp-credential-chain.md) | 凭证验证 → 断言 → 会话授权闭环的证据包 | 复审 / 答辩 |
| [control-loop.md](control-loop.md) | `control/` 增强层：控制卡、错误预算、证据包 | 需要可观测性时 |
| [migration.md](migration.md) | 0.6 → 0.8 的破坏性变更与迁移步骤 | 升级时 |
| [comparison.md](comparison.md) | 与相邻方案的能力对比 | 选型时 |
| [performance.md](performance.md) | 基准实测与口径 | 评估开销时 |
| [security.md](security.md) | 威胁模型与安全边界 | 安全评审 |
| [roadmap.md](roadmap.md) | 版本路线与完成状态 | 排期 |
| [design-history.md](design-history.md) | 逐版本设计过程概要：设计问题 → 决策 → 代价，含走偏与回头 | 追溯为何这样设计 |
| [known-gaps.md](known-gaps.md) | 真话台账：每个未兑现承诺的编号、证据、关闭条件 | 任何承诺前 |
| [TEST_REPORT.md](TEST_REPORT.md) | 测试矩阵、覆盖率、变异、基准 | 复验质量 |
| [artifact-probe.md](artifact-probe.md) | 制品探针：从 mooncakes 拉已发布版本跑通 185.4 §7/§8 | 验证发布物可用 |
| [test-audit-20261214.md](test-audit-20261214.md) | 授权链路测试系统审计：四层模型、状态向量、缺陷与盲区台账 | 安全复评 |
| [hardening-20261218.md](hardening-20261218.md) | 0.15.0 加固记录：规范串转义、wire 三分型、Int32 范围、证书键与挑战熵下限 | 安全加固 / 复验 |
| [hardening-20261219.md](hardening-20261219.md) | 0.15.0 第二轮加固：安全整数域、空种子守卫、AIP 对端/发送者容量 | 安全加固 / 复验 |
| [hardening-20261220.md](hardening-20261220.md) | 0.15.0 第三轮加固：注册响应 AIC 校验、接收空发送者、MQ 队列表容量与扇出原子预检 | 安全加固 / 复验 |
| [test-system-audit-20261220.md](test-system-audit-20261220.md) | 全仓库测试系统审计（L1–L4/状态向量）与第四轮加固：快照隔离、证据包防刷、预算数值饱和、变异器反馈修正 | 测试系统 / 安全复评 |
| [hardening-20261220-r5.md](hardening-20261220-r5.md) | 0.15.0 第五轮加固：挑战非正 TTL、空会话授权、审计快照、路由/委托空标识 | 安全加固 / 复验 |
| [hardening-20261221-r6.md](hardening-20261221-r6.md) | 0.15.1 第六轮加固：注册序列回滚与耗尽、凭证缺时钟、断言序列饱和、空白声明、空会话/裸群组边界 | 安全加固 / 复验 |
| [hardening-20261224-r7.md](hardening-20261224-r7.md) | 第七轮加固（随 0.15.3 发布）：Republish 原版本在线判据、证据包空白接受人、挑战与断言缺时钟 | 安全加固 / 复验 |
| [review-checklist-202612.md](review-checklist-202612.md) | 可勾选的复验清单（命令 + 期望输出） | 发版 / 复审 |
| [acceptance-20261231.md](acceptance-20261231.md) | 对照 12 月验收指南九条的自查：判据 / 命令 / 实测结果 + 平台口径 + 与参照项目对照 | 验收 / 抽查 |
| [coldread-20261224.md](coldread-20261224.md) | 冷读复现记录：空目录按回应信 §6 敲一遍的逐步耗时与三个发现 | 复审前 / 答辩 |
| [submission-202612.md](submission-202612.md) | 十二月黑客松申报材料（0.15.3 口径，含逐批整改与五次驳回回应） | 报名 |
| [response-to-committee-202612.md](response-to-committee-202612.md) | 对组委会历次关切的答复；§8 为立项评审版回复正文（复制即用） | 答辩 |
| [committee-qa-20261224.md](committee-qa-20261224.md) | 立项答辩问题预判：十问十答（凭什么信 / 覆盖率口径 / 变异质量 / 1.0 差额 / 边界自认） | 立项答辩 |
| [proposal.md](proposal.md) | 立项申报书（背景、目标、里程碑） | 立项 |
| [proposal-osc2026.md](proposal-osc2026.md) | OSC 2026 议题提案 | 投稿 |
| [licensing-review.md](licensing-review.md) | 许可与分发合规审查记录 | 分发前 |
| [licenses/README.md](licenses/README.md) | 站点分发的许可正文说明 | 部署站点 |
| [licenses/THIRD_PARTY_NOTICES.md](licenses/THIRD_PARTY_NOTICES.md) | 第三方归属（与根文件字节一致，LIC4 校验） | 合规审计 |

## 历史快照（数字冻结，不随版本回写）

| 文档 | 时点 | 说明 |
| --- | --- | --- |
| [acceptance.md](acceptance.md) | 0.7.3 | 验收材料逐条对应 |
| [assessment.md](assessment.md) | 0.7.3 | 九维自评与评分 |
| [GATE_REPORT.md](GATE_REPORT.md) | 0.7.3 | 上游库质量门禁复评（§1–§5 为 0.2.0，§6 为 0.4.0，§7 为 0.6.0） |
| [production-readiness.md](production-readiness.md) | 0.7.3 | 生产就绪勾选表 |
| [osc2026-review.md](osc2026-review.md) | 0.7.3 | OSC 2026 自查报告 |
| [committee-qa-202612.md](committee-qa-202612.md) | 0.6.2 | 答辩问题预判与答复强度 |
| [fusion-review-0.6.0.md](fusion-review-0.6.0.md) | 0.6.0 | 本体—增强—边界融合评审 |
| [page-test-report-round2.md](page-test-report-round2.md) | v0.2.1 | 演示页第二轮实测 |
| [archive/page-test-report-round1.md](archive/page-test-report-round1.md) | v0.2.1 | 演示页第一轮实测（归档） |

快照的用途是留证，不是现状。引用前先看本表时点；需要当前数字时用 [`metrics.json`](metrics.json)。

## 维护

- 新增文档：必须在本文登记，并在前 10 行写 `> 状态：【现行 · 版本】｜责任：…`，否则 `check_docs.mjs` 的 DG7/DG8 会失败。
- 数字变更：先改 [`metrics.json`](metrics.json)，再改正文；正文里只允许出现 `metrics.json` 认可的值。
- 记录历史：活文档中的历史数字必须在行内写 `<!-- metrics:history 0.7.3 -->`；整份历史文档用快照抬头。
- 根目录只允许 `README.md` / `CHANGELOG.md` / `CONTRIBUTING.md` / `CODE_OF_CONDUCT.md` / `SECURITY.md` / `AGENTS.md` / `THIRD_PARTY_NOTICES.md` 七份 Markdown；其余文档一律进 `docs/`。
