#!/usr/bin/env bash
# ==============================================================================
# TFTI Regression Prevention Test Suite Runner
# ==============================================================================
# Runs static analysis, Flutter tests, and Cloud Functions tests to safeguard
# TFTI's golden state against regressions across Web, Android, and iOS.
# ==============================================================================

set -euo pipefail

# Detect Flutter path (allow override via FLUTTER_BIN)
if [ -n "${FLUTTER_BIN:-}" ] && [ -x "$FLUTTER_BIN" ]; then
  FLUTTER_CMD="$FLUTTER_BIN"
elif command -v flutter >/dev/null 2>&1; then
  FLUTTER_CMD="flutter"
else
  echo "❌ Error: Flutter CLI not found in PATH. Set FLUTTER_BIN or add flutter to PATH."
  exit 1
fi

echo "=================================================="
echo "🛡️  Running TFTI Golden State Regression Checks..."
echo "=================================================="

# 1. Static Analysis (strict: fail on any warning, error, or info)
echo ""
echo "🔍 Step 1: Running Flutter static analysis..."
"$FLUTTER_CMD" analyze

# 2. Flutter Test Suite
echo ""
echo "🧪 Step 2: Running Flutter automated test suite..."
"$FLUTTER_CMD" test

# 3. Cloud Functions Syntax & Unit Tests
echo ""
echo "☁️  Step 3: Running Cloud Functions checks & tests..."
npm --prefix functions run lint
npm --prefix functions test

echo ""
echo "=================================================="
echo "✅ All regression prevention checks passed!"
echo "=================================================="
