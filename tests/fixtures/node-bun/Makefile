# Standard CI contract: setup, lint, test, build (release optional).
# CI only runs `make setup lint test build`. Keep tool choices here, not in CI.
#
# Supply-chain defaults (see also bunfig.toml):
# - Installs use the frozen lockfile, so CI installs exactly what was reviewed
#   in bun.lock. Bun doesn't fail on a missing lockfile, so `setup` checks for it.
# - Dependency install scripts are off. Without "trustedDependencies" in
#   package.json, Bun runs scripts for a built-in list of popular packages.
#   Setting it to [] (or an explicit list) means only packages you name can
#   run scripts. Postinstall scripts are the most common route for
#   malicious packages.

ENTRY ?= src/index.ts

.PHONY: setup lint test build

setup:
	@test -f bun.lock || { echo "bun.lock missing: run 'bun install' and commit it" >&2; exit 1; }
	@bun -e 'process.exit(Array.isArray(require("./package.json").trustedDependencies) ? 0 : 1)' \
	  || { echo 'package.json must set "trustedDependencies" (use [] for none)' >&2; exit 1; }
	bun install --frozen-lockfile

# Bun strips types without checking them, so tsc is the only type check.
# `bun run <bin>` uses node_modules/.bin and never downloads a package the way `bunx` can.
lint:
	bun run tsc --noEmit
	bun run biome ci .

test:
	bun test --pass-with-no-tests

build:
	bun build $(ENTRY) --outdir dist --target bun
