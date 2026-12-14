#!/usr/bin/env bash

set -euo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"

BUILD_DIR="$(mktemp -d)"
trap 'rm -rf "$BUILD_DIR"' EXIT

iverilog -g2012 -Wall \
    -o "$BUILD_DIR/sqrt_sim" \
    "$ROOT/rtl/FPSR_fpu.v" \
    "$ROOT/testbench/tb_FPSR_fpu.v"

mkdir -p "$ROOT/results"

cd "$ROOT/verification"

vvp "$BUILD_DIR/sqrt_sim" "$@" 2>&1 | \
    tee "$ROOT/results/verification_report.txt"
