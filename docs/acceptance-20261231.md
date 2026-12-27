# 验收自查（对照 12 月验收指南九条）

> 状态：【现行 · 0.15.3】｜责任：walkzzz｜数字唯一来源：docs/metrics.json｜自查日期：2026-12-27

验收口径：2027 年 1 月第一周按 **12 月 31 日 23:59 的仓库快照** 验收。本文把验收指南九条逐条落成「判据 → 可重跑命令 → 本轮实测结果」，评审不必相信本文，照命令敲一遍即可复核。所有命令在 Windows 11 + `moonc v1.0.0-rc3+59b6157b9`（2026-12-22）上实测；CI 在 ubuntu / windows / wasm / js / wasm-gc / prove / mutation 七个作业上并行复核同一份提交。

## 一、九条逐项

| # | 验收要求 | 判据（怎么算通过） | 自查命令 | 本轮实测 |
| - | - | - | - | - |
| 1 | MoonBit 为主要实现语言，`moonc` ≥ 1.0.0-rc3 | 编译器版本 ≥ 1.0.0-rc3；仓库以 `.mbt` 为主 | `moonc -v` | `v1.0.0-rc3+59b6157b9 (2026-12-22)`；源码 100% `.mbt`（`moon` 侧 `0.1.20261218`） |
| 2 | GitHub 公开可访问、提交记录清晰 | `visibility=PUBLIC`；提交为「一类事一条」的主题式提交 | `gh repo view walkzzz/gbz185.mbt --json visibility,licenseInfo,defaultBranchRef` | `PUBLIC`、`MIT`、默认分支 `main`；提交标题形如 `docs(0.15.2): …`、`feat(registry): …`，均带「为什么」正文 |
| 3 | 源代码结构清晰、能完成声明的核心功能 | 一包对一部分；每包有 `.mbti` 契约；能被外部模块 `moon add` 消费 | `moon info`（契约）/ 见第 8 条探针 | 13 包（`arch` 根包 + 七部分 + `wire`/`verify`/`control`/`transport_async`/`sm`/`signer`），`.mbti` 全入库且 CI 比对漂移 |
| 4 | README 说明目标、安装、用法、示例，并可复现 | README 含「环境要求 / 安装 / 快速开始（可直接跑通）/ 可运行示例 / 从零复现」五节，示例实测有输出 | 见 §二「复现四条命令」 | 五节齐备；快速开始的清单实测输出已写进 README（本轮修掉旧示例在 `NoIdentity` 上中止的问题） |
| 5 | 使用 CI，覆盖检查、构建、测试 | workflow 含 check / 四目标 test / prove / mutation / coverage / 契约漂移 | `gh run list --workflow ci.yml` | 最近一次 run 10 个作业全绿（macOS 按需跳过），见 §三 |
| 6 | 至少一个可运行示例或最小样例 | 一条命令能跑出可读输出 | `moon run examples/echo_demo --target native` | `Replay rejected: true` / `Tampered claims rejected: true` / `Guarded chain: authorized=true recv=true revoked_rejects=true` / `Session messages: 1` |
| 7 | 完整测试覆盖核心功能路径 | 四目标全绿；核心包行覆盖 ≥ 95% | `moon test --target native`、`moon test --target js\|wasm\|wasm-gc` | Windows 报 `Total tests: 535, passed: 535, failed: 0`；Linux/macOS 为 538（差额 3 条 Windows 不编译的 TLS 用例）；便携三目标各 `480` 全过；核心 12 包行覆盖 99.6% |
| 8 | 发布到 mooncakes.io | `moon add walkzzz/gbz185.mbt@<版本>` 能在干净模块里跑通 | 见 §二「制品探针」 | `0.15.3` 已在 mooncakes；探针模块 `moon add` 后运行成功（输出见下） |
| 9 | OSI 认可许可证；移植部分符合原许可 | 根 `LICENSE` 为 OSI 许可；上游归属进 `NOTICE`；分发目录许可齐全 | `node scripts/check_licensing.mjs` | MIT 全文 + `LICENSES/` + 根 `NOTICE`（保留华为归属行与各上游声明）；许可检查 27/27 通过 |

## 二、复现与探针（把上面四条命令原样敲一遍）

复现（干净克隆，本机热缓存 38 秒走完）：

```bash
git clone https://github.com/walkzzz/gbz185.mbt.git && cd gbz185.mbt
moon check --target all --warn-list +73 --deny-warn   # 首次自动拉取依赖
moon test --target native
moon run examples/echo_demo --target native
```

制品探针（只经公开 API 消费已发布版本，与仓库内部结构无关）：

