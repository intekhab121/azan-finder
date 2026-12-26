import 'dart:io';

/// Translates low-level technical network, database, and auth exceptions into
/// simple, clear messages that end users can easily understand.
class ErrorFormatter {
  ErrorFormatter._();

  /// Strips spaces, newlines, zero-width spaces, and directional marks that
  /// Android/iOS keyboards or clipboard copies often inject into email inputs.
  static String normalizeEmail(String raw) {
    return raw
        .replaceAll(
          RegExp(r'[\s\u00A0\u200B-\u200F\u202A-\u202E\u2060\uFEFF]'),
          '',
        )
        .toLowerCase();
  }

  static bool isValidEmail(String raw) {
    final email = normalizeEmail(raw);
    return RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$').hasMatch(email);
  }

  static String friendly(Object error) {
    final raw = error.toString().trim();
    final lower = raw.toLowerCase();

    if (error is SocketException ||
        error is HandshakeException ||
        lower.contains('socketexception') ||
        lower.contains('handshake') ||
        lower.contains('connection terminated') ||
        lower.contains('connection reset') ||
        lower.contains('failed host lookup') ||
        lower.contains('network is unreachable')) {
      return 'Unable to connect right now. Please check your internet connection and try again.';
    }
    if (lower.contains('timeout') || lower.contains('timed out')) {
      return 'The request took too long. Please check your internet and try again.';
    }
    if (lower.contains('invalid login credentials') ||
        lower.contains('invalid_credentials')) {
      return 'Incorrect email or password. Please check and try again.';
    }
    if (lower.contains('email_address_invalid') ||
        (lower.contains('email') && lower.contains('invalid'))) {
      return 'Please enter a valid email address without spaces (e.g. name@gmail.com).';
    }
    if (lower.contains('user already registered') ||
        lower.contains('already exists')) {
      return 'An account with this email already exists. Please sign in instead.';
    }
    if (lower.contains('weak_password') ||
        (lower.contains('password') && lower.contains('6'))) {
      return 'Please choose a stronger password with at least 6 characters.';
    }
    if (lower.contains('42501') ||
        lower.contains('row-level security') ||
        lower.contains('permission denied') ||
        lower.contains('not authorized') ||
        lower.contains('super administrator') ||
        lower.contains('super admin role')) {
      return 'You do not have permission to perform this action.';
    }
    if (lower.contains('duplicate') && lower.contains('masjid')) {
      return 'A mosque with similar details or location is already listed. Our team will review it.';
    }
    if (lower.contains('23505') || lower.contains('duplicate key')) {
      return 'This record already exists.';
    }
    if (lower.contains('please sign in') || lower.contains('sign in required')) {
      return 'Please sign in to your account to continue.';
    }
    if (lower.contains('unusual')) {
      return raw.replaceFirst('Bad state: ', '').replaceFirst('Exception: ', '');
    }

    // Strip verbose wrapper prefixes so technical jargon never leaks to users
    var clean = raw
        .replaceAll(RegExp(r'^(Bad state:|Exception:|StateError:|AuthApiException:|PostgrestException:)\s*', caseSensitive: false), '')
        .trim();
    if (clean.contains('message:')) {
      final match = RegExp(r'message:\s*([^,\)]+)').firstMatch(clean);
      if (match != null && (match.group(1)?.trim().isNotEmpty ?? false)) {
        clean = match.group(1)!.trim();
      }
    }
    if (clean.isEmpty || clean.length > 140 || clean.contains('statusCode')) {
      return 'Something went wrong. Please try again in a moment.';
    }
    return clean;
  }
}
