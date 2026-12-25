#!/usr/bin/env node
/**
 * check_docs.mjs — 开源文档治理门禁（DG1–DG39）。
 *
 * 背景：本项目 24 份 docs 文档里，「352」「2439/2895 = 84.2%」「65/65」等旧口径
 * 分别出现 54 / 45 / 37 次，同一份 README 的中英文把插桩用例数写成 352 与 349，
 * 徽章停在 tests-349 与 mutation-39/39。根因不是笔误，而是事实被复制进散文后
 * 没有任何机制发现副本漂移。本脚本把治理规则变成每次提交可复验的断言。
 *
 * 单一事实源：docs/metrics.json。所有活文档的数字必须由它推导，不另行手写。
 *
 * 检查项：
 *   DG1 版本一致：moon.mod 的 version == metrics.version；README 的 mooncakes 徽章 == metrics.published
 *   DG2 测试口径：活文档中的 native 测试数 / 便携目标数 / 插桩用例数 == metrics.tests
 *   DG3 变异口径：活文档中 X/Y KILLED == metrics.mutation
 *   DG4 覆盖率口径：活文档中 a/b = c% 三元组必须落在 metrics.coverage 允许集合内；
 *       紧跟「覆盖」的大分母裸分数（分母 ≥ 500）同样校验（DG4b）
 *   DG5 退役值：活文档不得再出现 metrics.retired 中登记的旧数字
 *   DG6 链接可达：相对 Markdown 链接指向的文件必须存在
 *   DG7 状态标注：docs/ 下每份文档前 8 行必须有「> 状态：【现行|快照 · 版本】」与责任行
 *   DG8 索引覆盖：docs/README.md 必须列出 docs/ 下每一份文档（含归档）
 *   DG9 豁免纪律：带 metrics:history 标记的行不得同时自述「当前有效/现行/最新」
 *   DG10 版本声称：任何「> 状态：【现行 · X】」的 X、README 的安装指令 @X、
 *        活文档里的 latest_version=X 都必须等于 metrics.version（旧版本串不得冒充现状）
 *   DG11 变更日志顶部：CHANGELOG.md 第一个版本小节 == metrics.version（发版必须留条目）
 *   DG12 变异点数散文：X 个变异点 / 变异矩阵（X 点）/ 变异测试（X 点）等写法 == metrics.mutation.total
 *   DG13 代码路径引用：文档写成路径的 pkg/x.mbt、scripts/x.mjs（含代码块内未加反引号的）必须存在
 *   DG14 门禁命令口径：文档里的 moon check ... --deny-warn 必须带 --warn-list +73（与 CI 同口径）
 *   DG15 缺陷计数：范围式「N 项缺陷（F-a~F-b）」的 N 必须等于范围长度；裸「N 项缺陷」必须等于
 *        metrics.defects.total（台账登记数，新增缺陷先登记再改数）
 *   DG16 门禁范围自洽：「门禁 DG1–DGn」的 n 必须等于本脚本实测的最大编号（头注释同受检）
 *   DG17 门禁条数散文：「N 条门禁」的 N 必须等于实测条数（范围与条数共用同一事实源）
 *   DG18 规则清单完备：doc-governance §8 的门禁表与实现逐条对应（缺行、虚行都报）
 *   DG20 展示页统计数字：docs/index.html 的 stat-grid 四项（native 测试数 / 便携目标 /
 *        核心覆盖率三元组 / 变异 KILLED）必须逐项等于 metrics.json —— 该块曾停在 372
 *        三轮无人发现，CI #128 也正因徽章失步而红。
 *   DG22 页面自检项数：含「页面门禁」或 check_pages 的行里每个「N 项 PASS」必须等于
 *        metrics.pages.checks —— 0.13.7 实测脚本 163 项，四份文档 5 处停在 162 无人发现
 *        （DG19 只断言 CI 调了脚本，不断言脚本说了什么）。
 *   DG21 表格断裂：活文档里表格块被空行截断（上一行空、上上行以 `|` 开头）即报错——
 *        文字门禁查不出「渲染成两张表」这种静默降级，回应信 §3 的 F-17/F-18 就曾脱表。
 *   DG23 内联版本声称：同一行里「mooncakes @X」「mooncakes 上架 X」「moon.mod = X」
 *        「已发布版本为 X」「最新发布 X」「最新版本 X」的 X 必须等于 metrics.version。来由：一次远端「同步」把自查表
 *        整体覆盖回 0.15.0 口径，DG1/DG10 只管抬头、安装指令与 latest_version=，
 *        这类内联版本串无人校验，最终是 DG14 因另一处命令行缺陷碰巧报红。
 *   DG24 驳回次数声称：「N 次初审驳回」「N 次驳回」的 N == metrics.rejections.total；
 *        「前 / 第 / 此 / 上 / 该」打头的相对序数不参与。来由：12-21 第五次驳回后回应信改「五次」、
 *        自查表仍写「四次」，同仓两套口径并存。
 *   DG25 落地页版本徽章：docs/index.html 的 `brand-ver` == metrics.version。来由：徽章停在 v0.13.4
 *        （落后四个版本），而 check_pages 的 includes(published) 被安装命令满足、DG20 只管 stat-grid。
 *   DG26 变异矩阵自洽：mutation_test.mbtx 的 `id: "M##"` 数量 == metrics.mutation.total，
 *        且自 M01 起连续、无重号无缺号（DG12 只管散文与 metrics，管不到两者与实际脚本的漂移）。
 *   DG27 协议包数：根包 + 12 子包（不含 playground / examples）的 moon.pkg 数 == metrics.packages。
 *   DG28 证明义务数：verify/*.mbt 的 `pub fn` 数与 `proof_ensure:` 数 == metrics.prove.obligations，
 *        且 proved == obligations（「已证明」不能多于「已声明」）。
 *   DG29 CI 证据：活文档里 `actions/runs/<id>`、`CI run <id>`、`run `<id>`` 的 id 与
 *        `main` @ `<sha>` 的 sha 必须等于 metrics.ci（run / head）。来由：0.15.2 发版后
 *        三份受审材料仍写着 0.15.1 的 run 50945548102 与旧 head，DG10/DG23 只校验版本串，
 *        整类发布证据无人管，靠人工逐行核对。
 *   DG30 日期声称：`（YYYY-MM-DD，tag `vX`` 的发布日 == metrics.published_at（X 须为 metrics.version）；
 *        `YYYY-MM-DD 复核/复测` 的复核日 == metrics.date；含「复核/复测/已发布/已上架」的行
 *        不得出现晚于 metrics.date 的日期（防笔误把未来日期写成既成事实）。来由：DG29 只钉
 *        run id 与 head，日期仍靠人核——0.15.2 发版那次就是「日期是对的、run 是旧的」。
 *   DG31 发布三件套：metrics.version == metrics.published，`tag v{published}` 存在、其树内
 *        `moon.mod` 版本 == published、且 tag 在 HEAD 历史内。来由：五次驳回里三次是「声称的
 *        发布状态与制品不一致」，而 DG10/DG23 只校验文档里的版本串，从没问过 git。
 *
 *   DG38 反序版本声称：受审材料（申报书 / 回应信 / 复审清单 / 立项现状页所在的 proposal）里
 *        「X 已发布」「X 已上架」的 X 必须 == metrics.version。来由：DG23 的六种句式全是正序，
 *        submission §8 的「计划（0.8.1 已发布，以下是剩余项）」把七个版本前的口径当现况读，
 *        却全绿通过；历史台账（acceptance / GATE_REPORT / 加固记录 / 快照文档）逐条带日期，不参与。
 *
 * 数字检查范围：docs/ 全树（licenses/ 只免 DG7/DG8 的注释约束）+ 根目录文档 + docs/index.html（落地页徽章同样是对现状的断言）
 * （README/AGENTS/CONTRIBUTING/SECURITY/CODE_OF_CONDUCT/THIRD_PARTY_NOTICES）
 * + aip/aip.mbt.md。CHANGELOG.md 是逐版本的发布历史，不参与现行数字校验，
 * 只由 DG11 校验其顶部条目与版本号一致。
 *
 * 豁免机制：活文档中需要记录历史数字的行，必须在行内写
 *   <!-- metrics:history 0.7.3 -->
 * 显式声明时点；门禁只放行这种带版本的声明，不认「看起来像历史」的行文。
 * 整份历史文档则用「> 状态：【快照 · 版本】」抬头，直接退出数字校验。
 *
 * 用法：
 *   node scripts/check_docs.mjs              # 全量校验，失败退出码 1
 *   node scripts/check_docs.mjs --verbose    # 打印全部通过项
 *   node scripts/check_docs.mjs --stats      # 只打印统计口径（供文档引用）
 */

import fs from 'node:fs';
import path from 'node:path';
import { execFileSync } from 'node:child_process';
import { fileURLToPath } from 'node:url';

const ROOT = fileURLToPath(new URL('..', import.meta.url));
const VERBOSE = process.argv.includes('--verbose');
const STATS_ONLY = process.argv.includes('--stats');

const SKIP_DIRS = new Set(['_build', '.git', '.mooncakes', 'node_modules', '.scratch', 'target']);
const METRICS = JSON.parse(fs.readFileSync(path.join(ROOT, 'docs/metrics.json'), 'utf8'));

const results = [];
const fail = (id, where, msg) => results.push({ id, ok: false, where, msg });
const pass = (id, where, msg = '') => results.push({ id, ok: true, where, msg });

