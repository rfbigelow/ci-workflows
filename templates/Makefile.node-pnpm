# Standard CI contract: setup, lint, test, build (release optional).
# CI only runs `make setup lint test build`. Keep tool choices here, not in CI.
#
# Supply-chain defaults (see pnpm-workspace.yaml):
# - Installs use the frozen lockfile, so CI installs exactly what was reviewed
#   in pnpm-lock.yaml and never resolves new versions.
# - pnpm blocks dependency build/install scripts unless they're allowlisted
#   under `allowBuilds`. Postinstall scripts are the most common route for
#   malicious packages, so each exception should be a deliberate, reviewed change.
# - minimumReleaseAge (3 days) skips versions newer than that. Most malicious
#   releases are found and pulled within that window.

.PHONY: setup lint test build

setup:
	@test -f pnpm-lock.yaml || { echo "pnpm-lock.yaml missing: run 'pnpm install' and commit it" >&2; exit 1; }
	pnpm install --frozen-lockfile

# Node strips types without checking them, so tsc is the only type check.
lint:
	pnpm exec tsc --noEmit
	pnpm exec biome ci .

test:
	node --test 'src/**/*.test.ts'

build:
	pnpm exec tsc --outDir dist
