#!/usr/bin/env bash

set -euo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"

echo "======================================"
echo " FP32 FUSED MULTIPLY-ADD VERIFICATION"
echo "======================================"

"$ROOT/FMA/run_verification.sh"

echo
echo "======================================"
echo " FP32 SQUARE ROOT VERIFICATION"
echo "======================================"

"$ROOT/Square_Root/run_verification.sh"

echo
echo "======================================"
echo " VERIFICATION RUNS COMPLETED"
echo " Check individual reports for results"
echo "======================================"
