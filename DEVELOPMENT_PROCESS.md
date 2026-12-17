# WebLibre - Processo Padronizado de Verificação, Correção e Otimização

## Visão Geral

Este documento estabelece o processo padronizado para garantir qualidade contínua, detecção precoce de problemas e otimização sistemática do código WebLibre.

---

## 1. Pipeline de Verificação Obrigatória (Pre-Commit / CI Local)

### 1.1 Execução Local (Antes de Push)

```bash
# 1. Formatação
melos format

# 2. Análise estática completa
melos exec -- dart analyze --fatal-infos

# 3. Testes unitários e widget
melos exec -- flutter test --coverage

# 4. Verificação de dependências
melos validate-dependencies

# 5. Build de verificação (debug)
flutter build apk --debug --flavor githubStable --target-platform android-arm64
```

### 1.2 Gates de Qualidade no CI

| Stage | Job | Critério de Falha |
|-------|-----|-------------------|
| **Security** | `security` | actions.lock inválido, shellcheck/actionlint errors, zizmor findings |
| **Test** | `test` | Qualquer teste falhando, cobertura < 80% (futuro) |
| **Build** | `build` (matrix) | Compilação falha, APK não gerado |

**Regra**: PR só pode ser mergeado após **todos** os jobs passarem.

---

## 2. Ciclo de Correção Padronizado

### 2.1 Classificação de Issues

| Severidade | SLA | Ação |
|------------|-----|------|
| **P0 - Blocker** | 24h | Build quebrado, security critical, data loss |
| **P1 - Crítico** | 72h | Funcionalidade principal quebrada, regression |
| **P2 - Alto** | 1 semana | Bug visível ao usuário, performance degradation |
| **P3 - Médio** | 2 semanas | Bug menor, tech debt, melhorias de DX |
| **P4 - Baixo** | Next release | Cosmético, documentação, refatoração opcional |

### 2.2 Fluxo de Correção

```
Issue Detectada
      │
      ▼
┌─────────────┐
│ Classificar │──► P0/P1: Hotfix branch + release imediato
│ Severidade  │
└─────────────┘
      │
      ▼
┌─────────────┐
│ Reproduzir  │──► Test case obrigatório (regression test)
│ + Isolar    │
└─────────────┘
      │
      ▼
┌─────────────┐
│ Fix Mínimo  │──► Single commit, mensagem convencional
│ + Test      │
└─────────────┘
      │
      ▼
┌─────────────┐
│ Code Review │──► 1 aprovação mínima, CI verde
│ + CI        │
└─────────────┘
      │
      ▼
┌─────────────┐
│ Merge +     │──► Tag se hotfix, changelog atualizado
│ Version Bump│
└─────────────┘
```

### 2.3 Convenção de Commits (Conventional Commits)

```
<tipo>(<escopo>): <descrição curta>

[corpo opcional]

[rodapé opcional]
```

**Tipos**:
- `fix`: Correção de bug
- `feat`: Nova funcionalidade
- `refactor`: Refatoração sem mudança de comportamento
- `perf`: Otimização de performance
- `docs`: Documentação
- `test`: Testes
- `chore`: Manutenção, deps, build
- `ci`: CI/CD
- `security`: Correção de segurança

**Exemplos**:
```
fix(proxy): handle connection timeout in sing-box startup
feat(search): add bang shortcuts for duckduckgo
refactor(init): split main.dart into AppBootstrap + ServiceRegistry
perf(db): add index on tab.last_accessed for faster restore
```

---

## 3. Processo de Otimização Contínua

### 3.1 Métricas Monitoradas

| Métrica | Ferramenta | Alvo | Frequência |
|---------|------------|------|------------|
| Build time (CI) | GitHub Actions | < 30 min | Por PR |
| APK size | Build artifacts | < 100 MB | Por release |
| Cold start time | Firebase Perf / local | < 3s | Semanal |
| Memory usage | DevTools / LeakCanary | < 150 MB | Semanal |
| Test coverage | `flutter test --coverage` | > 80% | Por PR |
| Analyzer issues | `dart analyze` | 0 errors, 0 warnings | Por PR |
| Dependency freshness | `dart pub outdated` | < 30 dias | Mensal |

### 3.2 Sessões de Otimização (Mensais)

