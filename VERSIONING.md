# WebLibre - Estratégia de Versionamento

## Visão Geral

Este documento define a estratégia oficial de versionamento do WebLibre, baseada em **Semantic Versioning 2.0.0 (SemVer)** com adaptações para distribuição móvel (Android `versionCode`/`versionName`).

---

## Formato da Versão

```
MAJOR.MINOR.PATCH[-PRERELEASE][+BUILD]
```

### Componentes

| Componente | Formato | Obrigatório | Descrição |
|------------|---------|-------------|-----------|
| **MAJOR** | Integer ≥ 0 | Sim | Mudanças incompatíveis (breaking changes) |
| **MINOR** | Integer ≥ 0 | Sim | Funcionalidades backward-compatible |
| **PATCH** | Integer ≥ 0 | Sim | Correções de bug backward-compatible |
| **PRERELEASE** | Alphanum + `.` + `-` | Não | Identificadores de pré-release (alpha, beta, rc) |
| **BUILD** | Alphanum + `.` + `-` | Não | Metadados de build (CI run number, commit hash) |

### Exemplos

| Versão | Tipo | Descrição |
|--------|------|-----------|
| `1.0.0` | Stable | Primeira versão estável |
| `1.1.0` | Stable | Nova funcionalidade (ex: novo motor de busca) |
| `1.1.1` | Stable | Bug fix (ex: crash no proxy) |
| `1.2.0-alpha.1` | Alpha | Primeira alpha da próxima minor |
| `1.2.0-beta.2` | Beta | Segunda beta, feature-complete |
| `1.2.0-rc.1` | RC | Release candidate |
| `1.2.0` | Stable | Release final |
| `1.2.1` | Hotfix | Patch na stable |
| `0.50.0-alpha.7+48` | Alpha atual | Versão atual do projeto |

---

## Regras de Incremento

### MAJOR (X.0.0)
**Quando**: Mudanças que quebram compatibilidade
- Remoção/alteração de API pública (Dart/Kotlin/Swift)
- Mudança de schema de banco de dados (Drift) sem migração automática
- Mudança de formato de configuração/preferências
- Remoção de funcionalidade
- Mudança de versão mínima do SDK (Flutter, Android, iOS)
- Mudança de licença

### MINOR (X.Y.0)
**Quando**: Nova funcionalidade backward-compatible
- Nova feature completa (ex: "Sync", "Web Push", "Containers")
- Nova API pública (adição, não remoção)
- Novo setting/preferência
- Novo motor de busca, provedor de proxy
- Suporte a nova plataforma (ex: Desktop, iOS)
- Melhoria significativa de UX sem breaking change

### PATCH (X.Y.Z)
**Quando**: Correção de bug backward-compatible
- Crash fix
- Memory leak fix
- Performance regression fix
- Security patch (CVE)
- Tradução/string fix
- Build/config fix
- Dependency update (patch version)

### PRERELEASE
**Formato**: `-<identifier>.<number>`
- `alpha.N` - Desenvolvimento ativo, instável, APIs podem mudar
- `beta.N` - Feature-complete, testes de integração, APIs estáveis
- `rc.N` - Release candidate, apenas bug fixes críticos

**Progressão**: `alpha.1` → `alpha.2` → ... → `beta.1` → `beta.2` → ... → `rc.1` → `rc.2` → ... → `stable`

### BUILD (Metadados)
**Formato**: `+<metadata>`
- CI: `+<run_number>` (ex: `+48`)
- Local: `+<timestamp>.<short_hash>` (ex: `+20261217.abc1234`)
- **Não afeta precedência** - apenas metadados

---

## Canais de Distribuição

### 1. Stable (GitHub Releases / F-Droid / Play Store)
- **Branch**: `main` (tags `vX.Y.Z`)
- **Version**: `X.Y.Z+<build>`
- **Criteria**: RC validado, sem bugs críticos conhecidos
- **Frequência**: ~mensal ou sob demanda

### 2. Alpha (GitHub Releases / Nightly)
- **Branch**: `main` (tags `vX.Y.Z-alpha.N`)
- **Version**: `X.Y.Z-alpha.N+<build>`
- **Criteria**: Main branch passing CI, novas features para teste
- **Frequência**: Semanal ou a cada merge significativo

### 3. Internal/Nightly (CI Artifacts apenas)
- **Branch**: `main` (qualquer commit)
- **Version**: `X.Y.Z-dev.YYYYMMDD+<hash>`
- **Criteria**: CI verde
- **Frequência**: Diária (scheduled workflow)

---

## VersionCode (Android)

### Estratégia: Inteiro Monotônico Crescente

