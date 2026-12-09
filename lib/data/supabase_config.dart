import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';

/// Supabase connection configured via build-time environment variables
/// (`--dart-define=SUPABASE_URL=... --dart-define=SUPABASE_PUBLIC_KEY=...` or
/// `--dart-define-from-file=.env`), falling back to the project's default
/// Supabase instance.
const kSupabaseUrl = String.fromEnvironment(
  'SUPABASE_URL',
  defaultValue: 'https://brwzoytsfhwrqupkltzo.supabase.co',
);
const kSupabasePublicKey = String.fromEnvironment(
  'SUPABASE_PUBLIC_KEY',
  defaultValue: 'sb_publishable_P5Bw7cKrCi1p3L3U1kui7A_Jea-Tn6m',
);
const kEmailConfirmationRedirectUrl = String.fromEnvironment(
  'EMAIL_CONFIRMATION_REDIRECT_URL',
  defaultValue: 'https://teamko.vercel.app/',
);

const kSupabaseAuthUserIdKey = 'supabase_auth_user_id';
const kSupabaseAuthEmailKey = 'supabase_auth_email';
const kSupabaseAuthDisplayNameKey = 'supabase_auth_display_name';
const kSupabaseAuthAccessTokenKey = 'supabase_auth_access_token';
const kSupabaseAuthRefreshTokenKey = 'supabase_auth_refresh_token';
const kSupabaseAuthExpiresAtKey = 'supabase_auth_expires_at';
const kOfflineModeKey = 'teamko_offline_mode';
const _kLegacyLocalUuidKey = 'supabase_user_uuid';

class SupabaseAuthException implements Exception {
  const SupabaseAuthException(this.message);

  final String message;

  @override
  String toString() => message;
}

class SupabaseAuthSession {
  const SupabaseAuthSession({
    required this.userId,
    required this.email,
    required this.displayName,
    required this.accessToken,
    required this.refreshToken,
    this.expiresAt,
  });

  final String userId;
  final String email;
  final String displayName;
  final String accessToken;
  final String refreshToken;
  final DateTime? expiresAt;

  bool get isExpired =>
      expiresAt != null &&
      DateTime.now().toUtc().isAfter(
        expiresAt!.toUtc().subtract(const Duration(seconds: 30)),
      );
}

class SupabaseAuthResult {
  const SupabaseAuthResult({
    this.session,
    this.requiresEmailConfirmation = false,
  });

  final SupabaseAuthSession? session;
  final bool requiresEmailConfirmation;
}

class SupabaseConfig {
  const SupabaseConfig({
    this.projectUrl = kSupabaseUrl,
    this.publicKey = kSupabasePublicKey,
    this.session,
    this.isOfflineMode = false,
    this.isAnonymousDebug = false,
  });

  final String projectUrl;
  final String publicKey;
  final SupabaseAuthSession? session;
  final bool isOfflineMode;
  final bool isAnonymousDebug;

  bool get isConfigured =>
      projectUrl.trim().isNotEmpty && publicKey.trim().isNotEmpty;

  bool get isAuthenticated =>
      isConfigured && session != null && session!.userId.isNotEmpty;

  /// Whether the user can enter the main app (signed in, mobile offline mode,
  /// or anonymous debug mode).
  bool get canEnterApp => isAuthenticated || isOfflineMode || isAnonymousDebug;

  /// The user's real Supabase `auth.users.id` UUID, or `null` when offline,
  /// anonymous, or signed out.
  String? get userUuid => isAuthenticated ? session!.userId : null;
}

class SupabaseAuthService {
  SupabaseAuthService({this.client});

  final http.Client? client;

