// lib/state/questionnaire_state.dart

import 'package:flutter/foundation.dart';

/// Represents the progress of the initial questionnaire.
enum QuestionnaireStatus { notStarted, inProgress, completed }

extension QuestionnaireStatusExtension on QuestionnaireStatus {
  static QuestionnaireStatus fromString(String value) {
    switch (value) {
      case 'inProgress':
        return QuestionnaireStatus.inProgress;
      case 'completed':
        return QuestionnaireStatus.completed;
      case 'notStarted':
      default:
        return QuestionnaireStatus.notStarted;
    }
    }
  String get name => toString().split('.').last;
}

/// Simple immutable holder for questionnaire status and current step.
@immutable
class QuestionnaireState {
  final QuestionnaireStatus status;
  final int currentStep;

  const QuestionnaireState({
    this.status = QuestionnaireStatus.notStarted,
    this.currentStep = 0,
  });

  QuestionnaireState copyWith({
    QuestionnaireStatus? status,
    int? currentStep,
  }) {
    return QuestionnaireState(
      status: status ?? this.status,
      currentStep: currentStep ?? this.currentStep,
    );
  }
}
