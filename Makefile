.PHONY: help install dev test clean build start stop

# Default target
help: ## Show this help message
	@echo "Scantron - Universal Code Scanner"
	@echo ""
	@echo "Available commands:"
	@awk 'BEGIN {FS = ":.*?## "} /^[a-zA-Z_-]+:.*?## / {printf "  \033[36m%-15s\033[0m %s\n", $$1, $$2}' $(MAKEFILE_LIST)

install: ## Install all dependencies
	@echo "Installing Perl dependencies..."
	cd backend && cpanm --installdeps . --notest
	@echo "Installing Elm if needed..."
	@which elm >/dev/null || npm install -g elm
	@echo "Installing SCSS compiler..."
	cd frontend && npm install
	@echo "Installing Rust CLI dependencies..."
	cd cli && cargo build
	@echo "Building Zig scanner module..."
	cd backend && ./build_scanner.sh
	@echo "Dependencies installed!"

dev: ## Start development servers
	@echo "Starting development environment..."
	@make stop-dev 2>/dev/null || true
	@make -j2 dev-backend dev-frontend

dev-backend: ## Start backend development server
	@echo "Starting Perl backend on http://localhost:3000..."
	cd backend && ./script/scantron daemon -l http://localhost:3000

dev-frontend: ## Compile and watch Elm frontend and SCSS
	@echo "Compiling SCSS and Elm frontend..."
	cd frontend && npx sass --source-map src/scss/main.scss:public/styles.css
	cd frontend && elm make src/Main.elm --output=public/elm.js --debug
	@echo "Frontend compiled! Open http://localhost:3000 in your browser."

build: ## Build production assets
	@echo "Building production assets..."
	cd frontend && npm run scss:build
	cd frontend && elm make src/Main.elm --output=public/elm.js --optimize
	@echo "Building CLI..."
	cd cli && cargo build --release
	@echo "Building Zig scanner..."
	cd backend && ./build_scanner.sh --no-test
	@echo "Building Rust detector..."
	cd backend && ./build_detector.sh --no-test
	@echo "Production build complete!"

test: ## Run all tests
	@echo "Running Perl tests..."
	cd backend && prove -l t/
	@echo "Running Zig scanner tests..."
	cd backend/zig-scripts && zig build test
	@echo "Running Rust detector tests..."
	cd backend/detector && cargo test
	@echo "Running Elm tests..."
	cd frontend && elm-test
	@echo "All tests completed!"

test-backend: ## Run only backend tests
	cd backend && prove -l t/

test-frontend: ## Run only frontend tests
	cd frontend && elm-test

start: ## Start production server and workers
	@echo "Starting production server..."
	cd backend && ./script/scantron prefork &
	@echo "Starting job workers..."
	@make start-workers
	@echo "All services started!"

stop: ## Stop production server and workers
	@echo "Stopping server..."
	@pkill -f "scantron prefork" || true
	@echo "Stopping job workers..."
	@make stop-workers
	@echo "All services stopped!"

stop-dev: ## Stop development servers
	@echo "Stopping development servers..."
	@pkill -f "scantron daemon" || true
	@lsof -ti:3000 | xargs kill -9 2>/dev/null || true
	@echo "Development servers stopped!"

start-workers: ## Start job queue workers
	@echo "Starting job queue workers..."
	@mkdir -p backend/pids backend/logs
	@for i in 1 2; do \
		cd backend && nohup ./script/scantron-worker --queues default --max-jobs 50 > logs/worker-$$i.log 2>&1 & \
		cd backend && echo $$! > pids/worker-$$i.pid; \
		cd ..; \
	done
	@echo "Workers started!"

stop-workers: ## Stop job queue workers
	@echo "Stopping job queue workers..."
	@mkdir -p backend/pids
	@for pidfile in backend/pids/worker-*.pid; do \
		if [ -f "$$pidfile" ]; then \
			kill `cat $$pidfile` 2>/dev/null || true; \
			rm -f "$$pidfile"; \
		fi; \
	done
	@pkill -f "scantron-worker" || true
	@echo "Workers stopped!"

worker-logs: ## Show worker logs
	@echo "Recent worker logs:"
	@mkdir -p backend/logs
	@tail -f backend/logs/worker-*.log 2>/dev/null || echo "No worker logs found"

clean: ## Clean build artifacts
	@echo "Cleaning build artifacts..."
	cd frontend && rm -f public/elm.js public/styles.css public/styles.css.map
	cd backend && rm -rf data/
	cd backend/lib/Scantron/Scanner/zig && rm -rf zig-out .zig-cache
	cd backend/detector && cargo clean
	cd cli && cargo clean
	@echo "Clean complete!"

