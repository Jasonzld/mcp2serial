#!/bin/bash
# ====================================================
# MCP2Serial Memory Usage Benchmark
# Measures memory footprint for Python vs Rust versions
# ====================================================

set -e

RUST_BIN="./target/release/mcp2serial-rs"
DURATION=10

echo "════════════════════════════════════════════════════════════"
echo "  MCP2Serial Memory Usage Benchmark"
echo "════════════════════════════════════════════════════════════"
echo ""

# Check if Rust binary exists
if [ ! -f "$RUST_BIN" ]; then
    echo "Error: Rust binary not found at $RUST_BIN"
    echo "Please run: cargo build --release"
    exit 1
fi

# Function to measure memory
measure_memory() {
    local pid=$1
    local samples=10
    local total=0

    for i in $(seq 1 $samples); do
        if ps -p $pid > /dev/null 2>&1; then
            mem=$(ps -o rss= -p $pid 2>/dev/null || echo "0")
            total=$((total + mem))
            sleep 1
        else
            echo "Process terminated"
            return 1
        fi
    done

    echo $((total / samples))
}

echo "Testing Rust version..."
echo "─────────────────────────────────────────────────────────────"

# Start Rust version in LOOP_BACK mode
$RUST_BIN --config default > /tmp/rust_output.log 2>&1 &
RUST_PID=$!

if ! ps -p $RUST_PID > /dev/null; then
    echo "Error: Failed to start Rust version"
    exit 1
fi

echo "  PID: $RUST_PID"
sleep 2

# Measure memory
echo -n "  Measuring memory usage"
RUST_MEM_KB=$(measure_memory $RUST_PID)
RUST_MEM_MB=$(echo "scale=2; $RUST_MEM_KB / 1024" | bc)

# Cleanup
kill $RUST_PID 2>/dev/null || true
wait $RUST_PID 2>/dev/null || true

echo ""
printf "  Memory usage: %7.2f MB (RSS)\n" $RUST_MEM_MB
echo ""

# Test Python version if available
if command -v python3 &> /dev/null && python3 -c "import mcp2serial" 2>/dev/null; then
    echo "Testing Python version..."
    echo "─────────────────────────────────────────────────────────────"

    python3 -m mcp2serial --config default > /tmp/python_output.log 2>&1 &
    PYTHON_PID=$!

    if ! ps -p $PYTHON_PID > /dev/null; then
        echo "Error: Failed to start Python version"
    else
        echo "  PID: $PYTHON_PID"
        sleep 2

        echo -n "  Measuring memory usage"
        PYTHON_MEM_KB=$(measure_memory $PYTHON_PID)
        PYTHON_MEM_MB=$(echo "scale=2; $PYTHON_MEM_KB / 1024" | bc)

        kill $PYTHON_PID 2>/dev/null || true
        wait $PYTHON_PID 2>/dev/null || true

        echo ""
        printf "  Memory usage: %7.2f MB (RSS)\n" $PYTHON_MEM_MB
        echo ""

        # Calculate improvement
        REDUCTION=$(echo "scale=2; (1 - $RUST_MEM_MB / $PYTHON_MEM_MB) * 100" | bc)
        RATIO=$(echo "scale=2; $PYTHON_MEM_MB / $RUST_MEM_MB" | bc)

        echo "Comparison:"
        echo "─────────────────────────────────────────────────────────────"
        printf "  Python:      %7.2f MB\n" $PYTHON_MEM_MB
        printf "  Rust:        %7.2f MB\n" $RUST_MEM_MB
        printf "  Reduction:   %7.2f%% 📉\n" $REDUCTION
        printf "  Ratio:       %7.2fx smaller\n" $RATIO
        echo ""
    fi
else
    echo "Note: Python version not found, skipping comparison"
    echo ""
fi

echo "════════════════════════════════════════════════════════════"
echo "✅ Benchmark completed!"
echo "════════════════════════════════════════════════════════════"

# Cleanup
rm -f /tmp/rust_output.log /tmp/python_output.log
