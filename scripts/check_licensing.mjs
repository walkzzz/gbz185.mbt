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
 *   LIC2 根 NOTICE 存在，且其上游段与工具链 ~/.moon/lib/core/NOTICE 逐字一致
 *   LIC3 THIRD_PARTY_NOTICES.md 给出 §4(a)/§4(d) 映射、上游 MIT 全文与组件表
 *   LIC4 docs/licenses/ 与根证书文件字节一致（站点随产物分发同一份正文）
 *   LIC5 docs/playground.js 顶部带许可头，且指向 ./licenses/ 下的正文与 NOTICE
 *   LIC6 CODE_OF_CONDUCT.md 明示适用 CC BY 4.0
 *   LIC7 站点首页可见归属（链接到 licenses/Apache-2.0.txt 与 licenses/NOTICE）
 *   LIC8 moon.mod 的 license 与根 LICENSE 自洽（MIT）
 *   LIC9 上游 MIT 版权行在仓库内有权威落点（THIRD_PARTY_NOTICES.md）
 *
 * 用法：
 *   node scripts/check_licensing.mjs            # 校验仓库
 *   node scripts/check_licensing.mjs --site _site   # 校验部署后的站点目录
 *   node scripts/check_licensing.mjs --sync     # 用工具链的 core NOTICE 重新生成根 NOTICE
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

const NOTICE_SEPARATOR = '='.repeat(78);

/** 根 NOTICE 的适用范围段（与上游 NOTICE 原文分隔）。 */
const NOTICE_HEADER = [
  'gbz185.mbt',
  'Copyright 2026 蒋本雄 (walkzzz)',
  '',
  '本 NOTICE 适用于本项目分发的编译产物（docs/playground.js、playground.wasm 等），',
  '这些产物包含 MoonBit 标准库 moonbitlang/core 的编译输出，按 Apache License 2.0 第 4(d) 条',
  '随附其 NOTICE 内容。以下分隔线之后为 moonbitlang/core 的 NOTICE 原文，逐字保留、未作改动',
  '（原文取自工具链内的 ~/.moon/lib/core/NOTICE）。',
  '',
  NOTICE_SEPARATOR,
  '',
  '',
].join('\n');

let total = 0;
const failures = [];

function check(name, ok, detail) {
  total += 1;
  if (ok) {
    console.log(`  ok   ${name}`);
  } else {
    failures.push(name + (detail ? ` — ${detail}` : ''));
    console.log(`  FAIL ${name}${detail ? ` — ${detail}` : ''}`);
  }
}

function read(rel) {
  const p = path.isAbsolute(rel) ? rel : path.join(ROOT, rel);
  return fs.existsSync(p) ? fs.readFileSync(p, 'utf8') : null;
}

function size(rel) {
  const p = path.isAbsolute(rel) ? rel : path.join(ROOT, rel);
  return fs.existsSync(p) ? fs.statSync(p).size : -1;
}

const sha256 = (s) => crypto.createHash('sha256').update(s, 'utf8').digest('hex');

/* ---------- --sync：从工具链同步 core NOTICE ---------- */

if (SYNC) {
  const coreNoticePath = path.join(CORE_DIR, 'NOTICE');
  if (!fs.existsSync(coreNoticePath)) {
    console.error(`[licensing] --sync 失败：找不到 ${coreNoticePath}`);
    process.exit(1);
  }
  const body = fs.readFileSync(coreNoticePath, 'utf8');
  const out = NOTICE_HEADER + body;
  fs.writeFileSync(path.join(ROOT, 'NOTICE'), out, 'utf8');
  fs.mkdirSync(path.join(ROOT, 'docs/licenses'), { recursive: true });
  fs.writeFileSync(path.join(ROOT, 'docs/licenses/NOTICE'), out, 'utf8');
  fs.copyFileSync(path.join(ROOT, 'LICENSES/Apache-2.0.txt'), path.join(ROOT, 'docs/licenses/Apache-2.0.txt'));
  console.log(`[licensing] NOTICE 已从 ${coreNoticePath} 同步（${Buffer.byteLength(out)} 字节）`);
  process.exit(0);
}

