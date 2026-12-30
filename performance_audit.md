# WebLibre - Performance & Quality Audit

## Project Overview

**Weblibre** is a Flutter-based web browser application (monorepo) using Riverpod for state management, Drift for local SQLite databases, and the GeckoView FFI layer for the Gecko engine. The project is approximately 1700 Dart files across multiple packages and features.

---

## 1. Potential Bugs & Issues

### 1.1. Riverpod Service Activation
**Location:** `lib/main.dart` (lines 130-141)

The `_activateService` function uses `ref.listenManual` with an empty callback to keep service providers reactive. This pattern is documented but can be error-prone:
- If a service's internal `watch`/`listen` subscriptions fail, nothing catches it
- The service silently stops updating
- **Risk:** Data inconsistency between Dart and native layers

**Suggestion:** Add error handling or a dedicated `onError` callback to detect service failures early.

### 1.2. Debouncer Flush on Error
**Location:** `lib/utils/debouncer.dart` (line 48)

The `flush()` method catches errors from `_fire()` but silently ignores them. If the debouncer is in a critical path (e.g., form submission, navigation), a silent error could lead to unexpected behavior.

**Suggestion:** Consider logging the error or re-throwing it in some cases.

### 1.3. LRU Cache `clear()` Method
**Location:** `lib/utils/lru_cache.dart` (lines 93-100)

The `clear()` method iterates over `values` and calls `onEvict` for each entry. If `onEvict` is slow (e.g., network I/O, complex computation), the cache clear becomes a bottleneck.

**Suggestion:** Consider batching eviction callbacks or using a separate thread for eviction.

### 1.4. Unawaited Operations in Main
**Location:** `lib/main.dart` (lines 803-870)

Multiple `unawaited()` calls are used for background tasks:
- Tor proxy startup (line 854)
- Proxy autostart (line 858)
- Proxy demand (line 865)
- Brokered launch claim (line 870)

**Issue:** If one of these tasks throws an exception, it won't be caught in the main flow. Also, long-running operations can block the event loop if the task is too slow.

**Suggestion:** Add timeouts to all `unawaited` operations and ensure they have proper error handling.

### 1.5. Database Function Error Handling
**Location:** `lib/data/database/functions/lexo_rank_functions.dart` (lines 49, 55)

`lexo_rank_reorder_after` and `lexo_rank_reorder_before` throw `Exception('Tab not found')` when the first argument is null. This is caught in UI code (e.g., toolbar button editor) but could propagate if not handled properly.

**Suggestion:** Use a more specific custom exception type.

### 1.6. Icon Data Converter Edge Case
**Location:** `lib/data/database/converters/icon_data.dart` (line 57)

The `fromJson` method throws `FormatException` if neither `name` nor `codePoint` is found. This could happen if the icon data is malformed.

**Suggestion:** Add better error context and consider a more graceful fallback.

### 1.7. Missing Null Safety in Some Paths

Several files use `non-nullable` types where nullable values might be returned by external APIs or databases. This can lead to null pointer exceptions in production.

**Suggestion:** Add proper null checks or use `?` where appropriate.

### 1.8. Mixed Exception Types

The codebase uses a mix of `Exception`, `FormatException`, `ArgumentError`, `StateError`, and custom exceptions. This inconsistency makes it harder to catch and handle errors uniformly.

**Suggestion:** Define a clear hierarchy of custom exceptions (e.g., `WebLibreException` base class) and use appropriate derived types.

---

## 2. Performance Optimization Opportunities

### 2.1. Database Function Optimization

**`generate_content_hash` function** (`lib/data/database/functions/url_functions.dart:54-68`)
- Uses a `BytesBuilder` and iterates over argument parts
- **Opportunity:** Could use `const` functions and pre-compile the builder

**`url_canonical` / `url_host` / `url_path` functions**
- Call external `canonicalizeUrl` for every argument
- **Opportunity:** Cache results or batch canonicalize multiple URLs at once

