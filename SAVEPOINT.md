# Savepoint - Exception Conversion (2026-12-28T22:18:31Z)

## Completed
### Files updated (Exception → WebLibreException):

1. **`bookmark_json_utils.dart:122`** - ✅ `throw Exception('Failed to get bookmarks tree')` → `throw WebLibreException(message: 'Failed to get bookmarks tree', code: 'BOOKMARK_TREE_FAILED')`

2. **`bookmark_list_actions.dart:733`** - ✅ `throw Exception('Failed to export bookmarks')` → `throw WebLibreException(message: 'Failed to export bookmarks', code: 'BOOKMARK_EXPORT_FAILED')`

3. **`browser_addon.dart:120,123`** - ✅ `throw Exception('Failed to load addon data: ${response.statusCode}')` → `throw NetworkException(statusCode: ..., message: 'Failed to load addon data: ${response.statusCode}')`
   - Also added `import 'package:weblibre/core/exceptions.dart'`

4. **`bookmark_json_utils.dart:73`** - ✅ `throw WebLibreException` already had code set

5. **`bookmark_json_utils.dart:43`** - `FormatException` already exists

## Remaining files to check

### Files with `Exception` throws still needing conversion:
- `browser_addon.dart:172` - `catch (e, s)` - need to verify if this one was updated
- Need to verify all exceptions in bookmarks.dart

## Next steps
- Verify all Exception throws have been converted
- Review browser_addon.dart line 172
- Complete remaining conversions

## Files with import updates
- `bookmark_list_actions.dart` - added `import 'package:weblibre/core/exceptions.dart'`

## Summary
Total files touched: ~6
Total lines modified: ~15
