# 0.15.0 加固记录：授权规范串与边界契约

> 状态：【现行 · 0.15.0】｜责任：walkzzz｜数字口径：docs/metrics.json（`node scripts/check_docs.mjs` 校验）

本轮不改协议语义、不新增公开 API，只把剩余的可判定边界收紧，并让质量口径回到实测值。动机是四层模型中的「规则覆盖不到的维度，写错了也不会有信号」：规范串转义、wire 三分型、整型窄化、内部存储键与熵下限此前都没有断言钉住。

## 1. 薄弱项

| 编号 | 薄弱项 | 失效形态 | 落点 |
| --- | --- | --- | --- |
| H1 | 规范串字段未转义、范围裸逗号拼接 | `["a,b"]` 与 `["a","b"]` 产生同一范围文本；字段内换行可以伪造后续 `key=value` 行，签名覆盖串不单射 | `registry/scope.mbt`、`registry/assertion.mbt`、`registry/delegation.mbt` |
| H2 | wire 字段助手非三分型 | `json_string_field` 把「存在但类型错」报成 `MissingField`；`json_bool_field` 把「缺失」报成 `BadType`，调用方无法区分缺失与类型错 | `wire/helpers.mbt` |
| H3 | 发布 JSON 的 Int32 字段直接 `to_int()` | 越界值静默回绕/截断（如 `4294967296` 读成 `0`），审计位次与回执序号可被畸形 JSON 改写 | `registry/publication.mbt` |
| H4 | 发布证书存储键用 `urn + "@" + version` | `("urn:a","b@v")` 与 `("urn:a@b","v")` 落到同一键，`warrant_of` 可返回另一份证书 | `registry/publication.mbt` |
| H5 | 挑战签发未落实 16 字节熵下限 | 退化/空随机源仍能签发可成功消耗的短挑战，与文档承诺的「随机材料须不少于 16 字节」不符 | `registry/challenge.mbt` |
| H6 | 质量口径漂移 | 实测 native 519、便携 461、差额 58，而文档仍停在旧值；部分旧口径隐藏在 README 英文段与落地页统计块 | `docs/metrics.json`、活动文档 |

## 2. 加固动作

1. **规范串转义（H1）**：新增 `claim_escape`（反斜杠 / 换行 / 回车）与 `scope_escape`（再加逗号）；断言规范串所有自由文本字段与委托的 `delegator`/`delegatee` 都经过转义，`scope_text` 按元素转义后再拼接。普通值（不含这些字符）逐字节不变，历史 `@1`–`@4` 与 `delegation@1` 兼容；含分隔符的病态值不再能伪造字段边界。
2. **wire 三分型（H2）**：`json_string_field` 缺失与类型错分开（`MissingField` / `BadType(_, "string")`）；`json_bool_field` 缺失返回 `MissingField`，存在但非布尔返回 `BadType(_, "boolean")`。
3. **整型范围（H3）**：发布回执的 `auditSeq` 与发布记录的 `receiptSeq` 改走 `json_int32_field`，先按 Int64 读整值再做 `[-2147483648, 2147483647]` 范围检查，越界报 `BadValue`。
4. **证书键（H4）**：`warrant_key` 改为长度前缀编码 `urn`，使 `(urn, version)` 对单射；`warrant_of` 与签发写入共用同一键函数。
5. **挑战熵下限（H5）**：不足 16 字节的随机材料仍返回挑战值并推进序号，但条目 `valid=false`；`consume` 一律 `ChallengeExpired`、`purge` 直接回收，且不依赖时钟是否回拨。
6. **证据与口径（H6）**：新增 7 例黑盒回归用例与 8 个新增变异点（M119–M126，全部 KILLED）；按实测，用逐包 trace 求和重算覆盖率并回写 `docs/metrics.json`，同步活动文档与落地页统计块。

## 3. 验证

| 门禁 | 结果 |
| --- | --- |
| `moon check --target all --warn-list +73 --deny-warn` | 四目标零警告 |
| `moon test --target native` | **519/519 全绿** |
| `moon test --target js` / `wasm` / `wasm-gc` | 各 **461/461** |
| `moon run scripts/mutation_test.mbtx`（M119–M158 五轮新增点逐点复验） | **158/158 KILLED**（五轮新增点逐点复验，基线自动还原） |
| 核心覆盖率（逐包 trace 求和） | **3111/3118 = 99.8%**；`registry/scope.mbt` **42/42**、`registry/assertion.mbt` **143/143**、`registry/delegation.mbt` **62/62**、`registry/publication.mbt` **464/464**、`registry/challenge.mbt` **31/31**、`wire/wire` **201/201**、`aip/aip` **603/603** |
| 文档治理 | `node scripts/check_docs.mjs` DG1–DG22 约束下的活动文档与 `docs/metrics.json` 对齐 |

复现命令：

```bash
moon check --target all --warn-list +73 --deny-warn
moon test --target native
moon test --target js
moon run scripts/mutation_test.mbtx M119
node scripts/check_docs.mjs
node scripts/check_pages.mjs
```

## 4. 兼容性与残余风险

- 规范串转义只改变含反斜杠、换行、回车或范围含逗号的病态输入；普通能力标识与 URN 的规范串字节不变。若跨版本对同一病态字段重算规范串，旧断言会按 `BadSignature` 拒绝（fail-closed）。
- 挑战签发对短随机源不抛异常（保持既有签名），而是发放一个永不通过的挑战值；接入方应监控 `issued_count` 与 `consumed_count` 的差值或直接保证 `ChallengeSource` 返回不少于 16 字节。
- 仍保留的边界见 `docs/known-gaps.md`：GAP-29 的外部模糊测试未纳入本轮；GAP-46 的六处「宜/可」条款仍不内置；其余不变。
