import 'package:shared_preferences/shared_preferences.dart';
import '../models/ai_profile.dart';

/// Service to persist the AI assistant profile locally.
class AiProfileService {
  static const _key = 'ai_profile';

  /// Load the stored profile, or return a default one if none exists.
  static Future<AiProfile> load() async {
    final prefs = await SharedPreferences.getInstance();
    final encoded = prefs.getString(_key);
    if (encoded == null) return AiProfile.defaultProfile();
    try {
      return AiProfile.fromEncoded(encoded);
    } catch (_) {
      // Corrupted data – fallback to default.
      return AiProfile.defaultProfile();
    }
  }

  /// Save the given profile.
  static Future<void> save(AiProfile profile) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_key, profile.toEncoded());
  }
}
