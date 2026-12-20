# 0.15.0 第二轮加固：数值域、空种子与协议容量

> 状态：【现行 · 0.15.0】｜责任：walkzzz｜数字口径：docs/metrics.json（`node scripts/check_docs.mjs` 校验）

本轮在第一轮规范串/边界加固之后，继续沿「输入域与资源边界」检查可判定缺陷；同样不改协议语义、不新增公开 API。

## 1. 薄弱项

| 编号 | 薄弱项 | 失效形态 | 落点 |
| --- | --- | --- | --- |
| H7 | `json_int64_field` / `json_optional_int64` 未守安全整数域 | `Double.to_int64()` 对 `NaN` 得到 0、对 ±Inf/`1e300` 饱和到 Int64 边界；畸形 JSON 可以静默伪装成合法整数，甚至绕过后续 Int32 范围检查 | `wire/helpers.mbt` |
| H8 | `seed32_bytes("")` 对空字节数组取模 | 运行时 SIGFPE（除零）直接终止进程，违背「公开辅助函数不因输入中止」 | `wire/helpers.mbt` |
| H9 | `AipProtocol` 对端目录无容量上界、发现响应接受空 URN | 发现响应可无限扩张 `peers` 映射造成内存耗尽；空 URN 还会占用对端槽位并被当作可单播目标 | `aip/protocol.mbt` |
| H10 | `AipProtocol` 发送者防重放水位表无容量上界 | 外部信封可携带任意新 `sender_urn`，`inbox_seq` 映射无界增长 | `aip/protocol.mbt` |

## 2. 加固动作

1. **安全整数域（H7）**：新增 `reject_unsafe_integer`，在 `Double.to_int64()` 之前拒绝 NaN、±Inf 与 `|n| ≥ 2^53`（与 `verify.in_js_safe_domain` 同边界），统一报 `BadType(key, "integer")`；两个整型字段入口都调用。
2. **空种子守卫（H8）**：`seed32_bytes("")` 显式生成 32 个 0 字节，非空输入保持原循环填充；不再执行 `% 0`。
3. **对端表上限与空 URN 过滤（H9）**：发现响应跳过空 URN；新对端超过 1024 时不再加入（已有对端仍可更新），返回值只统计实际新增/更新。
4. **发送者水位上限（H10）**：`receive` 先按已有发送者取水位并做防重放裁决；新发送者在水位表达到 1024 时抛 `Envelope` 且不写表，已有发送者仍可推进序号。
5. **证据**：新增 4 例回归用例（wire 2 + aip 2）与变异点 M127–M131，全部 KILLED；逐包 trace 重算核心覆盖并回写 `docs/metrics.json`。

## 3. 验证

| 门禁 | 结果 |
| --- | --- |
| `moon check --target all --warn-list +73 --deny-warn` | 四目标零警告 |
| `moon test --target native` | **519/519 全绿** |
| `moon test --target wasm` | **461/461 通过**（便携目标同源口径） |
| 新增变异点 M127–M131 | 逐点 **KILLED** |
| 变异矩阵合计 | **158/158 KILLED** |
| 核心覆盖率（逐包 trace 求和） | **3111/3118 = 99.8%**；`wire/wire` **201/201**、`aip/aip` **603/603** |

## 4. 兼容性与残余风险

- 安全整数域拒绝与 `verify.in_js_safe_domain` 同边界：既有安全域内的整数值不变；超出 `±2^53` 的 JSON 数字以前会被静默饱和，现在作为畸形输入拒绝（fail-closed）。
- `AipProtocol` 的 1024 上限保护库内状态不被外部发现/信封无限扩张；超限时对端目录静默停止接纳新对端、发送者水位表显式 `Envelope` 拒绝新发送者，已有主体的状态不受影响。需要更大规模的部署应在协议外层分片或扩展上限策略。
- 仍保留的边界见 `docs/known-gaps.md`：GAP-29 的外部模糊测试尚未纳入；GAP-46 的六处「宜/可」条款仍不内置。