**Agenda padrão (2h)**:
1. **Revisão de métricas** (15min) - Dashboards CI, performance, crashlytics
2. **Tech debt triage** (30min) - Revisar TODO/FIXME, analyzer warnings, deps outdated
3. **Deep dive** (60min) - Um tópico: startup, memory, bundle size, DB queries
4. **Action items** (15min) - Criar issues P3/P4 com owners e deadlines

### 3.3 Checklist de Otimização por Área

#### Startup Performance
- [ ] Profile `main()` com `dart:developer` Timeline
- [ ] Verificar `unawaited` sem error handling
- [ ] Lazy-load providers não-críticos
- [ ] Parallelize I/O independente no bootstrap

#### Memory
- [ ] `flutter analyze --watch` para leaks
- [ ] `ProviderScope` overrides em testes
- [ ] `ImageCache` size limits
- [ ] `StreamController` close em `dispose`

#### Bundle Size
- [ ] `--analyze-size` no build
- [ ] Tree-shaking: `--no-tree-shake-icons` apenas se necessário
- [ ] Remover assets não usados
- [ ] Split per-ABI (já configurado)

#### Database
- [ ] `EXPLAIN QUERY PLAN` em queries lentas
- [ ] Índices em colunas de filtro/join
- [ ] Drift: `explain` em DAOs complexos

---

## 4. Versionamento e Release

### 4.2 Estratégia de Versionamento (SemVer)

```
MAJOR.MINOR.PATCH[-PRERELEASE]+BUILD
```

| Componente | Quando Incrementar | Exemplo |
|------------|-------------------|---------|
| **MAJOR** | Breaking changes (API, DB schema, config) | 1.0.0 → 2.0.0 |
| **MINOR** | Nova funcionalidade backward-compatible | 1.0.0 → 1.1.0 |
| **PATCH** | Bug fix backward-compatible | 1.0.0 → 1.0.1 |
| **PRERELEASE** | Alpha/beta/rc para testes | 1.1.0-alpha.1 |
| **BUILD** | Build metadata (CI run number) | +48 |

### 4.2 Canais de Release

| Canal | Branch | Version Scheme | Trigger |
|-------|--------|----------------|---------|
| **Stable** | `main` (tags `v*`) | `X.Y.Z` | Tag push |
| **Alpha** | `main` (tags `v*-alpha*`) | `X.Y.Z-alpha.N` | Tag push |
| **Nightly** | `main` (auto) | `X.Y.Z-dev.YYYYMMDD+HASH` | Schedule/Cron |

### 4.3 Processo de Release

#### Stable Release
```bash
# 1. Preparar branch de release (opcional para hotfix)
git checkout -b release/v1.2.0 main

# 2. Atualizar versão no pubspec.yaml
# version: 1.2.0+<build_number>

# 3. Atualizar CHANGELOG.md
# - Seção "## [1.2.0] - YYYY-MM-DD"
# - Categorias: Added, Changed, Fixed, Removed, Security

# 4. Commit + Tag
git commit -am "chore(release): 1.2.0"
git tag -a v1.2.0 -m "Release 1.2.0"
git push origin release/v1.2.0 --tags

# 5. CI faz build + upload artifacts
# 6. GitHub Release manual ou auto via workflow
```

#### Alpha Release
```bash
# Mesmo processo, mas versão: 1.2.0-alpha.1+<build>
# Tag: v1.2.0-alpha.1
# CI condition: if: contains(github.ref, 'alpha')
```

#### Hotfix (em stable)
```bash
# 1. Branch da tag stable
git checkout -b hotfix/v1.2.1 v1.2.0

# 2. Fix + test
# 3. Bump PATCH version: 1.2.0 → 1.2.1
# 4. Tag: v1.2.1
# 5. Merge back to main (cherry-pick ou merge)
```

### 4.4 Build Number (Android `versionCode`)

**Estratégia**: Monotonic increasing integer
- Gerado automaticamente no CI: `github.run_number`
- Configurado no `pubspec.yaml`: `version: 0.50.0-alpha.7+48`
- Script de validação: `scripts/release/check_build_number.py`

---

## 5. Ferramentas e Automação

### 5.1 Scripts de Apoio (em `scripts/`)

| Script | Propósito |
|--------|-----------|
| `check_build_number.py` | Valida versionCode monotônico |
| `verify_artifacts.py` | Verifica integridade APK/AAB |
| `merge_l10n_arb.py` | Merge traduções ARB |
| `build_quotes_db.py` | Gera DB de citações |
| `build_sites_db.py` | Gera DB de sites populares |
| `update-assets.sh` | Download assets externos |

