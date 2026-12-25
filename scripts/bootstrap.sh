#!/usr/bin/env bash
# Copy CI starter files into a project. Never overwrites existing files.
#
# Usage: scripts/bootstrap.sh <target-repo-path> <go|python|node-pnpm|node-bun> [--release]
#
# --release also adds the release and PR title workflows (needs a GitHub App;
# see "Releases" in the README).
set -euo pipefail

usage() {
  echo "usage: $0 <target-repo-path> <go|python|node-pnpm|node-bun> [--release]" >&2
  exit 2
}

[ $# -eq 2 ] || [ $# -eq 3 ] || usage
target=$1
kind=$2
release=false
if [ $# -eq 3 ]; then
  [ "$3" = --release ] || usage
  release=true
fi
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

if $release; then
  # Only the Go Makefile template has a `release` target, so only Go builds files.
  if [ "$kind" = go ]; then
    sed 's/# toolchain: go .*/toolchain: go/; /# package_manager:/d' "$templates/release.yml"
  else
    cat "$templates/release.yml"
  fi | put .github/workflows/release.yml
  copy pr-title.yml .github/workflows/pr-title.yml
  sed "s/\"release-type\": \"go\"/\"release-type\": \"$toolchain\"/" \
    "$templates/release-please-config.json" | put release-please-config.json
  copy release-please-manifest.json .release-please-manifest.json
fi

cat <<EOF

Next steps:
  - Add the CLAUDE_CODE_OAUTH_TOKEN repo secret (run 'claude setup-token' to get one).
  - Fill in REVIEW.md.
EOF
case "$kind" in
  go)        echo '  - Add bin/ and dist/ (build output) to .gitignore.' ;;
  node-pnpm) echo '  - package.json: set "type": "module" and "packageManager": "pnpm@<version>"; add devDependencies typescript, @biomejs/biome, @types/node.' ;;
  node-bun)  echo '  - package.json: set "type": "module" and "trustedDependencies": []; add devDependencies typescript, @biomejs/biome, @types/bun.' ;;
esac
echo "  - Commit the lockfile, then run 'make setup lint test build' locally."
if $release; then
  echo '  - Releases: add the RELEASE_APP_CLIENT_ID variable and RELEASE_APP_PRIVATE_KEY secret, allow only squash merges, and protect main (see "Releases" in the README).'
fi
if [ -d "$target/openspec" ]; then
  echo '  - openspec/ found: add a job to ci.yml that calls rfbigelow/ci-workflows/.github/workflows/openspec.yml@v1 (see README).'
fi
