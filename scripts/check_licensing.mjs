#!/usr/bin/env node
/**
 * check_licensing.mjs — 许可与分发合规门禁（LIC1–LIC9）。
 *
 * 该门禁对应的是一次报名初审的驳回结论：`docs/playground.js` 直接分发 moonbitlang/core
 * 的编译代码，而仓库内既没有 Apache-2.0 正文，也没有随附其 NOTICE 归属内容；根 MIT 与
 * 依赖名称表不能代替 Apache §4(a)/§4(d)。本脚本把“补齐”变成每次 CI 都复验的断言，
 * 避免产物重建或文件被删后再无声回退。
 *
 * 检查项：
 *   LIC1 Apache-2.0 正文存在且完整（LICENSES/Apache-2.0.txt）
 *   LIC2 根 NOTICE 存在；与 docs/licenses/notice-source.json 记录的校验值一致（防静默改动）；
 *        且当前工具链 ~/.moon/lib/core/NOTICE 提到的每个改编文件路径都已收入本 NOTICE
 *        ——不要求逐字相同（工具链版本会变），要求“不漏归属”
 *   LIC3 THIRD_PARTY_NOTICES.md 给出 §4(a)/§4(d) 映射、上游 MIT 全文与组件表
 *   LIC4 docs/licenses/ 与根证书文件字节一致（站点随产物分发同一份正文）
 *   LIC5 docs/playground.js 顶部带许可头，且指向 ./licenses/ 下的正文与 NOTICE
 *   LIC6 CODE_OF_CONDUCT.md 明示适用 CC BY 4.0
 *   LIC7 站点首页可见归属（链接到 licenses/Apache-2.0.txt 与 licenses/NOTICE）
 *   LIC8 moon.mod 的 license 与根 LICENSE 自洽（MIT）
 *   LIC9 上游 MIT 版权行在仓库内有权威落点（THIRD_PARTY_NOTICES.md）
 *
 * 用法：
 *   node scripts/check_licensing.mjs                  # 校验仓库
 *   node scripts/check_licensing.mjs --site _site     # 校验部署后的站点目录
 *   node scripts/check_licensing.mjs --sync           # 用工具链的 core NOTICE 重建正文
 *   node scripts/check_licensing.mjs --sync --from f  # 用指定文件重建正文（如上游仓库 main 的 NOTICE）
 */

import fs from 'node:fs';
import path from 'node:path';
import crypto from 'node:crypto';
import { fileURLToPath } from 'node:url';

const ROOT = fileURLToPath(new URL('..', import.meta.url));
const HOME = process.env.USERPROFILE || process.env.HOME || '';
const CORE_DIR = path.join(HOME, '.moon', 'lib', 'core');

const args = process.argv.slice(2);
const SITE = (() => {
  const i = args.indexOf('--site');
  return i >= 0 ? path.resolve(args[i + 1]) : null;
})();
const SYNC = args.includes('--sync');
const FROM = (() => {
  const i = args.indexOf('--from');
  return i >= 0 ? path.resolve(args[i + 1]) : null;
})();

const NOTICE_SEPARATOR = '='.repeat(78);
const META_PATH = 'docs/licenses/notice-source.json';

const sha256 = (s) => crypto.createHash('sha256').update(s, 'utf8').digest('hex');
const norm = (s) => s.replace(/\r\n/g, '\n');

/** 根 NOTICE 的适用范围段。 */
function noticeHeader(bodySource, relation) {
  return [
    'gbz185.mbt',
    'Copyright 2026 蒋本雄 (walkzzz)',
    '',
    '本 NOTICE 适用于本项目分发的编译产物（docs/playground.js、playground.wasm 等）。',
    '这些产物包含 MoonBit 标准库 moonbitlang/core 的编译输出，按 Apache License 2.0 第 4(d) 条',
    '随附其 NOTICE 归属内容。分隔线之后为 moonbitlang/core 的 NOTICE 原文，逐字保留、未作改动。',
    '',
    `正文来源：${bodySource}（${relation}）。校验值与来源记录在 ${META_PATH}；`,
    '`node scripts/check_licensing.mjs` 会校验本文件与记录一致，并校验当前工具链 NOTICE 提到的',
    '每个改编文件路径都已包含在本文件内。',
    '',
    NOTICE_SEPARATOR,
    '',
    '',
  ].join('\n');
}

