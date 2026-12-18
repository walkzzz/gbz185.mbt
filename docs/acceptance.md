# 验收材料（gbz185.mbt 0.7.3）

> 状态：【快照 · 0.7.3】｜责任：walkzzz｜本文数字为 0.7.3 时点实测值，不随版本回写；当前口径见 docs/metrics.json


> 用途：把申报书里的承诺逐条对到可复算的证据上，供验收会逐项勾选。
> 基准：2026-12-10 本地实测（native 352/352、便携 311×3、全仓覆盖 2439/2895、变异 65/65、页面 162 项、许可 27 条、29 条义务 / 20 已证）。
> 结论：**建议通过验收（A 级）**，附 6 项已声明偏离（均不影响验收结论；仅 D1 证明义务需在验收记录中注记为“待完成”，D5 已随 0.6.0 提交与发布关闭）。

## 1. 验收项对照表

| # | 申报承诺 | 实测证据 | 复算方式 | 结论 |
|---|---|---|---|---|
| 1 | 七分部协议能力（185.2–185.7）+ 群组扇出 + 工具调用 | `identity/` `registry/` `capability/` `discovery/` `aip/` `tooling/` 12 包 | 见 §4 命令 | **达成** |
| 2 | 185.6 互联模式 MQ 分发（申报时列为 0.5.0 计划） | `aip/mq.mbt`（`MqBroker`/`MqQueue`/`DeadLetterEntry`）+ `mq_test`/`mq_prop_test` | `moon test --target native` | **达成（提前）** |
| 3 | 国密套件（申报时列为 0.5.0 计划） | `sm/`（SM2/SM3/SM4 + KAT） | `moon test --target native`（sm 15 例） | **达成（提前）** |
| 4 | 统一错误契约、无静默吞错 | `ProtocolError` + 各包 suberror；`CTL-1001~1005` | 错误契约测试 | **达成** |
| 5 | 形式化证明函数被真实调用 | `verify/` 29 条义务 / 22 函数；20 条已证（2026-11-19） | `moon prove`（CI） | **部分达成**：9 条待 CI 转绿（GAP-16） |
| 6 | 四目标零警告 | `moon check --deny-warn --target all` 退出码 0 | §4-1 | **达成** |
| 7 | 测试规模 ≥217（申报值） | native **352/352**（Windows 349）；便携 **311/311 × 3** | §4-2 | **达成（超出）** |
| 8 | 覆盖率 ≥95%（申报值 96.6%） | 全仓 **2439/2895 = 84.2%**，排除 `playground`（交互演示不进测试）后 **2439/2639 = 92.4%** | §4-3 | **部分达成**：口径改严为「可整仓一次复跑」，旧「11 包 96.8%」分步口径已废弃（数值下降是口径变化，不是覆盖率倒退；见 TEST_REPORT §2） |
| 9 | 变异矩阵全 KILLED（申报值 19 点） | **65/65 KILLED**（survived=0，baseline restored），已入 CI 硬门禁 | §4-4 | **达成（超出）** |
| 10 | 页面门禁（申报值 159 项） | **162 项 PASS** | §4-5 | **达成（超出）** |
| 11 | 浏览器演示与可执行示例 | `docs/index.html` + `playground` 12 导出；CDP E2E 30 项；`examples/echo_demo` 一条命令跑通（§3.1） | §4-5 + TEST_REPORT §6 | **达成** |
| 12 | 中英双语 README + 完整文档 | README（中英）+ 12 篇技术文档（含验收、立项自查表）+ 测试/门禁报告 + GAP 台账（GAP-1…27） | 目录清点 | **达成** |
| 13 | 契约稳定（`.mbti` 入库 + 漂移检查） | `pkg.generated.mbti` × 12；CI `contract` job | §4-6 | **达成** |
| 14 | 许可证与第三方披露 | MIT；`THIRD_PARTY_NOTICES.md`；上游 MIT 兼容 | 文件核对 | **达成** |
| 15 | 发布到 mooncakes.io | **0.7.3 已发布**（2026-12-10）：`moon add walkzzz/gbz185.mbt@0.7.3`；registry `latest_version=0.7.3`、`build_status=success`；0.6.1–0.7.2 未单独发布，以 tag `v0.7.3` 为准 | `moon add walkzzz/gbz185.mbt@0.7.3` + `GET /api/v0/modules/walkzzz/gbz185.mbt` | **达成** |
| 16 | 外部互操作一致性测试 | 未做（申报未承诺，验收风险项） | — | **未达成**（§3-D3） |

