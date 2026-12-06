// lib/services/configuration_service.dart

import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../models/user_preferences.dart';
import '../state/questionnaire_state.dart';

/// Service responsible for persisting and retrieving the user preferences
/// per account, as well as the questionnaire progress. It uses the same
/// `SharedPreferences` mechanism already employed throughout the project
/// (e.g. for AI profile, category cache, etc.).
///
/// The service is a `ChangeNotifier` so UI widgets can listen to changes
/// and rebuild automatically.
class ConfigurationService extends ChangeNotifier {
  final SharedPreferences _prefs;
  final String accountId;

  late UserPreferences _preferences;
  UserPreferences get preferences => _preferences;

  late QuestionnaireState _questionnaire;
  QuestionnaireState get questionnaire => _questionnaire;

  ConfigurationService(this._prefs, this.accountId) {
    _load();
  }

  /// Private helper that loads both the preferences and the questionnaire
  /// state from SharedPreferences. If no data exists, sensible defaults are
  /// created.
  void _load() {
    // ---------- Preferences ----------
    final prefKey = 'prefs_${accountId}_userPreferences';
    final prefJson = _prefs.getString(prefKey);
    if (prefJson != null) {
      try {
        final Map<String, dynamic> map = jsonDecode(prefJson);
        _preferences = UserPreferences.fromJson(map);
      } catch (_) {
        // Corrupted JSON – fall back to defaults.
        _preferences = UserPreferences();
      }
    } else {
      // No stored preferences – use defaults.
      _preferences = UserPreferences();
    }

    // ---------- Questionnaire ----------
    final qKey = 'prefs_${accountId}_questionnaireStatus';
    final statusString = _prefs.getString(qKey) ?? 'notStarted';
    final status = QuestionnaireStatusExtension.fromString(statusString);
    final stepKey = 'prefs_${accountId}_questionnaireStep';
    final step = _prefs.getInt(stepKey) ?? 0;
    _questionnaire = QuestionnaireState(status: status, currentStep: step);
  }

  /// Persist the current preferences to SharedPreferences.
  Future<void> savePreferences() async {
    final prefKey = 'prefs_${accountId}_userPreferences';
    final json = jsonEncode(_preferences.toJson());
    await _prefs.setString(prefKey, json);
    notifyListeners();
  }

  /// Persist questionnaire progress (status + step).
  Future<void> saveQuestionnaire() async {
    final qKey = 'prefs_${accountId}_questionnaireStatus';
    final stepKey = 'prefs_${accountId}_questionnaireStep';
    await _prefs.setString(qKey, _questionnaire.status.name);
    await _prefs.setInt(stepKey, _questionnaire.currentStep);
    notifyListeners();
  }

  /// Update preferences partially – callers provide a function that mutates
  /// a copy of the current object. This avoids having to recreate the whole
  /// object manually.
  void updatePreferences(void Function(UserPreferencesBuilder) updater) {
    final builder = UserPreferencesBuilder(_preferences);
    updater(builder);
    _preferences = builder.build();
    // Persist immediately (progressive save).
    savePreferences();
  }

  /// Advance questionnaire to the next step and persist.
  Future<void> advanceQuestionnaire() async {
    _questionnaire = _questionnaire.copyWith(
      currentStep: _questionnaire.currentStep + 1,
      status: QuestionnaireStatus.inProgress,
    );
    await saveQuestionnaire();
  }

  /// Mark questionnaire as completed.
  Future<void> completeQuestionnaire() async {
    _questionnaire = _questionnaire.copyWith(
      status: QuestionnaireStatus.completed,
    );
    await saveQuestionnaire();
  }
}

/// Helper builder for immutable `UserPreferences`. Allows selective field
/// updates without exposing a mutable model.
class UserPreferencesBuilder {
  String nickname;
  String locale;
  String region;
  List<String> secondaryLanguages;
  String timeZone;
  String currency;
  String dateFormat;
  String timeFormat;
  String numberFormat;
  ThemeModeEnum themeMode;
  VisualDensityEnum visualDensity;
  bool animationsEnabled;
  List<AccountTypeEnum> defaultAccountTypes;
  bool trackSubscriptions;
  bool trackDebts;
  bool enableLocalAI;
  AIAssistanceLevel aiAssistanceLevel;
  bool aiExplainInDetail;
  bool autoGenerateReports;
  bool allowRemoteSync;
  bool enableCalendar;
  bool enableTasks;
  bool enableNotes;
  bool enableProjects;
  bool enableWidgets;
  List<DevicePlatform> platforms;
  bool supportsBluetooth;
  bool supportsNfc;
  bool syncEnabled;
  int schemaVersion;
  DateTime lastUpdated;

  UserPreferencesBuilder(UserPreferences source)
      : nickname = source.nickname,
        locale = source.locale,
        region = source.region,
        secondaryLanguages = List<String>.from(source.secondaryLanguages),
        timeZone = source.timeZone,
        currency = source.currency,
        dateFormat = source.dateFormat,
        timeFormat = source.timeFormat,
        numberFormat = source.numberFormat,
        themeMode = source.themeMode,
        visualDensity = source.visualDensity,
        animationsEnabled = source.animationsEnabled,
        defaultAccountTypes = List<AccountTypeEnum>.from(source.defaultAccountTypes),
        trackSubscriptions = source.trackSubscriptions,
        trackDebts = source.trackDebts,
        enableLocalAI = source.enableLocalAI,
        aiAssistanceLevel = source.aiAssistanceLevel,
        aiExplainInDetail = source.aiExplainInDetail,
        autoGenerateReports = source.autoGenerateReports,
        allowRemoteSync = source.allowRemoteSync,
        enableCalendar = source.enableCalendar,
        enableTasks = source.enableTasks,
        enableNotes = source.enableNotes,
        enableProjects = source.enableProjects,
        enableWidgets = source.enableWidgets,
        platforms = List<DevicePlatform>.from(source.platforms),
        supportsBluetooth = source.supportsBluetooth,
        supportsNfc = source.supportsNfc,
        syncEnabled = source.syncEnabled,
        schemaVersion = source.schemaVersion,
        lastUpdated = source.lastUpdated;

  UserPreferences build() => UserPreferences(
        nickname: nickname,
        locale: locale,
        region: region,
        secondaryLanguages: secondaryLanguages,
        timeZone: timeZone,
        currency: currency,
        dateFormat: dateFormat,
        timeFormat: timeFormat,
        numberFormat: numberFormat,
        themeMode: themeMode,
        visualDensity: visualDensity,
        animationsEnabled: animationsEnabled,
        defaultAccountTypes: defaultAccountTypes,
        trackSubscriptions: trackSubscriptions,
        trackDebts: trackDebts,
        enableLocalAI: enableLocalAI,
        aiAssistanceLevel: aiAssistanceLevel,
        aiExplainInDetail: aiExplainInDetail,
        autoGenerateReports: autoGenerateReports,
        allowRemoteSync: allowRemoteSync,
        enableCalendar: enableCalendar,
        enableTasks: enableTasks,
        enableNotes: enableNotes,
        enableProjects: enableProjects,
        enableWidgets: enableWidgets,
        platforms: platforms,
        supportsBluetooth: supportsBluetooth,
        supportsNfc: supportsNfc,
        syncEnabled: syncEnabled,
        schemaVersion: schemaVersion,
        lastUpdated: DateTime.now(),
      );
}
