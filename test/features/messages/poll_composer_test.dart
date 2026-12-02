import 'package:flutter_test/flutter_test.dart';
import 'package:zenogram/features/messages/domain/poll_composer.dart';

void main() {
  group('validatePollDraft', () {
    test('accepts a regular poll', () {
      expect(
        validatePollDraft(
          PollDraft.blank().copyWith(
            question: 'Lunch?',
            options: ['Pizza', 'Sushi'],
          ),
        ),
        isNull,
      );
    });

    test('rejects missing questions and options', () {
      expect(validatePollDraft(PollDraft.blank()), isNotNull);
      expect(
        validatePollDraft(
          PollDraft.blank().copyWith(question: 'Q?', options: ['Only']),
        ),
        isNotNull,
      );
    });

    test('enforces length limits', () {
      expect(
        validatePollDraft(
          PollDraft.blank().copyWith(question: 'x' * 256, options: ['a', 'b']),
        ),
        isNotNull,
      );
      expect(
        validatePollDraft(
          PollDraft.blank().copyWith(question: 'Q?', options: ['x' * 101, 'b']),
        ),
        isNotNull,
      );
    });

    test('requires a correct answer for quizzes', () {
      expect(
        validatePollDraft(
          PollDraft.blank().copyWith(
            question: 'Q?',
            options: ['a', 'b'],
            isQuiz: true,
            correctOptionId: 5,
          ),
        ),
        isNotNull,
      );
      expect(
        validatePollDraft(
          PollDraft.blank().copyWith(
            question: 'Q?',
            options: ['a', 'b'],
            isQuiz: true,
            correctOptionId: 1,
          ),
        ),
        isNull,
      );
    });
  });

  group('PollDraft.toInputJson', () {
    test('builds regular poll input', () {
      final json = PollDraft.blank()
          .copyWith(question: 'Q?', options: ['a', 'b'])
          .toInputJson();

      expect(json['@type'], 'inputMessagePoll');
      expect(json['is_anonymous'], isTrue);
      final type = json['type'] as Map<String, dynamic>;
      expect(type['@type'], 'pollTypeRegular');
      expect(type['allow_multiple_answers'], isFalse);
      expect((json['options'] as List).length, 2);
    });

    test('builds quiz input with explanation', () {
      final json = PollDraft.blank()
          .copyWith(
            question: 'Q?',
            options: ['a', 'b'],
            isQuiz: true,
            correctOptionId: 1,
            explanation: 'Because.',
          )
          .toInputJson();

      final type = json['type'] as Map<String, dynamic>;
      expect(type['@type'], 'pollTypeQuiz');
      expect(type['correct_option_id'], 1);
      final explanation = type['explanation'] as Map<String, dynamic>;
      expect(explanation['text'], 'Because.');
    });
  });
}