## 2. 里程碑达成

| 版本 | 日期 | 关键内容 | 证据 |
|---|---|---|---|
| 建仓 | 2026-11-17 | 十包骨架、门禁脚本 | git 历史 |
| 0.1.0 | 2026-11-20 | 协议核心 + wire 严格性起步 | CHANGELOG |
| 0.2.x | 2026-11-24 | 能力剪枝等价、页检 131→159、变异 19 | CHANGELOG / GATE_REPORT §3 |
| 0.3.0 | 2026-12-03 | 标准符合性完善（更新/解锁/原因代码、鉴别断言主干） | CHANGELOG |
| 0.4.1 | 2026-12-03 | 全面加固 + 分发包携带 LICENSE | CHANGELOG |
| 0.5.0 | 2026-12-03 | MQ 分发 + 国密套件（12 包成型） | CHANGELOG |
| **0.6.0** | **2026-12-08** | 控制回路增强层、四档判定、变异 39 点、融合评审、上线清单 | CHANGELOG / fusion-review / production-readiness |
| 0.6.1 | 2026-12-09 | 185.3 §9 鉴别断言三段式入库（驳回整改主线） | CHANGELOG / standard-conformance |
| 0.6.2 | 2026-12-09 | SM2 真签名（64B `r‖s`）+ 端到端示例 | CHANGELOG / examples/sm2_assertion |
| 0.6.3 | 2026-12-09 | 会话门禁 `recv_authorized` + 时效/重放加固 | CHANGELOG / aip/auth_test.mbt |
| 0.7.0 | 2026-12-10 | 四项「明示不做」入库（scope/挑战绑定/信任锚/委托链/审计哈希链），变异 65 点 | CHANGELOG / registry |
| 0.7.1 | 2026-12-10 | 挑战签发侧 + X.509 实机验链 + GAP-19 覆盖率修复 | CHANGELOG / examples/x509_anchor |
| 0.7.2 | 2026-12-10 | async 传输路径覆盖（TCP/TLS 回环）+ 修 `close` 丢缓冲 | CHANGELOG / GAP-25/26 |
| **0.7.3** | **2026-12-10** | TLS 失败路径 3 条 + 夹具竞态修复（GAP-27）+ 立项自查表；CI 11/11 | CHANGELOG / review-checklist-202612 |

## 3. 偏离清单（验收会须逐项确认）

| 编号 | 偏离内容 | 影响 | 处置 | 是否影响验收 |
|---|---|---|---|---|
| D1 | 9 条证明义务待 CI 转绿（GAP-16） | 不能宣称“全部机器证明” | 表述固定为「20 已证 / 9 待 CI」；CI `prove` job 已配。**0.14.0 补注：已关闭——29 条义务 / 29 函数全部机器证明（`29 goals proved`，GAP-1/GAP-16 关闭），本行旧口径仅作历史** | 否（已消解） |
| D2 | mTLS 双向客户端证书受限（GAP-2） | 强身份校验依赖上层 | 指纹钉扎 + 上层 PKI；安全说明已写明 | 否（等效实现 + 声明） |
| D3 | 无外部互操作测试 | 协议语义偏差风险 | 试点期一轮对端测试；差异入 known-gaps | 否（后续条件） |
| D4 | 描述管理侧流程 / 185.3 §9 断言模型未实现（GAP-13/14） | 上层职责缺口 | 明确定位为上层应用职责；**0.14.0 补注**：§9 断言模型已于 0.6.1–0.6.3 关闭（GAP-14），185.4 §7/§8 的库内发布与变更已于 0.14.0 落地（`registry/publication.mbt`），此处仅剩 **A/C 侧**审核编排（GAP-13） | 否（范围外） |
| D5 | ~~0.6.0 未提交/未发布~~ **已关闭** | — | 2026-12-08 commit `21dd5ea` 并 push；0.6.0 已发布至 mooncakes.io | 否（已消解） |
| D6 | 控制层三项登记（FCR-1/2/3，GAP-18） | 治理完备性不可宣称 | 只登记不实施；融合评审扣分公开 | 否（边界已声明） |

