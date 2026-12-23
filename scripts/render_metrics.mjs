#!/usr/bin/env node
/**
 * render_metrics.mjs — L4 闭环：把 docs/metrics.json 的数字写进「评审第一眼」的位置。
 *
 * 来由（2026-12-23）：DG1–DG28 的做法是「人写数字、门禁比对」，方向仍是单向的——
 * metrics 一改，README 徽章和落地页统计就得靠人回去改，改漏了就红一次、修一次。
 * 这里把方向翻过来：metrics.json 是唯一事实源，徽章 / 落地页统计 / 安装版本由本脚本写。
 *
 * 覆盖范围（v1）：
 *   - README.md 的四个数字徽章（version / tests / moon prove / mutation）
 *   - docs/index.html 的品牌版本徽章、`moon add walkzzz/gbz185.mbt@X` 安装命令、stat-grid 四项统计
 * 未覆盖：散文里的数字仍由 check_docs.mjs 的 DG2–DG5 / DG12 / DG15 / DG22 / DG27 / DG28 单向校验
 * （known limitation：那些句子结构各异，机器改写风险高于收益）。
 *
 * 用法：
 *   node scripts/render_metrics.mjs            # 就地写入
 *   node scripts/render_metrics.mjs --check    # 只比对，过期即非 0 退出（CI 用）
 */

import fs from 'node:fs';
import path from 'node:path';
import { fileURLToPath } from 'node:url';

const ROOT = fileURLToPath(new URL('..', import.meta.url));
const CHECK = process.argv.includes('--check');
const M = JSON.parse(fs.readFileSync(path.join(ROOT, 'docs/metrics.json'), 'utf8'));

const read = (rel) => fs.readFileSync(path.join(ROOT, rel), 'utf8');
const write = (rel, text) => fs.writeFileSync(path.join(ROOT, rel), text, 'utf8');
const eolOf = (text) => (text.includes('\r\n') ? '\r\n' : '\n');

/** 单条规则：命中即替换；没命中记 warn（结构变了要更新本脚本，不静默跳过）。 */
function apply(text, rules, report, where) {
  let out = text;
  for (const [name, re, repl] of rules) {
    if (!re.test(out)) {
      report.push(`${where}: 未命中「${name}」（结构变了就更新 render_metrics.mjs）`);
      re.lastIndex = 0;
      continue;
    }
    re.lastIndex = 0;
    out = out.replace(re, repl);
  }
  return out;
}

const enc = encodeURIComponent;

/* ---------- README：四个数字徽章 ---------- */
const readmeRules = [
  ['version 徽章', /version-\d+\.\d+\.\d+-blueviolet/g, `version-${M.version}-blueviolet`],
  [
    'tests 徽章',
    /tests-[0-9]+%20native%20%C2%B7%20[0-9]+%C3%973-brightgreen/g,
    `tests-${M.tests.native}%20native%20%C2%B7%20${M.tests.portable}%C3%973-brightgreen`,
  ],
  ['prove 徽章', /moon%20prove-[0-9]+%20obligations-blue/g, `moon%20prove-${M.prove.obligations}%20obligations-blue`],
  [
    'mutation 徽章',
    /mutation-[0-9]+%2F[0-9]+%20KILLED-success/g,
    `mutation-${M.mutation.killed}%2F${M.mutation.total}%20KILLED-success`,
  ],
];

/* ---------- docs/index.html：品牌徽章 / 安装版本 / stat-grid ---------- */
const statPairs = [
  ['<span>测试（native）</span>', String(M.tests.native)],
  ['<span>js / wasm / wasm-gc</span>', `${M.tests.portable} × 3`],
  ['<span>变异点 KILLED</span>', `${M.mutation.killed} / ${M.mutation.total}`],
];

function renderIndex(html, report) {
  const eol = eolOf(html);
  let out = apply(
    html,
    [
      ['brand-ver', /(<span class="brand-ver">)v\d+\.\d+\.\d+(<\/span>)/g, `$1v${M.version}$2`],
      ['安装命令', /moon add walkzzz\/gbz185\.mbt@\d+\.\d+\.\d+/g, `moon add walkzzz/gbz185.mbt@${M.version}`],
    ],
    report,
    'docs/index.html',
  );
  const lines = out.split(/\r?\n/);
  for (const [label, want] of statPairs) {
    const at = lines.findIndex((l) => l.includes(label));
    if (at < 0) {
      report.push(`docs/index.html: stat-grid 缺少「${label}」`);
      continue;
    }
    const next = lines[at].replace(/(<strong>)[^<]*(<\/strong>)/, `$1${want}$2`);
    if (!/<strong>[^<]*<\/strong>/.test(lines[at])) report.push(`docs/index.html: stat-grid「${label}」行没有 <strong> 数字`);
    lines[at] = next;
  }
  const covAt = lines.findIndex((l) => l.includes('<span>核心覆盖（'));
  if (covAt >= 0) {
    lines[covAt] = lines[covAt]
      .replace(/核心覆盖（\d+\/\d+）/, `核心覆盖（${M.coverage.hit}/${M.coverage.total}）`)
      .replace(/(<strong>)[^<]*(<\/strong>)/, `$1${M.coverage.pct}%$2`);
  } else {
    report.push('docs/index.html: stat-grid 缺少「核心覆盖」一项');
  }
  return lines.join(eol);
}

/* ---------- 执行 ---------- */
const plan = [
  ['README.md', (t, r) => apply(t, readmeRules, r, 'README.md')],
  ['docs/index.html', renderIndex],
];

let stale = 0;
for (const [rel, fn] of plan) {
  const before = read(rel);
  const problems = [];
  const after = fn(before, problems);
  for (const p of problems) console.log(`  warn ${p}`);
  const changed = after !== before;
  if (CHECK) {
    if (changed) {
      stale += 1;
      console.log(`  STALE ${rel}（metrics 已变，文件没跟上）`);
      const a = before.split(/\r?\n/);
      const b = after.split(/\r?\n/);
      let shown = 0;
      for (let i = 0; i < Math.max(a.length, b.length) && shown < 8; i++) {
        if (a[i] !== b[i]) {
          shown += 1;
          console.log(`    ${rel}:${i + 1}  现 ${JSON.stringify(a[i] ?? '')}`);
          console.log(`    ${rel}:${i + 1}  应 ${JSON.stringify(b[i] ?? '')}`);
        }
      }
    } else if (!problems.length) {
      console.log(`  ok    ${rel} 与 metrics 一致`);
    }
  } else if (changed) {
    write(rel, after);
    console.log(`  wrote ${rel}`);
  } else {
    console.log(`  noop  ${rel}`);
  }
}

if (CHECK) {
  const total = plan.length;
  console.log(
    stale ? `\nrender check: ${stale}/${total} 份文件过期（跑 node scripts/render_metrics.mjs 重渲染）` : `\nrender check: PASS ${total} 份文件`,
  );
  process.exit(stale ? 1 : 0);
}