  Future<SupabaseAuthResult> signUp({
    String projectUrl = kSupabaseUrl,
    String publicKey = kSupabasePublicKey,
    required String email,
    required String password,
    String? displayName,
    String emailRedirectTo = kEmailConfirmationRedirectUrl,
  }) async {
    final cleanEmail = email.trim();
    final cleanName = (displayName ?? '').trim();
    final cleanRedirect = emailRedirectTo.trim();
    final client = this.client ?? http.Client();
    final shouldClose = this.client == null;
    try {
      final signupUri = Uri.parse(projectUrl.trim())
          .resolve('/auth/v1/signup')
          .replace(
            queryParameters: cleanRedirect.isEmpty
                ? null
                : {'redirect_to': cleanRedirect},
          );
      final response = await client
          .post(
            signupUri,
            headers: _headers(publicKey),
            body: jsonEncode({
              'email': cleanEmail,
              'password': password,
              if (cleanName.isNotEmpty) 'data': {'display_name': cleanName},
            }),
          )
          .timeout(const Duration(seconds: 15));

      final payload = _decodeJsonMap(response.body);
      if (response.statusCode < 200 || response.statusCode >= 300) {
        throw SupabaseAuthException(
          _extractError(payload, response.statusCode),
        );
      }

      final session = _parseSession(
        payload,
        fallbackEmail: cleanEmail,
        fallbackName: cleanName,
      );
      if (session != null) {
        final prefs = await SharedPreferences.getInstance();
        await prefs.setBool(kOfflineModeKey, false);
        await saveSession(prefs, session);
        return SupabaseAuthResult(session: session);
      }
      return const SupabaseAuthResult(requiresEmailConfirmation: true);
    } on SupabaseAuthException {
      rethrow;
    } on TimeoutException {
      throw const SupabaseAuthException(
        'Sign-up timed out. Check your internet connection and try again.',
      );
    } on http.ClientException catch (error) {
      final detail = error.message.trim();
      throw SupabaseAuthException(
        detail.isEmpty
            ? 'Could not reach Supabase Auth.'
            : 'Could not reach Supabase Auth ($detail).',
      );
    } finally {
      if (shouldClose) client.close();
    }
  }

  Future<SupabaseAuthSession> signIn({
    String projectUrl = kSupabaseUrl,
    String publicKey = kSupabasePublicKey,
    required String email,
    required String password,
  }) async {
    final cleanEmail = email.trim();
    final client = this.client ?? http.Client();
    final shouldClose = this.client == null;
    try {
      final response = await client
          .post(
            Uri.parse(
              projectUrl.trim(),
            ).resolve('/auth/v1/token?grant_type=password'),
            headers: _headers(publicKey),
            body: jsonEncode({'email': cleanEmail, 'password': password}),
          )
          .timeout(const Duration(seconds: 15));

      final payload = _decodeJsonMap(response.body);
      if (response.statusCode < 200 || response.statusCode >= 300) {
        throw SupabaseAuthException(
          _extractError(payload, response.statusCode),
        );
      }

      final session = _parseSession(payload, fallbackEmail: cleanEmail);
      if (session == null) {
        throw const SupabaseAuthException(
          'Supabase did not return a valid session.',
        );
      }

      final prefs = await SharedPreferences.getInstance();
      await prefs.setBool(kOfflineModeKey, false);
      await saveSession(prefs, session);
      return session;
    } on SupabaseAuthException {
      rethrow;
    } on TimeoutException {
      throw const SupabaseAuthException(
        'Sign-in timed out. Check your internet connection and try again.',
      );
    } on http.ClientException catch (error) {
      final detail = error.message.trim();
      throw SupabaseAuthException(
        detail.isEmpty
            ? 'Could not reach Supabase Auth.'
            : 'Could not reach Supabase Auth ($detail).',
      );
    } finally {
      if (shouldClose) client.close();
    }
  }

  Future<SupabaseAuthSession?> refreshSession({
    String projectUrl = kSupabaseUrl,
    String publicKey = kSupabasePublicKey,
    required String refreshToken,
  }) async {
    final client = this.client ?? http.Client();
    final shouldClose = this.client == null;
    try {
      final response = await client
          .post(
            Uri.parse(
              projectUrl.trim(),
            ).resolve('/auth/v1/token?grant_type=refresh_token'),
            headers: _headers(publicKey),
            body: jsonEncode({'refresh_token': refreshToken}),
          )
          .timeout(const Duration(seconds: 10));

      if (response.statusCode < 200 || response.statusCode >= 300) {
        return null;
      }
      final payload = _decodeJsonMap(response.body);
      final session = _parseSession(payload);
      if (session != null) {
        final prefs = await SharedPreferences.getInstance();
        await saveSession(prefs, session);
      }
      return session;
    } catch (_) {
      return null;
    } finally {
      if (shouldClose) client.close();
    }
  }

