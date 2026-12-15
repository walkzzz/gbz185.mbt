# 许可与分发合规整改说明（回应报名初审驳回）

> 状态：【现行 · 0.12.0】｜责任：walkzzz｜数字口径：docs/metrics.json（`node scripts/check_docs.mjs` 校验）


本文件逐条对应 MoonBit 开源大赛-十二月黑客松组委会对 `gbz185.mbt` 报名材料的驳回理由，给出整改后的落点、可复验命令与本轮**未**主张的事项。所有落点均为仓库内真实文件，可直接打开核对。

- 仓库：<https://github.com/walkzzz/gbz185.mbt>
- 整改提交：见本文件所在提交（`git log --oneline -1 -- docs/licensing-review.md`）
- 机器校验入口：`node scripts/check_licensing.mjs`（LIC1–LIC9，已接入 `.github/workflows/ci.yml` 的 `check` job）

## 一、逐条回应

### 1. `docs/playground.js` 直接分发 core 编译代码，但提交内未携带 Apache-2.0 正文与适用的 IDEA NOTICE 归属内容；“根 MIT + 依赖名称表”不能代替 Apache §4(a)(d)

事实确认：`docs/playground.js`（427 KB）由 `moon build --target js --release playground` 生成，含 `moonbitlang/core` 的编译输出（例如 `_M0TPC28internal7strconv9FloatInfo` 等符号），原文件无任何许可声明；`THIRD_PARTY_NOTICES.md` 当时只有一张依赖名表。

整改：

| 义务 | 整改落点 | 说明 |
| --- | --- | --- |
| §4(a) 提供许可证副本 | `LICENSES/Apache-2.0.txt`（11,367 字节） | 取自工具链 `~/.moon/lib/core/LICENSE` 的逐字原文，未改写 |
| §4(a) 站点侧同址副本 | `docs/licenses/Apache-2.0.txt` | 与根文件逐字节一致（LIC4 校验 sha256）；站点即产物分发目录，接收者拿到 JS 的同级就能拿到正文 |
| §4(d) 随附 NOTICE 归属内容 | 根 `NOTICE`（全文 12,710 字节 / 正文 11,834 字节） | 适用范围声明 + `moonbitlang/core` NOTICE 逐字原文，含 `This product includes software developed at International Digital Economy Academy (https://www.idea.edu.cn/).` 及 fdlibm/v8/Go/musl/Arm/FreeBSD 等改编声明与各自许可证全文 |
| §4(d) 站点侧同址副本 | `docs/licenses/NOTICE` | 与根 `NOTICE` 逐字节一致（LIC4） |
| 产物内可追溯线索 | `docs/playground.js` 首部 `/*! @license gbz185.mbt */` 许可头 | 由 `scripts/license_banner.mjs` 幂等注入；`scripts/check_pages.mjs` 在每次 `copyFileSync` 之后调用，`pages.yml` 在复制到 `_site/` 之后再调用一次，重建不会丢头 |
| wasm 产物 | `playground.wasm` | WASM 无法内嵌注释，采用“随附本目录”方式满足 §4(a)/(d)；`pages.yml` 部署时执行 `node scripts/check_licensing.mjs --site _site`，缺正文或 NOTICE 则部署失败 |
| 义务索引 | `THIRD_PARTY_NOTICES.md` §2 | 表格逐条列出 §4(a)/§4(b)/§4(c)/§4(d) 的落点与核对方式；§4(b) 明确“未修改 core 任何文件”，故无修改声明义务 |

复验：

```bash
node scripts/check_licensing.mjs
# LIC1 Apache 正文完整 / LIC2 NOTICE 与工具链原文 sha256 一致 / LIC4 站点副本字节一致 / LIC5 产物许可头在位
node scripts/license_banner.mjs --check docs/playground.js
head -20 docs/playground.js
```

### 2. 上游 MIT 版权文字虽从根 LICENSE 移除，仍可在 `docs/proposal.md` 与 `CHANGELOG.md` 找到（本轮未据此判定遗漏）