/** 从 NOTICE 文本中抽取被改编的文件路径（如 `math/hypot.mbt`、`double/exp.mbt`）。 */
function adaptedPaths(text) {
  const out = new Set();
  for (const m of text.matchAll(/`?([a-z0-9_]+(?:\/[a-z0-9_\-]+)+\.mbt)`?/gi)) {
    out.add(m[1]);
  }
  return [...out].sort();
}

/** 取 NOTICE 分隔线之后的正文。 */
function noticeBody(notice) {
  const i = notice.indexOf(NOTICE_SEPARATOR);
  return i < 0 ? '' : notice.slice(i + NOTICE_SEPARATOR.length).replace(/^\s*\n/, '');
}

let total = 0;
const failures = [];
const warnings = [];

function check(name, ok, detail) {
  total += 1;
  if (ok) {
    console.log(`  ok   ${name}`);
  } else {
    failures.push(name + (detail ? ` — ${detail}` : ''));
    console.log(`  FAIL ${name}${detail ? ` — ${detail}` : ''}`);
  }
}

function warn(name, detail) {
  warnings.push(name + (detail ? ` — ${detail}` : ''));
  console.log(`  warn ${name}${detail ? ` — ${detail}` : ''}`);
}

function read(rel) {
  const p = path.isAbsolute(rel) ? rel : path.join(ROOT, rel);
  return fs.existsSync(p) ? fs.readFileSync(p, 'utf8') : null;
}

/* ---------- --sync：重建 NOTICE 正文与来源记录 ---------- */

if (SYNC) {
  const source = FROM || path.join(CORE_DIR, 'NOTICE');
  if (!fs.existsSync(source)) {
    console.error(`[licensing] --sync 失败：找不到 ${source}`);
    process.exit(1);
  }
  const raw = norm(fs.readFileSync(source, 'utf8')).replace(/\s+$/, '') + '\n';
  const relation = FROM ? `取自 ${path.basename(source)}` : '工具链副本';
  const notice = noticeHeader(source.replace(/\\/g, '/'), relation) + raw;
  fs.writeFileSync(path.join(ROOT, 'NOTICE'), notice, 'utf8');
  fs.mkdirSync(path.join(ROOT, 'docs/licenses'), { recursive: true });
  fs.writeFileSync(path.join(ROOT, 'docs/licenses/NOTICE'), notice, 'utf8');
  fs.copyFileSync(path.join(ROOT, 'LICENSES/Apache-2.0.txt'), path.join(ROOT, 'docs/licenses/Apache-2.0.txt'));
  const meta = {
    component: 'moonbitlang/core',
    license: 'Apache-2.0',
    body_source: source.replace(/\\/g, '/'),
    body_retrieved: new Date().toISOString().slice(0, 10),
    body_sha256: sha256(raw),
    body_bytes: Buffer.byteLength(raw),
    notice_sha256: sha256(notice),
    notice_bytes: Buffer.byteLength(notice),
    relation_to_toolchain: relation,
  };
  fs.writeFileSync(path.join(ROOT, META_PATH), JSON.stringify(meta, null, 2) + '\n', 'utf8');
  console.log(`[licensing] NOTICE 已从 ${source} 重建（正文 ${meta.body_bytes} 字节 / 全文 ${meta.notice_bytes} 字节）`);
  console.log('[licensing] 记得同步 docs/licenses/THIRD_PARTY_NOTICES.md 与其中的字节数描述');
  process.exit(0);
}

/* ---------- 站点模式：校验部署目录 ---------- */

