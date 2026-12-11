# gbz185.mbt 项目申报书（OSC 2026）

> 状态：【快照 · 0.7.3】｜责任：walkzzz｜本文数字为 0.7.3 时点实测值，不随版本回写；当前口径见 docs/metrics.json


- **项目名称**：GB/Z 185-2026《人工智能 智能体互联》七部分协议栈的 MoonBit 实现
- **参赛者**：蒋本雄（GitHub：walkzzz）
- **仓库**：https://github.com/walkzzz/gbz185.mbt
- **方向**：MoonBit 协议基础库（移植项目，MIT）

**项目简介**
把 GB/Z 185.1–185.7 的智能体互联协议要素落成 12 个 MoonBit 包：身份码、注册鉴权、能力描述、发现、信封与防重放、群组扇出、工具调用、国密套件、控制回路判据；核心 sans-I/O，四目标（native/js/wasm/wasm-gc）编译。

**现有基础（0.7.3，2026-12-10 实测）**
- 12 包 + 演示层；四目标 `moon check --deny-warn --warn-list +73` 零警告
- 测试 native 352/352（Windows 349）、便携 311×3；覆盖率 2439/2895 = 84.2%（排除 `playground` 92.4%）
- 变异矩阵 65/65 KILLED（CI 硬门禁）；证明 29 条义务（20 已证 / 9 待 CI）
- 身份鉴别断言三段式 + SM2 真签名 + 会话门禁 + scope / 挑战绑定 / 信任锚 / 委托链 / 审计哈希链（初审驳回整改，见 [review-checklist-202612.md](review-checklist-202612.md)）
- 页面门禁 162 项；`moon run examples/echo_demo --target native` 可直接运行
- mooncakes.io 已发布 `0.7.3`（2026-12-10）；仓库 main 含 tag `v0.7.3`（0.7.3 代码提交 `f81d440`，其后仅文档提交）
- 文档：中英 README + 架构 / 性能 / 对比 / 迁移 / 安全 / 控制回路 / 验收 / 上线清单

**本次计划新增**
CI 补齐 9 条证明；外部互操作一致性测试；跨版本并存升级与回滚实证；`transport_async` 契约补齐。

**技术路线**
条文级审计（237 条）→ 分批整改 → 加固（严格 wire、确定性输出、容量防护）→ 四目标零警告 + 变异 + 覆盖率 + 页检 → SemVer 版本门禁。

**预期交付**：12 包协议栈（已交付）+ 控制层增强 + 身份鉴别断言闭环；测试 ≥350；文档与真话台账持续同步；mooncakes.io 发布。

**移植说明**：源自 agentskills-runtime（仓颉，MIT，https://gitcode.com/UCToo/agentskills-runtime）；仅取协议核心，不移植调度 / skills / 端点；本项目 MIT，保留版权与来源。

**AI 使用**：AI 辅助实现与文档，人工负责条文核对与验收拍板；验收以实测门禁为准。