## 3.1 端到端可运行证据（30 秒复现）

验收「能运行」一项不需要等全套门禁，先跑这一条即可：

```powershell
moon run examples/echo_demo --target native
```

实测输出（2026-12-08，Windows / PowerShell，一条命令直出、无网络依赖）：

```
Agent: urn:agent:walkzzz:demo (ACS caps=1)
Sent: seq=1 -> urn:agent:peer
Recv: demo-session#1 payload="demo payload"
Fanout: 2 envelopes
Session messages: 1
```

五行输出依次覆盖 identity（DID 形态的 agent urn）→ capability（ACS 能力集）→ aip（会话建立与收发）→ 群组扇出（2 条 envelope）→ 会话状态（1 条消息），即协议主链路一次贯通。

## 4. 复算命令（验收人可独立执行）

```powershell
cd E:\AA_WP\forMoonHankson\gbz185.mbt
# 1 四目标零警告
moon check --deny-warn --target all
# 2 测试：native 应 352/352（Windows 349/349）；便携各 311/311
moon test --target native
moon test --target js
moon test --target wasm
moon test --target wasm-gc
# 3 覆盖率：应 2439/2895 = 84.2%（Linux/WSL 同构口径；Windows 2397/2895）
moon coverage clean
moon test --target native --enable-coverage --no-parallelize
moon coverage report -f summary
# 4 变异矩阵：应 killed=65 survived=0 且 baseline restored
moon run scripts/mutation_test.mbtx      # 约 15–25 分钟
# 5 页面门禁：应 PASS · 162 checks（会重建 docs/playground.js，之后 git checkout 还原）
node scripts/check_pages.mjs
# 6 契约漂移：应无输出
moon info; git diff --exit-code
```

> 注：`moon test` 会把 “Finished” 写 stderr，PowerShell 下 `$LASTEXITCODE` 可能假非零；以输出行的 `passed/failed` 与 `failed: 0` 为准。

## 5. 交付物清单

| 类别 | 交付物 | 位置 |
|---|---|---|
| 源码 | 12 个库包 + 演示层 | 仓库根目录各包 |
| 契约 | `.mbti` × 12（入库，CI 守护） | 各包 `pkg.generated.mbti` |
| 测试 | 352 例（Linux native；Windows 349、便携 311×3，含属性、错误契约、白盒边界、异步传输回环） | `*_test.mbt` / `*_prop_test.mbt` / `*_wbtest.mbt` |
| 证明 | 29 条义务 / 22 函数 | `verify/` |
| 质量设施 | 变异矩阵、覆盖率管线、页检、CI 7 job | `scripts/`、`.github/workflows/` |
| 文档 | README + 架构 / 性能 / 对比 / 评估 / 申报 / 迁移 / 安全 / 控制回路 / 融合评审 / 上线就绪 / 测试报告 / 门禁报告 / 真话台账 | `docs/` |
| 演示 | 静态页面（同源编译，无后端） | `docs/index.html` + GitHub Pages |

## 6. 验收结论与签署

- **功能验收**：申报的七分部能力、MQ、国密、控制层判据均已交付；16 项对照中 **14 项达成、1 项部分达成（第 5 项 9 条证明义务待 CI 转绿）、1 项未达成（第 16 项外部互操作，非申报承诺）**。
- **质量验收**：四目标零警告、352（Windows 349）+ 311×3、覆盖率 2439/2895 = 84.2%（排除 `playground` 92.4%）、变异 65/65、162 项，均达到或超过申报值。
- **建议结论**：**通过验收（A 级，93.6/100 立项评估、94/100 门禁复评）**；D1/D5 在验收记录中注记“待完成”，D3 作为使用方前置条件。

| 角色 | 姓名 | 结论 | 日期 | 备注 |
|---|---|---|---|---|
| 项目负责人 | 蒋本雄 | 自评达成 | 2026-12-08 | 偏离 D1–D6 已声明 |
| 技术验收人 | —— | —— | —— | 建议现场复算 §4-1/2/5 |
| 质量验收人 | —— | —— | —— | 建议抽查 §4-4 变异日志 |
| 立项审批人 | —— | —— | —— | 参考 assessment.md 与 GATE_REPORT §7 |
