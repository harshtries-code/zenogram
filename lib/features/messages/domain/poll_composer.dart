import 'package:flutter/foundation.dart';

/// A poll being composed.
@immutable
class PollDraft {
  const PollDraft({
    required this.question,
    required this.options,
    required this.isAnonymous,
    required this.allowMultipleAnswers,
    required this.isQuiz,
    required this.correctOptionId,
    required this.explanation,
  });

  factory PollDraft.blank() => const PollDraft(
    question: '',
    options: ['', ''],
    isAnonymous: true,
    allowMultipleAnswers: false,
    isQuiz: false,
    correctOptionId: 0,
    explanation: '',
  );

  final String question;
  final List<String> options;
  final bool isAnonymous;
  final bool allowMultipleAnswers;
  final bool isQuiz;
  final int correctOptionId;
  final String explanation;

  PollDraft copyWith({
    String? question,
    List<String>? options,
    bool? isAnonymous,
    bool? allowMultipleAnswers,
    bool? isQuiz,
    int? correctOptionId,
    String? explanation,
  }) {
    return PollDraft(
      question: question ?? this.question,
      options: options ?? this.options,
      isAnonymous: isAnonymous ?? this.isAnonymous,
      allowMultipleAnswers: allowMultipleAnswers ?? this.allowMultipleAnswers,
      isQuiz: isQuiz ?? this.isQuiz,
      correctOptionId: correctOptionId ?? this.correctOptionId,
      explanation: explanation ?? this.explanation,
    );
  }

  /// Serializes to a TDLib `inputMessagePoll`.
  Map<String, dynamic> toInputJson() {
    return {
      '@type': 'inputMessagePoll',
      'question': _text(question.trim()),
      'options': [
        for (final option in options)
          if (option.trim().isNotEmpty) _text(option.trim()),
      ],
      'is_anonymous': isAnonymous,
      'type': isQuiz
          ? {
              '@type': 'pollTypeQuiz',
              'correct_option_id': correctOptionId,
              'explanation': _text(explanation.trim()),
            }
          : {
              '@type': 'pollTypeRegular',
              'allow_multiple_answers': allowMultipleAnswers,
            },
      'open_period': 0,
      'close_date': 0,
      'is_closed': false,
    };
  }

  Map<String, dynamic> _text(String value) {
    return {'@type': 'formattedText', 'text': value, 'entities': const []};
  }
}

/// Validates a draft against the server's limits. Returns the first
/// problem, if any.
String? validatePollDraft(PollDraft draft) {
  final question = draft.question.trim();
  if (question.isEmpty) {
    return 'Ask a question first.';
  }
  if (question.length > 255) {
    return 'Questions hold 255 characters at most.';
  }
  final options = [
    for (final option in draft.options)
      if (option.trim().isNotEmpty) option.trim(),
  ];
  if (options.length < 2) {
    return 'Add at least two answer options.';
  }
  if (options.length > 10) {
    return 'Polls hold 10 options at most.';
  }
  for (final option in options) {
    if (option.length > 100) {
      return 'Options hold 100 characters at most.';
    }
  }
  if (draft.isQuiz &&
      (draft.correctOptionId < 0 || draft.correctOptionId >= options.length)) {
    return 'Pick the correct answer.';
  }
  return null;
}
