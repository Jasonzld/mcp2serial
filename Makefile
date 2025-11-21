# ====================================================
# MCP2Serial Makefile
# Convenient commands for building, testing, and deploying
# ====================================================

.PHONY: help build build-release test bench clean install run doc check format lint all

# Default target
.DEFAULT_GOAL := help

# Variables
BINARY_NAME := mcp2serial-rs
TARGET_DIR := target
INSTALL_DIR := /usr/local/bin
CONFIG_DIR := /etc/mcp2serial

help: ## Show this help message
	@echo "════════════════════════════════════════════════════════════"
	@echo "  MCP2Serial Makefile"
	@echo "════════════════════════════════════════════════════════════"
	@echo ""
	@grep -E '^[a-zA-Z_-]+:.*?## .*$$' $(MAKEFILE_LIST) | sort | awk 'BEGIN {FS = ":.*?## "}; {printf "  \033[36m%-20s\033[0m %s\n", $$1, $$2}'
	@echo ""

build: ## Build debug version
	@echo "🔨 Building debug version..."
	cargo build
	@echo "✅ Build completed: $(TARGET_DIR)/debug/$(BINARY_NAME)"

build-release: ## Build optimized release version
	@echo "🚀 Building release version..."
	cargo build --release
	@echo "✅ Build completed: $(TARGET_DIR)/release/$(BINARY_NAME)"
	@ls -lh $(TARGET_DIR)/release/$(BINARY_NAME)

build-optimized: ## Build with maximum optimizations (PGO + native CPU)
	@echo "⚡ Building with maximum optimizations..."
	RUSTFLAGS="-C target-cpu=native" cargo build --release
	@echo "✅ Build completed with native CPU optimizations"

test: ## Run all tests
	@echo "🧪 Running tests..."
	cargo test
	@echo "✅ All tests passed"

test-verbose: ## Run tests with verbose output
	@echo "🧪 Running tests (verbose)..."
	cargo test -- --nocapture --test-threads=1
	@echo "✅ All tests passed"

bench: ## Run performance benchmarks
	@echo "📊 Running performance benchmarks..."
	@if [ -f scripts/run_all_benchmarks.sh ]; then \
		./scripts/run_all_benchmarks.sh; \
	else \
		echo "⚠️  Benchmark scripts not found"; \
	fi

bench-startup: ## Run startup time benchmark
	@echo "🚀 Running startup benchmark..."
	@./scripts/benchmark_startup.sh

bench-memory: ## Run memory usage benchmark
	@echo "💾 Running memory benchmark..."
	@./scripts/benchmark_memory.sh

