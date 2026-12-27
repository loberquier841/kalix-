import 'dart:convert';

/// Simple profile for the local AI assistant.
/// All fields are stored as JSON in SharedPreferences under the key
/// `ai_profile`.
class AiProfile {
  final String name;
  final String language;
  final String style; // e.g. concise, detailed.
  final bool memoryEnabled;

  const AiProfile({
    required this.name,
    required this.language,
    required this.style,
    required this.memoryEnabled,
  });

  factory AiProfile.defaultProfile() => const AiProfile(
        name: 'KALIX',
        language: 'fr',
        style: 'concise',
        memoryEnabled: true,
      );

  factory AiProfile.fromJson(Map<String, dynamic> json) => AiProfile(
        name: json['name'] as String? ?? 'KALIX',
        language: json['language'] as String? ?? 'fr',
        style: json['style'] as String? ?? 'concise',
        memoryEnabled: json['memoryEnabled'] as bool? ?? true,
      );

  Map<String, dynamic> toJson() => {
        'name': name,
        'language': language,
        'style': style,
        'memoryEnabled': memoryEnabled,
      };

  String toEncoded() => jsonEncode(toJson());

  static AiProfile fromEncoded(String encoded) =>
      AiProfile.fromJson(jsonDecode(encoded) as Map<String, dynamic>);
}
