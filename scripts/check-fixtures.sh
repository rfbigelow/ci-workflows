#!/usr/bin/env bash
# Fail if tests/fixtures/<kind> has drifted from what bootstrap.sh produces.
# The self-test runs standard.yml against these fixtures, so they must match
# the current templates.
set -euo pipefail

root="$(cd "$(dirname "$0")/.." && pwd)"
tmp="$(mktemp -d)"
trap 'rm -rf "$tmp"' EXIT

status=0
for kind in go node-pnpm node-bun; do
  out="$tmp/$kind"
  mkdir -p "$out"
  "$root/scripts/bootstrap.sh" "$out" "$kind" >/dev/null
  while IFS= read -r file; do
    rel="${file#"$out"/}"
    case "$rel" in .github/*|REVIEW.md) continue ;; esac
    if ! diff -u "$file" "$root/tests/fixtures/$kind/$rel"; then
      echo "drift: tests/fixtures/$kind/$rel differs from bootstrap output" >&2
      status=1
    fi
  done < <(find "$out" -type f)
done

[ "$status" -eq 0 ] && echo "fixtures match templates"
exit "$status"
