# Standard CI contract: setup, lint, test, build (release optional).
# CI only runs `make setup lint test build`. Keep tool choices here, not in CI.

.PHONY: setup lint test build release

setup:
	go mod download

lint:
	@unformatted="$$(gofmt -l .)"; \
	  if [ -n "$$unformatted" ]; then echo "gofmt needed:" >&2; echo "$$unformatted" >&2; exit 1; fi
	go vet ./...

test:
	go test -race ./...

build:
	go build -o bin/ ./...

# Used by the release workflow, which attaches every file in dist/ to the
# GitHub Release and sets VERSION to the tag.
VERSION ?= dev
PLATFORMS ?= linux/amd64 linux/arm64 darwin/amd64 darwin/arm64
NAME = $(notdir $(shell go list -m))

release:
	rm -rf dist
	@set -e; for p in $(PLATFORMS); do \
	  os=$${p%/*}; arch=$${p#*/}; out="bin/release/$$os-$$arch"; \
	  rm -rf "$$out"; mkdir -p "$$out" dist; \
	  echo "build $$p"; \
	  CGO_ENABLED=0 GOOS=$$os GOARCH=$$arch go build -trimpath -o "$$out/" ./...; \
	  tar -C "$$out" -czf "dist/$(NAME)_$(VERSION)_$${os}_$$arch.tar.gz" .; \
	done
	cd dist && shasum -a 256 *.tar.gz > checksums.txt