### 2.2. UI Re-rendering Optimization

**`_MainWidget` in `lib/main.dart`**
- Multiple `ref.watch()` calls for providers
- **Issue:** Each watch triggers a rebuild, even for independent providers
- **Suggestion:** Use `ProviderListenable` wrapper to group related providers

### 2.3. List Operations in UI

**`OrderedLayout` utilities** (`lib/utils/ordered_layout.dart`)
- Multiple `for (final entry in entries)` loops
- **Opportunity:** Use `ListView.builder` with `itemIndex` instead of building full list at once

### 2.4. Debouncer in Fast Path

The debouncer is used in user input scenarios (search, form validation). Consider:
- Using `const` values for debounce duration
- Caching debounced results
- Avoiding debouncer creation in hot path

### 2.5. LRU Cache for Frequent Lookups

**`LRUCache` usage in `lib/utils/lru_cache.dart`**
- The `get()` method temporarily removes and re-inserts the key
- **Issue:** This O(n) operation in LinkedHashMap could be slow for large caches
- **Suggestion:** Consider using a `TreeMap` with a separate `LruMap` for ordering, or implement a custom `OrderedMap`

### 2.6. Parallel Loading

Many data sources (history, bookmarks, settings) are loaded sequentially. Consider:
- Using `Future.wait()` to load independent data in parallel
- Caching intermediate results
- Using `StreamController` for incremental updates

### 2.7. Image/Asset Loading

**Image extraction** (`lib/utils/markdown/image_extractor.dart`)
- Processes markdown with image patterns
- **Opportunity:** Use `const` patterns and avoid regex compilation on every render

### 2.8. String/Text Processing

**Text highlighting** (`lib/utils/text_highlight.dart`)
- String matching and replacement
- **Opportunity:** Use `TextSpan` with `TextSpan.fromSpanString()` for better performance

---

## 3. Refactoring Opportunities

### 3.1. Extract Common Patterns

**`OrderedLayout` utilities** (`lib/utils/ordered_layout.dart`)
- Contains multiple helper functions (`defaultKey`, `toJson`, `tryFromJson`)
- **Suggestion:** Extract into a dedicated `OrderedLayout` class or library

**`TextHighlight` utilities** (`lib/utils/text_highlight.dart`)
- Contains `highlight` and `highlightWith` functions
- **Suggestion:** Merge into a single `TextHighlight` class

### 3.2. Error Handling Consistency

**Mixed error handling** across the codebase:
- Some places `throw Exception`
- Some places `throw FormatException`
- Some places custom exceptions
- **Suggestion:** Define a clear hierarchy of custom exceptions (e.g., `WebLibreException` base, subclasses for different failure modes)

### 3.3. Provider Dependency Injection

**`_MainWidget`** uses `ref.watch` for many providers. Consider:
- Using `ProviderScope` with a single `ProviderListenable` for related providers
- Grouping providers by domain (tabs, history, settings) into separate `ProviderScope`s

### 3.4. Database DAO Abstraction

**Database operations** are scattered across many files. Consider:
- Creating a `DatabaseManager` or `DataAccess` layer
- Using a factory pattern for DAO creation
- Centralizing transaction management

### 3.5. Test Coverage

The project has many complex features (Tor proxy, Geckoview FFI, sync). Consider:
- Adding unit tests for core utilities (debouncer, LRU cache, URL parsing)
- Using `flutter_test` with `mocktail` for FFI mocks
- Adding integration tests for critical user flows

### 3.6. Logging Consistency

**Mixed logging patterns:**
- Some use `logger.i`, `logger.e`
- Some use `logger.log` with level switches
- Some use `logger.d` for debug
- **Suggestion:** Standardize on `logger` with proper level constants

### 3.7. Dependency Injection

The app uses Riverpod but could benefit from:
- Using `@Injectable` for service layer classes
- Centralizing service registration
- Using `dependency_injector` package for cleaner DI