  Future<void> signOut({
    String projectUrl = kSupabaseUrl,
    String publicKey = kSupabasePublicKey,
    String? accessToken,
  }) async {
    final client = this.client ?? http.Client();
    final shouldClose = this.client == null;
    try {
      if (projectUrl.trim().isNotEmpty &&
          publicKey.trim().isNotEmpty &&
          accessToken != null &&
          accessToken.isNotEmpty) {
        await client
            .post(
              Uri.parse(projectUrl.trim()).resolve('/auth/v1/logout'),
              headers: {
                ..._headers(publicKey),
                'Authorization': 'Bearer $accessToken',
              },
            )
            .timeout(const Duration(seconds: 8));
      }
    } catch (_) {
      // Always allow local sign-out even when offline.
    } finally {
      if (shouldClose) client.close();
      final prefs = await SharedPreferences.getInstance();
      await prefs.setBool(kOfflineModeKey, false);
      await clearSession(prefs);
    }
  }

  Future<void> enterOfflineMode() async {
    final prefs = await SharedPreferences.getInstance();
    await clearSession(prefs);
    await prefs.setBool(kOfflineModeKey, true);
  }

  Future<void> exitOfflineMode() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(kOfflineModeKey, false);
  }

  static Future<void> saveSession(
    SharedPreferences prefs,
    SupabaseAuthSession session,
  ) async {
    await prefs.remove(_kLegacyLocalUuidKey);
    await prefs.setString(kSupabaseAuthUserIdKey, session.userId);
    await prefs.setString(kSupabaseAuthEmailKey, session.email);
    await prefs.setString(kSupabaseAuthDisplayNameKey, session.displayName);
    await prefs.setString(kSupabaseAuthAccessTokenKey, session.accessToken);
    await prefs.setString(kSupabaseAuthRefreshTokenKey, session.refreshToken);
    if (session.expiresAt != null) {
      await prefs.setString(
        kSupabaseAuthExpiresAtKey,
        session.expiresAt!.toUtc().toIso8601String(),
      );
    } else {
      await prefs.remove(kSupabaseAuthExpiresAtKey);
    }
  }

  static Future<void> clearSession(SharedPreferences prefs) async {
    await prefs.remove(_kLegacyLocalUuidKey);
    await prefs.remove(kSupabaseAuthUserIdKey);
    await prefs.remove(kSupabaseAuthEmailKey);
    await prefs.remove(kSupabaseAuthDisplayNameKey);
    await prefs.remove(kSupabaseAuthAccessTokenKey);
    await prefs.remove(kSupabaseAuthRefreshTokenKey);
    await prefs.remove(kSupabaseAuthExpiresAtKey);
  }

  static SupabaseAuthSession? loadSession(SharedPreferences prefs) {
    final userId = prefs.getString(kSupabaseAuthUserIdKey)?.trim();
    final accessToken = prefs.getString(kSupabaseAuthAccessTokenKey)?.trim();
    if (userId == null ||
        userId.isEmpty ||
        accessToken == null ||
        accessToken.isEmpty) {
      return null;
    }
    final email = prefs.getString(kSupabaseAuthEmailKey) ?? '';
    final displayName =
        prefs.getString(kSupabaseAuthDisplayNameKey) ??
        _fallbackDisplayName(email);
    final refreshToken = prefs.getString(kSupabaseAuthRefreshTokenKey) ?? '';
    final expiresRaw = prefs.getString(kSupabaseAuthExpiresAtKey);
    return SupabaseAuthSession(
      userId: userId,
      email: email,
      displayName: displayName,
      accessToken: accessToken,
      refreshToken: refreshToken,
      expiresAt: expiresRaw == null ? null : DateTime.tryParse(expiresRaw),
    );
  }

  static Map<String, String> _headers(String publicKey) => {
    'apikey': publicKey.trim(),
    'Content-Type': 'application/json',
    'Accept': 'application/json',
  };

  static Map<String, dynamic> _decodeJsonMap(String body) {
    final trimmed = body.trim();
    if (trimmed.isEmpty) return const {};
    try {
      final decoded = jsonDecode(trimmed);
      if (decoded is Map<String, dynamic>) return decoded;
    } catch (_) {}
    return const {};
  }

  static SupabaseAuthSession? _parseSession(
    Map<String, dynamic> payload, {
    String fallbackEmail = '',
    String fallbackName = '',
  }) {
    final sessionMap = payload['session'] is Map<String, dynamic>
        ? payload['session'] as Map<String, dynamic>
        : payload;
    final accessToken = (sessionMap['access_token'] as String?)?.trim();
    final refreshToken = (sessionMap['refresh_token'] as String?)?.trim() ?? '';
    final userMap = payload['user'] is Map<String, dynamic>
        ? payload['user'] as Map<String, dynamic>
        : sessionMap['user'] is Map<String, dynamic>
        ? sessionMap['user'] as Map<String, dynamic>
        : null;
    final userId = (userMap?['id'] as String?)?.trim();
    if (accessToken == null ||
        accessToken.isEmpty ||
        userId == null ||
        userId.isEmpty) {
      return null;
    }

    final email = (userMap?['email'] as String?)?.trim() ?? fallbackEmail;
    final metadata = userMap?['user_metadata'] is Map
        ? userMap!['user_metadata'] as Map
        : const {};
    final metaName =
        (metadata['display_name'] as String?)?.trim() ??
        (metadata['full_name'] as String?)?.trim() ??
        '';
    final displayName = metaName.isNotEmpty
        ? metaName
        : (fallbackName.isNotEmpty
              ? fallbackName
              : _fallbackDisplayName(email));

    DateTime? expiresAt;
    final expiresAtEpoch = sessionMap['expires_at'];
    final expiresIn = sessionMap['expires_in'];
    if (expiresAtEpoch is int) {
      expiresAt = DateTime.fromMillisecondsSinceEpoch(
        expiresAtEpoch * 1000,
        isUtc: true,
      );
    } else if (expiresIn is int) {
      expiresAt = DateTime.now().toUtc().add(Duration(seconds: expiresIn));
    }

    return SupabaseAuthSession(
      userId: userId,
      email: email,
      displayName: displayName,
      accessToken: accessToken,
      refreshToken: refreshToken,
      expiresAt: expiresAt,
    );
  }

  static String _fallbackDisplayName(String email) {
    final prefix = email.split('@').first.trim();
    return prefix.isNotEmpty ? prefix : 'You';
  }

  static String _extractError(Map<String, dynamic> payload, int statusCode) {
    for (final key in ['msg', 'message', 'error_description', 'error']) {
      final value = payload[key];
      if (value is String && value.trim().isNotEmpty) {
        return value.trim();
      }
    }
    return 'Authentication failed (HTTP $statusCode).';
  }
}

