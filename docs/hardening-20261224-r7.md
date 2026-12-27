# 第七轮加固：重发布判据、空白接受人与缺时钟（2026-12-24，随 0.15.3 发布）

> 状态：【现行 · 0.15.3】｜责任：walkzzz｜数字口径：docs/metrics.json（`node scripts/check_docs.mjs` 校验）

接续 0.15.1 第六轮加固与 0.15.2 文档门禁，本轮沿既有三条纪律复核描述发布状态机、控制证据包与挑战/断言时效接口：「文档即实现」「空白不算声明」「缺时钟不放行带到期时刻的凭据」。四处与文档或同包口径不一致的放行口按 fail-closed 收紧，不改既有正常路径语义。

## 1. 薄弱环节与修法

| 编号 | 薄弱环节 | 位置 | fail-closed 修法 |
| --- | --- | --- | --- |
| R7-1 | `apply_change(Republish)` 只查 live 槽位非空，不比对 `live.version == base_version`：新版本上线后针对旧版本的 Republish 仍被判生效，与「原版本仍在线」的文档语义不符 | `registry/publication.mbt` | Republish 分支要求在线版本正是 `base_version`，否则 `ChangeNotEffective(id)` |
| R7-2 | `EvidencePack::residual_risk_accepted` 用 `!= ""` 判非空：纯空白串填「残余风险 / 接受人」即算已被接受，而同包 `missing()` 用 `evidence_blank` 仍报缺项，单包内自相矛盾 | `control/evidence.mbt` | 改 `evidence_blank`，与 `missing()` 同口径 |
| R7-3 | `ChallengeBook::consume` 缺时钟（`now <= 0`）时 `now >= expires_at` 为假，把「忘记传时钟」等价成「尚未到期」并放行挑战 | `registry/challenge.mbt` | `now <= 0L` 与过期同判 `ChallengeExpired` 并回收条目 |
| R7-4 | `AuthAssertion::is_expired` 缺时钟（`now <= 0`）对带到期时刻的断言返回 false，与 `check_assertion` 的缺时钟守卫相反 | `registry/assertion.mbt` | `expires_at != 0L && now <= 0L` 先判过期 |

## 2. 证据

- **回归测试**：`registry/publication_test.mbt` 增补（新版本上线后旧版本 Republish 不生效）；`control/control_evidence_test.mbt` 增补（空白残余风险/接受人不算已接受）；`registry/challenge_test.mbt` 增补（缺时钟消费 → Expired 且台账回收）；`registry/assertion_test.mbt` 增补（`is_expired` 缺时钟 → 过期，边界时刻仍有效）。
- **测试口径**：native **538/538 全绿**（CI Linux 口径；本机 Windows **535/535**，差 3 条 `examples/tls_loopback`，GAP-50）；便携目标（js / wasm / wasm-gc）各 **480/480**（差额 58 全部来自 native-only 包）
- **变异矩阵**：**174/174 KILLED**（新增 M171–M174：Republish 不比对版本、证据残余风险空白放行、挑战缺时钟放行、`is_expired` 缺时钟放行）
- **核心覆盖率**：**3168/3180 = 99.6%**（逐包 trace 求和）；`registry/publication.mbt` **465/465 = 100.0%**、`registry/assertion.mbt` **147/147 = 100.0%**、`control/evidence.mbt` **74/74 = 100.0%**、`registry/challenge.mbt` **31/31 = 100.0%**
- **门禁**：`moon check --target all --warn-list +73 --deny-warn` 零警告；数字口径回写 `docs/metrics.json`

## 3. 状态向量

| 维 | 本轮前 | 本轮后 |
| --- | --- | --- |
| 通过率 `p` | 534/534 <!-- metrics:history 0.15.2 --> | 538/538 |
| 核心覆盖 `c` | 3164/3176 = 99.6% <!-- metrics:history 0.15.2 --> | 3168/3180 = 99.6% |
| 变异击杀 `m` | 170/170 <!-- metrics:history 0.15.2 --> | 174/174 |

历史数字仅在本表保留时点对照，不承担现状口径；当前值唯一来源为 [`metrics.json`](metrics.json)。

## 4. 兼容性与残余风险

- 正常路径不变：在线版本正是 `base_version` 时的 Republish、非空白残余风险与接受人、传入真实时钟的挑战消费与断言过期判定，行为与上一版一致。
- 三处收紧只把「缺时钟默认值 0」「纯空白串」「新版本上线后旧版本重发布」从放行改为拒绝；调用方若依赖默认 `now=0` 消费挑战或查询 `is_expired`，现在得到过期语义——与 `check_assertion` 及凭证有效期的既有缺时钟口径一致。
- 仍保留的边界见 [`known-gaps.md`](known-gaps.md)（GAP-18 / GAP-29 / GAP-50 等）。