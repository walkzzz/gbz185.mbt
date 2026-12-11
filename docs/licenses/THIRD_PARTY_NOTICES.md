# 第三方组件与分发声明（Third-Party Notices）

> 状态：【现行 · 0.8.0】｜责任：walkzzz｜数字口径：docs/metrics.json（`node scripts/check_docs.mjs` 校验）


本仓库同时分发**源代码**与**编译产物**（GitHub Pages 站点的 `playground.js` / `playground.wasm`，由 `moon build --target js|wasm-gc --release playground` 生成）。因此除源码层面的许可证声明外，还必须满足 Apache License 2.0 第 4 条对**目标代码分发**的要求：向接收者提供许可证副本（§4(a)）、保留 NOTICE 归属内容（§4(d)）。

本文件是这些义务的**唯一索引**：每条义务对应仓库中的一个具体路径，可直接核对。

## 1. 组件清单

| 组件 | 版本 | 许可证 | 用途 | 是否进入分发产物 |
| --- | --- | --- | --- | --- |
| [moonbitlang/core](https://github.com/moonbitlang/core) | 工具链内置（moon 0.1.20261126） | Apache-2.0 | MoonBit 标准库；`playground.js` / `playground.wasm` 内含其编译输出 | **是** |
| [moonbitlang/async](https://github.com/moonbitlang/async) | 0.22.9 | Apache-2.0 | `transport_async` 异步 TCP/TLS 通道 | 否（仅 native/wasm 测试目标链接） |
| [cc06b/mooncry](https://github.com/cc06b/mooncry) | 0.95.0 | Apache-2.0 | `transport_async` 的 SHA-256（对端证书指纹钉扎）；0.2.0 国密通道基础 | 否（同上） |
| [UCToo/agentskills-runtime](https://gitcode.com/UCToo/agentskills-runtime) | — | MIT | 本项目移植的协议语义上游（仓颉实现） | 是（作为衍生源码的来源） |

核心协议包（`wire` / `arch` / `identity` / `registry` / `capability` / `discovery` / `aip` / `tooling` / `verify`）不依赖上述 MoonBit 生态第三方包，仅依赖 `moonbitlang/core`。

## 2. Apache-2.0 §4 义务 → 仓库落点

| 条款 | 义务 | 本仓库落点 | 核对方式 |
| --- | --- | --- | --- |
| §4(a) | 向接收者提供许可证副本 | 仓库根 `LICENSES/Apache-2.0.txt`（11,367 字节，取自工具链 `~/.moon/lib/core/LICENSE` 逐字原文）；站点发布目录 `docs/licenses/Apache-2.0.txt`（同一文件，随 `playground.js` 一起被部署） | `node scripts/check_licensing.mjs`（LIC1/LIC4）比对两侧 sha256 |
| §4(b) | 修改过的文件须带显著修改声明 | 不适用：本项目未修改 `moonbitlang/core` 的任何文件，仅调用其公开 API 并由官方工具链编译 | — |
| §4(c) | 保留源码中的版权、专利、商标与归属声明 | `moonbitlang/core` 源码不经本仓库再分发，故无源码副本需保留；其归属内容以 NOTICE 形式随产物分发（见 §4(d)） | — |
| §4(d) | 若产品含 NOTICE 文件，则分发的衍生作品必须包含该 NOTICE 的归属内容 | 仓库根 `NOTICE`（适用范围声明 + `moonbitlang/core` NOTICE 逐字原文，全文 12,710 字节 / 正文 11,834 字节）；站点 `docs/licenses/NOTICE` | `node scripts/check_licensing.mjs`（LIC2/LIC4）：正文与 `docs/licenses/notice-source.json` 记录的 sha256 一致，且工具链 NOTICE 提到的每个改编文件路径都已覆盖 |
| §4 附加 | 产物内应有可追溯的许可线索 | `docs/playground.js` 顶部 `/*! ... */` 许可头由 `scripts/license_banner.mjs` 幂等注入，构建后可复现 | `node scripts/license_banner.mjs --check docs/playground.js` |

### `moonbitlang/core` NOTICE 的关键归属行（逐字）

```
This product includes software developed at
International Digital Economy Academy (https://www.idea.edu.cn/).
```

其后的改编声明涵盖 `double/exp`（v8）、`math/hypot`（fdlibm，Sun）、`internal/strconv`、`bigint`（Go）、musl、Arm（Rich Felker）、FreeBSD 等，并附各自许可证全文。上述全部内容**未经删改**地保留在根 `NOTICE` 与 `docs/licenses/NOTICE` 中。

> 正文取自上游仓库 <https://raw.githubusercontent.com/moonbitlang/core/main/NOTICE>（2026-12-09），是工具链内 `~/.moon/lib/core/NOTICE` 的超集：后者列出的每个改编文件路径都已包含在前者中。
> 门禁不要求与“本机工具链副本”逐字相同（工具链版本会变，逐字比对只会制造假红），而是判定**路径覆盖**：`~/.moon/lib/core/NOTICE` 里提到的每个 `xxx/yyy.mbt` 改编文件都必须出现在本 NOTICE 正文里，缺一个即失败。文本长度差异会以 `warn` 打印出来，便于人工核对。
> 需要换源重建时执行 `node scripts/check_licensing.mjs --sync [--from <上游 NOTICE 文件>]`，它会同时更新根 `NOTICE`、`docs/licenses/NOTICE` 与 `docs/licenses/notice-source.json` 的校验值。

## 3. 上游移植来源（MIT）

本项目是 [UCToo/agentskills-runtime](https://gitcode.com/UCToo/agentskills-runtime)（Agent Skills Runtime，仓颉实现）中智能体互联协议资产的 MoonBit 移植。

- 上游版权：`Copyright (c) Huawei, Inc. and its affiliates.`
- 上游许可证：MIT
- 本仓库根 `LICENSE` 为**本项目自有部分**的 MIT 许可（`Copyright (c) 2026 蒋本雄 (walkzzz)`）；上游 MIT 的版权行与许可全文在此处及 `docs/licenses/MIT-LICENSE.txt` 一并保留，满足 MIT「在软件的所有副本或实质性部分中保留上述版权声明与许可声明」的要求。

上游 MIT 许可全文：

```
MIT License

Copyright (c) Huawei, Inc. and its affiliates.

Permission is hereby granted, free of charge, to any person obtaining a copy
of this software and associated documentation files (the "Software"), to deal
in the Software without restriction, including without limitation the rights
to use, copy, modify, merge, publish, distribute, sublicense, and/or sell
copies of the Software, and to permit persons to whom the Software is
furnished to do so, subject to the following conditions:

The above copyright notice and this permission notice shall be included in all
copies or substantial portions of the Software.

THE SOFTWARE IS PROVIDED "AS IS", WITHOUT WARRANTY OF ANY KIND, EXPRESS OR
IMPLIED, INCLUDING BUT NOT LIMITED TO THE WARRANTIES OF MERCHANTABILITY,
FITNESS FOR A PARTICULAR PURPOSE AND NONINFRINGEMENT. IN NO EVENT SHALL THE
AUTHORS OR COPYRIGHT HOLDERS BE LIABLE FOR ANY CLAIM, DAMAGES OR OTHER
LIABILITY, WHETHER IN AN ACTION OF CONTRACT, TORT OR OTHERWISE, ARISING FROM,
OUT OF OR IN CONNECTION WITH THE SOFTWARE OR THE USE OR OTHER DEALINGS IN THE
SOFTWARE.
```

移植部分的修改版权归 2026 蒋本雄 (walkzzz) 所有，以 MIT 发布（见根 `LICENSE`）。

## 4. 本项目自身许可

- 代码：MIT（根 `LICENSE`，`moon.mod` 的 `license` 字段同为 `MIT`）
- 文档与站点内容（`docs/**`，不含其中的编译产物）：同上 MIT，另有说明者除外
- 行为准则 `CODE_OF_CONDUCT.md`：改编自 Contributor Covenant 2.1，适用 **CC BY 4.0**

## 5. 许可门禁

```bash
node scripts/license_banner.mjs --check docs/playground.js   # 产物许可头是否在位
node scripts/check_licensing.mjs                             # 上述全部条款的机器校验（LIC1–LIC8）
```

该校验已接入 CI（`.github/workflows/ci.yml` 的 `check` job）与发布前页面自检（`scripts/check_pages.mjs` 复制产物后自动补头），任何一项缺失即构建失败。