---

## 4. Code Quality & Maintainability

### 4.1. File Organization

The `lib` directory has:
- `utils/` - scattered helper functions
- `core/` - infrastructure
- `domain/` - business logic
- `features/` - feature-specific code
- `presentation/` - UI code

**Suggestion:** Consider moving some utilities into dedicated packages (e.g., `lib/shared/utils/`)

### 4.2. Naming Conventions

- Some class names use PascalCase, others snake_case
- Mix of `Provider` and `ProviderListenable` naming
- Inconsistent naming for async operations

**Suggestion:** Enforce consistent naming conventions

### 4.3. Documentation

- Missing JSDoc for many functions
- Some functions have only comments
- No API documentation generated

**Suggestion:** Add JSDoc for all public methods and classes

### 4.4. Code Duplication

**Duplicate logic found:**
- Error handling patterns in many files
- Database read pattern (with error handling)
- Similar debounce implementations
- Similar provider activation patterns

**Suggestion:** Extract common patterns into reusable classes/functions

### 4.5. Unused Imports

Many files have imports that are not used. This clutter can be cleaned up.

**Suggestion:** Run `dart analyze` and remove unused imports

---

## 5. Specific Issues in Key Files

### 5.1. `lib/main.dart` (1081 lines)

**Issues:**
- Very long file with many responsibilities
- Complex initialization logic
- Multiple `unawaited` calls
- Hard to read and navigate

**Suggestion:** Consider splitting into:
- `lib/main.dart` - entry point only
- `lib/main_app.dart` - app structure and providers
- `lib/app_lifecycle.dart` - lifecycle and background tasks
- `lib/startup_sequence.dart` - startup logic

### 5.2. `lib/core/filesystem.dart` (376 lines)

**Issues:**
- Central file system access point
- Complex permission handling
- Multiple CRUD operations

**Suggestion:** This file is critical. Consider:
- Adding better error messages
- Caching for repeated lookups
- Batch operations

### 5.3. `lib/data/database/functions/`

**Issues:**
- SQL injection concerns (though using parameterized queries)
- Function names are somewhat cryptic
- No input validation

**Suggestion:**
- Add parameter validation
- Use more descriptive function names
- Add JSDoc with examples

---

## 6. Testing Recommendations

### 6.1. Unit Tests

Add unit tests for:
- `Debouncer` class
- `LRUCache` class
- `OrderedLayout` utilities
- `TextHighlight` utilities
- `URI` parsing utilities
- `Number format` utilities

### 6.2. Widget Tests

Add widget tests for:
- Key UI screens (tab bar, settings, bookmarks)
- Form validation
- Custom widgets (animated gradient shader, multi-finger tap guard)

### 6.3. Integration Tests

Add integration tests for:
- Full app startup flow
- Navigation between screens
- Data persistence and restoration
- Network requests
- File system operations

### 6.4. Performance Tests

Add:
- Benchmark tests for critical algorithms
- Memory profiling tests
- Startup time benchmarks
- Tab management benchmarks

---

## Summary & Priority Recommendations

| Priority | Issue | Impact | Effort |
|----------|-------|--------|--------|
| High | Riverpod service activation | Data consistency | Low |
| High | Debouncer flush on error | Silent failures | Low |
| High | Unawaited operations | Missing error handling | Medium |
| Medium | Database function optimization | Query performance | Medium |
| Medium | LRU cache get() complexity | Memory performance | Medium |
| Medium | Error handling consistency | Developer experience | Low |
| Low | File organization | Maintainability | Low |
| Low | Documentation | Discoverability | Low |

---

## Next Steps

1. **Fix critical bugs** - Review and address the high-priority issues
2. **Profile the application** - Use Flutter DevTools to identify actual bottlenecks
3. **Add tests** - Start with unit tests for core utilities
4. **Refactor incrementally** - Start with small, focused refactorings
5. **Add benchmarks** - Establish a baseline for performance regression