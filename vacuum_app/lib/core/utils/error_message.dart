import 'dart:convert';

import 'package:dio/dio.dart';

String friendlyErrorMessage(
  Object error, {
  String fallback = 'Something went wrong. Please try again.',
}) {
  if (error is DioException) {
    final status = error.response?.statusCode;
    final bodyMessage = _messageFromBody(error);
    final code = errorCodeOf(error);

    if (code == 'TECHNICIAN_NOT_FOUND') {
      return 'No technician profile is linked to your account. Contact your administrator.';
    }

    if (_isConnectionIssue(error)) {
      return 'Unable to reach the server. Please check your internet connection and try again.';
    }

    if (status == 401) {
      return 'Your session has expired. Please log out and log in again.';
    }

    if (status == 403) {
      if (_looksLikeSessionExpiry(bodyMessage)) {
        return 'Your session has expired. Please log in again.';
      }
      if (bodyMessage != null && bodyMessage.isNotEmpty) {
        return bodyMessage;
      }
      return 'You do not have permission to do this. Please contact your admin.';
    }

    if (status == 404) {
      return bodyMessage ?? 'The item you are looking for was not found.';
    }

    if (status == 422 || status == 400 || status == 409) {
      if (bodyMessage != null) return bodyMessage;
      return 'Some details are invalid. Please check the form and try again.';
    }

    if (status != null && status >= 500) {
      return 'The server is having trouble right now. Please try again later.';
    }

    if (bodyMessage != null) return bodyMessage;
  }

  final text = error.toString().trim();
  if (text.isNotEmpty && text != 'Exception') {
    return _cleanMessage(text);
  }
  return fallback;
}

String _cleanMessage(String text) {
  if (text.startsWith('Exception: ')) {
    return text.substring('Exception: '.length).trim();
  }
  return text;
}

/// The API's `error_code` (e.g. `MISSING_REQUIRED_FIELDS`), if any.
String? errorCodeOf(Object error) {
  if (error is! DioException) return null;
  final data = _bodyMap(error);
  final code = data?['error_code']?.toString().trim();
  return (code == null || code.isEmpty) ? null : code;
}

/// Field names the API flagged in `details.field` / `details.missing_fields`.
List<String> errorFieldsOf(Object error) {
  if (error is! DioException) return const [];
  final details = _bodyMap(error)?['details'];
  if (details is! Map) return const [];
  return [
    if (details['field'] != null) details['field'].toString(),
    if (details['missing_fields'] is List)
      for (final f in details['missing_fields'] as List) f.toString(),
  ];
}

/// Error bodies on byte responses (Excel downloads) arrive undecoded.
Map? _bodyMap(DioException error) {
  final data = error.response?.data;
  if (data is Map) return data;
  if (data is List<int>) {
    try {
      final decoded = jsonDecode(utf8.decode(data));
      if (decoded is Map) return decoded;
    } catch (_) {}
  }
  if (data is String && data.trim().startsWith('{')) {
    try {
      final decoded = jsonDecode(data);
      if (decoded is Map) return decoded;
    } catch (_) {}
  }
  return null;
}

String? _messageFromBody(DioException error) {
  final data = _bodyMap(error);
  if (data is Map && data['message'] != null) {
    final message = data['message'].toString().trim();
    if (message.isNotEmpty) return message;
  }
  if (data is Map && data['error'] != null) {
    final message = data['error'].toString().trim();
    if (message.isNotEmpty) return message;
  }
  final message = error.message?.trim();
  if (message != null && message.isNotEmpty) return message;
  return null;
}

bool _isConnectionIssue(DioException e) {
  return switch (e.type) {
    DioExceptionType.connectionError ||
    DioExceptionType.connectionTimeout ||
    DioExceptionType.receiveTimeout ||
    DioExceptionType.sendTimeout ||
    DioExceptionType.badCertificate ||
    DioExceptionType.unknown => true,
    _ => false,
  };
}

bool _looksLikeSessionExpiry(String? message) {
  final text = (message ?? '').toLowerCase();
  if (text.isEmpty) return false;
  return text.contains('session') ||
      text.contains('expired') ||
      text.contains('token') ||
      text.contains('login') ||
      text.contains('log in') ||
      text.contains('unauthor') ||
      text.contains('auth');
}
