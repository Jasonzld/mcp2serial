#!/bin/bash
# ====================================================
# MCP2Serial Complete Benchmark Suite
# Runs all performance benchmarks and generates report
# ====================================================

set -e

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
PROJECT_ROOT="$(dirname "$SCRIPT_DIR")"
RESULTS_DIR="$PROJECT_ROOT/benchmark_results"
TIMESTAMP=$(date +%Y%m%d_%H%M%S)

cd "$PROJECT_ROOT"

echo ""
echo "╔════════════════════════════════════════════════════════════╗"
echo "║                                                            ║"
echo "║           MCP2Serial Benchmark Suite v1.0                 ║"
echo "║                                                            ║"
echo "╚════════════════════════════════════════════════════════════╝"
echo ""

# Create results directory
mkdir -p "$RESULTS_DIR"

# Check if Rust binary exists
if [ ! -f "./target/release/mcp2serial-rs" ]; then
    echo "⚠️  Rust binary not found. Building..."
    cargo build --release
    echo "✅ Build completed"
    echo ""
fi

# Create result file
RESULT_FILE="$RESULTS_DIR/benchmark_${TIMESTAMP}.txt"

{
    echo "MCP2Serial Benchmark Results"
    echo "============================"
    echo ""
    echo "Date: $(date)"
    echo "System: $(uname -a)"
    echo "CPU: $(grep "model name" /proc/cpuinfo | head -1 | cut -d: -f2 | xargs)"
    echo "Memory: $(free -h | grep Mem | awk '{print $2}')"
    echo "Rust Version: $(rustc --version)"
    echo "Python Version: $(python3 --version 2>/dev/null || echo 'Not installed')"
    echo ""
    echo "============================"
    echo ""
} > "$RESULT_FILE"

# Run benchmarks
echo "📊 Running benchmarks..."
echo ""

# 1. Startup time benchmark
echo "🚀 [1/2] Testing startup time..."
if [ -f "$SCRIPT_DIR/benchmark_startup.sh" ]; then
    bash "$SCRIPT_DIR/benchmark_startup.sh" | tee -a "$RESULT_FILE"
else
    echo "⚠️  benchmark_startup.sh not found, skipping"
fi
echo ""

# 2. Memory usage benchmark
echo "💾 [2/2] Testing memory usage..."
if [ -f "$SCRIPT_DIR/benchmark_memory.sh" ]; then
    bash "$SCRIPT_DIR/benchmark_memory.sh" | tee -a "$RESULT_FILE"
else
    echo "⚠️  benchmark_memory.sh not found, skipping"
fi
echo ""

# Generate summary
echo "═══════════════════════════════════════════════════════════"
echo ""
echo "✅ All benchmarks completed!"
echo ""
echo "📁 Results saved to: $RESULT_FILE"
echo ""

# Display quick summary
if grep -q "Speedup" "$RESULT_FILE"; then
    echo "Quick Summary:"
    echo "─────────────────────────────────────────────────────────"
    grep -A 3 "Comparison:" "$RESULT_FILE" | tail -3 || true
    echo "─────────────────────────────────────────────────────────"
    echo ""
fi

# Check if Python version is available
if ! command -v python3 &> /dev/null || ! python3 -c "import mcp2serial" 2>/dev/null; then
    echo ""
    echo "ℹ️  Note: Python version not found. Install it to run comparison benchmarks:"
    echo "   pip install mcp2serial"
    echo ""
fi

# Offer to view results
echo ""
read -p "📖 View full results now? (y/n) " -n 1 -r
echo
if [[ $REPLY =~ ^[Yy]$ ]]; then
    less "$RESULT_FILE"
fi

echo ""
echo "╔════════════════════════════════════════════════════════════╗"
echo "║                                                            ║"
echo "║                  Benchmark Complete! 🎉                   ║"
echo "║                                                            ║"
echo "╚════════════════════════════════════════════════════════════╝"
echo ""
