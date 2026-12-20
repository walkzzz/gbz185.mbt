# 0.15.0 第五轮加固：挑战时效、空会话授权与空标识边界

> 状态：【现行 · 0.15.0】｜责任：walkzzz｜数字口径：docs/metrics.json（`node scripts/check_docs.mjs` 校验）

本轮继续按测试系统理论的 L1 契约边界与 L4 反馈闭环，检查前几轮未覆盖的时效/空标识/快照面。

## 1. 薄弱项

| 编号 | 薄弱项 | 失效形态 | 落点 |
| --- | --- | --- | --- |
| H15 | `ChallengeBook::issue` 只校验随机材料长度，不校验 TTL | `ttl <= 0` 的挑战记录 `expires_at <= now`，但时钟回拨到 `now < expires_at` 时 `consume` 未到期判定会放行，非正 TTL 绕过时效 | `registry/challenge.mbt` |
| H16 | `AuthorizedSessions::grant` / `is_granted` 允许空会话标识 | `grant("")` 写入空键并被 `is_granted("")` 判为已授权，空会话进入授权表 | `aip/auth.mbt` |
| H17 | `AuditChain::entries` 直接返回内部可变数组 | 调用方可改写/清空审计链底层数组，把「篡改检测」暴露为外部可写接口 | `registry/audit.mbt` |
| H18 | 路由表与委托链接受空 URN 边界 | `join`/`add_group`/`add_peer` 接受空字符串污染表；`fanout` 生成空收件人信封；空 root/subject 的零跳委托链 `verify_delegation_chain("","",[])` 返回 `Ok([])` | `aip/route.mbt`、`registry/delegation.mbt` |

## 2. 加固动作

1. **挑战时效（H15）**：`issue` 的 `valid` 条件收紧为 `material.length() >= 16 && ttl > 0L`；非正 TTL 与短材料同口径 fail-closed，不可消耗并可由 `purge` 回收。
2. **空会话授权（H16）**：`grant("")` 直接忽略，`is_granted("")` 恒为 false，授权表不出现空键。
3. **审计快照（H17）**：`AuditChain::entries` 返回数组拷贝；原黑盒篡改测试迁到白盒测试直接改写内部数组，保留「改正文/断链/截尾」三条篡改定位断言，并新增外部快照不可改写内部链的断言。
4. **空标识边界（H18）**：`RouteTable::add_group`/`join`/`add_peer` 忽略空 URN 或空 endpoint；`fanout` 跳过空成员；`walk_chain` 拒绝空 root/subject（`BrokenChain`），保留非空同主体零跳链。
5. **证据**：新增 5 例回归测试（含白盒审计篡改迁移后净增 1 例）与变异点 M151–M158，逐点 KILLED；逐包 trace 重算核心覆盖并回写 `docs/metrics.json`。

## 3. 验证

| 门禁 | 结果 |
| --- | --- |
| `moon check --target all --warn-list +73 --deny-warn` | 四目标零警告 |
| `moon test --target native` | **519/519 全绿** |
| `moon test --target wasm` | **461/461 通过**（便携目标同源口径） |
| 新增变异点 M151–M158 | 逐点 **KILLED** |
| 变异矩阵合计 | **158/158 KILLED** |
| 核心覆盖率（逐包 trace 求和） | **3111/3118 = 99.8%**；`aip/aip` **603/603**、`registry/audit.mbt` **23/23**、`registry/delegation.mbt` **62/62**、`registry/publication.mbt` **464/464** |

## 4. 兼容性与残余风险

- 正常 TTL（>0）挑战、合法非空会话授权与合法非空路由/委托链行为不变；非正 TTL、空会话键与空 URN 从「静默接受」改为 fail-closed。
- `AuditChain::entries()` 的调用方若依赖实时数组修改内部状态，现在只得到副本；篡改检测仍由 `first_tampered` 与白盒测试覆盖。
- 仍保留的边界见 `docs/known-gaps.md` GAP-29（变异矩阵尚未覆盖剩余源文件）与测试系统审计文档 §5。
