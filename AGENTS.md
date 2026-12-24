# gbz185.mbt Agent Guide

MoonBit 项目：**walkzzz/gbz185.mbt** —— GB/Z 185-2026《人工智能 智能体互联》协议栈（13 包：wire/arch 根包/identity/registry/capability/discovery/aip/tooling/transport_async/verify/sm/signer/control）。依赖：moonbitlang/async@0.22.9、cc06b/mooncry@0.95.0（transport_async 与 sm 使用）；核心协议包零 mooncakes 依赖（sm 与 signer 为 native-only：sm 依赖 mooncry + wire，signer 依赖 sm + registry + wire）。

## One-Line Summary

gbz185.mbt 是国标协议栈**库**（非应用）：wire 统一错误契约 + 七部分协议建模 + 传输扩展；协议核心 sans-I/O，鉴权（CAIVerifier）与工具绑定（ToolCallable/handler）全部 trait/闭包注入。

## Developer roles and trust boundary

- **核心开发者**（walkzzz）：拥有协议语义正确性、wire 契约、verify 证明函数与包边界（依赖方向 aip→discovery 单向等钉扎决策，见 ARCH §2.5）。
- **下游应用开发者**：组合各包（registry/capability/discovery/aip/tooling），实现 `CAIVerifier`/`ToolCallable` 注入；不触碰内部字段（priv 化）。
- **传输扩展开发者**：接入 `TcpChannel`/`TlsTcpChannel` 或自研 Transport；不经核心改协议语义。
- **最终用户**：信任测试矩阵与形式化证明（verify 29 goals proved / 29 函数，CI `moon prove` 全绿）。

## Commands（门禁纪律）

```bash
moon check --target all --warn-list +73 --deny-warn   # 与 CI 逐字一致；+73 开 unnecessary_annotation（本地漏开曾致 CI run #100 红）
moon test --target native             # 538/538（seed 固定可复现）
moon run examples/echo_demo --target native   # 演示含 `Guarded chain: authorized=... recv=... revoked_rejects=...`
moon test --target js                 # 480/480；wasm / wasm-gc 同（transport_async / sm / signer / examples/sm2_assertion 为 native-only）
moon run examples/echo_demo --target native  # 端到端演示（§9 走 SM2 真签名）
moon fmt                              # 格式化
moon info                             # 更新 .mbti 契约（git 入库，diff 必查；当前工具链不覆盖 native-only 包——transport_async / sm，GAP-7）
moon bench --target native            # 4 项基准（dispatch / lookup / wire / 能力检索）
node scripts/check_pages.mjs          # 展示页自检（结构 / 移动端导航 / 钩子 / 12 导出 / AIP·URN·MCP 语义，163 项）
node scripts/check_licensing.mjs       # 许可与分发：LIC1–LIC9（Apache-2.0 §4(a)/(d) / 上游 MIT / CC BY 4.0）
node scripts/check_docs.mjs            # 文档治理：DG1–DG36（数字口径 / 断链 / 状态抬头 / 索引覆盖 / 历史标记 / 版本声称 / CHANGELOG 顶部 / 变异点数 / 代码路径引用 / check 命令口径 / 缺陷计数 / 页面项数 / 驳回次数 / 包数 / 证明义务）
node scripts/collect_metrics.mjs         # L4 回填：pages.checks / packages / mutation.total 从仓库实况复算（--check 只比对）
node scripts/render_metrics.mjs --check  # L4：metrics.json → README 徽章 / 落地页统计（改数字后重渲染，CI 过期即红）
node scripts/check_docs.mjs --self-check   # DG23/DG24/DG26/DG29/DG30/DG31/DG32/DG33/DG34/DG35/DG36 判据的负例夹具（改正则必须先过这 58 条，CI 第一步就查）
node scripts/license_banner.mjs --check docs/playground.js   # 产物许可头是否在位

# 发布纪律：`moon publish` 打包的是工作树，不看 .gitignore —— 发布前必须清掉 `_coverage/`
# 等报告与临时目录（0.13.2 曾把 7 个覆盖率 HTML 一起打进制品）；发布后用 `moon add` 探针核对包里没有这些目录。
```

覆盖率（整仓 `moon coverage report -f summary` 会报 `conflicting trace metadata`——上游合并缺陷，串行同样复现，GAP-19；`scripts/coverage.mjs` 改为逐包报告后求和）：

