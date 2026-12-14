#!/usr/bin/env bash

set -euo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"

BUILD_DIR="$(mktemp -d)"
trap 'rm -rf "$BUILD_DIR"' EXIT

iverilog -g2012 -Wall -s tb_FMA \
    -o "$BUILD_DIR/fma_sim" \
    "$ROOT/rtl/FMA_FPU_1.v" \
    "$ROOT/testbench/tb_FMA.v"

mkdir -p "$ROOT/results"

cd "$ROOT/verification"

vvp "$BUILD_DIR/fma_sim" 2>&1 | \
    tee "$ROOT/results/verification_report.txt"
