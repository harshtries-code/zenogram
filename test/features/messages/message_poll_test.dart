import 'package:flutter_test/flutter_test.dart';
import 'package:zenogram/features/messages/domain/message_poll.dart';

void main() {
  group('parsePoll', () {
    test('parses a full poll with votes', () {
      final poll = parsePoll({
        '@type': 'messagePoll',
        'poll': {
          'question': {'@type': 'formattedText', 'text': 'Best color?'},
          'options': [
            {
              'text': {'@type': 'formattedText', 'text': 'Blue'},
              'voter_count': 7,
              'vote_percentage': 70,
              'is_chosen': true,
            },
            {
              'text': {'@type': 'formattedText', 'text': 'Red'},
              'voter_count': 3,
              'vote_percentage': 30,
              'is_chosen': false,
            },
          ],
          'total_voter_count': 10,
          'is_closed': false,
          'is_anonymous': false,
        },
      });

      expect(poll, isNotNull);
      expect(poll!.question, 'Best color?');
      expect(poll.options.length, 2);
      expect(poll.options.first.text, 'Blue');
      expect(poll.options.first.votePercentage, 70);
      expect(poll.hasVoted, isTrue);
      expect(poll.totalVoterCount, 10);
      expect(poll.isClosed, isFalse);
    });

    test('returns null for missing or empty polls', () {
      expect(parsePoll(null), isNull);
      expect(parsePoll({'@type': 'messageText'}), isNull);
      expect(parsePoll({'@type': 'messagePoll'}), isNull);
      expect(
        parsePoll({
          '@type': 'messagePoll',
          'poll': {'options': []},
        }),
        isNull,
      );
    });

    test('tolerates missing option fields', () {
      final poll = parsePoll({
        '@type': 'messagePoll',
        'poll': <String, dynamic>{
          'options': [
            <String, dynamic>{'text': <String, dynamic>{}},
          ],
        },
      });

      expect(poll, isNotNull);
      expect(poll!.question, 'Poll');
      expect(poll.options.single.text, '');
      expect(poll.hasVoted, isFalse);
    });
  });

  group('canStopPoll', () {
    const open = PollData(
      question: 'Q?',
      options: [],
      totalVoterCount: 0,
      isClosed: false,
      isAnonymous: true,
    );
    const closed = PollData(
      question: 'Q?',
      options: [],
      totalVoterCount: 1,
      isClosed: true,
      isAnonymous: true,
    );

    test('shows only for own open polls', () {
      expect(canStopPoll(isOutgoing: true, poll: open), isTrue);
      expect(canStopPoll(isOutgoing: true, poll: closed), isFalse);
      expect(canStopPoll(isOutgoing: false, poll: open), isFalse);
      expect(canStopPoll(isOutgoing: true, poll: null), isFalse);
    });
  });

  group('canSeePollVoters', () {
    const public = PollData(
      question: 'Q?',
      options: [],
      totalVoterCount: 3,
      isClosed: false,
      isAnonymous: false,
    );
    const anonymous = PollData(
      question: 'Q?',
      options: [],
      totalVoterCount: 3,
      isClosed: false,
      isAnonymous: true,
    );
    const empty = PollData(
      question: 'Q?',
      options: [],
      totalVoterCount: 0,
      isClosed: false,
      isAnonymous: false,
    );

    test('shows only for public polls with votes', () {
      expect(canSeePollVoters(public), isTrue);
      expect(canSeePollVoters(anonymous), isFalse);
      expect(canSeePollVoters(empty), isFalse);
      expect(canSeePollVoters(null), isFalse);
    });
  });

  group('resolveVoteOptionIds', () {
    PollData pollWith({
      bool isQuiz = false,
      bool allowMultipleAnswers = false,
      List<bool> chosen = const [false, false],
    }) {
      return PollData(
        question: 'Q?',
        options: [
          for (final isChosen in chosen)
            PollOptionData(
              text: 'opt',
              voterCount: 0,
              votePercentage: 0,
              isChosen: isChosen,
            ),
        ],
        totalVoterCount: 0,
        isClosed: false,
        isAnonymous: true,
        isQuiz: isQuiz,
        allowMultipleAnswers: allowMultipleAnswers,
      );
    }

    test('single-choice retracts on the chosen option', () {
      expect(resolveVoteOptionIds(pollWith(), 1), [1]);
      expect(resolveVoteOptionIds(pollWith(chosen: [true, false]), 0), isEmpty);
      expect(resolveVoteOptionIds(pollWith(chosen: [true, false]), 1), [1]);
    });

    test('multiple-choice toggles options', () {
      final poll = pollWith(allowMultipleAnswers: true, chosen: [true, false]);
      expect(resolveVoteOptionIds(poll, 0), isEmpty);
      expect(resolveVoteOptionIds(poll, 1), [0, 1]);
    });

    test('quiz and null polls send the tapped option', () {
      expect(resolveVoteOptionIds(pollWith(isQuiz: true), 0), [0]);
      expect(resolveVoteOptionIds(null, 2), [2]);
    });
  });

  group('parsePoll type fields', () {
    test('reads quiz and multiple-answer flags', () {
      final quiz = parsePoll({
        '@type': 'messagePoll',
        'poll': {
          'question': {'@type': 'formattedText', 'text': 'Q?'},
          'options': [
            {
              'text': {'@type': 'formattedText', 'text': 'A'},
              'voter_count': 0,
              'vote_percentage': 0,
              'is_chosen': false,
            },
          ],
          'type': {'@type': 'pollTypeQuiz'},
        },
      })!;
      expect(quiz.isQuiz, isTrue);
      expect(quiz.allowMultipleAnswers, isFalse);

      final multi = parsePoll({
        '@type': 'messagePoll',
        'poll': {
          'question': {'@type': 'formattedText', 'text': 'Q?'},
          'options': [
            {
              'text': {'@type': 'formattedText', 'text': 'A'},
              'voter_count': 0,
              'vote_percentage': 0,
              'is_chosen': false,
            },
          ],
          'type': {'@type': 'pollTypeRegular', 'allow_multiple_answers': true},
        },
      })!;
      expect(multi.isQuiz, isFalse);
      expect(multi.allowMultipleAnswers, isTrue);
    });
  });

  group('parsePollVoters', () {
    test('parses user and chat senders', () {
      final page = parsePollVoters({
        '@type': 'messageSenders',
        'total_count': 2,
        'senders': [
          {'@type': 'messageSenderUser', 'user_id': 7},
          {'@type': 'messageSenderChat', 'chat_id': -100},
        ],
      });
      expect(page.totalCount, 2);
      expect(page.rows.length, 2);
      expect(page.rows.first.userId, 7);
      expect(page.rows.last.chatId, -100);
    });

    test('tolerates missing data', () {
      expect(parsePollVoters(null).rows, isEmpty);
      expect(parsePollVoters({}).totalCount, 0);
    });
  });
}
