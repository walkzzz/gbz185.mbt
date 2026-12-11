#!/usr/bin/env node
/**
 * coverage.mjs — 覆盖率汇总（GAP-19 的正解）。
 *
 * 背景：整仓 `moon coverage report -f summary`（不给显式 trace）在合并多份 trace 时报
 *   conflicting trace metadata for file id 'walkzzz/gbz185.mbt/registry$assertion'
 * 这是上游合并逻辑对同一源文件的元数据判定不一致，不是并发问题——串行 `--no-parallelize`
 * 跑完照样复现。可行的办法是绕开它的合并：逐个包用自己的 trace 报告，再由本脚本求和。
 *
 * 口径：与 docs/metrics.json 的 coverage.scope 一致——只计核心包，排除 transport_async /
 * playground / examples（前者为传输扩展，后两者是演示，插桩数会稀释协议核心的可信度）。
 *
 * trace 去重：同一包会产出 `<pkg>.trace.source`、`<pkg>.internal_test.trace.source`、
 * `<pkg>.whitebox_test.trace.source` 三份，内容相同；直接全丢进报告会把命中数翻三倍。
 * 本脚本按 sha256 去重，并断言同组副本字节一致（不一致说明构建残留，直接报错）。
 *
 * 用法：
 *   node scripts/coverage.mjs                # 人类可读表 + 核心合计
 *   node scripts/coverage.mjs --all          # 含 transport_async / playground / examples
 *   node scripts/coverage.mjs --json         # 机器可读（stdout）
 *   node scripts/coverage.mjs --write-metrics  # 把核心合计写回 docs/metrics.json
 *   node scripts/coverage.mjs --run          # 先跑插桩测试再汇总（约 3 分钟）
 */

import fs from 'node:fs';
import path from 'node:path';
import crypto from 'node:crypto';
import { execFileSync } from 'node:child_process';
import { fileURLToPath } from 'node:url';

const ROOT = fileURLToPath(new URL('..', import.meta.url));
const TRACE_ROOT = path.join(ROOT, '_build', 'native', 'debug', 'test');
const ALL = process.argv.includes('--all');
const JSON_OUT = process.argv.includes('--json');
const WRITE = process.argv.includes('--write-metrics');
const RUN = process.argv.includes('--run');

/** 与 metrics.json 的 coverage.scope 一致：核心包之外不计。 */
const EXCLUDED = ['transport_async', 'playground', 'examples'];

/** 演示与传输扩展包，--all 时才计入。 */
const canonical = (file) =>
  file.replace(/\.trace\.source$/, '').replace(/\.(internal_test|whitebox_test)$/, '');

function walk(dir) {
  const out = [];
  for (const entry of fs.readdirSync(dir, { withFileTypes: true })) {
    const p = path.join(dir, entry.name);
    if (entry.isDirectory()) out.push(...walk(p));
    else if (entry.name.endsWith('.trace.source')) out.push(p);
  }
  return out;
}

function sha256(file) {
  return crypto.createHash('sha256').update(fs.readFileSync(file)).digest('hex');
}

/** 包名 → 该包唯一一份 trace（按内容去重，并校验副本字节一致）。 */
function collect() {
  if (!fs.existsSync(TRACE_ROOT)) {
    console.error(`no traces at ${path.relative(ROOT, TRACE_ROOT)} — run with --run`);
    process.exit(1);
  }
  const groups = new Map();
  for (const file of walk(TRACE_ROOT)) {
    const pkg = canonical(path.basename(file));
    const rel = path.relative(TRACE_ROOT, path.dirname(file));
    const key = rel === '' ? pkg : path.join(rel, pkg);
    if (!groups.has(key)) groups.set(key, []);
    groups.get(key).push(file);
  }
  const picked = new Map();
  for (const [pkg, files] of groups) {
    const hashes = new Set(files.map(sha256));
    if (hashes.size > 1) {
      console.error(`trace copies disagree for ${pkg}: ${files.map((f) => path.basename(f))}`);
      process.exit(1);
    }
    const preferred =
      files.find((f) => !/\.(internal_test|whitebox_test)\.trace\.source$/.test(f)) ?? files[0];
    picked.set(pkg, { trace: preferred, copies: files.length });
  }
  return picked;
}

/** 跑一次 moon coverage report，解析 “path: hit/total” 与 “Total: hit/total”。 */
function report(trace) {
  let out;
  try {
    out = execFileSync('moon', ['coverage', 'report', '-f', 'full_summary', trace], {
      cwd: ROOT,
      encoding: 'utf8',
      maxBuffer: 32 * 1024 * 1024,
    });
  } catch (e) {
    // 只跑过一次的演示包常出现 trace 与源文件不同步，报告直接拒绝；
    // 记为不可用而不是中断——核心包失败才由 main 负责退出。
    const why = String(e.stderr || e.message).trim().split(/\r?\n/).pop();
    return { error: why };
  }
  const files = [];
  let total = null;
  for (const line of out.split(/\r?\n/)) {
    const sum = line.match(/^Total:\s+(\d+)\/(\d+)\s*$/);
    if (sum) {
      total = { hit: +sum[1], total: +sum[2] };
      continue;
    }
    const file = line.match(/^(.+?):\s+(\d+)\/(\d+)\s*$/);
    if (file) {
      files.push({ path: file[1], hit: +file[2], total: +file[3] });
      continue;
    }
  }
  if (!total) return { error: 'no Total line in report' };
  return { files, ...total };
}

const pct = (hit, total) => (total === 0 ? 100 : Math.round((hit / total) * 1000) / 10);