format: ## Format code
	@echo "Formatting Perl code..."
	cd backend && find lib -name "*.pm" -exec perltidy -i=4 -pt=2 {} \;
	@echo "Formatting Elm code..."
	cd frontend && elm-format src/ --yes
	@echo "Code formatting complete!"

lint: ## Run linters
	@echo "Running Perl::Critic..."
	cd backend && perlcritic lib/
	@echo "Checking Elm code..."
	cd frontend && elm make src/Main.elm --output=/dev/null
	@echo "Linting complete!"

docs: ## Generate documentation
	@echo "Generating documentation..."
	@echo "README.md is the main documentation"
	@echo "API documentation available at http://localhost:3000/api/v1/ when server is running"

deploy: build ## Deploy to production
	@echo "Deploying to production..."
	@echo "Please configure your production deployment process"
	@echo "1. Copy backend/ to your production server"
	@echo "2. Install dependencies with 'cpanm --installdeps . --notest'"
	@echo "3. Copy frontend/public/ to your web server"
	@echo "4. Start with './script/scantron prefork'"

# Development helpers
watch-elm: ## Watch and recompile Elm on changes
	cd frontend && elm-live src/Main.elm --output=public/elm.js --pushstate -- --debug

watch-scss: ## Watch and recompile SCSS on changes
	cd frontend && npm run scss:watch

watch-frontend: ## Watch both Elm and SCSS files for changes
	@echo "Starting frontend watchers..."
	@make -j2 watch-elm watch-scss

setup-git-hooks: ## Setup git hooks for development
	@echo "Setting up git hooks..."
	@echo '#!/bin/sh\nmake test' > .git/hooks/pre-commit
	@chmod +x .git/hooks/pre-commit
	@echo "Git hooks installed!"

# Project info
info: ## Show project information
	@echo "Scantron - Universal Code & Configuration Scanner"
	@echo "Backend: Perl/Mojolicious"
	@echo "Frontend: Elm"
	@echo "License: MIT"
	@echo ""
	@echo "Project structure:"
	@tree -I 'node_modules|elm-stuff' . || ls -la

# CLI targets
cli-build: ## Build CLI in release mode
	@echo "Building CLI..."
	cd cli && cargo build --release
	@echo "CLI built at cli/target/release/scantron"

cli-dev: ## Build CLI in debug mode
	@echo "Building CLI (debug)..."
	cd cli && cargo build
	@echo "CLI built at cli/target/debug/scantron"

cli-install: ## Install CLI binary to system
	@echo "Installing CLI to system..."
	cd cli && cargo install --path .
	@echo "CLI installed! Use 'scantron --help' to get started"

cli-test: ## Test the CLI
	@echo "Testing CLI..."
	cd cli && cargo test

# Zig Scanner Targets
build-zig: ## Build Zig scanner module
	@echo "Building Zig scanner..."
	cd backend && ./build_scanner.sh

test-zig: ## Test Zig scanner
	@echo "Testing Zig scanner..."
	cd backend/lib/Scantron/Scanner/zig && zig build test

bench-zig: ## Benchmark Zig scanner performance
	@echo "Running Zig scanner benchmarks..."
	cd backend/lib/Scantron/Scanner/zig && zig build bench || echo "Benchmarks not implemented yet"

# Performance comparison targets
bench-scanners: ## Compare Perl vs Zig scanner performance
	@echo "Comparing scanner performance..."
	@echo "=== Perl Scanner Performance ==="
	@cd backend && time perl -Ilib -e 'use Scantron::Scanner::Engine; my $$e = Scantron::Scanner::Engine->new(profile=>{patterns=>[{name=>"test",regex=>"console\\.log"}]}, target=>{path=>"../test-codebase"}); $$e->scan;' 2>&1 | tail -1 || echo "Perl scanner test failed"
	@echo "=== Zig Scanner Performance ==="
	@cd backend && time perl test_zig_ffi.pl 2>&1 | tail -1 || echo "Zig scanner test failed"

# Rust detector targets  
build-detector: ## Build Rust detector module
	@echo "Building Rust detector..."
	cd backend && ./build_detector.sh

test-detector: ## Test Rust detector
	@echo "Testing Rust detector..."
	cd backend/detector && cargo test

# Quick development setup
quick-start: install build ## Quick setup and start
	@echo "Quick start complete!"
	@echo "Run 'make dev' to start development servers"
	@echo "Or use the CLI: ./cli/target/release/scantron --help"