clean: ## Clean build artifacts
	@echo "🧹 Cleaning build artifacts..."
	cargo clean
	@rm -rf benchmark_results/*.txt
	@echo "✅ Clean completed"

install: build-release ## Install to system (requires sudo)
	@echo "📦 Installing $(BINARY_NAME)..."
	@sudo install -m 755 $(TARGET_DIR)/release/$(BINARY_NAME) $(INSTALL_DIR)/
	@echo "✅ Installed to $(INSTALL_DIR)/$(BINARY_NAME)"
	@echo ""
	@echo "To install configuration:"
	@echo "  sudo mkdir -p $(CONFIG_DIR)"
	@echo "  sudo cp config.yaml $(CONFIG_DIR)/"

uninstall: ## Uninstall from system (requires sudo)
	@echo "🗑️  Uninstalling $(BINARY_NAME)..."
	@sudo rm -f $(INSTALL_DIR)/$(BINARY_NAME)
	@echo "✅ Uninstalled"

install-user: build-release ## Install to user directory
	@echo "📦 Installing $(BINARY_NAME) to ~/bin..."
	@mkdir -p ~/bin
	@install -m 755 $(TARGET_DIR)/release/$(BINARY_NAME) ~/bin/
	@echo "✅ Installed to ~/bin/$(BINARY_NAME)"
	@echo ""
	@echo "Make sure ~/bin is in your PATH:"
	@echo "  export PATH=\"\$$HOME/bin:\$$PATH\""

run: ## Run with default config
	@echo "▶️  Running $(BINARY_NAME)..."
	cargo run --release -- --config default

run-debug: ## Run with debug logging
	@echo "🐛 Running with debug logging..."
	RUST_LOG=debug cargo run -- --config default

run-loop: ## Run in LOOP_BACK mode (no hardware)
	@echo "🔄 Running in LOOP_BACK mode..."
	cargo run --release -- --config default

doc: ## Generate and open documentation
	@echo "📚 Generating documentation..."
	cargo doc --no-deps --open

check: ## Check code without building
	@echo "🔍 Checking code..."
	cargo check
	@echo "✅ Check completed"

format: ## Format code
	@echo "✨ Formatting code..."
	cargo fmt
	@echo "✅ Format completed"

format-check: ## Check code formatting
	@echo "🔍 Checking code format..."
	cargo fmt -- --check

lint: ## Lint code with clippy
	@echo "🔍 Running clippy..."
	cargo clippy -- -D warnings
	@echo "✅ Lint completed"

lint-fix: ## Fix linting issues automatically
	@echo "🔧 Fixing linting issues..."
	cargo clippy --fix --allow-dirty --allow-staged
	@echo "✅ Auto-fix completed"

audit: ## Check dependencies for security issues
	@echo "🔒 Auditing dependencies..."
	cargo audit
	@echo "✅ Audit completed"

update: ## Update dependencies
	@echo "⬆️  Updating dependencies..."
	cargo update
	@echo "✅ Update completed"

outdated: ## Check for outdated dependencies
	@echo "📦 Checking for outdated dependencies..."
	cargo outdated
	@echo "✅ Check completed"

size: build-release ## Show binary size information
	@echo "📏 Binary size information:"
	@size $(TARGET_DIR)/release/$(BINARY_NAME)
	@echo ""
	@ls -lh $(TARGET_DIR)/release/$(BINARY_NAME)

bloat: build-release ## Analyze binary bloat
	@echo "📊 Analyzing binary bloat..."
	@if command -v cargo-bloat >/dev/null 2>&1; then \
		cargo bloat --release; \
	else \
		echo "⚠️  cargo-bloat not installed. Install with:"; \
		echo "  cargo install cargo-bloat"; \
	fi

deps-tree: ## Show dependency tree
	@echo "🌳 Dependency tree:"
	cargo tree

all: format check lint test build-release ## Run all checks and build

ci: format-check check lint test ## Run CI checks
	@echo "✅ All CI checks passed"

release: clean all ## Prepare for release (clean + all checks + build)
	@echo ""
	@echo "════════════════════════════════════════════════════════════"
	@echo "  🎉 Release build ready!"
	@echo "════════════════════════════════════════════════════════════"
	@echo ""
	@echo "Binary location: $(TARGET_DIR)/release/$(BINARY_NAME)"
	@echo "Binary size: $$(ls -lh $(TARGET_DIR)/release/$(BINARY_NAME) | awk '{print $$5}')"
	@echo ""

# Development shortcuts
dev: ## Start development environment
	@echo "🛠️  Starting development mode..."
	@echo "Watching for changes..."
	cargo watch -x check -x test -x build

watch: ## Watch for changes and rebuild
	@echo "👀 Watching for changes..."
	cargo watch -x build

# Platform-specific builds
build-linux: ## Build for Linux
	@echo "🐧 Building for Linux..."
	cargo build --release --target x86_64-unknown-linux-gnu

build-macos: ## Build for macOS
	@echo "🍎 Building for macOS..."
	cargo build --release --target x86_64-apple-darwin

build-windows: ## Build for Windows
	@echo "🪟 Building for Windows..."
	cargo build --release --target x86_64-pc-windows-gnu

# Docker targets
docker-build: ## Build Docker image
	@echo "🐳 Building Docker image..."
	docker build -t mcp2serial-rs:latest .

docker-run: ## Run Docker container
	@echo "🐳 Running Docker container..."
	docker run -it --rm \
		--device=/dev/ttyUSB0 \
		-v $$(pwd)/config.yaml:/etc/mcp2serial/config.yaml:ro \
		mcp2serial-rs:latest

# Version management
version: ## Show current version
	@echo "Current version: $$(grep '^version' Cargo.toml | head -1 | cut -d'"' -f2)"

bump-patch: ## Bump patch version
	@echo "⬆️  Bumping patch version..."
	@cargo set-version --bump patch
	@echo "New version: $$(grep '^version' Cargo.toml | head -1 | cut -d'"' -f2)"

bump-minor: ## Bump minor version
	@echo "⬆️  Bumping minor version..."
	@cargo set-version --bump minor
	@echo "New version: $$(grep '^version' Cargo.toml | head -1 | cut -d'"' -f2)"

bump-major: ## Bump major version
	@echo "⬆️  Bumping major version..."
	@cargo set-version --bump major
	@echo "New version: $$(grep '^version' Cargo.toml | head -1 | cut -d'"' -f2)"

# Help message at the end
.PHONY: help-detail
help-detail: ## Show detailed help
	@echo "════════════════════════════════════════════════════════════"
	@echo "  MCP2Serial Makefile - Detailed Help"
	@echo "════════════════════════════════════════════════════════════"
	@echo ""
	@echo "Common workflows:"
	@echo ""
	@echo "  Development:"
	@echo "    make build        - Quick debug build"
	@echo "    make test         - Run tests"
	@echo "    make run          - Build and run"
	@echo "    make dev          - Watch mode for development"
	@echo ""
	@echo "  Quality checks:"
	@echo "    make check        - Check without building"
	@echo "    make lint         - Run clippy"
	@echo "    make format       - Format code"
	@echo "    make all          - Run all checks"
	@echo ""
	@echo "  Release:"
	@echo "    make release      - Prepare release build"
	@echo "    make bench        - Run benchmarks"
	@echo "    make install      - Install to system"
	@echo ""
	@echo "For a quick reference, run: make help"
	@echo ""