### 5.2 Melos Scripts Disponíveis

```bash
melos bootstrap          # Instala deps + link packages
melos build              # Gera código (build_runner, pigeon, l10n)
melos build-components   # Build JS + DBs
melos build-go-runtime   # Build Go AAR
melos test               # Executa todos os testes (NOVO)
melos format             # dart format .
melos validate-dependencies  # dependency_validator
melos update-assets      # Baixa assets externos
```

### 5.3 Adicionar `melos test` ao workspace

Em `pubspec.yaml` (raiz), adicionar à seção `melos.scripts`:

```yaml
test:
  description: Run all tests in workspace
  packageFilters:
    scope:
      - weblibre
      - flutter_mozilla_components
      - flutter_tor
      - simple_intent_receiver
      - locale_resolver
      - speech_to_text_dialog
      - flutter_singbox_proxy
  exec: flutter test --coverage
```

Example packages are excluded (they only contain boilerplate widget tests).

---

## 6. Governança e Responsabilidades

### 6.1 Roles

| Role | Responsabilidades |
|------|-------------------|
| **Release Manager** | Tag releases, changelog, coordenar hotfixes |
| **CI Guardian** | Monitorar CI, flaky tests, performance regressions |
| **Security Champion** | Dependency scanning, security advisories |
| **Performance Owner** | Métricas startup/memory/bundle, otimizações |
| **Tech Lead** | Aprovar refactors grandes, arquitetura |

### 6.2 Reuniões Recorrentes

| Reunião | Frequência | Duração | Participantes |
|---------|------------|---------|---------------|
| **Sprint Planning** | 2 semanas | 1h | Todos |
| **Tech Debt Review** | Mensal | 2h | Tech Lead + Performance Owner |
| **Release Retrospective** | Por release | 30min | Release Manager + Team |
| **Security Review** | Trimestral | 1h | Security Champion + Team |

---

## 7. Checklist de Qualidade por PR

### Obrigatório (CI falha se não passar)
- [ ] `melos format` aplicado
- [ ] `dart analyze --fatal-infos` limpo (0 errors, 0 warnings)
- [ ] `flutter test` passa (todos os packages)
- [ ] Cobertura não diminuiu (futuro: > 80%)
- [ ] `pubspec.lock` atualizado se deps mudaram
- [ ] CHANGELOG.md atualizado (se user-facing)

### Recomendado (Code Review)
- [ ] Commits seguem Conventional Commits
- [ ] Testes novos para bugs/fixes (regression)
- [ ] Documentação atualizada (README, docs/, comments)
- [ ] Sem `TODO`/`FIXME` novo sem issue vinculada
- [ ] Performance: sem regression óbvia (startup, memory)
- [ ] Segurança: sem secrets, validação de input, deps seguras

### Nice to Have
- [ ] Benchmark comparativo (se perf-related)
- [ ] Screenshots/video (se UI change)
- [ ] Migration guide (se breaking change)

---

## 8. Melhorias Futuras (Roadmap)

### Q1 2025
- [ ] Adicionar `melos test` script
- [ ] Enforçar coverage > 80% no CI
- [ ] Dashboard Grafana para métricas CI/performance
- [ ] Automated dependabot PRs com auto-merge para patch

### Q2 2025
- [ ] Nightly builds automáticos com Firebase App Distribution
- [ ] Performance regression detection no CI (comparar com main)
- [ ] Automated changelog generation from conventional commits
- [ ] SBOM generation para compliance

### Q3 2025
- [ ] Fuzzing integration (dart_fuzz)
- [ ] Contract testing para APIs internas
- [ ] Chaos engineering para proxy/Tor resilience
- [ ] Automated APK size budget enforcement

---

## 9. Referências

- [Conventional Commits](https://www.conventionalcommits.org/)
- [Semantic Versioning](https://semver.org/)
- [Flutter Performance Best Practices](https://docs.flutter.dev/perf/best-practices)
- [Dart Analyzer Rules](https://dart.dev/tools/linter-rules)
- [GitHub Actions Best Practices](https://docs.github.com/en/actions/security-guides/security-hardening-for-github-actions)

---

*Documento vivo - atualizar conforme processo evolui. Última atualização: 2026-12-17*