if (SITE) {
  const need = [
    'licenses/Apache-2.0.txt',
    'licenses/NOTICE',
    'licenses/MIT-LICENSE.txt',
    'licenses/THIRD_PARTY_NOTICES.md',
    'licenses/notice-source.json',
    'playground.js',
    'NOTICE',
    'LICENSE',
  ];
  for (const rel of need) {
    check(`site has ${rel}`, fs.existsSync(path.join(SITE, rel)));
  }
  const js = read(path.join(SITE, 'playground.js'));
  check('site playground.js carries license banner', !!js && js.startsWith('/*! @license gbz185.mbt'));
  const apache = read(path.join(SITE, 'licenses/Apache-2.0.txt'));
  check(
    'site Apache-2.0 text is complete',
    !!apache && apache.includes('END OF TERMS AND CONDITIONS') && Buffer.byteLength(apache) > 10000,
  );
  const notice = read(path.join(SITE, 'licenses/NOTICE'));
  check(
    'site NOTICE keeps IDEA attribution',
    !!notice && notice.includes('International Digital Economy Academy (https://www.idea.edu.cn/)'),
  );
  finish('site');
}

/* ---------- LIC1 ---------- */

const apache = read('LICENSES/Apache-2.0.txt');
check('LIC1 LICENSES/Apache-2.0.txt exists', !!apache);
check(
  'LIC1 Apache-2.0 text is complete',
  !!apache &&
    apache.includes('Apache License') &&
    apache.includes('Version 2.0, January 2004') &&
    apache.includes('TERMS AND CONDITIONS FOR USE, REPRODUCTION, AND DISTRIBUTION') &&
    apache.includes('END OF TERMS AND CONDITIONS') &&
    Buffer.byteLength(apache) > 10000,
  apache ? `${Buffer.byteLength(apache)} bytes` : 'missing',
);

/* ---------- LIC2 ---------- */

const notice = read('NOTICE');
check('LIC2 root NOTICE exists', !!notice);
check(
  'LIC2 NOTICE keeps IDEA attribution notice',
  !!notice && notice.includes('International Digital Economy Academy (https://www.idea.edu.cn/)'),
);

const metaRaw = read(META_PATH);
let meta = null;
try {
  meta = metaRaw ? JSON.parse(metaRaw) : null;
} catch {
  meta = null;
}
check('LIC2 notice-source.json is valid JSON', !!meta);
if (meta && notice) {
  const body = noticeBody(notice);
  check(
    'LIC2 NOTICE matches recorded sha256 (no silent drift)',
    meta.notice_sha256 === sha256(norm(notice)),
    `recorded ${String(meta.notice_sha256).slice(0, 12)} vs actual ${sha256(norm(notice)).slice(0, 12)}`,
  );
  check(
    'LIC2 NOTICE body matches recorded body sha256',
    meta.body_sha256 === sha256(norm(body)),
    `recorded ${String(meta.body_sha256).slice(0, 12)} vs actual ${sha256(norm(body)).slice(0, 12)}`,
  );
}

{
  const body = notice ? noticeBody(notice) : '';
  const markers = ['fdlibm', 'musl', 'FreeBSD', 'Sun Microsystems', 'International Digital Economy Academy'];
  check(
    'LIC2 NOTICE body covers known third-party families',
    markers.every((m) => body.includes(m)),
    markers.filter((m) => !body.includes(m)).join(', '),
  );

  const toolchainPath = path.join(CORE_DIR, 'NOTICE');
  if (fs.existsSync(toolchainPath) && body) {
    const toolText = norm(fs.readFileSync(toolchainPath, 'utf8'));
    const required = adaptedPaths(toolText);
    const missing = required.filter((p) => !body.includes(p));
    check(
      'LIC2 every adapted file path in toolchain NOTICE is covered',
      missing.length === 0,
      missing.length ? `${missing.length} 个缺失：${missing.slice(0, 6).join(', ')}` : '',
    );
    if (sha256(toolText.trim()) !== sha256(norm(body).trim())) {
      warn(
        'LIC2 shipped body differs from installed toolchain NOTICE text',
        `ours ${Buffer.byteLength(body)} B / toolchain ${Buffer.byteLength(toolText)} B（版本差异，非缺陷；按路径覆盖判定）`,
      );
    }
  } else {
    warn('LIC2 toolchain NOTICE not found', '跳过“工具链路径覆盖”校验（本机未安装 moon 工具链）');
  }
}