```
versionCode = BUILD_NUMBER (github.run_number)
```

**Vantagens**:
- Garante `versionCode` sempre crescente (requisito Play Store)
- Rastreabilidade direta ao CI run
- Simples, sem colisões

### Configuração no `pubspec.yaml`

```yaml
version: 0.50.0-alpha.7+48
#                    └── versionCode (build number)
```

### Validação Automatizada

Script: `scripts/release/check_build_number.py`

```python
# Verifica:
# 1. versionCode > último release (GitHub Releases API)
# 2. versionCode == github.run_number (no CI)
# 3. Formato SemVer válido
```

---

## Changelog

### Formato: Keep a Changelog

```markdown
# Changelog

## [1.2.0] - 2026-01-15
### Added
- Nova funcionalidade X (#123)

### Changed
- Comportamento Y melhorado (#456)

### Fixed
- Crash no proxy (#789)
- Memory leak na tab restoration (#101)

### Security
- Atualização dependência vulnerável (#202)

## [1.1.1] - 2026-01-10
### Fixed
- Hotfix: crash ao abrir link externo (#303)
```

### Categorias Obrigatórias
- `Added` - Novas funcionalidades
- `Changed` - Mudanças em funcionalidades existentes
- `Deprecated` - Funcionalidades marcadas para remoção
- `Removed` - Funcionalidades removidas
- `Fixed` - Correções de bugs
- `Security` - Correções de segurança

### Geração Automatizada (Futuro)
- Usar `conventional-changelog` a partir de commits Conventional Commits
- Script: `scripts/release/generate_changelog.py`

---

## Processo de Release

### Release Stable

```bash
# 1. Preparar (main branch, CI verde)
git checkout main && git pull

# 2. Determinar versão
#   - Patch: 1.2.0 → 1.2.1
#   - Minor: 1.2.0 → 1.3.0
#   - Major: 1.2.0 → 2.0.0

# 3. Atualizar pubspec.yaml
version: 1.3.0+<next_build_number>

# 4. Atualizar CHANGELOG.md
#   Adicionar seção ## [1.3.0] - YYYY-MM-DD

# 5. Commit
git commit -am "chore(release): 1.3.0"

# 6. Tag anotada
git tag -a v1.3.0 -m "Release 1.3.0

Changelog: https://github.com/weblibre/weblibre/blob/main/CHANGELOG.md#130---2026-01-15"

# 7. Push + Tags
git push origin main --tags

# 8. CI faz build + upload artifacts
# 9. GitHub Release: criar a partir da tag, anexar APKs/AAB
```

### Release Alpha

```bash
# Mesmo processo, mas:
version: 1.3.0-alpha.1+<build>
git tag -a v1.3.0-alpha.1 -m "Alpha 1 for 1.3.0"
# CI condition: if: contains(github.ref, 'alpha')
```

### Hotfix (em Stable)

```bash
# 1. Branch da tag stable
git checkout -b hotfix/v1.2.1 v1.2.0

# 2. Fix + test
# 3. Bump PATCH: 1.2.0 → 1.2.1
# 4. Tag: v1.2.1
# 5. Push tag
# 6. Merge/cherry-pick para main
git checkout main && git merge hotfix/v1.2.1
```

---

## Versionamento de Packages Internos

Packages no workspace (`packages/*`) seguem **versionamento sincronizado** com o app principal:
- Mesmo `version` no `pubspec.yaml` do package
- Publicados juntos (se publicados)
- Não versionados independentemente

**Exceção**: Packages publicados independentemente no pub.dev (nenhum atualmente).

---

## Dependências

### Política de Atualização

| Tipo | Frequência | Processo |
|------|------------|----------|
| **Patch** | Contínua (Dependabot) | Auto-merge se CI verde |
| **Minor** | Semanal | PR manual, review + test |
| **Major** | Planejado | Issue + branch + migration guide |

### Pinning Strategy

- **Diretas**: `^1.2.3` (permite patch/minor)
- **Git deps**: Sempre `ref: <commit-hash>` ou tag estável
- **Overrides**: Em `dependency_overrides` apenas para fixes urgentes

### Lockfiles
- `pubspec.lock` **comitado** em todos os packages
- `melos bootstrap` usa `--enforce-lockfile`

---

## Referências

- [Semantic Versioning 2.0.0](https://semver.org/)
- [Keep a Changelog](https://keepachangelog.com/)
- [Conventional Commits](https://www.conventionalcommits.org/)
- [Flutter Versioning](https://docs.flutter.dev/release/versioning)
- [Android Versioning](https://developer.android.com/studio/publish/versioning)

---

*Última atualização: 2026-12-17*