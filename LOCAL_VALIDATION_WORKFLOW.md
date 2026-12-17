# WebLibre - Workflow de Validação Local (Pre-Push)

## Objetivo
Eliminar ciclos de "push → CI falha → fix → push" validando **localmente** antes de commitar.

---

## Checklist Obrigatório Antes de `git push`

### 1. Formatação e Análise Estática
```bash
# Formata todo o workspace
melos format

# Análise estrita (zero errors, zero warnings)
melos exec -- dart analyze --fatal-infos

# Verifica dependências
melos validate-dependencies
```

### 2. Testes Completos
```bash
# Todos os testes Dart com cobertura
melos exec -- flutter test --coverage

# Testes Android (requer setup local)
cd apps/weblibre/android
./gradlew --continue \
  :flutter_mozilla_components:testDebugUnitTest \
  :flutter_singbox_proxy:testDebugUnitTest \
  :simple_intent_receiver:testDebugUnitTest \
  :app:testGithubStableDebugUnitTest
```

### 3. Validação de Workflow YAML
```bash
# Sintaxe YAML
python3 -c "import yaml; yaml.safe_load(open('.github/workflows/ci.yml'))"

# actionlint (lint de workflows)
go install github.com/rhysd/actionlint/cmd/actionlint@latest
actionlint -color

# shellcheck nos scripts
shellcheck -x scripts/release/*.sh
find scripts native -name '*.sh' -print0 | xargs -0 shellcheck -S error -x
```

### 4. Actions Lock (Supply Chain)
```bash
# Verifica lockfile localmente (sem network para CI)
gh actions-lock --verify-local

# Ou verifica completo (com network)
gh actions-lock --verify --ignore-local-actions
```

### 5. Zizmor Security Scan Local
```bash
# Executa zizmor localmente (requer Docker)
docker run --rm -v $(pwd):/workspace zizmorcore/zizmor:latest \
  --collect all --persona auditor /workspace/.github/workflows
```

---

## Script Automatizado: `scripts/pre_push_check.sh`

```bash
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
```

---

## Git Hook (Opcional)

```bash
# .git/hooks/pre-push
#!/usr/bin/env bash
exec ./scripts/pre_push_check.sh
chmod +x .git/hooks/pre-push
```

---

## Validação de Mudanças Específicas

### Workflow YAML (.github/workflows/*.yml)
```bash
# 1. YAML válido
python3 -c "import yaml; yaml.safe_load(open('file.yml'))"

# 2. actionlint
actionlint file.yml

# 3. gh actions-lock --verify-local
# 4. Test matrix conditions com dry-run mental
```

### Composite Action (.github/actions/*/action.yml)
```bash
# 1. YAML válido
python3 -c "import yaml; yaml.safe_load(open('action.yml'))"

# 2. Todos os uses: com hash pin + version comment
# Ex: uses: actions/cache@0057852bfaa89a56745cba8c7296529d2fc39830 # v4.3.0

# 3. Sem GITHUB_PATH/GITHUB_ENV writes - usar env:/export
```

### Dart Code
```bash
# 1. dart format .
# 2. dart analyze --fatal-infos
# 3. flutter test
# 4. Sem TODO/FIXME sem issue vinculada
```

---

## Fluxo Recomendado

```
┌─────────────────────┐
│  Fazer alterações   │
└─────────┬───────────┘
          │
          ▼
┌─────────────────────┐
│  ./scripts/pre_push_check.sh  │
└─────────┬───────────┘
          │
    ┌─────┴─────┐
    │ PASS?     │
    └─────┬─────┘
          │
    ┌─────┴─────┐
    │ YES  NO   │
    ▼           ▼
git push   Fix errors
             │
             └──────────►
```

---

## CI Gate Checklist (Para Revisão de PR)

| Gate | Job | Critério |
|------|-----|----------|
| Security | `security` | actions.lock, actionlint, shellcheck, zizmor (annotations=false) |
| Test | `test` | `flutter test --coverage` + Android unit tests |
| Build | `build-stable`/`build-alpha` | 12 APKs gerados |
| Build | `build-bundle-play` | AAB gerado |

**Regra**: PR só merge após **todos** gates verdes.

---

## Comandos Úteis Rápidos

```bash
# Ver status do CI sem push
gh run list --limit 3

# Ver logs de falha
gh run view <RUN_ID> --log | grep -A 30 "FAILED_STEP"

# Re-run job específico
gh run rerun <RUN_ID> --job <JOB_ID>

# Validar lockfile sem network
gh actions-lock --verify-local

# Lint workflow apenas
actionlint .github/workflows/ci.yml

# Analyze apenas app
dart analyze apps/weblibre --fatal-infos
```

---

## Métricas de Sucesso

- **Zero** falhas de CI por sintaxe/lockfile/lint
- **< 3** pushes por feature (1 feature, 1 fix, 1 merge)
- **100%** validações locais passando antes de push
- **Tempo médio** pre-push check: < 5 min

---

*Use este workflow consistentemente. Atualize `scripts/pre_push_check.sh` quando novas validações forem necessárias.*