/* ---------- LIC3 ---------- */

const tpn = read('THIRD_PARTY_NOTICES.md');
check('LIC3 THIRD_PARTY_NOTICES.md exists', !!tpn);
check(
  'LIC3 maps Apache §4(a)/§4(d) to concrete paths',
  !!tpn && tpn.includes('§4(a)') && tpn.includes('§4(d)') && tpn.includes('LICENSES/Apache-2.0.txt'),
);
check(
  'LIC3 lists component table with license column',
  !!tpn && tpn.includes('moonbitlang/core') && tpn.includes('Apache-2.0') && tpn.includes('0.22.9'),
);
check(
  'LIC3 includes upstream MIT full text',
  !!tpn && tpn.includes('Huawei, Inc. and its affiliates.') && tpn.includes('Permission is hereby granted, free of charge'),
);

/* ---------- LIC4 ---------- */

const pairs = [
  ['LICENSES/Apache-2.0.txt', 'docs/licenses/Apache-2.0.txt'],
  ['NOTICE', 'docs/licenses/NOTICE'],
  ['LICENSE', 'docs/licenses/MIT-LICENSE.txt'],
  ['THIRD_PARTY_NOTICES.md', 'docs/licenses/THIRD_PARTY_NOTICES.md'],
];
for (const [a, b] of pairs) {
  const ta = read(a);
  const tb = read(b);
  check(`LIC4 ${b} is byte-identical to ${a}`, !!ta && !!tb && sha256(ta) === sha256(tb));
}

/* ---------- LIC5 ---------- */

const js = read('docs/playground.js');
check('LIC5 docs/playground.js exists', !!js);
check('LIC5 docs/playground.js starts with license banner', !!js && js.startsWith('/*! @license gbz185.mbt'));
check(
  'LIC5 banner points to licenses/Apache-2.0.txt and licenses/NOTICE',
  !!js && js.slice(0, 2000).includes('./licenses/Apache-2.0.txt') && js.slice(0, 2000).includes('./licenses/NOTICE'),
);
check(
  'LIC5 banner states Apache-2.0 + IDEA copyright',
  !!js && js.slice(0, 2000).includes('Apache License, Version 2.0') && js.slice(0, 2000).includes('International Digital Economy Academy'),
);

/* ---------- LIC6 / LIC7 / LIC8 / LIC9 ---------- */

const coc = read('CODE_OF_CONDUCT.md');
check('LIC6 CODE_OF_CONDUCT.md states CC BY 4.0', !!coc && /CC BY 4\.0/.test(coc));

const html = read('docs/index.html');
check('LIC7 docs/index.html links licenses/Apache-2.0.txt', !!html && html.includes('licenses/Apache-2.0.txt'));
check('LIC7 docs/index.html links licenses/NOTICE', !!html && html.includes('licenses/NOTICE'));

const mod = read('moon.mod');
const license = read('LICENSE');
check(
  'LIC8 moon.mod license matches root LICENSE (MIT)',
  !!mod && /^license\s*=\s*"MIT"/m.test(mod) && !!license && license.includes('MIT License'),
);
check('LIC8 root LICENSE keeps project copyright line', !!license && license.includes('Copyright (c) 2026 蒋本雄 (walkzzz)'));

check(
  'LIC9 upstream copyright line has an authoritative home',
  !!tpn && tpn.includes('Copyright (c) Huawei, Inc. and its affiliates.'),
);

finish('repo');

function finish(mode) {
  console.log(
    `\n=== licensing check (${mode}): ${failures.length === 0 ? 'PASS' : 'FAIL'} (${total - failures.length}/${total}) ===`,
  );
  if (warnings.length > 0) {
    console.log(`  ${warnings.length} 条提示：`);
    for (const w of warnings) console.log(`  - ${w}`);
  }
  if (failures.length > 0) {
    for (const f of failures) console.log(`  - ${f}`);
    console.log('\n提示：`node scripts/check_licensing.mjs --sync [--from <上游 NOTICE>]` 可重建 NOTICE 与来源记录。');
    process.exit(1);
  }
  process.exit(0);
}