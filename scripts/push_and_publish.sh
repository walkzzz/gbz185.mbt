#!/usr/bin/env bash
# gbz185.mbt 0.15.1：拉取远端 -> 门禁 -> 推送 main / 对齐 tag -> 清理工作树 -> moon publish
#
# 用法（Git Bash / WSL）：
#   bash scripts/push_and_publish.sh [仓库路径]
# 可选环境变量：
#   SKIP_TESTS=1     跳过 check/test
#   RUN_FMT=1        先跑 moon fmt（Windows 默认关闭）（不建议发布时跳过）
#   RUN_MUTATION=1   发布前跑变异矩阵（较慢，约 15–25 分钟）
#   SKIP_PUSH=1      只做校验与发布，不推送
#   MOVE_TAG=0       不把 v0.15.1 标签强制对齐到当前 HEAD
set -euo pipefail

REPO="${1:-$(cd "$(dirname "$0")/.." && pwd)}"
cd "$REPO"
echo "==> 仓库：$(pwd)"

VERSION="$(sed -n 's/^version[[:space:]]*=[[:space:]]*"\([^"]*\)".*/\1/p' moon.mod | head -n1)"
EXPECTED="0.15.1"
if [ "$VERSION" != "$EXPECTED" ]; then
  echo "错误：moon.mod version=$VERSION，期望 $EXPECTED" >&2
  exit 1
fi

if ! git diff --quiet || ! git diff --cached --quiet; then
  echo "错误：工作区有未提交改动，请先处理：" >&2
  git status --short
  exit 1
fi

echo "==> 同步远端 main"
git fetch --tags origin main
git checkout main
if git merge-base --is-ancestor HEAD origin/main; then
  git merge --ff-only origin/main
elif ! git merge-base --is-ancestor origin/main HEAD; then
  echo "错误：本地 main 与 origin/main 已分叉，请先手动 rebase/merge" >&2
  exit 1
fi
echo "==> HEAD：$(git log --oneline -1)"

echo "==> 文档 / 页面 / 许可门禁"
if command -v node >/dev/null 2>&1; then
  node scripts/check_docs.mjs
  node scripts/check_pages.mjs
  git checkout -- docs/playground.js
  node scripts/check_licensing.mjs
  node scripts/license_banner.mjs --check docs/playground.js
else
  echo "警告：未找到 node，跳过 node 门禁；CI 仍会检查" >&2
fi

if [ "${SKIP_TESTS:-0}" != "1" ]; then
  if [ "${RUN_FMT:-0}" = "1" ]; then
    echo "==> moon fmt"
    moon fmt
    CHANGED="$(git diff --name-only -- '*.mbt')"
    if [ -n "$CHANGED" ]; then
      echo "警告：moon fmt 在当前工具链改动了已提交文件，已恢复提交版本：$CHANGED" >&2
      git checkout -- .
    fi
  fi
  echo "==> moon check"
  moon check --target all --warn-list +73 --deny-warn
  echo "==> moon test（native / js / wasm / wasm-gc）"
  moon test --target native
  moon test --target js
  moon test --target wasm
  moon test --target wasm-gc
fi

if [ "${RUN_MUTATION:-0}" = "1" ]; then
  echo "==> 变异矩阵（全量）"
  moon run scripts/mutation_test.mbtx
fi

if [ "${SKIP_PUSH:-0}" != "1" ]; then
  echo "==> 推送 main"
  git push origin main
  if [ "${MOVE_TAG:-1}" = "1" ]; then
    SHA="$(git rev-parse HEAD)"
    OLD="$(git rev-parse -q --verify "v$EXPECTED^{commit}" 2>/dev/null || true)"
    if [ "$OLD" != "$SHA" ]; then
      echo "==> v$EXPECTED: ${OLD:-<无>} -> $SHA（发布制品需与标签同源）"
      git tag -f "v$EXPECTED" "$SHA"
      git push origin "refs/tags/v$EXPECTED" --force
    fi
  fi
fi

echo "==> 发布卫生检查"
# moon publish 打包工作树，不看 .gitignore：必须清掉覆盖率报告与临时目录
rm -rf _coverage
for d in standard .scratch; do
  if [ -d "$d" ]; then
    echo "错误：$d 目录存在；moon publish 会打包工作树，请先把它移出仓库再重跑" >&2
    exit 1
  fi
done
LEFT="$(find . -maxdepth 1 -type f \( -name '_*.json' -o -name '_*.txt' -o -name '_*.log' -o -name '_*.cjs' -o -name '_*.py' -o -name 'c_*.txt' \) -print)"
if [ -n "$LEFT" ]; then
  echo "错误：根目录还有临时文件，发布前请移走或删除：" >&2
  echo "$LEFT" >&2
  exit 1
fi

echo "==> moon publish --dry-run"
moon publish --dry-run
echo "==> moon publish $EXPECTED"
moon publish
echo "==> 发布完成。核对："
echo "    curl -s https://mooncakes.io/api/v0/modules/walkzzz/gbz185.mbt"
