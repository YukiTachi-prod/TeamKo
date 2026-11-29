import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:uuid/uuid.dart';

const kSupabaseUrlKey = 'supabase_project_url';
const kSupabasePublicKey = 'supabase_public_key';
const kSupabaseLastConnectionKey = 'supabase_last_connection_check';
const kSupabaseUserUuidKey = 'supabase_user_uuid';

const _uuidGenerator = Uuid();

Future<String> ensureSupabaseUserUuid(SharedPreferences prefs) async {
  final existing = prefs.getString(kSupabaseUserUuidKey)?.trim();
  if (existing != null &&
      existing.isNotEmpty &&
      Uuid.isValidUUID(fromString: existing)) {
    return existing;
  }
  final generated = _uuidGenerator.v4();
  await prefs.setString(kSupabaseUserUuidKey, generated);
  return generated;
}

class SupabaseConfig {
  const SupabaseConfig({
    this.projectUrl = '',
    this.publicKey = '',
    this.userUuid,
    this.lastConnectionCheck,
  });

  final String projectUrl;
  final String publicKey;
  final String? userUuid;
  final DateTime? lastConnectionCheck;

  bool get isConfigured =>
      projectUrl.trim().isNotEmpty && publicKey.trim().isNotEmpty;
}

final supabaseConfigProvider = FutureProvider<SupabaseConfig>((ref) async {
  final prefs = await SharedPreferences.getInstance();
  final url = prefs.getString(kSupabaseUrlKey) ?? '';
  final key = prefs.getString(kSupabasePublicKey) ?? '';
  final lastCheckRaw = prefs.getString(kSupabaseLastConnectionKey);
  final configured = url.trim().isNotEmpty && key.trim().isNotEmpty;
  final userUuid = configured ? await ensureSupabaseUserUuid(prefs) : null;
  return SupabaseConfig(
    projectUrl: url,
    publicKey: key,
    userUuid: userUuid,
    lastConnectionCheck:
        lastCheckRaw == null ? null : DateTime.tryParse(lastCheckRaw),
  );
});
