#!/usr/bin/env bash
# Copy CI starter files into a project. Never overwrites existing files.
#
# Usage: scripts/bootstrap.sh <target-repo-path> <go|python|node-pnpm|node-bun>
set -euo pipefail

usage() {
  echo "usage: $0 <target-repo-path> <go|python|node-pnpm|node-bun>" >&2
  exit 2
}

[ $# -eq 2 ] || usage
target=$1
kind=$2
templates="$(cd "$(dirname "$0")/.." && pwd)/templates"

[ -d "$target" ] || { echo "error: $target is not a directory" >&2; exit 1; }

case "$kind" in
  go)        toolchain=go;     pm="" ;;
  python)    toolchain=python; pm="" ;;
  node-pnpm) toolchain=node;   pm=pnpm ;;
  node-bun)  toolchain=node;   pm=bun ;;
  *) usage ;;
esac

# put <dest-relative-path> <content-from-stdin>
put() {
  local dest="$target/$1"
  if [ -e "$dest" ]; then
    echo "skip   $1 (exists)"
    cat >/dev/null
    return
  fi
  mkdir -p "$(dirname "$dest")"
  cat >"$dest"
  echo "create $1"
}

copy() { put "$2" <"$templates/$1"; }

if [ -n "$pm" ]; then
  sed -e "s/toolchain: go/toolchain: $toolchain/" \
      -e "s/# package_manager: pnpm .*/package_manager: $pm/" \
      "$templates/ci.yml" | put .github/workflows/ci.yml
else
  sed -e "s/toolchain: go/toolchain: $toolchain/" \
      -e "/# package_manager:/d" \
      "$templates/ci.yml" | put .github/workflows/ci.yml
fi
copy review.yml .github/workflows/review.yml
copy REVIEW.md REVIEW.md

case "$kind" in
  go)
    copy Makefile.go Makefile ;;
  python)
    echo "note   no Python Makefile template yet: add setup/lint/test/build targets yourself" ;;
  node-pnpm)
    copy Makefile.node-pnpm Makefile
    copy tsconfig.json tsconfig.json
    copy biome.json biome.json
    copy pnpm-workspace.yaml pnpm-workspace.yaml ;;
  node-bun)
    copy Makefile.node-bun Makefile
    sed 's/"types": \["node"\]/"types": ["bun"]/' "$templates/tsconfig.json" | put tsconfig.json
    copy biome.json biome.json
    copy bunfig.toml bunfig.toml ;;
esac

cat <<EOF

Next steps:
  - Add the CLAUDE_CODE_OAUTH_TOKEN repo secret (run 'claude setup-token' to get one).
  - Fill in REVIEW.md.
EOF
case "$kind" in
  go)        echo '  - Add bin/ (build output) to .gitignore.' ;;
  node-pnpm) echo '  - package.json: set "type": "module" and "packageManager": "pnpm@<version>"; add devDependencies typescript, @biomejs/biome, @types/node.' ;;
  node-bun)  echo '  - package.json: set "type": "module" and "trustedDependencies": []; add devDependencies typescript, @biomejs/biome, @types/bun.' ;;
esac
echo "  - Commit the lockfile, then run 'make setup lint test build' locally."
if [ -d "$target/openspec" ]; then
  echo '  - openspec/ found: add a job to ci.yml that calls rfbigelow/ci-workflows/.github/workflows/openspec.yml@v1 (see README).'
fi
