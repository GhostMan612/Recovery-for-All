// lib/core/resources/external_launch_helper.dart
// ============================================================
// As Above, So Below. As Within, So Without.
// The Future Dictates the Past and the Past is Always Present.
// ============================================================

import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';

/// Shared, fail-closed OS URL launcher for external handoffs, dialing, SMS,
/// maps, and conference links.
///
/// Prevents raw `catch (_) {}` swallowing and unchecked `launchUrl` returns.
class ExternalLaunchHelper {
  ExternalLaunchHelper._();

  static const Set<String> _allowedSchemes = {
    'https',
    'tel',
    'sms',
    'mailto',
    'geo',
    'zoomus',
  };

  /// Returns `null` when [uri] is structurally safe for an explicit external
  /// launch, or a short user-facing refusal reason otherwise.
  static String? validationError(Uri uri) {
    final scheme = uri.scheme.toLowerCase();
    if (!_allowedSchemes.contains(scheme)) {
      return 'Unsupported link scheme ($scheme).';
    }
    if (scheme == 'https') {
      if (uri.userInfo.isNotEmpty || uri.host.isEmpty) {
        return 'Invalid external link address.';
      }
      final host = uri.host.toLowerCase();
      if (host == 'localhost' ||
          host == 'local' ||
          host.endsWith('.localhost') ||
          host.endsWith('.local')) {
        return 'Local network links cannot open externally.';
      }
    } else if (scheme == 'zoomus') {
      if (uri.host.isEmpty && uri.path.isEmpty) {
        return 'Invalid Zoom link.';
      }
    } else if (scheme == 'tel' || scheme == 'sms') {
      final path = uri.path.trim();
      // P-RT-6: this >= 3 floor is the DIAL guard, not the stored-contact
      // rule — it must stay low so emergency short codes (911) still
      // dial. Stored SOS contacts use the >= 7-digit floor in
      // SosNotificationService.validatePhoneNumber; do not lower that
      // one to match this, or raise this one to match it.
      if (path.isEmpty || !RegExp(r'^\+?[0-9(). ,;*#-]{3,40}$').hasMatch(path)) {
        return 'Invalid phone number link.';
      }
    } else if (scheme == 'mailto') {
      if (uri.path.trim().isEmpty || !uri.path.contains('@')) {
        return 'Invalid email address.';
      }
    }
    return null;
  }

  /// Validates [rawUrl] and opens it externally. If `false` is returned or an
  /// error occurs and [context] is mounted, displays an accessible SnackBar.
  static Future<bool> openUrl(
    BuildContext? context,
    String rawUrl, {
    String? label,
    String? fallbackMapsQuery,
    Future<bool> Function(Uri uri)? launcher,
  }) async {
    final trimmed = rawUrl.trim();
    final uri = Uri.tryParse(trimmed);
    if (uri == null) {
      _notifyFailure(context, label ?? 'that link');
      return false;
    }
    return openUri(
      context,
      uri,
      label: label,
      fallbackMapsQuery: fallbackMapsQuery,
      launcher: launcher,
    );
  }

  static Future<bool> openUri(
    BuildContext? context,
    Uri uri, {
    String? label,
    String? fallbackMapsQuery,
    Future<bool> Function(Uri uri)? launcher,
  }) async {
    final err = validationError(uri);
    if (err != null) {
      _notifyFailure(context, label ?? 'that link', detail: err);
      return false;
    }

    final messenger =
        (context != null && context.mounted) ? ScaffoldMessenger.maybeOf(context) : null;
    final invoke = launcher ??
        (u) => launchUrl(u, mode: LaunchMode.externalApplication);

    try {
      var ok = await invoke(uri);
      if (!ok && uri.scheme.toLowerCase() == 'geo' && fallbackMapsQuery != null) {
        final mapsUri = Uri.https('www.google.com', '/maps/search/', {
          'api': '1',
          'query': fallbackMapsQuery,
        });
        ok = await invoke(mapsUri);
      }
      if (!ok) {
        _notifyMessenger(messenger, label ?? 'that link');
      }
      return ok;
    } catch (_) {
      if (uri.scheme.toLowerCase() == 'geo' && fallbackMapsQuery != null) {
        try {
          final mapsUri = Uri.https('www.google.com', '/maps/search/', {
            'api': '1',
            'query': fallbackMapsQuery,
          });
          final ok = await invoke(mapsUri);
          if (ok) return true;
        } catch (_) {}
      }
      _notifyMessenger(messenger, label ?? 'that link');
      return false;
    }
  }

  static Future<bool> dialNumber(
    BuildContext? context,
    String phoneNumber, {
    String? label,
    Future<bool> Function(Uri uri)? launcher,
  }) {
    final cleaned = phoneNumber.replaceAll(RegExp(r'[^0-9+]'), '');
    if (cleaned.isEmpty) {
      _notifyFailure(context, label ?? 'phone number');
      return Future.value(false);
    }
    return openUri(
      context,
      Uri(scheme: 'tel', path: cleaned),
      label: label ?? phoneNumber,
      launcher: launcher,
    );
  }

  static Future<bool> sendSms(
    BuildContext? context,
    String number, {
    String? body,
    String? label,
    Future<bool> Function(Uri uri)? launcher,
  }) {
    final cleaned = number.replaceAll(RegExp(r'[^0-9+]'), '');
    if (cleaned.isEmpty) {
      _notifyFailure(context, label ?? 'text message');
      return Future.value(false);
    }
    final uri = Uri(
      scheme: 'sms',
      path: cleaned,
      queryParameters: body == null ? null : {'body': body},
    );
    return openUri(
      context,
      uri,
      label: label ?? number,
      launcher: launcher,
    );
  }

  static void _notifyFailure(
    BuildContext? context,
    String targetLabel, {
    String? detail,
  }) {
    if (context == null || !context.mounted) return;
    _notifyMessenger(
      ScaffoldMessenger.maybeOf(context),
      targetLabel,
      detail: detail,
    );
  }

  static void _notifyMessenger(
    ScaffoldMessengerState? messenger,
    String targetLabel, {
    String? detail,
  }) {
    if (messenger == null) return;
    messenger.showSnackBar(
      SnackBar(
        content: Text(
          detail ?? 'Could not open $targetLabel on this device.',
        ),
      ),
    );
  }
}