事实确认：提交 `f564db7`（"use canonical MIT text so GitHub license detection succeeds"）把根 `LICENSE` 换成标准 MIT 文本，上游版权行随之消失；`docs/proposal.md` 第 52 行仍写着 `MIT（Copyright (c) Huawei, Inc. and its affiliates.）`，但只有一句话，没有许可全文。

整改：`THIRD_PARTY_NOTICES.md` §3 新增“上游移植来源（MIT）”专节，包含

- 上游项目与链接：`UCToo/agentskills-runtime`（仓颉实现）
- 版权行：`Copyright (c) Huawei, Inc. and its affiliates.`
- MIT 许可全文（代码块，逐字）
- 本仓库自有部分（`Copyright (c) 2026 蒋本雄 (walkzzz)`）与上游部分的许可关系说明

这样满足 MIT“在软件的所有副本或实质性部分中保留版权声明与许可声明”的要求，且不改动根 `LICENSE` 的 GitHub 识别结果。LIC9 断言该版权行在 `THIRD_PARTY_NOTICES.md` 中有权威落点。

### 3. `CODE_OF_CONDUCT.md` 的改编来源已标明，但未明示适用 CC BY 4.0

整改：`CODE_OF_CONDUCT.md` 的“归属”节补充明确表述——改编自 Contributor Covenant 2.1，原文以 Creative Commons Attribution 4.0 International（CC BY 4.0）发布，本改编文本同样以 CC BY 4.0 授权，附许可链接，并声明不含非商业/`NoDerivatives`/`ShareAlike` 附加限制。LIC6 校验 `CC BY 4.0` 字样存在。

### 4. 没有找到覆盖这些缺项的另行授权

本轮不主张任何“另行授权”。整改路径是把缺项本身补齐：许可正文、NOTICE 归属、产物许可头、上游 MIT 全文、行为准则许可声明，全部落在仓库内并接门禁。`docs/proposal.md`、`README.md` 的许可段同步改写为指向这些文件的索引，避免出现“声明与文件不一致”的第二类问题。

## 二、门禁（防止回退）

| 门禁 | 位置 | 触发时机 |
| --- | --- | --- |
| `scripts/check_licensing.mjs`（LIC1–LIC9） | `.github/workflows/ci.yml` → `check` job | 每次 push / PR |
| `scripts/check_licensing.mjs --site _site` | `.github/workflows/pages.yml` → `Assemble site` | 每次 Pages 部署前 |
| `scripts/license_banner.mjs` | `scripts/check_pages.mjs`（复制产物后）、`pages.yml`（复制到 `_site` 后） | 页面自检 / 部署 |

LIC1–LIC9 覆盖：正文存在与完整性；NOTICE 与来源记录（`docs/licenses/notice-source.json`）的 sha256 一致，且当前工具链 NOTICE 提到的每个改编文件路径都被收入（漏归属即失败、版本措辞差异只告警）；§4 映射与组件表；站点副本字节一致；产物许可头与其指向；CC BY 4.0 声明；首页可见归属；`moon.mod` 与 `LICENSE` 自洽；上游版权行落点。

## 三、边界声明（本轮不主张的内容）

- **未修改** `moonbitlang/core`、`moonbitlang/async`、`cc06b/mooncry` 的任何文件，也未重新分发其源码；因此不涉及 §4(b) 的修改声明义务。
- **未对 core 的许可做任何解释性扩展**：本仓库不声明 core 为 MIT，也不声明本项目整体为 Apache-2.0。
- 版本号保持 `0.6.0`：本轮改动为仓库侧许可/分发与构建链，不改库行为，也未重新发布至 mooncakes；CHANGELOG 在 0.6.0 段落下以“许可与分发合规（2026-12-09）”子节记录。
- NOTICE 的同步依赖工具链：若 `moon` 升级导致 `~/.moon/lib/core/NOTICE` 变动，LIC2 会因 sha256 不一致而失败；此时执行 `node scripts/check_licensing.mjs --sync` 重新生成根 `NOTICE` 与 `docs/licenses/NOTICE`，并提交两处变更。
