/// Base exception class for WebLibre errors.
class WebLibreException implements Exception {
  final String? message;
  final String? code;
  final DateTime? timestamp;

  WebLibreException({this.message, this.code, this.timestamp});

  /// Creates a [WebLibreException] with a message.
  WebLibreException(String message) : message = message;

  /// Returns a localized message.
  ///
  /// [locale] is passed to [String.format].
  String? get localized => message?.tr;
}

/// Exception thrown when a tab is not found in the database.
class TabNotFoundException extends WebLibreException {
  final int? tabId;

  TabNotFoundException({int? tabId, String? message})
      : super(
          message: message ?? 'Tab not found',
          code: 'TAB_NOT_FOUND',
        ) {
    this.tabId = tabId;
  }
}

/// Exception thrown when a URL is not found in the database.
class UrlNotFoundException extends WebLibreException {
  final String? url;

  UrlNotFoundException({String? url, String? message})
      : super(
          message: message ?? 'URL not found',
          code: 'URL_NOT_FOUND',
        ) {
    this.url = url;
  }
}

/// Exception thrown when a bookmark is not found in the database.
class BookmarkNotFoundException extends WebLibreException {
  final String? bookmarkId;

  BookmarkNotFoundException({String? bookmarkId, String? message})
      : super(
          message: message ?? 'Bookmark not found',
          code: 'BOOKMARK_NOT_FOUND',
        ) {
    this.bookmarkId = bookmarkId;
  }
}

/// Exception thrown when a profile is not found.
class ProfileNotFoundException extends WebLibreException {
  final String? profileId;

  ProfileNotFoundException({String? profileId, String? message})
      : super(
          message: message ?? 'Profile not found',
          code: 'PROFILE_NOT_FOUND',
        ) {
    this.profileId = profileId;
  }
}

/// Exception thrown when a database operation fails.
class DatabaseException extends WebLibreException {
  final String? table;
  final String? operation;
  final dynamic cause;

  DatabaseException({
    String? table,
    String? operation,
    dynamic cause,
    String? message,
  }) : super(
          message: message,
          code: 'DATABASE_ERROR',
          cause: cause,
        ) {
    this.table = table;
    this.operation = operation;
  }
}

/// Exception thrown when a network request fails.
class NetworkException extends WebLibreException {
  final int? statusCode;
  final String? responseBody;

  NetworkException({
    int? statusCode,
    String? responseBody,
    dynamic cause,
    String? message,
  }) : super(
          message: message,
          code: 'NETWORK_ERROR',
          cause: cause,
        ) {
    this.statusCode = statusCode;
    this.responseBody = responseBody;
  }
}

/// Exception thrown when a proxy connection fails.
class ProxyException extends WebLibreException {
  final String? proxyUrl;
  final int? statusCode;

  ProxyException({
    String? proxyUrl,
    int? statusCode,
    dynamic cause,
    String? message,
  }) : super(
          message: message,
          code: 'PROXY_ERROR',
          cause: cause,
        ) {
    this.proxyUrl = proxyUrl;
    this.statusCode = statusCode;
  }
}

/// Exception thrown when a browser addon fails to load.
class AddonException extends WebLibreException {
  final String? addonId;
  final int? statusCode;

  AddonException({
    String? addonId,
    int? statusCode,
    dynamic cause,
    String? message,
  }) : super(
          message: message,
          code: 'ADDON_ERROR',
          cause: cause,
        ) {
    this.addonId = addonId;
    this.statusCode = statusCode;
  }
}

/// Exception thrown when an API request fails.
class ApiException extends WebLibreException {
  final String? endpoint;
  final int? statusCode;

  ApiException({
    String? endpoint,
    int? statusCode,
    dynamic cause,
    String? message,
  }) : super(
          message: message,
          code: 'API_ERROR',
          cause: cause,
        ) {
    this.endpoint = endpoint;
    this.statusCode = statusCode;
  }
}

/// Exception thrown when a file operation fails.
class FileException extends WebLibreException {
  final String? filePath;
  final String? operation;

  FileException({
    String? filePath,
    String? operation,
    dynamic cause,
    String? message,
  }) : super(
          message: message,
          code: 'FILE_ERROR',
          cause: cause,
        ) {
    this.filePath = filePath;
    this.operation = operation;
  }
}

/// Exception thrown when a sync operation fails.
class SyncException extends WebLibreException {
  final String? endpoint;
  final dynamic cause;

  SyncException({
    String? endpoint,
    dynamic cause,
    String? message,
  }) : super(
          message: message,
          code: 'SYNC_ERROR',
          cause: cause,
        ) {
    this.endpoint = endpoint;
  }
}

/// Exception thrown when a browser engine error occurs.
class BrowserEngineException extends WebLibreException {
  final String? errorType;
  final dynamic cause;

  BrowserEngineException({
    String? errorType,
    dynamic cause,
    String? message,
  }) : super(
          message: message,
          code: 'BROWSER_ERROR',
          cause: cause,
        ) {
    this.errorType = errorType;
  }
}

/// Exception thrown when a container data clear is pending.
class ContainerDataClearPendingException extends WebLibreException {
  final String? containerId;

  ContainerDataClearPendingException({
    String? containerId,
    String? message,
  }) : super(
          message: message,
          code: 'CONTAINER_CLEAR_PENDING',
        ) {
    this.containerId = containerId;
  }
}

/// Exception thrown when a bookmark destination is invalid.
class BookmarkDestinationException extends WebLibreException {
  final String? check;
  final String? targetGuid;

  BookmarkDestinationException({
    String? check,
    String? targetGuid,
    String? message,
  }) : super(
          message: message,
          code: 'BOOKMARK_DESTINATION_ERROR',
        ) {
    this.check = check;
    this.targetGuid = targetGuid;
  }
}

/// Exception thrown when a browser addon file is invalid.
class AddonFileException extends WebLibreException {
  final String? filePath;
  final String? expectedType;

  AddonFileException({
    String? filePath,
    String? expectedType,
    dynamic cause,
    String? message,
  }) : super(
          message: message,
          code: 'ADDON_FILE_ERROR',
          cause: cause,
        ) {
    this.filePath = filePath;
    this.expectedType = expectedType;
  }
}

/// Exception thrown when an icon data conversion fails.
class IconDataException extends WebLibreException {
  final dynamic cause;

  IconDataException({dynamic cause, String? message})
      : super(
          message: message,
          code: 'ICON_ERROR',
          cause: cause,
        );
}

/// Exception thrown when a form validation fails.
class FormValidationException extends WebLibreException {
  final String? fieldName;
  final String? errorCode;

  FormValidationException({
    String? fieldName,
    String? errorCode,
    dynamic cause,
    String? message,
  }) : super(
          message: message,
          code: 'FORM_VALIDATION_ERROR',
          cause: cause,
        ) {
    this.fieldName = fieldName;
    this.errorCode = errorCode;
  }
}

/// Exception thrown when a URL canonicalization fails.
class UrlCanonicalException extends WebLibreException {
  final String? url;

  UrlCanonicalException({
    String? url,
    dynamic cause,
    String? message,
  }) : super(
          message: message,
          code: 'URL_CANONICALIZATION_ERROR',
          cause: cause,
        ) {
    this.url = url;
  }
}

/// Exception thrown when a bookmark migration fails.
class BookmarkMigrationException extends WebLibreException {
  final dynamic cause;

  BookmarkMigrationException({
    dynamic cause,
    String? message,
  }) : super(
          message: message,
          code: 'BOOKMARK_MIGRATION_ERROR',
          cause: cause,
        );
}