function main() {
  if (RUN) {
    execFileSync('moon', ['coverage', 'clean'], { cwd: ROOT, stdio: 'inherit' });
    execFileSync(
      'moon',
      ['test', '--target', 'native', '--enable-coverage', '--no-parallelize'],
      { cwd: ROOT, stdio: 'inherit' },
    );
  }

  const picked = collect();
  const rows = [];
  const fileRows = [];
  const skipped = [];
  for (const [pkg, { trace, copies }] of [...picked].sort()) {
    const isCore = !EXCLUDED.some((x) => pkg === x || pkg.startsWith(x + path.sep));
    if (!isCore && !ALL) continue;
    const r = report(trace);
    if (r.error) {
      skipped.push({ pkg: pkg.split(path.sep).join('/'), core: isCore, why: r.error });
      continue;
    }
    rows.push({ pkg: pkg.split(path.sep).join('/'), core: isCore, copies, ...r });
    for (const f of r.files) {
      fileRows.push({ pkg: pkg.split(path.sep).join('/'), ...f, core: isCore });
    }
  }

  const sum = (list) =>
    list.reduce((acc, r) => ({ hit: acc.hit + r.hit, total: acc.total + r.total }), {
      hit: 0,
      total: 0,
    });

  const core = rows.filter((r) => r.core);
  const rest = rows.filter((r) => !r.core);
  const coreTotal = sum(core);
  const allTotal = sum(rows);

  if (JSON_OUT) {
    console.log(
      JSON.stringify(
        {
          scope: ALL ? 'all' : 'core',
          packages: rows.map(({ pkg, core, copies, hit, total }) => ({
            pkg,
            core,
            copies,
            hit,
            total,
            pct: pct(hit, total),
          })),
          core: { ...coreTotal, pct: pct(coreTotal.hit, coreTotal.total) },
          all: { ...allTotal, pct: pct(allTotal.hit, allTotal.total) },
          files: fileRows.map((f) => ({ ...f, pct: pct(f.hit, f.total) })),
          skipped,
        },
        null,
        2,
      ),
    );
    return;
  }

  const width = Math.max(...rows.map((r) => r.pkg.length), 8);
  for (const r of rows) {
    const mark = r.core ? ' ' : '·';
    console.log(
      `${mark} ${r.pkg.padEnd(width)}  ${String(r.hit).padStart(5)}/${String(r.total).padEnd(5)}  ${pct(r.hit, r.total).toFixed(1)}%`,
    );
  }
  console.log('');
  console.log(
    `core  ${String(coreTotal.hit).padStart(5)}/${String(coreTotal.total).padEnd(5)}  ${pct(coreTotal.hit, coreTotal.total).toFixed(1)}%  (${core.length} packages, scope=core-packages)`,
  );
  if (rest.length) {
    console.log(
      `rest  ${String(allTotal.hit - coreTotal.hit).padStart(5)}/${String(allTotal.total - coreTotal.total).padEnd(5)}  (${rest.length} packages: ${rest.map((r) => r.pkg).join(', ')})`,
    );
    console.log(
      `all   ${String(allTotal.hit).padStart(5)}/${String(allTotal.total).padEnd(5)}  ${pct(allTotal.hit, allTotal.total).toFixed(1)}%`,
    );
  }

  for (const s of skipped) {
    console.log(`! ${s.pkg}  skipped: ${s.why}`);
  }
  const coreSkipped = skipped.filter((s) => s.core);
  if (coreSkipped.length) {
    console.error(`\n${coreSkipped.length} core package(s) have no usable trace:` +
      ` ${coreSkipped.map((s) => s.pkg).join(', ')} — rerun with --run`);
    process.exit(1);
  }

  if (WRITE) writeMetrics(coreTotal, fileRows);
}

/** 只改 coverage 块里的数字，其余排版一字不动（避免整份 JSON 重新序列化的 diff 噪音）。 */
function writeMetrics(coreTotal, fileRows) {
  const file = path.join(ROOT, 'docs', 'metrics.json');
  const src = fs.readFileSync(file, 'utf8');
  const start = src.indexOf('"coverage"');
  if (start < 0) {
    console.error('metrics.json has no coverage block');
    process.exit(1);
  }
  const open = src.indexOf('{', start);
  let depth = 0;
  let end = open;
  for (let i = open; i < src.length; i += 1) {
    if (src[i] === '{') depth += 1;
    else if (src[i] === '}' && --depth === 0) {
      end = i;
      break;
    }
  }
  let block = src.slice(open, end + 1);
  block = block
    .replace(/"hit":\s*\d+/, `"hit": ${coreTotal.hit}`)
    .replace(/"total":\s*\d+/, `"total": ${coreTotal.total}`)
    .replace(/"pct":\s*[\d.]+/, `"pct": ${pct(coreTotal.hit, coreTotal.total)}`);
  const assertion = fileRows.find((f) => f.path.replace(/\\/g, '/') === 'registry/assertion.mbt');
  if (assertion) {
    block = block.replace(
      /("path":\s*"registry\/assertion\.mbt",\s*"hit":\s*)\d+(",\s*"total":\s*)\d+(",\s*"pct":\s*)[\d.]+/,
      `$1${assertion.hit}$2${assertion.total}$3${pct(assertion.hit, assertion.total)}`,
    );
  }
  fs.writeFileSync(file, src.slice(0, open) + block + src.slice(end + 1), 'utf8');
  console.log(`metrics.json: coverage ${coreTotal.hit}/${coreTotal.total} = ${pct(coreTotal.hit, coreTotal.total)}%`);
}

main();