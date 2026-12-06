import 'package:equatable/equatable.dart';
import 'package:flutter/material.dart';

/// Central model that stores all configurable preferences for a KALIX account.
///
/// The model is versioned (`schemaVersion`) to allow safe migrations in the
/// future.  All fields are typed and have sensible defaults so that the
/// questionnaire can be partially completed without breaking the app.
class UserPreferences extends Equatable {
  // ---------------------------------------------------------------------------
  // General UI / localisation
  // ---------------------------------------------------------------------------
  final String nickname; // "Prénom ou pseudonyme"
  final String locale; // e.g. "fr_FR"
  final String region; // e.g. "FR"
  final List<String> secondaryLanguages; // optional
  final String timeZone; // e.g. "Europe/Paris"
  final String currency; // ISO‑4217 code, e.g. "EUR"
  final String dateFormat; // e.g. "dd/MM/yyyy"
  final String timeFormat; // e.g. "HH:mm"
  final String numberFormat; // e.g. "#,##0.##"

  // Theme & visual density
  final ThemeModeEnum themeMode;
  final VisualDensityEnum visualDensity;
  final bool animationsEnabled;

  // Finance defaults
  final List<AccountTypeEnum> defaultAccountTypes;
  final bool trackSubscriptions;
  final bool trackDebts;

  // AI settings
  final bool enableLocalAI;
  final AIAssistanceLevel aiAssistanceLevel;
  final bool aiExplainInDetail;
  final bool autoGenerateReports;
  final bool allowRemoteSync;

  // Productivity toggles
  final bool enableCalendar;
  final bool enableTasks;
  final bool enableNotes;
  final bool enableProjects;
  final bool enableWidgets;

  // Device capabilities (read‑only, filled by discovery)
  final List<DevicePlatform> platforms; // e.g. [DevicePlatform.macOS]
  final bool supportsBluetooth;
  final bool supportsNfc;
  final bool syncEnabled;

  // Misc
  final int schemaVersion;
  final DateTime lastUpdated;

  UserPreferences({
    // General UI
    this.nickname = '',
    this.locale = 'en_US',
    this.region = 'US',
    this.secondaryLanguages = const [],
    this.timeZone = 'UTC',
    this.currency = 'USD',
    this.dateFormat = 'MM/dd/yyyy',
    this.timeFormat = 'HH:mm',
    this.numberFormat = '#,##0.##',
    // Visual
    this.themeMode = ThemeModeEnum.system,
    this.visualDensity = VisualDensityEnum.standard,
    this.animationsEnabled = true,
    // Finance
    this.defaultAccountTypes = const [AccountTypeEnum.checking],
    this.trackSubscriptions = true,
    this.trackDebts = true,
    // AI
    this.enableLocalAI = true,
    this.aiAssistanceLevel = AIAssistanceLevel.standard,
    this.aiExplainInDetail = true,
    this.autoGenerateReports = false,
    this.allowRemoteSync = false,
    // Productivity
    this.enableCalendar = true,
    this.enableTasks = true,
    this.enableNotes = true,
    this.enableProjects = true,
    this.enableWidgets = true,
    // Device
    this.platforms = const [],
    this.supportsBluetooth = false,
    this.supportsNfc = false,
    this.syncEnabled = false,
    // Misc
    this.schemaVersion = 1,
    DateTime? lastUpdated,
  }) : lastUpdated = lastUpdated ?? DateTime.now();

  /// Factory that builds a [UserPreferences] from a raw JSON map.
  /// Missing keys are replaced with defaults, unknown keys are ignored.
  factory UserPreferences.fromJson(Map<String, dynamic> json) {
    return UserPreferences(
      nickname: json['nickname'] as String? ?? '',
      locale: json['locale'] as String? ?? 'en_US',
      region: json['region'] as String? ?? 'US',
      secondaryLanguages: (json['secondaryLanguages'] as List<dynamic>?)
              ?.map((e) => e as String)
              .toList() ??
          const [],
      timeZone: json['timeZone'] as String? ?? 'UTC',
      currency: json['currency'] as String? ?? 'USD',
      dateFormat: json['dateFormat'] as String? ?? 'MM/dd/yyyy',
      timeFormat: json['timeFormat'] as String? ?? 'HH:mm',
      numberFormat: json['numberFormat'] as String? ?? '#,##0.##',
      themeMode: ThemeModeEnumExtension.fromString(
          json['themeMode'] as String? ?? 'system'),
      visualDensity: VisualDensityEnumExtension.fromString(
          json['visualDensity'] as String? ?? 'standard'),
      animationsEnabled: json['animationsEnabled'] as bool? ?? true,
      defaultAccountTypes: (json['defaultAccountTypes'] as List<dynamic>?)
              ?.map((e) => AccountTypeEnumExtension.fromString(e as String))
              .toList() ??
          const [AccountTypeEnum.checking],
      trackSubscriptions: json['trackSubscriptions'] as bool? ?? true,
      trackDebts: json['trackDebts'] as bool? ?? true,
      enableLocalAI: json['enableLocalAI'] as bool? ?? true,
      aiAssistanceLevel: AIAssistanceLevelExtension.fromString(
          json['aiAssistanceLevel'] as String? ?? 'standard'),
      aiExplainInDetail: json['aiExplainInDetail'] as bool? ?? true,
      autoGenerateReports: json['autoGenerateReports'] as bool? ?? false,
      allowRemoteSync: json['allowRemoteSync'] as bool? ?? false,
      enableCalendar: json['enableCalendar'] as bool? ?? true,
      enableTasks: json['enableTasks'] as bool? ?? true,
      enableNotes: json['enableNotes'] as bool? ?? true,
      enableProjects: json['enableProjects'] as bool? ?? true,
      enableWidgets: json['enableWidgets'] as bool? ?? true,
      platforms: (json['platforms'] as List<dynamic>?)
              ?.map((e) => DevicePlatformExtension.fromString(e as String))
              .toList() ??
          const [],
      supportsBluetooth: json['supportsBluetooth'] as bool? ?? false,
      supportsNfc: json['supportsNfc'] as bool? ?? false,
      syncEnabled: json['syncEnabled'] as bool? ?? false,
      schemaVersion: json['schemaVersion'] as int? ?? 1,
      lastUpdated: json['lastUpdated'] != null
          ? DateTime.parse(json['lastUpdated'] as String)
          : DateTime.now(),
    );
  }