/** 本脚本实测实现的 DG 编号（唯一事实源：fail('DGn') / pass('DGn') 的字面量）。 */
const SELF_SRC = fs.readFileSync(fileURLToPath(import.meta.url), 'utf8');
const GATE_IDS = [...new Set([...SELF_SRC.matchAll(/['"](DG\d+)['"]/g)].map((m) => m[1]))].sort(
  (a, b) => +a.slice(2) - +b.slice(2),
);
const GATE_MAX = Math.max(...GATE_IDS.map((x) => +x.slice(2)));

/** 所有待检 Markdown：根目录白名单 + docs 全树。 */
function walk(dir, out = []) {
  for (const e of fs.readdirSync(dir, { withFileTypes: true })) {
    if (e.isDirectory()) {
      if (SKIP_DIRS.has(e.name)) continue;
      walk(path.join(dir, e.name), out);
    } else if (e.name.endsWith('.md')) out.push(path.join(dir, e.name));
  }
  return out;
}

const rel = (p) => path.relative(ROOT, p).replace(/\\/g, '/');
/** 根目录也要进数字校验的文档（读者会当「现状」读的）。CHANGELOG 例外：见 DG11。 */
const ROOT_DOCS = [
  'README.md',
  'AGENTS.md',
  'CONTRIBUTING.md',
  'SECURITY.md',
  'CODE_OF_CONDUCT.md',
  'THIRD_PARTY_NOTICES.md',
  'aip/aip.mbt.md',
].map((f) => path.join(ROOT, f));

const DOC_FILES = [...walk(path.join(ROOT, 'docs')), ...ROOT_DOCS]
  .filter((p) => fs.existsSync(p))
  // docs/licenses/ 是站点分发的字节镜像（LIC4 保证与根文件一致），不受 DG7/DG8 注释约束
  .filter((p) => !rel(p).startsWith('docs/licenses/'))
  .sort();
/** 数字口径作用的文件集合（DG2–DG5、DG12） = 上面这些，去掉整份快照。
 *  另加 docs/licenses/README.md 与 docs/index.html：落地页上的测试/变异/覆盖率徽章
 *  同样是对现状的断言（0.10.0 首跑发现它停在 384 / 339×3 / 90/90 / 96.7% 四个旧值，
 *  而 docs/ 的 Markdown 门禁根本不扫 HTML，只有 check_pages 顺带比了三个数）。 */
const NUM_FILES = [
  ...DOC_FILES,
  path.join(ROOT, 'docs/licenses/README.md'),
  path.join(ROOT, 'docs/index.html'),
].filter((p) => fs.existsSync(p));

/** 状态行解析：「> 状态：【现行 · 0.8.0】...」/「> 状态：【快照 · 0.7.3】...」 */
const STATUS_RE = /^>\s*状态：\s*【(现行|快照)(?:\s*·\s*([0-9][\w.\-]*))?】/;
function statusOf(text) {
  const head = text.split(/\r?\n/).slice(0, 10);
  for (const line of head) {
    const m = line.match(STATUS_RE);
    if (m) return { kind: m[1], version: m[2] || '', line };
  }
  return null;
}

const isSnapshot = new Map(); // path -> bool
for (const p of NUM_FILES) {
  const st = statusOf(fs.readFileSync(p, 'utf8'));
  isSnapshot.set(p, st?.kind === '快照');
}
const liveFiles = NUM_FILES.filter((p) => !isSnapshot.get(p) && rel(p) !== 'docs/metrics.json');

/* ---------- DG1 版本一致 ---------- */
{
  const mod = fs.readFileSync(path.join(ROOT, 'moon.mod'), 'utf8');
  const m = mod.match(/version\s*=\s*"([^"]+)"/);
  const modVer = m ? m[1] : '(缺失)';
  modVer === METRICS.version
    ? pass('DG1', 'moon.mod', modVer)
    : fail('DG1', 'moon.mod', `moon.mod version=${modVer}，metrics.version=${METRICS.version}`);

  const readme = fs.readFileSync(path.join(ROOT, 'README.md'), 'utf8');
  const badge = readme.match(/version-([0-9][\w.\-]*)-blueviolet/);
  const bv = badge ? badge[1] : '(缺失)';
  bv === METRICS.version
    ? pass('DG1', 'README 徽章', `version ${bv}`)
    : fail('DG1', 'README 徽章', `version 徽章=${bv}，metrics.version=${METRICS.version}`);
}

/* ---------- DG2/DG3/DG4/DG5 数字口径 ---------- */
const T = METRICS.tests;
const M = METRICS.mutation;
const COV_OK = new Set([
  `${METRICS.coverage.hit}/${METRICS.coverage.total}=${METRICS.coverage.pct.toFixed(1)}`,
  ...METRICS.coverage.files.map((f) => `${f.hit}/${f.total}=${f.pct.toFixed(1)}`),
]);

// 覆盖率裸分数允许集合（DG4b）：核心合计 + 各文件明细
const COV_PAIRS = new Set([
  `${METRICS.coverage.hit}/${METRICS.coverage.total}`,
  ...METRICS.coverage.files.map((f) => `${f.hit}/${f.total}`),
]);

const RULES = [
  // [编号, 正则, 期望, 说明]
  ['DG2', /(\d+)\s*\/\s*(\d+)\s*(?:全绿|passed|green)/g, (a, b) => String(a) === String(b) && [T.native, T.portable].includes(+a), `应为 ${T.native} 或 ${T.portable}`],
  ['DG2', /(\d+)\s*例插桩/g, (a) => +a === T.native, `插桩用例应为 ${T.native}`],
  ['DG2', /(?:测试矩阵|用例）|用例\)\s*[（(])(\d+)/g, (a) => +a === T.native, `应为 ${T.native}`],
  ['DG2', /测试矩阵[（(](\d+)/g, (a) => +a === T.native, `应为 ${T.native}`],
  ['DG2', /tests-(\d+)%20native/g, (a) => +a === T.native, `徽章应为 ${T.native}`],
  ['DG2', /(\d+)\s*\/\s*(\d+)\s*（(?:黑盒|js)/g, (a, b) => +a === T.portable && +b === T.portable, `便携目标应为 ${T.portable}`],
  ['DG3', /(\d+)\s*\/\s*(\d+)\s*KILLED/g, (a, b) => +a === M.killed && +b === M.total, `应为 ${M.killed}/${M.total}`],
  ['DG3', /mutation-(\d+)%2F(\d+)%20KILLED/g, (a, b) => +a === M.killed && +b === M.total, `应为 ${M.killed}/${M.total}`],
  // DG12：变异点数常以散文形式出现（「85 个变异点」「变异矩阵（65 点）」），历史版本号最易在这里漏改
  ['DG12', /(\d+)\s*个变异点/g, (a) => +a === M.total, `变异点数应为 ${M.total}`],
  ['DG12', /变异点\s*(\d+)\s*个/g, (a) => +a === M.total, `变异点数应为 ${M.total}`],
  ['DG12', /变异矩阵[^\d\n]{0,8}(\d+)\s*点/g, (a) => +a === M.total, `变异点数应为 ${M.total}`],
  ['DG12', /变异测试[^\d\n]{0,8}(\d+)\s*点/g, (a) => +a === M.total, `变异点数应为 ${M.total}`],
  ['DG12', /(\d+)\s*点变异矩阵/g, (a) => +a === M.total, `变异点数应为 ${M.total}`],
];

const RETIRED = [
  ...METRICS.retired.tests.map((v) => [`${v}/${v}`, `退役测试口径 ${v}`]),
  ...METRICS.retired.tests.map((v) => [`${v} 例`, `退役测试口径 ${v}`]),
  ...METRICS.retired.mutation.map((v) => [`${v}/${v} KILLED`, `退役变异口径 ${v}`]),
  ...METRICS.retired.mutation.map((v) => [`变异-${v}`, `退役变异口径 ${v}`]),
  ...METRICS.retired.coverage_pairs.map(([a, b]) => [`${a}/${b}`, `退役覆盖率分子分母 ${a}/${b}`]),
  ...METRICS.retired.coverage_pct.map((v) => [`= ${v}%`, `退役覆盖率 ${v}%`]),
];

const HISTORY_RE = /<!--\s*metrics:history(?:\s+([\w.\-]+))?\s*-->/;

for (const p of liveFiles) {
  const text = fs.readFileSync(p, 'utf8');
  const lines = text.split(/\r?\n/);
  let fenced = false;
  lines.forEach((line, i) => {
    const at = `${rel(p)}:${i + 1}`;
    // 代码块内是示例与输出，不是对现状的断言，跳过
    if (/^\s*(```|~~~)/.test(line)) { fenced = !fenced; return; }
    if (fenced) return;
    // 逐行历史豁免：必须在行内写明时点版本，否则不放行（DG5 只认显式声明）
    // DG9：历史标记不得挂在自称「当前有效」的行上——否则就等于用豁免盖住过期数字
    if (HISTORY_RE.test(line)) {
      if (/当前有效|现行口径|最新口径/.test(line)) {
        fail('DG9', at, '该行既标 metrics:history 又自述「当前」，请把现值与历史行拆开');
      }
      return;
    }
    for (const [id, re, ok, hint] of RULES) {
      re.lastIndex = 0;
      let m;
      while ((m = re.exec(line)) !== null) {
        if (!ok(...m.slice(1))) fail(id, at, `${m[0].trim()} → ${hint}`);
      }
    }
    // DG4 覆盖率三元组
    for (const m of line.matchAll(/(\d{3,4})\s*\/\s*(\d{3,4})\s*=\s*([\d.]+)\s*%/g)) {
      const key = `${m[1]}/${m[2]}=${m[3]}`;
      if (!COV_OK.has(key)) fail('DG4', at, `${m[0].trim()} 不在 metrics.coverage 允许集合（${[...COV_OK].join(' / ')}）`);
    }
    // DG4b 覆盖率裸分数：紧跟「覆盖率/覆盖」的大分母分数（核心合计口径）必须在允许集合内
    // 分母 < 500 的是单文件行覆盖（如 mtls 30/33），不属核心口径，跳过
    for (const m of line.matchAll(/覆盖(?:率)?[^\d\n]{0,12}(\d{2,4})\s*\/\s*(\d{2,4})(?![\d.])/g)) {
      if (+m[2] < 500) continue;
      const pair = `${m[1]}/${m[2]}`;
      if (!COV_PAIRS.has(pair)) fail('DG4', at, `覆盖率裸分数 ${pair} 不在 metrics.coverage 允许集合（${[...COV_PAIRS].join(' / ')}）`);
    }
    // DG5 退役值
    for (const [needle, why] of RETIRED) {
      if (line.includes(needle)) fail('DG5', at, `${needle} → ${why}`);
    }
    // DG10 版本声称：latest_version= 是「当前发布」的强断言，必须等于 metrics.version
    for (const m of line.matchAll(/latest_version=(\d+\.\d+\.\d+)/g)) {
      if (m[1] !== METRICS.version) fail('DG10', at, `latest_version=${m[1]}，metrics.version=${METRICS.version}`);
    }
  });
}
if (!results.some((r) => ['DG2', 'DG3', 'DG4', 'DG5', 'DG12'].includes(r.id) && !r.ok)) {
  pass('DG2/DG3/DG4/DG5/DG12', `${liveFiles.length} 份活文档`, '数字口径与 metrics.json 一致');
}

/* ---------- DG10 状态抬头与安装指令的版本 ---------- */
{
  // 抬头「> 状态：【现行 · X】」是最容易被忽略的版本副本：docs/licenses/ 曾停在 0.8.0
  let checked = 0;
  for (const p of walk(path.join(ROOT, 'docs'))) {
    const st = statusOf(fs.readFileSync(p, 'utf8'));
    if (!st || st.kind !== '现行') continue;
    checked++;
    if (st.version && st.version !== METRICS.version) {
      fail('DG10', `${rel(p)}`, `状态抬头【现行 · ${st.version}】，metrics.version=${METRICS.version}`);
    }
  }
  // 安装指令是给读者的第一条命令，版本写旧就等于教人装旧版。
  // 原先只扫 README：自查表里的 `moon add walkzzz/gbz185.mbt@0.12.0` 在 0.13.2 时还挂着旧号
  // （同段散文已写 0.13.2，命令却是 0.12.0——读者照抄就装到旧版，而门禁全绿）。
  // 现扫全部活文档的 `moon add` 指令；CHANGELOG 与 migration.md 记录的是版本史，
  // 它们的旧版本号是内容本身，不是「当前发布」的断言。
  const EFFORT_HISTORY = new Set(['CHANGELOG.md', 'migration.md']);
  for (const p of liveFiles) {
    if (EFFORT_HISTORY.has(path.basename(p))) continue;
    const lines = fs.readFileSync(p, 'utf8').split(/\r?\n/);
    lines.forEach((line, i) => {
      if (HISTORY_RE.test(line)) return;
      for (const m of line.matchAll(/moon add walkzzz\/gbz185\.mbt@(\d+\.\d+\.\d+)/g)) {
        checked++;
        if (m[1] !== METRICS.version) {
          fail('DG10', `${rel(p)}:${i + 1}`, `安装指令 @${m[1]}，metrics.version=${METRICS.version}`);
        }
      }
    });
  }
  if (!results.some((r) => r.id === 'DG10' && !r.ok)) pass('DG10', `${checked} 处版本声称`, `全部指向 ${METRICS.version}`);
}

/* ---------- 共享判据：内联版本串 / 驳回次数（DG23、DG24 与 --self-check 共用） ---------- */
const VERSION_CLAIMS = [
  [/mooncakes\s*`?@(\d+\.\d+\.\d+)/g, 'mooncakes @X'],
  [/mooncakes\s*上架[^0-9\n]{0,8}(\d+\.\d+\.\d+)/g, 'mooncakes 上架 X'],
  [/moon\.mod`?\s*=\s*(\d+\.\d+\.\d+)/g, 'moon.mod = X'],
  [/已发布版本为[^0-9\n]{0,12}(\d+\.\d+\.\d+)/g, '已发布版本为 X'],
  [/最新发布(?:版本)?\s*[`*]{0,2}(\d+\.\d+\.\d+)/g, '最新发布 X'],
  [/最新版本[^0-9\n]{0,6}(\d+\.\d+\.\d+)/g, '最新版本 X'],
];
const CN_NUM = { 一: 1, 二: 2, 三: 3, 四: 4, 五: 5, 六: 6, 七: 7, 八: 8, 九: 9, 十: 10 };
// 容忍 Markdown 强调：`**五次**初审驳回`、`五次`驳回` 里的星号/反引号/空格
const REJECTION_RE = /(?<![前第此上该])(\d+|[一二三四五六七八九十]+)\s*次[*_`\s]{0,4}(?:初审)?驳回/g;

function versionClaims(line) {
  const out = [];
  for (const [re, label] of VERSION_CLAIMS) {
    for (const m of line.matchAll(re)) out.push({ label, value: m[1] });
  }
  return out;
}
function rejectionClaims(line) {
  const out = [];
  for (const m of line.matchAll(REJECTION_RE)) {
    out.push({ text: m[0], n: /^\d+$/.test(m[1]) ? +m[1] : CN_NUM[m[1]] });
  }
  return out;
}
// 变异矩阵自洽判据：点数对上 metrics + 自 M01 起连续无重号/缺号
function matrixIssues(ids, want) {
  const out = [];
  if (ids.length !== want) out.push(`实测 ${ids.length} 个变异点，metrics.mutation.total=${want}`);
  const dup = [...new Set(ids.filter((x, i) => ids.indexOf(x) !== i))];
  if (dup.length) out.push(`重号：${dup.join(', ')}`);
  const expected = Array.from({ length: ids.length }, (_, i) => `M${String(i + 1).padStart(2, '0')}`);
  const missing = expected.filter((x) => !ids.includes(x));
  if (missing.length) out.push(`缺号：${missing.slice(0, 8).join(', ')}${missing.length > 8 ? ' …' : ''}`);
  return out;
}

// DG29 判据：CI 证据声称（run id / head sha）
const CI_RUN_PATTERNS = [
  /actions\/runs\/(\d{6,})/g,
  /\bCI run\s*`?(\d{8,})`?/g,
  /\brun\s+`(\d{8,})`/g,
];
const CI_HEAD_PATTERNS = [
  /`main`\s*@\s*`([0-9a-f]{7,40})`/g,
  /\bmain\s*@\s*`?([0-9a-f]{7,40})`?/g,
  /发布证据提交\s*`([0-9a-f]{7,40})`/g,
];
function ciClaims(line) {
  const out = new Set();
  for (const re of CI_RUN_PATTERNS) for (const m of line.matchAll(re)) out.add(`run:${m[1]}`);
  for (const re of CI_HEAD_PATTERNS) for (const m of line.matchAll(re)) out.add(`head:${m[1]}`);
  return [...out];
}

// DG30 判据：发布日 / 复核日 / 未来日期
const RELEASE_DATE_RE = /（(\d{4}-\d{2}-\d{2})，tag\s*`v(\d+\.\d+\.\d+)`/g;
const REVIEW_DATE_RE = /(\d{4}-\d{2}-\d{2})[^\n]{0,12}?(复核|复测)/g;
const ANY_DATE_RE = /(\d{4}-\d{2}-\d{2})/g;
const DONE_WORDS = /复核|复测|已发布|已上架/;
function dateIssues(line, ctx) {
  const out = [];
  for (const [, d, v] of line.matchAll(RELEASE_DATE_RE)) {
    if (v !== ctx.version) continue; // 旧版本的发布日属历史，交给快照 / metrics:history 处理
    if (d !== ctx.publishedAt) out.push(`发布日 ${d}，metrics.published_at=${ctx.publishedAt}`);
  }
  for (const [, d] of line.matchAll(REVIEW_DATE_RE)) {
    if (d !== ctx.date) out.push(`复核日 ${d}，metrics.date=${ctx.date}`);
  }
  if (DONE_WORDS.test(line)) {
    for (const [, d] of line.matchAll(ANY_DATE_RE)) {
      if (d > ctx.date && !out.some((s) => s.includes(d))) out.push(`日期 ${d} 晚于 metrics.date=${ctx.date}：未来不能写成既成事实`);
    }
  }
  return out;
}

// DG31 判据：发布三件套（metrics.version == published、tag 存在、tag 树内 moon.mod == published、tag 在 HEAD 历史内）
function releaseTripletIssues({ version, published, tagExists, tagVersion, ancestor }, tag) {
  const out = [];
  if (version !== published) out.push(`metrics.version=${version} 与 published=${published} 不等：当前树不是已发布状态`);
  if (!tagExists) out.push(`tag ${tag} 不存在`);
  else {
    if (tagVersion !== published) out.push(`tag ${tag} 树内 moon.mod version=${tagVersion}，published=${published}`);
    if (ancestor === false) out.push(`tag ${tag} 不在 HEAD 历史里（发布状态没合进 main）`);
  }
  return out;
}

// DG32 判据：known-gaps 台账（编号连续无重号、所有 GAP-NN 引用都有定义）
function gapIssues(defIds, refs) {
  const out = [];
  const dup = [...new Set(defIds.filter((x, i) => defIds.indexOf(x) !== i))];
  if (dup.length) out.push(`重复定义：${dup.map((x) => `GAP-${x}`).join(', ')}`);
  const max = Math.max(0, ...defIds);
  const missing = [];
  for (let i = 1; i <= max; i++) if (!defIds.includes(i)) missing.push(i);
  if (missing.length) out.push(`缺号：${missing.slice(0, 8).map((x) => `GAP-${x}`).join(', ')}${missing.length > 8 ? ' …' : ''}`);
  const known = new Set(defIds);
  const dangling = [...new Set(refs.filter((r) => !known.has(r.id)).map((r) => `GAP-${r.id}（${r.file}）`))];
  if (dangling.length) out.push(`悬空引用：${dangling.slice(0, 8).join(', ')}${dangling.length > 8 ? ' …' : ''}`);
  return out;
}

/* ---------- DG33 判据：文本文件里不得有 \t \n \r 之外的控制字符 ---------- */
function controlCharIssues(samples) {
  const out = [];
  for (const { file, buf } of samples) {
    let line = 1;
    for (let i = 0; i < buf.length; i++) {
      const b = buf[i];
      if (b === 0x0a) line++;
      else if (b === 0x09 || b === 0x0d) continue;
      else if (b < 0x20 || b === 0x7f) {
        out.push(`${file}:${line} 控制字符 0x${b.toString(16).padStart(2, '0')}`);
        break; // 一处就够定位，避免同一行刷屏
      }
    }
  }
  return out;
}

/* ---------- DG34 判据：文档命令行里的 `node scripts/x.mjs --flag` 必须是脚本真认的 ---------- */
function commandFlagIssues(commands, scriptTextOf) {
  const out = new Set();
  const cmdRe = /node\s+(scripts\/[\w.-]+\.mjs)/g;
  for (const { file, line, text } of commands) {
    // 一行里常并排多条命令（`node a.mjs --x` 与 `node b.mjs --y`，或 `moon check --deny-warn / node scripts/x.mjs`）。
    // 按「字符位置」把每个 flag 归给它前面最近的那个 node 命令，而不是切段猜。
    const starts = [...text.matchAll(cmdRe)].map((m) => ({ idx: m.index, script: m[1] }));
    if (!starts.length) continue;
    const srcCache = new Map();
    const srcOf = (s) => {
      if (!srcCache.has(s)) {
        const raw = scriptTextOf(s);
        // 注释里的示例不算「脚本认这个开关」——否则门禁会被自己的说明文字说服
        srcCache.set(
          s,
          raw == null ? null : raw.replace(/\/\*[\s\S]*?\*\//g, '').replace(/^\s*\/\/.*$/gm, ''),
        );
      }
      return srcCache.get(s);
    };
    for (const st of starts) {
      if (srcOf(st.script) == null) out.add(`${file}:${line} 脚本不存在：${st.script}`);
    }
    for (const m of text.matchAll(/--[a-z][a-z-]+/g)) {
      let owner = null;
      for (const st of starts) if (st.idx < m.index) owner = st;
      if (!owner) continue;
      const src = srcOf(owner.script);
      if (src == null) continue;
      // 词边界：`--write-metric` 不能被 `--write-metrics` 兜住
      const re = new RegExp(`${m[0].replace(/[.*+?^${}()|[\]\\]/g, '\\$&')}(?![A-Za-z-])`);
      if (!re.test(src)) out.add(`${file}:${line} ${owner.script} 不认 ${m[0]}`);
    }
  }
  return [...out];
}

/* ---------- DG35 判据：metrics.pages.checks 必须等于 check_pages.mjs 的实测项数 ---------- */
function pagesCountIssue(stdout, claimed) {
  const m = String(stdout).match(/PASS · (\d+) checks/);
  if (!m) return '读不到 check_pages.mjs 的实测项数（输出格式变了？）';
  const actual = Number(m[1]);
  return actual === claimed ? null : `实测 ${actual} 项，metrics.pages.checks=${claimed}`;
}

/* ---------- DG36 判据：受审材料之间的章节引用必须真的落地 ---------- */
// 三份受审材料（回应信 / 自查表 / 申报书）互相引用时写「xxx.md §3」。
// 重排一次章节，引用就全成了猜谜：回应信从 9 章重排后 §3 换了内容，
// 申报书那句「F-05~F-12 见 response §3」当场失去落点，而所有数字门禁都绿。
// 判据三层：① 目标文件必须是这三份之一；② §N 必须在目标文件的标题集合里
// （支持 `## 3.` 与 `## 三、` 两种写法）；③ 同一处引用里点名的 F-NN（含 F-05~F-07 区间）
// 必须真的出现在目标文件正文——②只保证「节在」，③才保证「节里真有这件事」。
function sectionRefIssues(refs, heads, bodies) {
  const out = [];
  for (const r of refs) {
    const set = heads[r.target];
    if (!set) {
      out.push(`${r.file}:${r.line} 目标不是受审材料：${r.target}`);
      continue;
    }
    if (!set.has(r.section)) {
      out.push(`${r.file}:${r.line} 引用 ${r.target} §${r.section}，该文件没有这一节`);
      continue;
    }
    for (const fid of r.fids || []) {
      if (!new RegExp(`${fid}(?![0-9])`).test(bodies[r.target] || '')) {
        out.push(`${r.file}:${r.line} 声称 ${r.target} §${r.section} 讲了 ${fid}，目标文件里没有这个编号`);
      }
    }
  }
  return out;
}

/* ---------- DG37 判据：标题与索引里的版本串必须与状态抬头同口径 ---------- */
// 「给评审第一眼看的版本」有两处：H1 标题里括号中的版本、docs/README.md 索引表里的描述。
// 两处都不在 DG10（只查抬头与 install 指令）/ DG23（只认四种内联句式）的射程内，
// 于是出现「标题写 0.4.0，抬头写【现行 · 0.15.2】」「索引把现行申报材料写成 0.14.2 口径」
// 这种第一次翻就自相矛盾的文档。判据：现行文档提到的版本必须等于抬头版本；
// 快照文档允许写不高于冻结时点的历史轮次，但不许声称更新（防把未来版本写成既成事实）。
const VERSION_TOKEN_RE = /\bv?(\d+\.\d+\.\d+)\b/g;
const cmpVer = (a, b) => {
  const pa = a.split('.').map(Number);
  const pb = b.split('.').map(Number);
  for (let i = 0; i < 3; i++) if (pa[i] !== pb[i]) return pa[i] - pb[i];
  return 0;
};
function titleVersionIssues(entries) {
  const out = [];
  for (const e of entries) {
    const vs = [...new Set(e.versions)];
    if (!vs.length) continue;
    if (e.kind === '现行') {
      const bad = vs.filter((v) => v !== e.version);
      if (bad.length) {
        out.push(`${e.where} 写 ${bad.join('/')}，抬头是【现行 · ${e.version}】——现行文档只有当前一个版本`);
      }
    } else if (e.version) {
      const bad = vs.filter((v) => cmpVer(v, e.version) > 0);
      if (bad.length) {
        out.push(`${e.where} 写 ${bad.join('/')}，高于快照时点 ${e.version}——快照不能声称更晚的版本`);
      }
    }
  }
  return out;
}

/* ---------- DG38 判据：受审材料里的反序版本声称「X 已发布 / 已上架」 ---------- */
// DG23 认的六种句式（mooncakes @X / mooncakes 上架 X / moon.mod = X / 已发布版本为 X /
// 最新发布 X / 最新版本 X）全是**版本在前或带标签的正序写法**；而「计划（0.8.1 已发布…）」
// 这种版本在前的反序句，正好能把七个版本前的口径当现况读，且一个门禁都不响。
// 判据：受审材料里反序声称的版本必须 == metrics.version。历史台账不在此列——
// 它们逐条带日期（0.7.3 已发布（2026-12-10）），属于记录而非现况。
const REVERSE_PUBLISHED_RE = /(\d+\.\d+\.\d+)[`*\s]{0,3}已(?:经)?(?:发布|上架)/g;
function publishedClaims(line) {
  return [...line.matchAll(REVERSE_PUBLISHED_RE)].map((m) => m[1]);
}
function publishedClaimIssues(entries, version) {
  const out = [];
  for (const e of entries) {
    const bad = [...new Set(e.versions.filter((v) => v !== version))];
    if (bad.length) out.push(`${e.where} 写 ${bad.join('/')} 已发布，metrics.version=${version}`);
  }
  return out;
}

/* ---------- DG39 判据：派生数字必须与 metrics.derived 同源 ---------- */
// 465/465（单文件覆盖率）、181（registry 包用例数）、14 分 47 秒 / 857 秒（冷读耗时）
// 都是「脚本跑出来、但 CI 不重跑」的派生值：DG2–DG5 只校验 metrics 里已有的字段，
// DG35 只回填 pages.checks / packages / mutation.total。这类数字过去散在五六份文档里手抄，
// 改一次覆盖率没人知道哪句该跟着改。判据：全仓出现处必须等于 metrics.derived 的单一值；
// verified_at 不得晚于 metrics.date（防把未来日期写成已核对）。
const DERIVED_PATTERNS = [
  ['publication', /`registry\/publication\.mbt`[^\n]{0,20}?(\d+)\/(\d+)/g],
  ['registryTests', /Total tests: (\d+), passed: (\d+)/g],
  ['registryTests', /(\d+) 例全绿/g],
  ['coldread', /(\d+) 分 (\d+) 秒/g],
];
// 变异耗时只认「变异」那一句里的整段秒数：`47 秒` 不能从 `14 分 47 秒` 里被截出来
const MUTATION_SECONDS_RE = /(?<!分 )(?<!\d)(\d+) 秒/g;

function derivedClaims(line) {
  const out = [];
  for (const [kind, re] of DERIVED_PATTERNS) {
    for (const m of line.matchAll(re)) {
      // `Total tests:` 也出现在跑全仓的那一行（535 例），只有 `-p registry` 那行才是本项口径
      if (kind === 'registryTests' && m[0].startsWith('Total') && !line.includes('-p registry')) continue;
      out.push({ kind, nums: m.slice(1).map(Number) });
    }
  }
  if (line.includes('变异')) for (const m of line.matchAll(MUTATION_SECONDS_RE)) out.push({ kind: 'mutationSeconds', nums: [Number(m[1])] });
  return out;
}

function derivedIssues(entries, derived, date) {
  const out = [];
  if (!derived) return ['metrics.derived 缺失——派生数字没有单一事实源'];
  if (derived.verified_at > date) out.push(`derived.verified_at=${derived.verified_at} 晚于 metrics.date=${date}，核对日期不能是未来`);
  const want = {
    publication: [derived.publication_coverage.hit, derived.publication_coverage.total],
    registryTests: [derived.registry_tests.count],
    coldread: [derived.coldread.seconds],
    mutationSeconds: [derived.coldread.mutation_seconds],
  };
  for (const e of entries) {
    for (const { kind, nums } of e.claims) {
      const w = want[kind];
      const ok = kind === 'publication'
        ? nums[0] === w[0] && nums[1] === w[1] && nums[0] === nums[1]
        : kind === 'coldread'
          ? nums[0] * 60 + nums[1] === w[0]
          : nums.every((n) => n === w[0]);
      if (!ok) out.push(`${e.where} 写 ${kind} ${nums.join('/')}，metrics.derived 是 ${w.join('/')}`);
    }
  }
  return out;
}

/* ---------- --self-check：判据的负例夹具（规则自己也要被测试） ----------
 * 为什么需要：DG23/DG24 上线前是靠人手改文档、跑一遍、再改回来「演练」的，
 * 这种验证只在当时成立。把夹具固化下来，正则被改坏会在 CI 第一步就红。 */
if (process.argv.includes('--self-check')) {
  const cases = [
    ['version', 'mooncakes `@0.15.0`', ['0.15.0']],
    ['version', 'mooncakes 上架版本 0.15.0', ['0.15.0']],
    ['version', '`moon.mod` = 0.15.0', ['0.15.0']],
    ['version', '最新已发布版本为 **`0.15.0`**', ['0.15.0']],
    ['version', 'mooncakes `@0.15.1`', ['0.15.1']],
    ['version', '最新发布 0.15.0', ['0.15.0']],
    ['version', 'mooncakes 最新版本为 **0.15.2**', ['0.15.2']],
    ['version', 'tag `v0.15.1` 已推送', []],
    ['rejection', '本表把**五次**初审驳回意见逐条拆开', [5]],
    ['rejection', '对组委会五次初审驳回的回应', [5]],
    ['rejection', '即可认为五次驳回的意见都已在库内闭环', [5]],
    ['rejection', '前四次驳回的修复原样保留', []],
    ['rejection', '第三次驳回指的不是代码缺陷', []],
    ['rejection', '4 次驳回已全部闭环', [4]],
    ['ci', 'CI run `51293754249`（`main` @ `8f96525`）全绿', ['run:51293754249', 'head:8f96525']],
    ['ci', '[CI run 51291049817](https://github.com/walkzzz/gbz185.mbt/actions/runs/51291049817)', ['run:51291049817']],
    ['ci', 'tag `v0.15.2` 指向发布提交，`moon run` 演练照常', []],
    ['ci', '发布证据提交 `8f96525` → [CI run 51293754249](https://x/actions/runs/51293754249)', ['run:51293754249', 'head:8f96525']],
  ];
  let bad = 0;
  for (const [kind, line, want] of cases) {
    const claimers = { version: (l) => versionClaims(l).map((x) => x.value), rejection: (l) => rejectionClaims(l).map((x) => x.n), ci: ciClaims };
    const got = claimers[kind](line);
    const ok = JSON.stringify(got) === JSON.stringify(want);
    if (!ok) {
      bad++;
      console.log(`FAIL  self-check  ${kind}  «${line}»  got=${JSON.stringify(got)} want=${JSON.stringify(want)}`);
    }
  }
  // DG26 判据的夹具：完好 / 少一个 / 重号 / 编号跳号
  // 注意重号必然同时造成缺号（长度对得上时，重复项占掉了本该出现的编号），所以那条期望是 2 条问题
  const matrixCases = [
    [['M01', 'M02', 'M03'], 3, 0],
    [['M01', 'M02'], 3, 1],
    [['M01', 'M01', 'M03'], 3, 2],
    [['M01', 'M03', 'M04'], 3, 1],
  ];
  for (const [ids, want, expect] of matrixCases) {
    const n = matrixIssues(ids, want).length;
    if (n !== expect) {
      bad++;
      console.log(`FAIL  self-check  matrix ${JSON.stringify(ids)} want=${want}  issues=${n} expect=${expect}`);
    }
  }
  // DG30 判据的夹具：发布日一致 / 偏一天 / 复核日一致 / 复核日偏 / 计划日期放行 / 未来已发布必红 / 旧版本发布日放行
  const dateCtx = { version: '0.15.2', date: '2026-12-23', publishedAt: '2026-12-23' };
  const dateCases = [
    ['（2026-12-23，tag `v0.15.2` = 发布提交 `d000362`', 0],
    ['（2026-12-22，tag `v0.15.2` = 发布提交 `d000362`', 1],
    ['`0.15.2`（2026-12-23 复核 `latest_version=0.15.2`）', 0],
    ['`0.15.2`（2026-12-21 复核 `latest_version=0.15.2`）', 1],
    ['计划 2027-01-15 提交下一轮材料', 0],
    ['2026-12-25 已发布 0.15.3', 1],
    ['（2026-12-20，tag `v0.13.4`；mooncakes 上架版本 0.15.2', 0],
  ];
  for (const [line, expect] of dateCases) {
    const n = dateIssues(line, dateCtx).length;
    if (n !== expect) {
      bad++;
      console.log(`FAIL  self-check  date  «${line}»  issues=${n} expect=${expect}`);
    }
  }
  // DG31 判据的夹具：三件套齐 / 版本未发 / tag 缺 / tag 树内版本不符 / tag 不在历史
  const relBase = { version: '0.15.2', published: '0.15.2', tagExists: true, tagVersion: '0.15.2', ancestor: true };
  const releaseCases = [
    [relBase, 0],
    [{ ...relBase, published: '0.15.1', tagVersion: '0.15.1' }, 1],
    [{ ...relBase, tagExists: false }, 1],
    [{ ...relBase, tagVersion: '0.15.1' }, 1],
    [{ ...relBase, ancestor: false }, 1],
  ];
  for (const [state, expect] of releaseCases) {
    const n = releaseTripletIssues(state, `v${state.published}`).length;
    if (n !== expect) {
      bad++;
      console.log(`FAIL  self-check  release  ${JSON.stringify(state)}  issues=${n} expect=${expect}`);
    }
  }
  // DG32 判据的夹具：台账完好 / 悬空引用 / 缺号 / 重复定义 / 从 GAP-2 起缺首条
  const gapCases = [
    [[1, 2, 3], [{ id: 1, file: 'a.md' }, { id: 3, file: 'b.md' }], 0],
    [[1, 2], [{ id: 1, file: 'a.md' }, { id: 3, file: 'b.md' }], 1],
    [[1, 3], [{ id: 1, file: 'a.md' }], 1],
    [[1, 1, 2], [{ id: 2, file: 'a.md' }], 1],
    [[2, 3], [{ id: 2, file: 'a.md' }], 1],
  ];
  for (const [defs, refs, expect] of gapCases) {
    const n = gapIssues(defs, refs).length;
    if (n !== expect) {
      bad++;
      console.log(`FAIL  self-check  gap  defs=${JSON.stringify(defs)} refs=${JSON.stringify(refs.map((r) => r.id))}  issues=${n} expect=${expect}`);
    }
  }
  // DG33 判据的夹具：干净文本 / BEL / CR 与 tab 合法 / 行号准确
  const ctrlCases = [
    [[Buffer.from('ok\tline\r\nnext\n')], 0],
    [[Buffer.from('a\nbad\x07line\n')], 1],
    [[Buffer.from('\x1b[31mred\n')], 1],
    [[Buffer.from('x'.repeat(10) + '\n' + 'y\x7f\n')], 1],
  ];
  for (const [bufs, expect] of ctrlCases) {
    const n = controlCharIssues(bufs.map((b, i) => ({ file: `f${i}.md`, buf: b }))).length;
    if (n !== expect) {
      bad++;
      console.log(`FAIL  self-check  ctrl  ${JSON.stringify(bufs.map((b) => b.toString('utf8')))}  issues=${n} expect=${expect}`);
    }
  }
  // 行号必须指向真正那一行（第 2 行）
  const lineMsg = controlCharIssues([{ file: 'f.md', buf: Buffer.from('ok\nbad\x07\n') }])[0] || '';
  if (!lineMsg.includes(':2 ')) {
    bad++;
    console.log(`FAIL  self-check  ctrl  line number  报出 ${JSON.stringify(lineMsg)}，应为 f.md:2`);
  }
  // DG34 判据的夹具：flag 存在 / flag 拼错 / 脚本不存在 / 非 node 命令不参与 / 只写在注释里不算
  const scripts = {
    'scripts/ok.mjs': 'if (process.argv.includes("--write-metrics")) {}',
    'scripts/comment-only.mjs': '// 例：node comment-only.mjs --fake\nconst a = 1;\n',
  };
  const cmdCases = [
    [[{ file: 'a.md', line: 1, text: 'node scripts/ok.mjs --write-metrics' }], 0],
    [[{ file: 'a.md', line: 2, text: 'node scripts/ok.mjs --write-metric' }], 1],
    [[{ file: 'a.md', line: 3, text: 'node scripts/none.mjs --check' }], 1],
    [[{ file: 'a.md', line: 4, text: 'moon test --target native' }], 0],
    [[{ file: 'a.md', line: 5, text: 'node scripts/comment-only.mjs --fake' }], 1],
  ];
  for (const [cmds, expect] of cmdCases) {
    const n = commandFlagIssues(cmds, (k) => scripts[k] ?? null).length;
    if (n !== expect) {
      bad++;
      console.log(`FAIL  self-check  cmd  ${JSON.stringify(cmds.map((c) => c.text))}  issues=${n} expect=${expect}`);
    }
  }
  // DG35 判据的夹具：一致 / 项数不符 / 输出没有可读项数
  const pagesCases = [
    ['=== pages check: PASS · 163 checks ===', 163, 0],
    ['=== pages check: PASS · 164 checks ===', 163, 1],
    ['=== pages check: green ===', 163, 1],
  ];
  for (const [out, claimed, expect] of pagesCases) {
    const n = pagesCountIssue(out, claimed) ? 1 : 0;
    if (n !== expect) {
      bad++;
      console.log(`FAIL  self-check  pages  ${JSON.stringify(out)} claimed=${claimed}  issues=${n} expect=${expect}`);
    }
  }
  // DG36 判据的夹具：节存在 / 节不存在 / 目标不是受审材料 / F 编号在目标里 / F 编号不在目标里 / 区间端点缺一
  const secHeads = { 'a.md': new Set(['1', '2', '3', '2.4']) };
  const secBodies = { 'a.md': '## 3. 前四次\n\n缺陷 F-05、F-06 与 F-07 在这里。\n' };
  const secCases = [
    [[{ file: 'b.md', line: 1, target: 'a.md', section: '3' }], 0],
    [[{ file: 'b.md', line: 2, target: 'a.md', section: '2.4' }], 0],
    [[{ file: 'b.md', line: 3, target: 'a.md', section: '9' }], 1],
    [[{ file: 'b.md', line: 4, target: 'z.md', section: '1' }], 1],
    [[{ file: 'b.md', line: 5, target: 'a.md', section: '3', fids: ['F-05', 'F-07'] }], 0],
    [[{ file: 'b.md', line: 6, target: 'a.md', section: '3', fids: ['F-05', 'F-12'] }], 1],
  ];
  for (const [refs, expect] of secCases) {
    const n = sectionRefIssues(refs, secHeads, secBodies).length;
    if (n !== expect) {
      bad++;
      console.log(`FAIL  self-check  section  ${JSON.stringify(refs)}  issues=${n} expect=${expect}`);
    }
  }
  // DG37 判据的夹具：现行同版 / 现行旧版 / 现行混旧版 / 快照同版 / 快照低轮次 / 快照超前 / 无版本
  const titleCases = [
    [[{ where: 'a.md 标题', kind: '现行', version: '0.15.2', versions: ['0.15.2'] }], 0],
    [[{ where: 'a.md 标题', kind: '现行', version: '0.15.2', versions: ['0.7.3'] }], 1],
    [[{ where: 'a.md 标题', kind: '现行', version: '0.15.2', versions: ['0.15.2', '0.15.0'] }], 1],
    [[{ where: 'a.md 标题', kind: '快照', version: '0.15.0', versions: ['0.15.0'] }], 0],
    [[{ where: 'a.md 标题', kind: '快照', version: '0.15.2', versions: ['0.15.1'] }], 0],
    [[{ where: 'a.md 标题', kind: '快照', version: '0.15.0', versions: ['0.15.2'] }], 1],
    [[{ where: 'a.md 标题', kind: '现行', version: '0.15.2', versions: [] }], 0],
  ];
  for (const [entries, expect] of titleCases) {
    const n = titleVersionIssues(entries).length;
    if (n !== expect) {
      bad++;
      console.log(`FAIL  self-check  title  ${JSON.stringify(entries)}  issues=${n} expect=${expect}`);
    }
  }
  // DG38 判据的夹具：抽取层（反序句）与判定层（同版 / 旧版 / 混写 / 无声称）
  const claimCases = [
    ['0.15.2 已发布，配方见下', ['0.15.2']],
    ['**计划**（0.8.1 已发布，以下是剩余项）', ['0.8.1']],
    ['tag `v0.8.1` 已发布', ['0.8.1']],
    ['mooncakes 已上架 0.15.2（正序，归 DG23）', []],
    ['发布到 mooncakes.io | 0.7.3 已发布（2026-12-10）', ['0.7.3']],
  ];
  for (const [line, want] of claimCases) {
    const got = publishedClaims(line);
    if (JSON.stringify(got) !== JSON.stringify(want)) {
      bad++;
      console.log(`FAIL  self-check  published  «${line}»  got=${JSON.stringify(got)} want=${JSON.stringify(want)}`);
    }
  }
  const pubCases = [
    [[{ where: 'a.md:1', versions: ['0.15.2'] }], 0],
    [[{ where: 'a.md:1', versions: ['0.8.1'] }], 1],
    [[{ where: 'a.md:1', versions: ['0.15.2', '0.8.1'] }], 1],
    [[{ where: 'a.md:1', versions: ['0.8.1', '0.8.1'] }], 1],
    [[], 0],
  ];
  for (const [entries, expect] of pubCases) {
    const n = publishedClaimIssues(entries, '0.15.2').length;
    if (n !== expect) {
      bad++;
      console.log(`FAIL  self-check  published  ${JSON.stringify(entries)}  issues=${n} expect=${expect}`);
    }
  }
  // DG39 判据的夹具：抽取层四条句式 + 判定层（同值 / 旧值 / 未来核对日 / 缺块 / 覆盖率不等）
  const derClaimCases = [
    ['- 证据：`registry/publication.mbt` 覆盖率 **465/465 = 100.0%**', [{ kind: 'publication', nums: [465, 465] }]],
    ['| 3 | `moon test --target native -p registry` | `Total tests: 181, passed: 181, failed: 0` | 3.9 s |', [{ kind: 'registryTests', nums: [181, 181] }]],
    ['| registry 包 | 181 例全绿（含 `registry_aic_test.mbt` 7 例） | 一致 |', [{ kind: 'registryTests', nums: [181] }]],
    ['合计约 **14 分 47 秒**，其中第 5 步占 96%。', [{ kind: 'coldread', nums: [14, 47] }]],
    ['且 857 秒全在变异矩阵——Windows 本机串行', [{ kind: 'mutationSeconds', nums: [857] }]],
    ['30 秒复现：identity → capability → dispatch', []],
  ];
  for (const [line, want] of derClaimCases) {
    const got = derivedClaims(line);
    if (JSON.stringify(got) !== JSON.stringify(want)) {
      bad++;
      console.log(`FAIL  self-check  derived  «${line.slice(0, 40)}»  got=${JSON.stringify(got)} want=${JSON.stringify(want)}`);
    }
  }
  const D = { verified_at: '2026-12-24', publication_coverage: { hit: 465, total: 465 }, registry_tests: { count: 181 }, coldread: { seconds: 887, mutation_seconds: 857 } };
  const derCases = [
    [[{ where: 'a.md:1', claims: [{ kind: 'publication', nums: [465, 465] }] }], 0],
    [[{ where: 'a.md:1', claims: [{ kind: 'publication', nums: [464, 465] }] }], 1],
    [[{ where: 'a.md:1', claims: [{ kind: 'registryTests', nums: [181] }] }], 0],
    [[{ where: 'a.md:1', claims: [{ kind: 'registryTests', nums: [180, 181] }] }], 1],
    [[{ where: 'a.md:1', claims: [{ kind: 'coldread', nums: [14, 47] }] }], 0],
    [[{ where: 'a.md:1', claims: [{ kind: 'coldread', nums: [9, 3] }] }], 1],
    [[{ where: 'a.md:1', claims: [{ kind: 'mutationSeconds', nums: [857] }] }], 0],
    [[{ where: 'a.md:1', claims: [{ kind: 'mutationSeconds', nums: [300] }] }], 1],
  ];
  for (const [entries, expect] of derCases) {
    const n = derivedIssues(entries, D, '2026-12-24').length;
    if (n !== expect) {
      bad++;
      console.log(`FAIL  self-check  derived  ${JSON.stringify(entries)}  issues=${n} expect=${expect}`);
    }
  }
  if (derivedIssues([], { ...D, verified_at: '2027-01-01' }, '2026-12-24').length !== 1) {
    bad++;
    console.log('FAIL  self-check  derived  verified_at 未来必须报 1 条');
  }
  if (derivedIssues([], null, '2026-12-24').length !== 1) {
    bad++;
    console.log('FAIL  self-check  derived  缺 block 必须报 1 条');
  }
  const total =
    cases.length +
    matrixCases.length +
    dateCases.length +
    releaseCases.length +
    gapCases.length +
    ctrlCases.length +
    cmdCases.length +
    pagesCases.length +
    secCases.length +
    titleCases.length +
    claimCases.length +
    pubCases.length +
    derClaimCases.length +
    derCases.length +
    2 +
    1;
  console.log(bad ? `self-check: ${bad}/${total} 失败` : `self-check: PASS ${total} 条夹具`);
  process.exit(bad ? 1 : 0);
}

/* ---------- DG23 内联版本声称（mooncakes / moon.mod / 已发布版本） ---------- */
{
  // 来由：2026-12-23 拉取远端时，自查表被一次「同步」覆盖回 0.15.0 口径
  // （`mooncakes @0.15.0`、`moon.mod` = 0.15.0、「最新已发布版本为 0.15.0」），
  // DG1/DG10 只盯抬头、moon add 指令与 latest_version=，这一整类内联版本串无人校验，
  // 最后是 DG14 因为顺带缺了 `--warn-list +73` 才碰巧报红——版本错，报的却是命令行。
  // 判据：同一行里「mooncakes @X」「mooncakes 上架 X」「moon.mod = X」「已发布版本为 X」
  // 的 X 必须等于 metrics.version；版本史文件（CHANGELOG / migration）与带 metrics:history 的行豁免。
  const HISTORY_FILES = new Set(['CHANGELOG.md', 'migration.md']);
  let checked = 0;
  for (const p of liveFiles) {
    if (HISTORY_FILES.has(path.basename(p))) continue;
    const lines = fs.readFileSync(p, 'utf8').split(/\r?\n/);
    let fenced = false;
    lines.forEach((line, i) => {
      if (/^\s*(```|~~~)/.test(line)) { fenced = !fenced; return; }
      if (fenced || HISTORY_RE.test(line)) return;
      for (const { label, value } of versionClaims(line)) {
        checked++;
        if (value !== METRICS.version) {
          fail('DG23', `${rel(p)}:${i + 1}`, `${label} 写作 ${value}，metrics.version=${METRICS.version}`);
        }
      }
    });
  }
  if (!results.some((r) => r.id === 'DG23' && !r.ok)) pass('DG23', `${checked} 处内联版本`, `全部等于 ${METRICS.version}`);
}

/* ---------- DG24 驳回次数声称 ---------- */
{
  // 来由：这份材料的故事主干是「第几次驳回、前几次修了什么」。2026-12-21 第五次驳回后，
  // 回应信改成了「五次」，自查表却整份还写「四次初审驳回」——同一份仓库里两个数字各自成句，
  // 评审随手一翻就撞上。次数是 narrative 的骨架，必须有单一事实源。
  // 判据：「N 次初审驳回」「N 次驳回」的 N（阿拉伯或中文数字）== metrics.rejections.total；
  // 前面带「前 / 第 / 此 / 上 / 该」的是相对序数（「前四次驳回的修复」「第三次驳回」），不参与。
  const want = METRICS.rejections.total;
  const HISTORY_FILES = new Set(['CHANGELOG.md', 'migration.md']);
  let checked = 0;
  for (const p of liveFiles) {
    if (HISTORY_FILES.has(path.basename(p))) continue;
    const lines = fs.readFileSync(p, 'utf8').split(/\r?\n/);
    lines.forEach((line, i) => {
      if (HISTORY_RE.test(line)) return;
      for (const { text, n } of rejectionClaims(line)) {
        checked++;
        if (n !== want) {
          fail('DG24', `${rel(p)}:${i + 1}`, `「${text}」→ ${n}，metrics.rejections.total=${want}`);
        }
      }
    });
  }
  if (!results.some((r) => r.id === 'DG24' && !r.ok)) pass('DG24', `${checked} 处驳回次数`, `全部等于 ${want}`);
}

/* ---------- DG25 落地页版本徽章 ---------- */
{
  // 来由：2026-12-23 在给项目加门禁时顺手看了一眼 docs/index.html，
  // header 的品牌徽章还写着 v0.13.4（当时已 0.15.1，落后四个版本）。
  // check_pages 的 "landing page shows published version" 只做 `html.includes(published)`，
  // 安装命令里的 @0.15.1 一样能让它绿；DG20 只管 stat-grid 四个数字。徽章是评审第一眼，
  // 却是唯一没人管的那处版本副本。
  const page = path.join(ROOT, 'docs/index.html');
  if (!fs.existsSync(page)) {
    fail('DG25', 'docs/index.html', '落地页缺失');
  } else {
    const lines = fs.readFileSync(page, 'utf8').split(/\r?\n/);
    let checked = 0;
    lines.forEach((line, i) => {
      for (const m of line.matchAll(/brand-ver[^>]*>\s*v?(\d+\.\d+\.\d+)/g)) {
        checked++;
        if (m[1] !== METRICS.version) {
          fail('DG25', `docs/index.html:${i + 1}`, `品牌徽章 v${m[1]}，metrics.version=${METRICS.version}`);
        }
      }
    });
    if (!checked) fail('DG25', 'docs/index.html', '找不到 brand-ver 版本徽章（结构变了就更新这条门禁）');
    if (checked && !results.some((r) => r.id === 'DG25' && !r.ok)) pass('DG25', `${checked} 处品牌徽章`, `等于 ${METRICS.version}`);
  }
}

/* ---------- DG26 变异矩阵自洽（点数 / 编号连续） ---------- */
{
  // DG12 只校验「散文里写的点数 == metrics.mutation.total」，管不到 metrics 与脚本本身。
  // 结果是三方可以各自漂移：脚本删了一个点、metrics 没改 → 门禁全绿而实际只剩 169。
  // 判据：mutation_test.mbtx 里 `id: "M##"` 的数量 == metrics.mutation.total，
  // 编号必须是从 M01 起连续、无重号无缺号。
  const src = fs.readFileSync(path.join(ROOT, 'scripts/mutation_test.mbtx'), 'utf8');
  const ids = [...src.matchAll(/id:\s*"(M\d+)"/g)].map((m) => m[1]);
  for (const msg of matrixIssues(ids, METRICS.mutation.total)) {
    fail('DG26', 'scripts/mutation_test.mbtx', msg);
  }
  if (!results.some((r) => r.id === 'DG26' && !r.ok)) pass('DG26', `${ids.length} 个变异点`, `M01…M${String(ids.length).padStart(2, '0')} 连续，等于 metrics`);
}

/* ---------- DG27 协议包数（metrics.packages == 实际 moon.pkg 数） ---------- */
{
  // 「13 包」散在 README / 申报书 / 自查表 / 架构文档里，此前没有任何一条门禁对着仓里真数。
  // 口径：根包（arch）+ 12 个协议子包，不含 playground（演示用）与 examples/（示例）。
  const pkgFiles = [];
  const walk = (dir, depth) => {
    for (const ent of fs.readdirSync(dir, { withFileTypes: true })) {
      if (ent.name === '_build' || ent.name === 'node_modules' || ent.name.startsWith('.')) continue;
      const p = path.join(dir, ent.name);
      if (ent.isDirectory()) {
        if (depth === 0 && (ent.name === 'playground' || ent.name === 'examples')) continue;
        walk(p, depth + 1);
        continue;
      }
      if (ent.name === 'moon.pkg') pkgFiles.push(rel(p));
    }
  };
  walk(ROOT, 0);
  const want = METRICS.packages;
  if (pkgFiles.length !== want) {
    fail('DG27', 'moon.pkg 清单', `实测 ${pkgFiles.length} 个包，metrics.packages=${want}：${pkgFiles.join(', ')}`);
  }
  if (!results.some((r) => r.id === 'DG27' && !r.ok)) pass('DG27', `${pkgFiles.length} 个协议包`, `等于 metrics.packages=${want}`);
}

/* ---------- DG28 证明义务数（verify 源码 == metrics.prove） ---------- */
{
  // 「29 个函数 / 29 条义务已证明」是评审最容易抽查的数字之一，但此前只写在文档里。
  // 判据：verify/*.mbt（不含 *_test.mbt）里 `pub fn` 数 == `proof_ensure:` 数 == metrics.prove.obligations，
  // 且 metrics.prove.proved == obligations（「已证明」不能多于「已声明」）。
  const dir = path.join(ROOT, 'verify');
  const srcs = fs.readdirSync(dir).filter((f) => f.endsWith('.mbt') && !f.endsWith('_test.mbt'));
  let fns = 0;
  let ensures = 0;
  for (const f of srcs) {
    const text = fs.readFileSync(path.join(dir, f), 'utf8');
    fns += [...text.matchAll(/^pub fn /gm)].length;
    ensures += [...text.matchAll(/proof_ensure:/g)].length;
  }
  const { obligations, proved } = METRICS.prove;
  if (proved !== obligations) fail('DG28', 'docs/metrics.json', `proved=${proved} 与 obligations=${obligations} 不等`);
  if (fns !== obligations) fail('DG28', 'verify/*.mbt', `实测 ${fns} 个 pub fn，metrics.prove.obligations=${obligations}`);
  if (ensures !== obligations) fail('DG28', 'verify/*.mbt', `实测 ${ensures} 条 proof_ensure，metrics.prove.obligations=${obligations}`);
  if (!results.some((r) => r.id === 'DG28' && !r.ok)) pass('DG28', `${fns} 个证明函数 / ${ensures} 条义务`, `等于 metrics.prove=${proved}/${obligations}`);
}

/* ---------- DG29 CI 证据（run id / head sha 对着 metrics.ci） ---------- */
{
  // 来由：0.15.2 发版后，三份受审材料里的 `CI run 50945548102` 与 `main @ e565d3a`
  // 全成了旧值，而 DG10/DG23 只校验版本串，这一整类「发布证据」无人管——全绿放行，
  // 靠人工逐行核对才发现。判据：活文档里的 run id 与 head sha 必须等于 metrics.ci。
  // 边界：只比对「声称 == 单一事实源」，不联网验 run 是否真存在（门禁必须离线可跑）。
  const ci = METRICS.ci || {};
  const wantRun = String(ci.run || '');
  const wantHead = String(ci.head || '');
  if (!wantRun || !wantHead) fail('DG29', 'docs/metrics.json', '缺 ci.run / ci.head');
  const HISTORY_FILES = new Set(['CHANGELOG.md', 'migration.md']);
  const seen = { run: 0, head: 0 };
  for (const p of liveFiles) {
    if (HISTORY_FILES.has(path.basename(p))) continue;
    const lines = fs.readFileSync(p, 'utf8').split(/\r?\n/);
    let fenced = false;
    lines.forEach((line, i) => {
      if (/^\s*(```|~~~)/.test(line)) { fenced = !fenced; return; }
      if (fenced || HISTORY_RE.test(line)) return;
      for (const c of ciClaims(line)) {
        const [kind, value] = c.split(':');
        if (kind === 'run') {
          seen.run++;
          if (value !== wantRun) fail('DG29', `${rel(p)}:${i + 1}`, `run ${value}，metrics.ci.run=${wantRun}`);
        } else {
          seen.head++;
          if (!(wantHead.startsWith(value) || value.startsWith(wantHead))) {
            fail('DG29', `${rel(p)}:${i + 1}`, `head ${value}，metrics.ci.head=${wantHead}`);
          }
        }
      }
    });
  }
  if (!results.some((r) => r.id === 'DG29' && !r.ok)) pass('DG29', `${seen.run} 处 run / ${seen.head} 处 head`, `等于 metrics.ci=${wantRun}/${wantHead}`);
}

/* ---------- DG30 日期声称（发布日 / 复核日 / 未来日期） ---------- */
{
  // 来由：DG29 只钉 run id 与 head，日期仍靠人工——0.15.2 那次就是「日期写对了、run 是旧的」，
  // 反过来也可能出现「run 对、日期停在旧的一天」。判据见 dateIssues()：发布日 == metrics.published_at
  // （仅当 tag 指向 metrics.version）、复核日 == metrics.date、既成事实句不得出现未来日期。
  const ctx = {
    version: METRICS.version,
    date: METRICS.date,
    publishedAt: METRICS.published_at || '',
  };
  if (!ctx.publishedAt) fail('DG30', 'docs/metrics.json', '缺 published_at');
  const HISTORY_FILES = new Set(['CHANGELOG.md', 'migration.md']);
  let checked = 0;
  for (const p of liveFiles) {
    if (HISTORY_FILES.has(path.basename(p))) continue;
    const lines = fs.readFileSync(p, 'utf8').split(/\r?\n/);
    let fenced = false;
    lines.forEach((line, i) => {
      if (/^\s*(```|~~~)/.test(line)) { fenced = !fenced; return; }
      if (fenced || HISTORY_RE.test(line)) return;
      const issues = dateIssues(line, ctx);
      checked += issues.length;
      for (const msg of issues) fail('DG30', `${rel(p)}:${i + 1}`, msg);
    });
  }
  if (!results.some((r) => r.id === 'DG30' && !r.ok)) {
    pass('DG30', `发布日 ${ctx.publishedAt} / 复核日 ${ctx.date}`, `${checked} 处日期声称核对通过`);
  }
}

/* ---------- DG31 发布三件套（version == published == tag 树内 moon.mod，且 tag 在 HEAD 历史里） ---------- */
{
  // 来由：五次驳回里有三次是「声称的发布状态与制品不一致」。DG10/DG23 校验的是**文档里的版本串**，
  // 没有一条门禁去问 git 要证据：tag 到底存不存在、tag 指向的那棵树里 moon.mod 是不是这个版本、
  // 发布状态有没有真合进 main。判据见 releaseTripletIssues()。
  // 依赖：docs gate 的 checkout 必须 fetch-depth: 0（默认浅克隆取不到 tag，下面会给出可操作报错）。
  const { version, published } = METRICS;
  const tag = `v${published}`;
  let tagExists = false;
  let tagVersion = '(缺)';
  let ancestor = null;
  let gitNote = '';
  try {
    tagExists = String(execFileSync('git', ['-C', ROOT, 'tag', '--list', tag], { encoding: 'utf8' })).trim() === tag;
    if (tagExists) {
      const mod = String(execFileSync('git', ['-C', ROOT, 'show', `${tag}:moon.mod`], { encoding: 'utf8' }));
      const m = mod.match(/version\s*=\s*"([\d.]+)"/);
      tagVersion = m ? m[1] : '(moon.mod 无 version)';
      try {
        execFileSync('git', ['-C', ROOT, 'merge-base', '--is-ancestor', tag, 'HEAD'], { stdio: 'ignore' });
        ancestor = true;
      } catch {
        ancestor = false;
      }
    } else if (fs.existsSync(path.join(ROOT, '.git', 'shallow'))) {
      gitNote = '浅克隆里没有 tag：把 docs gate job 的 checkout 改成 fetch-depth: 0';
    } else {
      gitNote = `git tag --list ${tag} 为空`;
    }
  } catch (e) {
    gitNote = `git 不可用：${String(e.message).split('\n')[0]}`;
  }
  const issues = releaseTripletIssues({ version, published, tagExists, tagVersion, ancestor }, tag);
  if (gitNote) issues.push(gitNote);
  for (const msg of issues) fail('DG31', `tag ${tag}`, msg);
  if (!results.some((r) => r.id === 'DG31' && !r.ok)) {
    pass('DG31', `tag ${tag} → moon.mod ${tagVersion}`, `= metrics.published=${published}，且在 HEAD 历史内`);
  }
}

/* ---------- DG32 known-gaps 台账（编号连续无重号 + 引用无悬空） ---------- */
{
  // 来由：known-gaps 是「真话台账」，49 条编号散着被 AGENTS / 架构文档 / 回应信引用，
  // 但没有任何门禁：删一条定义、跳号、或引用一个不存在的 GAP-99，全部静默通过。
  // 判据见 gapIssues()。边界：只扫活文档与根目录文档，代码注释里的 GAP 引用不在此列。
  const kgPath = path.join(ROOT, 'docs', 'known-gaps.md');
  const defIds = [];
  fs.readFileSync(kgPath, 'utf8').split(/\r?\n/).forEach((line) => {
    const m = line.match(/^\|\s*GAP-(\d+)\s*\|/);
    if (m) defIds.push(+m[1]);
  });
  const scan = new Set(liveFiles);
  for (const extra of ['AGENTS.md', 'README.md', 'CONTRIBUTING.md']) {
    const p = path.join(ROOT, extra);
    if (fs.existsSync(p)) scan.add(p);
  }
  const refs = [];
  for (const p of scan) {
    const text = fs.readFileSync(p, 'utf8');
    for (const m of text.matchAll(/GAP-(\d+)/g)) refs.push({ id: +m[1], file: rel(p) });
  }
  const issues = gapIssues(defIds, refs);
  for (const msg of issues) fail('DG32', 'docs/known-gaps.md', msg);
  if (!results.some((r) => r.id === 'DG32' && !r.ok)) {
    pass('DG32', `${defIds.length} 条 GAP（GAP-1…GAP-${Math.max(...defIds)}）`, `${refs.length} 处引用全部有定义，无重号缺号`);
  }
}

/* ---------- DG33 文本文件控制字符（不可见噪声不入库） ---------- */
{
  // 来由：CHANGELOG 的 DG29 条目被 PowerShell 反引号转义吃成 BEL + CR，整条截断，
  // 全仓没有任何检查能发现——它渲染出来只是「少了个字母、多了个换行」。
  // 判据见 controlCharIssues()。边界：只看受版本管理的文件；含 NUL 的按二进制跳过。
  const tracked = String(
    execFileSync('git', ['-C', ROOT, 'ls-files', '-z'], { encoding: 'utf8', maxBuffer: 64 * 1024 * 1024 }),
  )
    .split('\0')
    .filter(Boolean);
  const samples = [];
  for (const f of tracked) {
    const p = path.join(ROOT, f);
    if (!fs.existsSync(p)) continue;
    const buf = fs.readFileSync(p);
    if (buf.includes(0)) continue; // 二进制
    samples.push({ file: f, buf });
  }
  const issues = controlCharIssues(samples);
  for (const msg of issues.slice(0, 12)) {
    const at = msg.indexOf(':');
    fail('DG33', msg.slice(0, at), msg.slice(at + 1).trim());
  }
  if (issues.length > 12) fail('DG33', '(多份文件)', `还有 ${issues.length - 12} 处未列出`);
  if (!results.some((r) => r.id === 'DG33' && !r.ok)) {
    pass('DG33', `${samples.length} 份受管文本文件`, '只有 \\t \\n \\r，无其他控制字符');
  }
}

/* ---------- DG34 文档命令行与脚本真实开关一致 ---------- */
{
  // 来由：DG13 只查「scripts/x.mjs 这个文件在不在」，DG14 只查 `moon check` 的口径；
  // 评审照着文档敲 `--write-metric`（少个 s）或 `--selfcheck`，脚本会当没传、静默跑默认路径，
  // 于是「文档写着这么跑、实际跑的是另一件事」——正是五次驳回归纳的那类根因。
  // 判据见 commandFlagIssues()。边界：只认「脚本源码里出现过这个 flag」，不验证语义组合
  // （如 `--run` 与 `--write-metrics` 同时用是否合理），那要真跑一遍才知道。
  const scan = new Set(liveFiles);
  for (const extra of ['AGENTS.md', 'README.md', 'CONTRIBUTING.md']) {
    const p = path.join(ROOT, extra);
    if (fs.existsSync(p)) scan.add(p);
  }
  const commands = [];
  for (const p of scan) {
    fs.readFileSync(p, 'utf8')
      .split(/\r?\n/)
      .forEach((text, i) => {
        if (/node\s+scripts\/[\w.-]+\.mjs/.test(text)) commands.push({ file: rel(p), line: i + 1, text });
      });
  }
  const cache = new Map();
  const scriptTextOf = (relPath) => {
    if (!cache.has(relPath)) {
      const full = path.join(ROOT, relPath);
      cache.set(relPath, fs.existsSync(full) ? fs.readFileSync(full, 'utf8') : null);
    }
    return cache.get(relPath);
  };
  const issues = commandFlagIssues(commands, scriptTextOf);
  for (const msg of issues) {
    const at = msg.indexOf(' ');
    const head = msg.slice(0, at);
    const cut = head.lastIndexOf(':');
    fail('DG34', head.slice(0, cut), `第 ${head.slice(cut + 1)} 行 ${msg.slice(at + 1)}`);
  }
  if (!results.some((r) => r.id === 'DG34' && !r.ok)) {
    pass('DG34', `${commands.length} 条文档命令行`, '脚本存在、flag 都是脚本真认的');
  }
}

/* ---------- DG35 metrics 的页面项数必须等于实测 ---------- */
{
  // 来由：metrics.pages.checks 是手抄的。check_pages 新增一条断言（163 → 164）后，
  // 除了重跑没人知道；DG20/DG22 只校验文档之间一致，不校验这个数字本身从哪来。
  // 判据见 pagesCountIssue()；`scripts/collect_metrics.mjs` 是它的回填工具。
  let out = '';
  try {
    out = String(execFileSync(process.execPath, [path.join(ROOT, 'scripts', 'check_pages.mjs')], {
      cwd: ROOT,
      encoding: 'utf8',
      maxBuffer: 16 * 1024 * 1024,
      stdio: ['ignore', 'pipe', 'pipe'],
    }));
  } catch (e) {
    out = String(e.stdout || '') + String(e.stderr || '');
  }
  const issue = pagesCountIssue(out, METRICS.pages.checks);
  if (issue) {
    fail('DG35', 'docs/metrics.json', issue);
  } else {
    pass('DG35', `pages.checks=${METRICS.pages.checks}`, '与 check_pages.mjs 实测一致');
  }
}

/* ---------- DG36 三份受审材料之间的章节引用必须真的落地 ---------- */
{
  // 来由：回应信按「现状 → 五次驳回复盘 → 逐条证据索引」重排后，§3 从「修法二」变成
  // 「前四次驳回」，申报书里那句「F-05~F-12 见 response-to-committee-202612.md §3」
  // 就地悬空——节号存在（§3 还在），但它讲的事不在了。DG6 只管链接指向的文件存在，
  // 没有任何门禁问过「你引的那一节，内容还是你以为的那个吗」。
  // 边界：只查三份受审材料互指（指名文件 + §N）；其它文档里对历史版本章节的追述不参与。
  const MATERIALS = ['response-to-committee-202612.md', 'review-checklist-202612.md', 'submission-202612.md'];
  const CN = { 零: '0', 一: '1', 二: '2', 三: '3', 四: '4', 五: '5', 六: '6', 七: '7', 八: '8', 九: '9' };
  const cnNum = (s) => (s.length === 1 ? CN[s] : s === '十' ? '10' : s[0] === '十' ? `1${CN[s[1]]}` : `${CN[s[0]]}${s[1] === '十' ? '0' : CN[s[1]] ?? ''}`);
  const heads = {};
  const bodies = {};
  for (const name of MATERIALS) {
    const text = fs.readFileSync(path.join(ROOT, 'docs', name), 'utf8');
    bodies[name] = text;
    const set = new Set();
    for (const line of text.split(/\r?\n/)) {
      const m = line.match(/^#{1,4}\s+(?:(\d+(?:\.\d+)?)[.、]?|([零一二三四五六七八九十]+)、)/);
      if (m) set.add(m[1] ?? cnNum(m[2]));
    }
    heads[name] = set;
  }
  const refs = [];
  for (const p of liveFiles) {
    const lines = fs.readFileSync(p, 'utf8').split(/\r?\n/);
    let fenced = false;
    lines.forEach((line, i) => {
      if (/^\s*(```|~~~)/.test(line)) { fenced = !fenced; return; }
      if (fenced) return; // 代码块里的示例引用不是对本仓章节的承诺
      for (const m of line.matchAll(/(response-to-committee-202612|review-checklist-202612|submission-202612)\.md/g)) {
        const tail = line.slice(m.index + m[0].length, m.index + m[0].length + 40);
        const s = tail.match(/§(\d+(?:\.\d+)?)/);
        if (!s) continue;
        const fids = [];
        for (const r of line.matchAll(/F-(\d{2})\s*[~～\-–]\s*F-(\d{2})/g)) {
          for (let k = +r[1]; k <= +r[2]; k++) fids.push(`F-${String(k).padStart(2, '0')}`);
        }
        for (const f of line.matchAll(/\bF-(\d{2})(?![0-9])/g)) fids.push(`F-${f[1]}`);
        refs.push({ file: rel(p), line: i + 1, target: `${m[1]}.md`, section: s[1], fids: [...new Set(fids)] });
      }
    });
  }
  const issues = sectionRefIssues(refs, heads, bodies);
  issues.forEach((msg) => fail('DG36', msg.split(' ')[0], msg.slice(msg.indexOf(' ') + 1)));
  if (!issues.length) {
    pass('DG36', `${refs.length} 处受审材料互指`, '节号与点名的缺陷编号都在目标文件里');
  }
}

/* ---------- DG37 标题与索引里的版本串必须与状态抬头同口径 ---------- */
{
  // 来由：立项材料里七份「现行」文档的标题还写着 0.7.3 / 0.8.2 / 0.15.0 / 0.15.1，
  // docs/README.md 索引把现行申报材料标成「0.14.2 口径」。DG10 只校验抬头与 install 指令，
  // DG23 只认「mooncakes @X / moon.mod = X」四种句式；而评审翻文档第一眼看到的是标题，
  // 抬头在第三条引用行——两处互相打脸，恰好复现了五次驳回的同一个根因。
  const entries = [];
  for (const p of DOC_FILES) {
    const text = fs.readFileSync(p, 'utf8');
    const st = statusOf(text);
    if (!st || !st.version) continue;
    const h1 = text.split(/\r?\n/).find((l) => l.startsWith('# ')) || '';
    entries.push({
      where: `${rel(p)} 标题`,
      kind: st.kind,
      version: st.version,
      versions: [...h1.matchAll(VERSION_TOKEN_RE)].map((m) => m[1]),
    });
  }
  const idx = path.join(ROOT, 'docs/README.md');
  fs.readFileSync(idx, 'utf8')
    .split(/\r?\n/)
    .forEach((line, i) => {
      const m = line.match(/^\|\s*\[[^\]]+\]\(([^)]+)\)\s*\|([^|]*)\|([^|]*)\|/);
      if (!m) return;
      const target = path.resolve(path.dirname(idx), m[1]);
      if (!fs.existsSync(target) || path.extname(target) !== '.md') return;
      const st = statusOf(fs.readFileSync(target, 'utf8'));
      if (!st || !st.version) return;
      entries.push({
        where: `docs/README.md:${i + 1} → ${path.basename(target)}`,
        kind: st.kind,
        version: st.version,
        versions: [...`${m[2]} ${m[3]}`.matchAll(VERSION_TOKEN_RE)].map((x) => x[1]),
      });
    });
  const issues = titleVersionIssues(entries);
  issues.forEach((msg) => fail('DG37', msg.split(' ')[0], msg.slice(msg.indexOf(' ') + 1)));
  if (!issues.length) {
    pass('DG37', `${entries.filter((e) => e.versions.length).length} 处标题/索引版本串`, '都与状态抬头同口径');
  }
}

/* ---------- DG38 受审材料里的反序版本声称 ---------- */
{
  // 来由：2026-12-24 立项材料复查——`docs/submission-202612.md` §8 写着
  // 「**计划**（0.8.1 已发布，以下是剩余项）」，而抬头是【现行 · 0.15.2】，
  // 「不承诺」段还写着 0.8.1 的 96.0% 覆盖率。DG23 的六种句式全是正序，
  // DG37 只管 H1 标题与索引行，于是「材料停在 0.8.1」这句话全绿地留在主申报材料里。
  // 判据：只查评审当作「现况」读的四份材料；历史台账（acceptance / GATE_REPORT /
  // 加固记录 / 快照文档）逐条带日期，属于记录，不参与。
  const MATERIALS = new Set([
    'proposal.md',
    'submission-202612.md',
    'response-to-committee-202612.md',
    'review-checklist-202612.md',
  ]);
  const entries = [];
  for (const p of liveFiles) {
    if (!MATERIALS.has(path.basename(p))) continue;
    const lines = fs.readFileSync(p, 'utf8').split(/\r?\n/);
    let fenced = false;
    lines.forEach((line, i) => {
      if (/^\s*(```|~~~)/.test(line)) { fenced = !fenced; return; }
      if (fenced || HISTORY_RE.test(line)) return;
      const versions = publishedClaims(line);
      if (versions.length) entries.push({ where: `${rel(p)}:${i + 1}`, versions });
    });
  }
  const issues = publishedClaimIssues(entries, METRICS.version);
  issues.forEach((msg) => fail('DG38', msg.split(' ')[0], msg.slice(msg.indexOf(' ') + 1)));
  if (!issues.length) {
    pass('DG38', `${entries.length} 处受审材料版本声称`, `反序写法全部等于 ${METRICS.version}`);
  }
}

/* ---------- DG39 派生数字与 metrics.derived 同源 ---------- */
{
  // 来由：465/465、181、857 秒这些数字是「跑出来一次、抄进五六份文档」的派生值。
  // DG2–DG5 只认 metrics 里已有的字段，DG35 只回填 pages / packages / mutation.total；
  // 于是覆盖率的单文件口径与冷读耗时一旦重测，没有任何门禁知道哪句话该跟着改。
  // 判据：全仓出现处必须等于 metrics.derived；核对日期不得晚于 metrics.date。
  const entries = [];
  for (const p of liveFiles) {
    const lines = fs.readFileSync(p, 'utf8').split(/\r?\n/);
    let fenced = false;
    lines.forEach((line, i) => {
      if (/^\s*(```|~~~)/.test(line)) { fenced = !fenced; return; }
      if (fenced || HISTORY_RE.test(line)) return;
      const claims = derivedClaims(line);
      if (claims.length) entries.push({ where: `${rel(p)}:${i + 1}`, claims });
    });
  }
  const issues = derivedIssues(entries, METRICS.derived, METRICS.date);
  issues.forEach((msg) => fail('DG39', msg.split(' ')[0], msg.slice(msg.indexOf(' ') + 1)));
  if (!issues.length) {
    const n = entries.reduce((s, e) => s + e.claims.length, 0);
    pass('DG39', `${n} 处派生数字`, `与 metrics.derived 同源（核对于 ${METRICS.derived.verified_at}）`);
  }
}

/* ---------- DG11 变更日志顶部 ---------- */
{
  const cl = fs.readFileSync(path.join(ROOT, 'CHANGELOG.md'), 'utf8');
  const top = cl.match(/^##\s*\[?(\d+\.\d+\.\d+)\]?/m);
  const v = top ? top[1] : '(缺失)';
  v === METRICS.version
    ? pass('DG11', 'CHANGELOG.md', `顶部小节 ${v}`)
    : fail('DG11', 'CHANGELOG.md', `顶部小节=${v}，metrics.version=${METRICS.version}`);
}

/* ---------- DG6 链接可达 ---------- */
{
  let checked = 0;
  for (const p of DOC_FILES) {
    const text = fs.readFileSync(p, 'utf8');
    for (const m of text.matchAll(/\[[^\]]*\]\(([^)\s]+?\.md)(?:#[^)]*)?\)/g)) {
      const target = m[1];
      if (/^https?:/.test(target)) continue;
      checked++;
      const abs = path.resolve(path.dirname(p), decodeURIComponent(target));
      if (!fs.existsSync(abs)) fail('DG6', `${rel(p)}`, `断链 → ${target}`);
    }
  }
  pass('DG6', `${checked} 条相对链接`, '全部可达');
}

/* ---------- DG13 代码路径引用可达 ---------- */
{
  // 文档里写 `registry/scope.mbt`、`scripts/coverage.mjs`、`moon run scripts/mutation_test.mbtx`
  // 这类路径时，文件改名/删除后没人会发现——评审照着命令跑，第一步就 File not found。
  // 校验「首段是真实存在目录 + 带扩展名」的 token（含代码块里未加反引号的），
  // 避开模块名（walkzzz/gbz185.mbt）、构建产物（playground.wasm）与示例占位（xxx/yyy.mbt）。
  // 长扩展名在前（mbtx 先于 mbt）：否则 `x.mbtx` 会被截成 `x.mbt` 造成误报。
  const TOKEN_RE = /(?:^|[^`\w/.-])((?:[A-Za-z0-9_][\w-]*\/)+[\w.-]+\.(?:mbtx|mbt|mjs|json|ya?ml|html|js))(?=[^`\w]|$)/g;
  const topDirs = new Set(
    fs.readdirSync(ROOT, { withFileTypes: true }).filter((e) => e.isDirectory()).map((e) => e.name),
  );
  let checked = 0;
  for (const p of NUM_FILES) {
    const text = fs.readFileSync(p, 'utf8');
    const lines = text.split(/\r?\n/);
    lines.forEach((line, i) => {
      if (HISTORY_RE.test(line)) return;
      for (const m of line.matchAll(TOKEN_RE)) {
        const tok = m[1];
        const head = tok.split('/')[0];
        // _build/ 是本地构建产物目录，仓库里不存在，文档引用它属正常
        if (!topDirs.has(head) || head === '_build') continue;
        checked++;
        const cands = [path.join(ROOT, tok), path.join(ROOT, 'docs', tok)];
        if (!cands.some((c) => fs.existsSync(c))) fail('DG13', `${rel(p)}:${i + 1}`, `引用的文件不存在 → ${tok}`);
      }
    });
  }
  if (!results.some((r) => r.id === 'DG13' && !r.ok)) pass('DG13', `${checked} 处代码路径引用`, '全部存在');
}

/* ---------- DG14 门禁命令与 CI 逐字一致 ---------- */
{
  // 文档教人跑 `moon check --deny-warn` 却不带 `--warn-list +73`，读者本地全绿、
  // CI 却红在同一份代码上——0.9.2 的 run #100 就是这么掉的。命令即承诺，必须与 CI 同口径。
  let checked = 0;
  for (const p of liveFiles) {
    const lines = fs.readFileSync(p, 'utf8').split(/\r?\n/);
    lines.forEach((line, i) => {
      if (!/moon check/.test(line) || !/--deny-warn/.test(line)) return;
      if (HISTORY_RE.test(line)) return;
      checked++;
      if (!/--warn-list\s*\+?73/.test(line)) {
        fail('DG14', `${rel(p)}:${i + 1}`, '门禁命令缺 `--warn-list +73`（与 CI 不一致）');
      }
    });
  }
  if (!results.some((r) => r.id === 'DG14' && !r.ok)) pass('DG14', `${checked} 处门禁命令`, '与 CI 同口径');
}

/* ---------- DG15 缺陷计数与台账一致 ---------- */
{
  // 「9 项缺陷（F-05~F-13）」这类句子里的 9 是算出来的，不是记出来的：
  // 范围长度必须自洽，且不带范围的「N 项缺陷」必须等于 metrics.defects.total。
  const D = METRICS.defects;
  let checked = 0;
  for (const p of liveFiles) {
    const lines = fs.readFileSync(p, 'utf8').split(/\r?\n/);
    lines.forEach((line, i) => {
      if (!/项(?:审计)?缺陷|F-\d\d\s*[~～]\s*F-\d\d/.test(line)) return;
      if (HISTORY_RE.test(line)) return;
      const at = `${rel(p)}:${i + 1}`;
      // R1：范围 + 数量 → 数量必须等于范围长度（F-a ~ F-b 共 b-a+1 条）
      const range = line.match(/F-(\d\d)\s*[~～]\s*F-(\d\d)/);
      if (range) {
        const span = Math.abs(+range[2] - +range[1]) + 1;
        const cnt = line.match(/(\d+)\s*项/);
        if (cnt) {
          checked++;
          if (+cnt[1] !== span) fail('DG15', at, `「${cnt[1]} 项」与范围 ${range[0]}（${span} 条）不符`);
        }
        return;
      }
      // R2：不带范围的「N 项缺陷」= 台账总数
      for (const m of line.matchAll(/(\d+)\s*项(?:审计)?缺陷/g)) {
        checked++;
        if (+m[1] !== D.total) fail('DG15', at, `${m[0]}，台账 metrics.defects.total=${D.total}`);
      }
    });
  }
  if (!results.some((r) => r.id === 'DG15' && !r.ok)) pass('DG15', `${checked} 处缺陷计数`, `与台账 ${D.total} 条一致`);
}

/* ---------- DG16 门禁编号范围自洽 ---------- */
{
  // 「门禁 DG1–DGn」是对门禁本身的断言，而它自己从来没有门禁：
  // docs/README.md 曾把门禁范围挂了七个版本，期间脚本一路加编号也没人发现（DG16 就是这条的产物）。
  // 这里以本脚本自身实现的 DG 编号为唯一事实源，任何范围上限都必须等于实测最大编号。
  const self = SELF_SRC;
  const maxId = GATE_MAX;
  let checked = 0;
  // 工作流也要扫：ci.yml 的步骤名曾长期停在「8 条」时代的范围写法，而评审看 CI 日志第一眼就是它。
  const scanTargets = [
    ...liveFiles,
    ...fs
      .readdirSync(path.join(ROOT, '.github/workflows'))
      .filter((f) => /\.ya?ml$/.test(f))
      .map((f) => path.join(ROOT, '.github/workflows', f)),
  ];
  for (const p of scanTargets) {
    const lines = fs.readFileSync(p, 'utf8').split(/\r?\n/);
    lines.forEach((line, i) => {
      if (HISTORY_RE.test(line)) return;
      for (const m of line.matchAll(/DG1\s*[–~—-]\s*DG(\d+)/g)) {
        checked++;
        if (+m[1] !== maxId) fail('DG16', `${rel(p)}:${i + 1}`, `写作 ${m[0]}，实际实现到 DG${maxId}`);
      }
    });
  }
  // 自检：脚本自己若声明了范围，也必须与实测一致（防止头注释再次落后于实现）
  for (const m of self.matchAll(/DG1\s*[–~—-]\s*DG(\d+)/g)) {
    if (+m[1] !== maxId) fail('DG16', 'scripts/check_docs.mjs', `头注释写作 ${m[0]}，实际实现到 DG${maxId}`);
  }
  if (!results.some((r) => r.id === 'DG16' && !r.ok)) pass('DG16', `${checked} 处门禁范围声称`, `一致到 DG${maxId}`);
}


/* ---------- DG20 展示页统计数字与 metrics 一致 ---------- */
{
  // 落地页的四个大数字是评审第一眼看到的东西，却是唯一没人校验的一处：
  // 它曾停在 372（当时实测已 413），徽章也失步过一次（CI #128 红）。
  const page = path.join(ROOT, 'docs/index.html');
  const lines = fs.readFileSync(page, 'utf8').split(/\r?\n/);
  const M = METRICS;
  const pairs = [
    ['<span>测试（native）</span>', String(M.tests.native), `native 测试 ${M.tests.native}`],
    ['<span>js / wasm / wasm-gc</span>', `${M.tests.portable} × 3`, `便携 ${M.tests.portable} × 3`],
    ['<span>变异点 KILLED</span>', `${M.mutation.killed} / ${M.mutation.total}`, `变异 ${M.mutation.killed}/${M.mutation.total}`],
    [
      `<span>核心覆盖（${M.coverage.hit}/${M.coverage.total}）</span>`,
      `${M.coverage.pct}%`,
      `核心覆盖 ${M.coverage.hit}/${M.coverage.total} = ${M.coverage.pct}%`,
    ],
  ];
  let checked = 0;
  for (const [label, want, human] of pairs) {
    const at = lines.findIndex((l) => l.includes(label));
    if (at < 0) {
      fail('DG20', 'docs/index.html', `stat-grid 缺少「${label}」一项，期望 ${human}`);
      continue;
    }
    checked++;
    const got = (lines[at].match(/<strong>([^<]+)<\/strong>/) || [])[1];
    if (got !== want) fail('DG20', `docs/index.html:${at + 1}`, `stat-grid 写作 ${got}，metrics 为 ${want}（${human}）`);
  }
  if (!results.some((r) => r.id === 'DG20' && !r.ok)) pass('DG20', `${checked} 项展示页统计`, '与 metrics 一致');
}

/* ---------- DG19 CI 覆盖本地门禁 ---------- */
{
  // 「本地绿、CI 不跑」等于没有门禁：license_banner 就是这么被漏掉的一步（本地一直在跑，
  // ci.yml 里根本没有）。这里把「本地门禁脚本清单」变成断言，新增门禁脚本忘了接 CI 会报。
  const LOCAL_GATES = ['check_docs.mjs', 'check_pages.mjs', 'check_licensing.mjs', 'license_banner.mjs', 'render_metrics.mjs'];
  const wf = path.join(ROOT, '.github/workflows/ci.yml');
  const yml = fs.readFileSync(wf, 'utf8');
  const missing = LOCAL_GATES.filter((s) => !yml.includes(s));
  missing.forEach((s) => fail('DG19', '.github/workflows/ci.yml', `未调用本地门禁 ${s}`));
  if (!results.some((r) => r.id === 'DG19' && !r.ok)) pass('DG19', `${LOCAL_GATES.length} 个本地门禁`, 'CI 逐条调用');
}

/* ---------- DG17 门禁条数散文 ---------- */
{
  // DG16 只认「DG1–DGn」这种范围写法，拦不住「16 条可执行门禁」这种计数写法：
  // 升到 16 条时它仍写 15 条，是我手动找到改掉的。条数与范围必须同一个事实源。
  const want = GATE_IDS.length;
  let checked = 0;
  for (const p of liveFiles) {
    const lines = fs.readFileSync(p, 'utf8').split(/\r?\n/);
    lines.forEach((line, i) => {
      if (HISTORY_RE.test(line)) return;
      for (const m of line.matchAll(/(\d+)\s*条(?:可执行)?门禁/g)) {
        checked++;
        if (+m[1] !== want) fail('DG17', `${rel(p)}:${i + 1}`, `「${m[0]}」，实际实现 ${want} 条`);
      }
      // 同一行既写了「DG1–DGn」范围、又用「N 条全绿」收尾时，N 也是门禁条数——
      // 回应信 §7 曾把范围写到 DG22、收尾仍写「21 条全绿」（加门禁时只改范围、没改条数），
      // 「N 条门禁」的正则看不见它。只在同行出现范围时才判，避免误伤「29 条全证」这类别的计数。
      if (/DG1[–-]DG\d+/.test(line)) {
        for (const m of line.matchAll(/(\d+)\s*条全绿/g)) {
          checked++;
          if (+m[1] !== want) fail('DG17', `${rel(p)}:${i + 1}`, `「${m[0]}」出现在门禁范围同句，应为 ${want} 条`);
        }
      }
    });
  }
  if (!results.some((r) => r.id === 'DG17' && !r.ok)) pass('DG17', `${checked} 处门禁条数`, `与实现 ${want} 条一致`);
}

/* ---------- DG18 规则清单完备 ---------- */
{
  // 反向缺口：脚本实现了 DG19 但 doc-governance §8 没有对应行，读者就永远查不到这条规则
  // （DG15 正是「实现了但未入表」过一次）。表里已有的编号也必须是真实实现。
  const govPath = path.join(ROOT, 'docs/doc-governance.md');
  // 注意：这里不能用 \s*——它会把换行也吃掉，跨行匹配出拼接的假编号（首版即踩此坑）。
  // 取编号也必须用捕获组，不能靠 replace 剥字符（会把 "D" 一起剥成 "G15"）。
  const listed = new Set(
    [...fs.readFileSync(govPath, 'utf8').matchAll(/^\|[^\S\n]*(DG\d+)[^\S\n]*\|/gm)].map((m) => m[1]),
  );
  const missing = GATE_IDS.filter((id) => !listed.has(id));
  const extra = [...listed].filter((id) => !GATE_IDS.includes(id));
  missing.forEach((id) => fail('DG18', `docs/doc-governance.md §8`, `${id} 已实现但未入门禁表`));
  extra.forEach((id) => fail('DG18', `docs/doc-governance.md §8`, `${id} 出现在门禁表但脚本未实现`));
  if (!results.some((r) => r.id === 'DG18' && !r.ok)) pass('DG18', `${listed.size} 行门禁表`, '与实现逐条对应');
}

/* ---------- DG21 表格断裂 ---------- */
{
  // 文字门禁只管数字，管不了排版：表格块中间被空行劈开时，Markdown 会静默渲染成两张表，
  // 后半截丢表头。回应信 §3 的 F-17/F-18 就是这样脱表的（评审看到的是一段裸文本）。
  // 判据：某行以 `|` 开头、其上一行为空、上上行也以 `|` 开头 —— 说明上一张表没结束就断了。
  // 代码块（``` 围栏）内的内容不参与，避免把示例里的竖线当成表格。
  let checked = 0;
  for (const p of liveFiles) {
    const lines = fs.readFileSync(p, 'utf8').split(/\r?\n/);
    let inFence = false;
    for (let i = 0; i < lines.length; i++) {
      const l = lines[i];
      if (/^\s*(```|~~~)/.test(l)) {
        inFence = !inFence;
        continue;
      }
      if (inFence) continue;
      if (!/^\|/.test(l.trim())) continue;
      checked++;
      if (i >= 2 && lines[i - 1].trim() === '' && /^\|/.test(lines[i - 2].trim())) {
        fail('DG21', `${rel(p)}:${i + 1}`, '表格被空行截断（上一张表未结束），渲染时会丢表头');
      }
    }
  }
  if (!results.some((r) => r.id === 'DG21' && !r.ok)) pass('DG21', `${checked} 行表格`, '无断裂');
}

/* ---------- DG22 页面自检项数 ---------- */
{
  // DG19 只断言 CI 调了 check_pages.mjs，不断言它说了什么：0.13.7 实测脚本 163 项，
  // 五份文档停在 162，中间十几轮门禁全绿。项数同样是「对现状的断言」，进 metrics 才算数。
  const want = METRICS.pages.checks;
  let checked = 0;
  for (const p of liveFiles) {
    const lines = fs.readFileSync(p, 'utf8').split(/\r?\n/);
    lines.forEach((line, i) => {
      if (HISTORY_RE.test(line)) return;
      // 只认与页面门禁同行的数字，且容忍 Markdown 转义（check\_pages.mjs）。known-gaps 里
      // CDP E2E 的「30 项 PASS」曾与页面项数同行，已拆成独立条目，否则 30 会被当成漂移。
      if (!/页面门禁|check\\?_pages\.mjs/.test(line)) return;
      for (const m of line.matchAll(/(\d+)\s*项(?=\s*(?:PASS|（|\(|）|\)|$))/g)) {
        checked++;
        if (+m[1] !== want) fail('DG22', `${rel(p)}:${i + 1}`, `「${m[0]}」→ check_pages 实测 ${want} 项`);
      }
    });
  }
  if (!results.some((r) => r.id === 'DG22' && !r.ok)) pass('DG22', `${checked} 处页面项数`, `与 check_pages 实测 ${want} 项一致`);
}

/* ---------- DG7 状态标注 ---------- */
{
  const missing = [];
  const docsDir = path.join(ROOT, 'docs');
  for (const p of DOC_FILES.filter((x) => x.startsWith(docsDir))) {
    const r = rel(p);
    if (r === 'docs/metrics.json') continue;
    const text = fs.readFileSync(p, 'utf8');
    const st = statusOf(text);
    if (!st) {
      missing.push(r);
      continue;
    }
    if (!/责任：/.test(text.split(/\r?\n/).slice(0, 10).join('\n'))) missing.push(`${r}（缺责任行）`);
    if (st.kind === '快照' && !st.version) missing.push(`${r}（快照缺版本号）`);
  }
  missing.length === 0
    ? pass('DG7', `${DOC_FILES.filter((x) => x.startsWith(docsDir)).length} 份 docs 文档`, '状态与责任齐备')
    : missing.forEach((m) => fail('DG7', m, '缺「> 状态：」或「> 责任：」'));
}

/* ---------- DG8 索引覆盖 ---------- */
{
  const indexPath = path.join(ROOT, 'docs/README.md');
  if (!fs.existsSync(indexPath)) {
    fail('DG8', 'docs/README.md', '缺少文档索引');
  } else {
    const index = fs.readFileSync(indexPath, 'utf8');
    const listed = new Set([...index.matchAll(/\]\(([^)#\s]+\.md)/g)].map((m) => decodeURIComponent(m[1]).replace(/\\/g, '/')));
    const docsDir = path.join(ROOT, 'docs');
    const orphans = DOC_FILES.filter((x) => x.startsWith(docsDir))
      .map((x) => path.relative(docsDir, x).replace(/\\/g, '/'))
      .filter((x) => x !== 'README.md' && !listed.has(x));
    orphans.length === 0
      ? pass('DG8', 'docs/README.md', '索引覆盖全部文档')
      : orphans.forEach((o) => fail('DG8', `docs/${o}`, '未出现在 docs/README.md 索引中'));
  }
}

/* ---------- 输出 ---------- */
const grouped = new Map();
for (const r of results) {
  if (!grouped.has(r.id)) grouped.set(r.id, []);
  grouped.get(r.id).push(r);
}

if (STATS_ONLY) {
  console.log(JSON.stringify({
    docs: DOC_FILES.length,
    live: liveFiles.length,
    snapshot: DOC_FILES.length - liveFiles.length,
    status: [...isSnapshot.entries()].filter(([, v]) => v).map(([k]) => rel(k)),
  }, null, 2));
  process.exit(0);
}

let failed = 0;
for (const [id, rs] of grouped) {
  const bad = rs.filter((r) => !r.ok);
  failed += bad.length;
  const head = `${bad.length === 0 ? 'PASS' : 'FAIL'}  ${id}`;
  console.log(`${head}  ${rs.length - bad.length}/${rs.length}`);
  for (const r of bad) console.log(`      ${r.where}  ${r.msg}`);
  if (VERBOSE) for (const r of rs.filter((x) => x.ok && x.msg)) console.log(`      · ${r.where}  ${r.msg}`);
}
console.log(`\n${failed === 0 ? 'docs gate: green' : `docs gate: ${failed} 项不一致`}  (${DOC_FILES.length} 份文档 / ${liveFiles.length} 份活文档)`);
process.exit(failed === 0 ? 0 : 1);