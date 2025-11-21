#!/bin/bash
# ====================================================
# MCP2Serial Startup Time Benchmark
# Tests program startup time for Python vs Rust versions
# ====================================================

set -e

ITERATIONS=50
RUST_BIN="./target/release/mcp2serial-rs"

echo "════════════════════════════════════════════════════════════"
echo "  MCP2Serial Startup Time Benchmark"
echo "════════════════════════════════════════════════════════════"
echo ""

# Check if Rust binary exists
if [ ! -f "$RUST_BIN" ]; then
    echo "Error: Rust binary not found at $RUST_BIN"
    echo "Please run: cargo build --release"
    exit 1
fi

# Warm up
echo "Warming up..."
for i in {1..5}; do
    $RUST_BIN --version > /dev/null 2>&1
done

echo ""
echo "Testing Rust version (${ITERATIONS} iterations)..."
echo "─────────────────────────────────────────────────────────────"

RUST_TIMES=()
RUST_TOTAL=0

for i in $(seq 1 $ITERATIONS); do
    START=$(date +%s%N)
    $RUST_BIN --version > /dev/null 2>&1
    END=$(date +%s%N)

    TIME_MS=$((($END - $START) / 1000000))
    RUST_TIMES+=($TIME_MS)
    RUST_TOTAL=$(($RUST_TOTAL + $TIME_MS))

    printf "\rIteration %3d/%d: %3dms" $i $ITERATIONS $TIME_MS
done

echo ""
echo ""

# Calculate statistics
RUST_AVG=$(echo "scale=2; $RUST_TOTAL / $ITERATIONS" | bc)

# Sort times for percentile calculation
IFS=$'\n' SORTED_TIMES=($(sort -n <<<"${RUST_TIMES[*]}"))
unset IFS

RUST_MIN=${SORTED_TIMES[0]}
RUST_MAX=${SORTED_TIMES[-1]}
RUST_P50=${SORTED_TIMES[$((ITERATIONS / 2))]}
RUST_P95=${SORTED_TIMES[$((ITERATIONS * 95 / 100))]}
RUST_P99=${SORTED_TIMES[$((ITERATIONS * 99 / 100))]}

# Display results
echo "Results:"
echo "─────────────────────────────────────────────────────────────"
printf "  Average:     %7.2fms\n" $RUST_AVG
printf "  Minimum:     %7dms\n" $RUST_MIN
printf "  Maximum:     %7dms\n" $RUST_MAX
printf "  P50 (median):%7dms\n" $RUST_P50
printf "  P95:         %7dms\n" $RUST_P95
printf "  P99:         %7dms\n" $RUST_P99
echo ""

# Compare with Python if available
if command -v python3 &> /dev/null && python3 -c "import mcp2serial" 2>/dev/null; then
    echo "Testing Python version for comparison..."
    echo "─────────────────────────────────────────────────────────────"

    PYTHON_TIMES=()
    PYTHON_TOTAL=0

    for i in $(seq 1 $ITERATIONS); do
        START=$(date +%s%N)
        python3 -m mcp2serial --version > /dev/null 2>&1
        END=$(date +%s%N)

        TIME_MS=$((($END - $START) / 1000000))
        PYTHON_TIMES+=($TIME_MS)
        PYTHON_TOTAL=$(($PYTHON_TOTAL + $TIME_MS))

        printf "\rIteration %3d/%d: %3dms" $i $ITERATIONS $TIME_MS
    done

    echo ""
    echo ""

    PYTHON_AVG=$(echo "scale=2; $PYTHON_TOTAL / $ITERATIONS" | bc)
    SPEEDUP=$(echo "scale=2; $PYTHON_AVG / $RUST_AVG" | bc)

    echo "Python Results:"
    echo "─────────────────────────────────────────────────────────────"
    printf "  Average:     %7.2fms\n" $PYTHON_AVG
    echo ""

    echo "Comparison:"
    echo "─────────────────────────────────────────────────────────────"
    printf "  Python:      %7.2fms\n" $PYTHON_AVG
    printf "  Rust:        %7.2fms\n" $RUST_AVG
    printf "  Speedup:     %7.2fx faster 🚀\n" $SPEEDUP
    echo ""
else
    echo "Note: Python version not found, skipping comparison"
    echo ""
fi

echo "════════════════════════════════════════════════════════════"
echo "✅ Benchmark completed!"
echo "════════════════════════════════════════════════════════════"