final supabaseAuthServiceProvider = Provider<SupabaseAuthService>(
  (ref) => SupabaseAuthService(),
);

/// Bypasses sign-in and runs the app anonymously in debug builds.
final debugAnonymousAuthProvider = Provider<bool>((ref) => kDebugMode);

final supabaseConfigProvider = FutureProvider<SupabaseConfig>((ref) async {
  final url = kSupabaseUrl.trim();
  final key = kSupabasePublicKey.trim();
  if (ref.watch(debugAnonymousAuthProvider)) {
    return SupabaseConfig(
      projectUrl: url,
      publicKey: key,
      isAnonymousDebug: true,
    );
  }
  final prefs = await SharedPreferences.getInstance();
  // Clean up any legacy locally generated UUID.
  if (prefs.containsKey(_kLegacyLocalUuidKey)) {
    await prefs.remove(_kLegacyLocalUuidKey);
  }
  final configured = url.isNotEmpty && key.isNotEmpty;
  final isOfflineMode = prefs.getBool(kOfflineModeKey) ?? false;
  var session = configured && !isOfflineMode
      ? SupabaseAuthService.loadSession(prefs)
      : null;

  if (configured &&
      session != null &&
      session.isExpired &&
      session.refreshToken.isNotEmpty) {
    final refreshed = await ref
        .read(supabaseAuthServiceProvider)
        .refreshSession(
          projectUrl: url,
          publicKey: key,
          refreshToken: session.refreshToken,
        );
    if (refreshed != null) {
      session = refreshed;
    }
  }

  return SupabaseConfig(
    projectUrl: url,
    publicKey: key,
    session: session,
    isOfflineMode: isOfflineMode,
  );
});
