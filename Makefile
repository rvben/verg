# The minimum supported Rust version, as a rustup toolchain name.
MSRV = $(shell sed -n 's/^rust-version = "\([0-9]*\.[0-9]*\)"$$/\1.0/p' Cargo.toml)

.PHONY: build release test lint fmt check msrv coverage ci-tools clean install e2e agent-linux agent-cache release-patch release-minor release-major

build:
	cargo build

release:
	cargo build --release

test:
	cargo test

lint:
	cargo fmt -- --check
	cargo clippy --all-targets -- -D warnings

fmt:
	cargo fmt

check: lint test

# Check that the crate builds on the declared minimum supported Rust version.
msrv:
	cargo +$(MSRV) check --locked --all-targets

# Write a Cobertura coverage report (cobertura.xml) for Codecov.
coverage:
	cargo tarpaulin --out xml

# Install the Rust toolchain from rust-toolchain.toml on a bare runner.
ci-tools:
	rustup toolchain install

clean:
	cargo clean

install: release
	cp target/release/verg ~/.local/bin/verg
	cp target/release/verg-agent ~/.local/bin/verg-agent

e2e:
	./e2e/run.sh

# Build static Linux agent binary (musl) for x86_64 via Docker
agent-linux:
	docker run --rm --platform linux/amd64 \
		-v "$(CURDIR):/src" -w /src \
		rust:1.100.1-slim \
		sh -c "apt-get update -qq && apt-get install -y -qq musl-tools >/dev/null 2>&1 && \
		       rustup target add x86_64-unknown-linux-musl >/dev/null 2>&1 && \
		       cargo build --release --target x86_64-unknown-linux-musl --bin verg-agent 2>&1 | tail -3"
	@echo "Built: target/x86_64-unknown-linux-musl/release/verg-agent"

# Build and cache the agent binary for auto-download path (versioned)
agent-cache: agent-linux
	$(eval VERSION := $(shell grep '^version' Cargo.toml | head -1 | sed 's/.*"\(.*\)".*/\1/'))
	mkdir -p "$(HOME)/Library/Application Support/verg/agents/$(VERSION)"
	cp target/x86_64-unknown-linux-musl/release/verg-agent \
		"$(HOME)/Library/Application Support/verg/agents/$(VERSION)/verg-agent-x86_64-unknown-linux-gnu"
	@echo "Cached at ~/Library/Application Support/verg/agents/$(VERSION)/verg-agent-x86_64-unknown-linux-gnu"

release-patch:
	vership bump patch

release-minor:
	vership bump minor

release-major:
	vership bump major
