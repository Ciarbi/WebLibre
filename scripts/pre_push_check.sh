#!/usr/bin/env bash
# scripts/pre_push_check.sh - Executa todas as validações pre-push
# Uso: ./scripts/pre_push_check.sh

set -euo pipefail

RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
NC='\033[0m'

log() { echo -e "${GREEN}[✓]${NC} $*"; }
warn() { echo -e "${YELLOW}[!]${NC} $*"; }
error() { echo -e "${RED}[✗]${NC} $*"; }

FAILED=0

run_check() {
    local name="$1"
    shift
    echo -e "\n=== $name ==="
    if "$@"; then
        log "$name passed"
    else
        error "$name FAILED"
        FAILED=1
    fi
}

# 1. Format
run_check "Format" melos format

# 2. Analyze
run_check "Analyze" melos exec -- dart analyze --fatal-infos

# 3. Dependencies
run_check "Validate Deps" melos validate-dependencies

# 4. Tests
run_check "Flutter Tests" melos exec -- flutter test --coverage

# 5. YAML syntax
run_check "CI YAML Syntax" python3 -c "import yaml; yaml.safe_load(open('.github/workflows/ci.yml'))"
run_check "Action YAML Syntax" python3 -c "import yaml; yaml.safe_load(open('.github/actions/setup-build-env/action.yml'))"

# 6. actionlint (if installed)
if command -v actionlint >/dev/null; then
    run_check "Actionlint" actionlint -color
else
    warn "actionlint not installed (go install github.com/rhysd/actionlint/cmd/actionlint@latest)"
fi

# 7. shellcheck (if installed)
if command -v shellcheck >/dev/null; then
    run_check "Shellcheck Release" shellcheck -x scripts/release/*.sh
    run_check "Shellcheck All" find scripts native -name '*.sh' -print0 | xargs -0 shellcheck -S error -x
else
    warn "shellcheck not installed"
fi

# 8. actions.lock verify-local (no network)
if command -v gh >/dev/null; then
    run_check "Actions Lock Verify-Local" gh actions-lock --verify-local
else
    warn "gh CLI not installed"
fi

# 9. Check for common issues
run_check "No 'on:' unquoted" bash -c "! grep -q '^on:' .github/workflows/ci.yml || (echo 'ERROR: on: must be quoted as \"on\":' && exit 1)"
run_check "No \$/ local refs in workflow" bash -c "! grep -q 'uses: \$/' .github/workflows/ci.yml || (echo 'ERROR: Use ./.github/actions/... format' && exit 1)"
run_check "Action pins have version comments" bash -c "
    if grep -q 'uses:.*@[a-f0-9]\{40\}' .github/actions/setup-build-env/action.yml; then
        if ! grep -B1 'uses:.*@[a-f0-9]\{40\}' .github/actions/setup-build-env/action.yml | grep -q '# '; then
            echo 'ERROR: Hash pins need version comments (# vX.Y.Z)'
            exit 1
        fi
    fi
"

echo -e "\n=== RESULT ==="
if [ $FAILED -eq 0 ]; then
    log "ALL CHECKS PASSED - Safe to push"
    exit 0
else
    error "SOME CHECKS FAILED - Fix before pushing"
    exit 1
fi