```bash
node scripts/coverage.mjs                 # 核心 12 包（含 native-only 的 sm / signer），排除 transport_async / playground / examples
node scripts/coverage.mjs --all           # 连演示与传输扩展一起看，并列出无可用 trace 的包
node scripts/coverage.mjs --run           # 先 moon coverage clean + 插桩测试再汇总（约 3 分钟）
node scripts/coverage.mjs --write-metrics # 把核心合计写回 docs/metrics.json
# 目标：>= 95%（当前核心 3168/3180 = 99.6%，2026-12-21 复算）
```

形式化验证走 WSL（Windows 本地 moon prove 有 `\\?` mkdir 平台 bug——EINVAL/EACCES，勿反复重试）：

```bash
wsl -e bash -c "cd /mnt/d/forMoonbit/gbz185.mbt && ~/.moon/bin/moon prove"   # 2026-12-18 实测：29 goals proved / 1 of 1 packages proved
```

## Mock Pattern

- 测试一律走 `FakeTransport`（内存直连 sans-I/O）或 seed 数据（`generate_dispatch_envelopes`/`generate_mutated_envelope`/`generate_mock_nodes`），不起真 socket。
- **MoonBit test 块不可调 async fn**（4149）——async E2E 只走 cmd main + shell 脚本模式。
- bench 文件必须在 `*_test.mbt` 模式内且 test 块无名（官方 API：`b.bench(name=..., fn(){...})` + `b.keep(...)`）。

## Rules

- wire 数字字段显式 `Json::number(x.to_double())`（**Int64 的 ToJson 序列化为字符串**——防 JS 精度丢失）；Option[X] 无 `.to_json()`，显式 match。
- 跨包实现 trait 需 `pub(open) trait`；`#derive(Eq, Debug)` 必配 `pub extend T with Eq::{equal, not_equal}` + `pub extend T with @moonbitlang/core/debug.Debug::{to_repr}`。
- 函数值字段调用必须括号：`(entry.handler)(inv)`。
- 注释纪律：中英双语 doc 只写非自明语义，禁止零价值注释。
- 文档即实现：任何协议语义变更先改 `docs/TEST_REPORT.md` 对应节，再动实现。
- 变异基线：`scripts/mutation_test.mbtx` 174 变异点全 KILLED（击杀率 100%）是回归红线（判据为显式 `--target native`——本工具链裸 `moon test` 默认便携目标，不含 native-only 包）；变异 old_sub 必须随实现演进同步更新（曾因签名重构出现 NOT-APPLIED）。
- 行尾与写入纪律：库内与检出统一 LF（`.gitattributes` `* text=auto eol=lf`，仅 `*.ps1` / `*.bat` / `*.cmd` 保留 CRLF）。改写大文档用 `[IO.File]::WriteAllText` 或 node `fs.writeFileSync`；**禁止**用 PowerShell 双引号字符串承载含反引号的 Markdown（`` `a `` 会变 BEL、`` `r `` 会变 CR，曾把 CHANGELOG 条目吃成两行）。提交前必看 `git diff --stat` 行数。
- 已知边界见 `docs/known-gaps.md`（真话台账），README 只写能力不写尚未兑现的承诺。
- 工具链浮动（GAP-49）：CI 只能装 `MOONBIT_VERSION: latest`（版本化二进制 403）。0.1.20261218 起上游新增 `pub_struct_all_private` 告警、`.mbti` 首行文案由「Generated using `moon info`」改为「Generated file」——代码没动也会红。处置：句柄类型写 `pub(all) struct`（字段仍 `priv`，契约只差关键字）；contract job 逐行比对跳过首行。上游再改版可能再红，按同法适配并更新 GAP-49。
- 排序语义：MoonBit `Compare for String` 是 shortlex（长度优先）——不要假设 `sort()` 为字典序；新增确定性清单 API 须在 doc 中写明。
- 覆盖率口径：native 插桩点（full_summary），排除 transport_async/playground/examples；数字只改 docs/metrics.json，其余文档引用它，由 check_docs.mjs 校验（DG2–DG5）。
- 文档状态：docs/ 每份文档前 10 行必须有 > 状态：【现行|快照 · 版本】｜责任：…；历史数字行加 <!-- metrics:history 版本 -->；新增文档须登记进 docs/README.md（DG7/DG8）。
- 新增 API 纪律：每个公开函数至少一处黑盒断言 + 可被变异矩阵覆盖（当前 174 个变异点全部有对应断言）。
