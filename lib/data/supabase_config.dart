import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

const kSupabaseUrlKey = 'supabase_project_url';
const kSupabasePublicKey = 'supabase_public_key';
const kSupabaseLastConnectionKey = 'supabase_last_connection_check';

class SupabaseConfig {
  const SupabaseConfig({
    this.projectUrl = '',
    this.publicKey = '',
    this.lastConnectionCheck,
  });

  final String projectUrl;
  final String publicKey;
  final DateTime? lastConnectionCheck;

  bool get isConfigured =>
      projectUrl.trim().isNotEmpty && publicKey.trim().isNotEmpty;
}

final supabaseConfigProvider = FutureProvider<SupabaseConfig>((ref) async {
  final prefs = await SharedPreferences.getInstance();
  final url = prefs.getString(kSupabaseUrlKey) ?? '';
  final key = prefs.getString(kSupabasePublicKey) ?? '';
  final lastCheckRaw = prefs.getString(kSupabaseLastConnectionKey);
  return SupabaseConfig(
    projectUrl: url,
    publicKey: key,
    lastConnectionCheck:
        lastCheckRaw == null ? null : DateTime.tryParse(lastCheckRaw),
  );
});
