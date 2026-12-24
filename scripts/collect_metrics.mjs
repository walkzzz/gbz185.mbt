#!/usr/bin/env node
/**
 * collect_metrics.mjs — 把 `docs/metrics.json` 里「可由仓库事实复算」的字段回填，
 * 让 L4 之后的最后一段手抄消失。原则：只写「跑一条命令就能得到、且与平台无关」的数字。
 *
 * 用法：
 *   node scripts/collect_metrics.mjs            # 复算并写回 docs/metrics.json
 *   node scripts/collect_metrics.mjs --check    # 只比对，不写；不一致退出 1
 *   node scripts/collect_metrics.mjs --quiet    # 只在有变化时打印
 *
 * 覆盖字段：
 *   pages.checks      ← `node scripts/check_pages.mjs` 的 `PASS · N checks`
 *   packages          ← 仓库内 `moon.pkg` / `moon.pkg.json` 计数（= DG27 同源）
 *   mutation.total    ← `scripts/mutation_test.mbtx` 的 `M##` 变异点计数（= DG26 同源）
 *
 * 刻意不覆盖：
 *   tests.native / tests.portable —— 分平台（CI Linux 534 / Windows 本地 531，差 3 条
 *     `examples/tls_loopback`，见 GAP-50）。离线无法确定该记哪一档，写回会掩盖口径差异；
 *     正确来源是 CI 日志，属人工核对范围。
 *   coverage —— 走 `node scripts/coverage.mjs --write-metrics`（要插桩跑测试）。
 *   mutation.killed / prove.* —— 需要真跑，不能静态复算。
 */
import fs from 'node:fs';
import path from 'node:path';
import { execFileSync } from 'node:child_process';
import { fileURLToPath } from 'node:url';

const ROOT = fileURLToPath(new URL('..', import.meta.url));
const METRICS_PATH = path.join(ROOT, 'docs', 'metrics.json');
const argv = process.argv.slice(2);
const CHECK = argv.includes('--check');
const QUIET = argv.includes('--quiet');

const metrics = JSON.parse(fs.readFileSync(METRICS_PATH, 'utf8'));
const changes = [];

function set(field, next, prev) {
  if (next === prev) return;
  changes.push(`${field}: ${prev} → ${next}`);
  if (!CHECK) {
    const keys = field.split('.');
    let obj = metrics;
    for (const k of keys.slice(0, -1)) obj = obj[k];
    obj[keys[keys.length - 1]] = next;
  }
}

/* ---------- pages.checks：跑展示页自检，取实测项数 ---------- */
{
  const out = String(
    execFileSync(process.execPath, [path.join(ROOT, 'scripts', 'check_pages.mjs')], {
      cwd: ROOT,
      encoding: 'utf8',
      maxBuffer: 16 * 1024 * 1024,
    }),
  );
  const m = out.match(/PASS · (\d+) checks/);
  if (!m) {
    console.error('FAIL  未能从 check_pages.mjs 输出里读到项数（输出格式变了？）');
    process.exit(2);
  }
  set('pages.checks', Number(m[1]), metrics.pages.checks);
}

/* ---------- packages：数协议包（= DG27 口径：根包 + 12 个子包，排除 playground / examples） ---------- */
{
  const SKIP = new Set(['_build', 'node_modules', '.mooncakes', 'examples', 'playground']);
  const found = [];
  const walk = (dir) => {
    for (const e of fs.readdirSync(dir, { withFileTypes: true })) {
      if (e.name.startsWith('.') || (e.isDirectory() && SKIP.has(e.name))) continue;
      const full = path.join(dir, e.name);
      if (e.isDirectory()) walk(full);
      else if (e.name === 'moon.pkg' || e.name === 'moon.pkg.json') found.push(full);
    }
  };
  walk(ROOT);
  set('packages', found.length, metrics.packages);
}

/* ---------- mutation.total：数变异点编号（M1 / M001 都算，按唯一号计） ---------- */
{
  const src = fs.readFileSync(path.join(ROOT, 'scripts', 'mutation_test.mbtx'), 'utf8');
  const ids = new Set([...src.matchAll(/\bM(\d{1,3})\b/g)].map((m) => Number(m[1])));
  set('mutation.total', ids.size, metrics.mutation.total);
}

if (changes.length) {
  if (CHECK) {
    for (const c of changes) console.error(`FAIL  metrics.json 与仓库实况不一致  ${c}`);
    console.error('提示：跑 `node scripts/collect_metrics.mjs` 回填，再 `node scripts/render_metrics.mjs` 重渲染徽章');
    process.exit(1);
  }
  fs.writeFileSync(METRICS_PATH, `${JSON.stringify(metrics, null, 2)}\n`, { encoding: 'utf8' });
  for (const c of changes) console.log(`更新  ${c}`);
  console.log('docs/metrics.json 已回填；记得跑 `node scripts/render_metrics.mjs` 重渲染徽章与落地页');
} else if (!QUIET) {
  console.log('collect_metrics: 一致，无需回填（pages.checks / packages / mutation.total）');
}
