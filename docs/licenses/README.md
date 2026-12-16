# 站点许可包（licenses/）

> 状态：【现行 · 0.13.5】｜责任：walkzzz｜数字口径：docs/metrics.json（`node scripts/check_docs.mjs` 校验）


本目录随 GitHub Pages 站点一起发布，服务于一个事实：站点分发的 `playground.js` 与 `playground.wasm` 是 `moon build --target js|wasm-gc --release playground` 的编译产物，其中包含 MoonBit 标准库 `moonbitlang/core` 的编译代码。按 Apache License 2.0，向接收者分发目标代码时必须提供许可证副本（§4(a)）并保留 NOTICE 归属内容（§4(d)）。

| 文件 | 作用 | 与仓库根的关系 |
| --- | --- | --- |
| `Apache-2.0.txt` | Apache-2.0 许可正文（`moonbitlang/core` 适用） | 与 `LICENSES/Apache-2.0.txt` 逐字节一致 |
| `NOTICE` | 适用范围声明 + `moonbitlang/core` NOTICE 原文（含 IDEA 归属行与 fdlibm/v8/Go/musl/Arm/FreeBSD 改编声明） | 与根 `NOTICE` 逐字节一致 |
| `MIT-LICENSE.txt` | 本项目自有部分的 MIT 许可 | 与根 `LICENSE` 逐字节一致 |
| `THIRD_PARTY_NOTICES.md` | 组件清单、§4(a)/§4(d) 义务映射、上游 MIT 全文 | 与根同名文件逐字节一致 |
| `notice-source.json` | NOTICE 正文来源（上游仓库 main 的 NOTICE）、取得日期、正文与全文 sha256、与工具链副本的关系 | 仅站点/仓库一处，供 `check_licensing.mjs` 校验 |

## 产物对应关系

| 产物 | 生成命令 | 许可线索 |
| --- | --- | --- |
| `playground.js`（站点根） | `moon build --target js --release playground` | 文件首部 `/*! @license gbz185.mbt */` 许可头，由 `scripts/license_banner.mjs` 在复制到 `docs/` 与 `_site/` 之后注入 |
| `playground.wasm`（站点根） | `moon build --target wasm-gc --release playground` | WASM 无法内嵌注释，故以“随附本目录”方式满足 §4(a)/§4(d)；部署时 `pages.yml` 会校验本目录已在站点内 |

## 校验

```bash
node scripts/check_licensing.mjs              # 仓库：LIC1–LIC9
node scripts/check_licensing.mjs --site _site # 部署目录：许可包是否随产物一起上线
```

`docs/licenses/` 是本目录的**权威副本**：如果根证书文件更新（例如工具链升级导致 `core/NOTICE` 变动），先运行 `node scripts/check_licensing.mjs --sync` 重新同步 `NOTICE`，再把四份文件复制到本目录；LIC4 会因字节不一致而失败，从而阻止只改一处的半更新。