  /// Serialises the model to JSON ready for persistence.
  Map<String, dynamic> toJson() => {
        'nickname': nickname,
        'locale': locale,
        'region': region,
        'secondaryLanguages': secondaryLanguages,
        'timeZone': timeZone,
        'currency': currency,
        'dateFormat': dateFormat,
        'timeFormat': timeFormat,
        'numberFormat': numberFormat,
        'themeMode': themeMode.name,
        'visualDensity': visualDensity.name,
        'animationsEnabled': animationsEnabled,
        'defaultAccountTypes':
            defaultAccountTypes.map((e) => e.name).toList(),
        'trackSubscriptions': trackSubscriptions,
        'trackDebts': trackDebts,
        'enableLocalAI': enableLocalAI,
        'aiAssistanceLevel': aiAssistanceLevel.name,
        'aiExplainInDetail': aiExplainInDetail,
        'autoGenerateReports': autoGenerateReports,
        'allowRemoteSync': allowRemoteSync,
        'enableCalendar': enableCalendar,
        'enableTasks': enableTasks,
        'enableNotes': enableNotes,
        'enableProjects': enableProjects,
        'enableWidgets': enableWidgets,
        'platforms': platforms.map((e) => e.name).toList(),
        'supportsBluetooth': supportsBluetooth,
        'supportsNfc': supportsNfc,
        'syncEnabled': syncEnabled,
        'schemaVersion': schemaVersion,
        'lastUpdated': lastUpdated.toIso8601String(),
      };

  @override
  List<Object?> get props => [
        nickname,
        locale,
        region,
        secondaryLanguages,
        timeZone,
        currency,
        dateFormat,
        timeFormat,
        numberFormat,
        themeMode,
        visualDensity,
        animationsEnabled,
        defaultAccountTypes,
        trackSubscriptions,
        trackDebts,
        enableLocalAI,
        aiAssistanceLevel,
        aiExplainInDetail,
        autoGenerateReports,
        allowRemoteSync,
        enableCalendar,
        enableTasks,
        enableNotes,
        enableProjects,
        enableWidgets,
        platforms,
        supportsBluetooth,
        supportsNfc,
        syncEnabled,
        schemaVersion,
        lastUpdated,
      ];
}

// ---------------------------------------------------------------------------
// Enumerations & extensions used by the model
// ---------------------------------------------------------------------------

enum ThemeModeEnum { light, dark, system }

extension ThemeModeEnumExtension on ThemeModeEnum {
  static ThemeModeEnum fromString(String value) {
    switch (value.toLowerCase()) {
      case 'light':
        return ThemeModeEnum.light;
      case 'dark':
        return ThemeModeEnum.dark;
      default:
        return ThemeModeEnum.system;
    }
  }
}

enum VisualDensityEnum { compact, standard, comfortable }

extension VisualDensityEnumExtension on VisualDensityEnum {
  static VisualDensityEnum fromString(String value) {
    switch (value.toLowerCase()) {
      case 'compact':
        return VisualDensityEnum.compact;
      case 'comfortable':
        return VisualDensityEnum.comfortable;
      default:
        return VisualDensityEnum.standard;
    }
  }
}

enum AccountTypeEnum { checking, savings, credit, cash, unknown }

extension AccountTypeEnumExtension on AccountTypeEnum {
  static AccountTypeEnum fromString(String value) {
    switch (value.toLowerCase()) {
      case 'checking':
        return AccountTypeEnum.checking;
      case 'savings':
        return AccountTypeEnum.savings;
      case 'credit':
        return AccountTypeEnum.credit;
      case 'cash':
        return AccountTypeEnum.cash;
      default:
        return AccountTypeEnum.unknown;
    }
  }
}

enum AIAssistanceLevel { minimal, standard, full }

extension AIAssistanceLevelExtension on AIAssistanceLevel {
  static AIAssistanceLevel fromString(String value) {
    switch (value.toLowerCase()) {
      case 'minimal':
        return AIAssistanceLevel.minimal;
      case 'full':
        return AIAssistanceLevel.full;
      default:
        return AIAssistanceLevel.standard;
    }
  }
}

enum DevicePlatform { macOS, windows, linux, android, iOS }

extension DevicePlatformExtension on DevicePlatform {
  static DevicePlatform fromString(String value) {
    switch (value.toLowerCase()) {
      case 'macos':
        return DevicePlatform.macOS;
      case 'windows':
        return DevicePlatform.windows;
      case 'linux':
        return DevicePlatform.linux;
      case 'android':
        return DevicePlatform.android;
      case 'ios':
        return DevicePlatform.iOS;
      default:
        return DevicePlatform.macOS; // fallback – will be overridden by discovery
    }
  }
}