/* ---------- 站点模式：校验部署目录 ---------- */

if (SITE) {
  const need = [
    'licenses/Apache-2.0.txt',
    'licenses/NOTICE',
    'licenses/MIT-LICENSE.txt',
    'licenses/THIRD_PARTY_NOTICES.md',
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

/* ---------- 仓库模式 ---------- */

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

const notice = read('NOTICE');
check('LIC2 root NOTICE exists', !!notice);
const coreNoticePath = path.join(CORE_DIR, 'NOTICE');
const coreNotice = fs.existsSync(coreNoticePath) ? fs.readFileSync(coreNoticePath, 'utf8') : null;
{
  const hasIdea = !!notice && notice.includes('International Digital Economy Academy (https://www.idea.edu.cn/)');
  check('LIC2 NOTICE keeps IDEA attribution notice', hasIdea);
  const body = notice ? notice.slice(notice.indexOf(NOTICE_SEPARATOR) + NOTICE_SEPARATOR.length).replace(/^\s*\n/, '') : '';
  if (coreNotice) {
    check(
      'LIC2 NOTICE upstream section is verbatim (sha256 vs toolchain)',
      sha256(body.trim()) === sha256(coreNotice.trim()),
      coreNotice ? 'differs from ~/.moon/lib/core/NOTICE' : 'toolchain NOTICE missing',
    );
  } else {
    // 无工具链时退化为结构检查：改编声明条目必须齐全。
    const marks = ['fdlibm', 'musl', 'FreeBSD'];
    check(
      'LIC2 NOTICE upstream section present (structural fallback)',
      marks.every((m) => body.includes(m)),
    );
  }
}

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

const js = read('docs/playground.js');
check('LIC5 docs/playground.js exists', !!js);
check(
  'LIC5 docs/playground.js starts with license banner',
  !!js && js.startsWith('/*! @license gbz185.mbt'),
);
check(
  'LIC5 banner points to licenses/Apache-2.0.txt and licenses/NOTICE',
  !!js &&
    js.slice(0, 2000).includes('./licenses/Apache-2.0.txt') &&
    js.slice(0, 2000).includes('./licenses/NOTICE'),
);
check(
  'LIC5 banner states Apache-2.0 + IDEA copyright',
  !!js && js.slice(0, 2000).includes('Apache License, Version 2.0') && js.slice(0, 2000).includes('International Digital Economy Academy'),
);

const coc = read('CODE_OF_CONDUCT.md');
check('LIC6 CODE_OF_CONDUCT.md states CC BY 4.0', !!coc && /CC BY 4\.0/.test(coc));

const html = read('docs/index.html');
check(
  'LIC7 docs/index.html links licenses/Apache-2.0.txt',
  !!html && html.includes('licenses/Apache-2.0.txt'),
);
check('LIC7 docs/index.html links licenses/NOTICE', !!html && html.includes('licenses/NOTICE'));

const mod = read('moon.mod');
const license = read('LICENSE');
check(
  'LIC8 moon.mod license matches root LICENSE (MIT)',
  !!mod && /^license\s*=\s*"MIT"/m.test(mod) && !!license && license.includes('MIT License'),
);
check(
  'LIC8 root LICENSE keeps project copyright line',
  !!license && license.includes('Copyright (c) 2026 蒋本雄 (walkzzz)'),
);

check(
  'LIC9 upstream copyright line has an authoritative home',
  !!tpn && tpn.includes('Copyright (c) Huawei, Inc. and its affiliates.'),
);

finish('repo');

function finish(mode) {
  console.log(`\n=== licensing check (${mode}): ${failures.length === 0 ? 'PASS' : 'FAIL'} (${total - failures.length}/${total}) ===`);
  if (failures.length > 0) {
    for (const f of failures) console.log(`  - ${f}`);
    console.log('\n提示：`node scripts/check_licensing.mjs --sync` 可从工具链重新同步 NOTICE。');
    process.exit(1);
  }
  process.exit(0);
}