```bash
mkdir probe && cd probe
printf 'name = "probe/gbz185_probe"\n\nversion = "0.1.0"\n' > moon.mod
moon add walkzzz/gbz185.mbt@0.15.3
# 按 README「快速开始」写 moon.pkg + main.mbt
moon run . --target native
```

探针实测输出（2026-12-27）：

```
seq=1 to=urn:agent:group:ops id=urn:agent:probe:node-1#1
json={"envelope_version":"1","protocol":"aip","sender_urn":"urn:agent:probe:node-1","recipient_urn":"urn:agent:group:ops","seq":1,"timestamp":0,"kind":"event","payload":"hello"}
```

## 三、CI 证据

发布取证用 run `52078012859`（`e558534`）：10 个作业全部 success——`check`（四目标，`--warn-list +73 --deny-warn`）、native 测试（ubuntu + windows 两个作业）、js / wasm / wasm-gc 测试、`moon prove`（Why3 + Z3）、mutation matrix、coverage analyze、`.mbti` 契约漂移检查；`moon test --target native (macos-14, 按需)` 按设计跳过（托管 macOS runner 长期不分配，见 known-gaps）。

一处发布顺序的教训照实记：发布提交 `7587ff5` 那一轮 run 里 `check` 作业是红的，红的只有 DG31——当时 `git tag v0.15.3` 才在本机打完、还没推，而 DG31 的判据是「仓库里存在这个 tag」。tag 推送后其直接后继 `e558534` 的 run 转绿，故发布证据取 tag 推送之后的那一轮；要避免这种「先推提交再推 tag」，顺序应是先打并推 tag、再让 CI 取证。CI 装的是 `latest` 工具链，所以「工具链一升级就红」这件事被流水线当场暴露，而不是留到验收。

## 四、平台口径（评审最容易被绊的一处）

同一条 `moon test --target native` 在 Linux/macOS 报 538、Windows 报 535，差额是 `examples/tls_loopback` 里 3 条带 `#cfg(not(platform="windows"))` 的 TLS 用例——Windows 的 schannel 只接受 PKCS#12，与库语义无关。这不是「跳过」也不是「本地环境问题」，两侧都是全绿；判断口径只看 `failed: 0`。

## 五、与参照项目（abc2midi，约 70 分档）的对照

验收提到「完成度、代码质量达到 abc2midi 水平大概率能过」。按这两维自评（不吹）：

| 维度 | 本仓库现状 | 判定 |
| - | - | - |
| 完成度：声明的功能是否真能跑 | 七部分条文各有实现与入口；`examples/` 四条命令可跑；制品可被外部模块消费 | 高于参照（参照是单体工具，本仓库是被依赖的库，两者形态不同） |
| 完成度：文档是否够读 | README 中英双语 + 49 份文档（活文档 33 份，全带状态抬头与责任栏） | 相当或更高 |
| 代码质量：结构 | 一包一部分、`.mbti` 契约入库并防漂移、sans-I/O、策略全注入 | 更高 |
| 代码质量：测试 | 四目标用例全绿；核心行覆盖 99.6%；变异 174/174 KILLED；29 条形式化义务由 CI 证明 | 更高 |
| 短板（主动认） | ① 无第三方互操作实证（只有本栈两端互测）；② `transport_async` 的 `.mbti` 契约仍缺（GAP-7）；③ SM2 非常量时间（GAP-20）；④ 覆盖率整仓一次命令跑不通、靠逐包求和（GAP-19）；⑤ 派生数字（单文件覆盖、冷读耗时）不在 CI 重跑（GAP-51） | 已知边界，全部登记在 docs/known-gaps.md，不藏 |

一句话：**功能面与质量面的证据都比参照项目厚，短板集中在「与外部世界的实证」而不是「自身是否完整」**——这也是立项后三个月里程碑（docs/roadmap.md）第一条要补的。

## 六、本轮到 12-31 快照之间还做与不做

- 做：只做文档与验收材料的口径同步；任何代码改动都要走「改 → 四目标测试 → 门禁 → 提交 → CI 绿」，并确认 mooncakes 版本与仓库版本一致（当前均为 0.15.3）。
- 不做：不为了「好看」改 API、不新增未测功能、不动 `0.15.3` 的发布制品（版本与仓库一致是验收第 8 条最容易翻车的地方）。
- 快照后：`main` 保持可克隆可复现；1 月第一周的复核者按本文 §二 敲四条命令即可。

数字若与 `docs/metrics.json` 不一致，以 `metrics.json` 为准，并按门禁（DG2–DG5 / DG35 / DG39）回改本文。
