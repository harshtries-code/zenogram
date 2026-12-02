import 'package:flutter/foundation.dart';

/// Whether the Stop control shows for a poll: own open polls only.
bool canStopPoll({required bool isOutgoing, required PollData? poll}) {
  return isOutgoing && poll != null && !poll.isClosed;
}

/// Whether the voters list is available: public polls with votes.
bool canSeePollVoters(PollData? poll) {
  return poll != null && !poll.isAnonymous && poll.totalVoterCount > 0;
}

/// One raw voter row from `getPollVoters`.
@immutable
class PollVoterRow {
  const PollVoterRow({required this.userId, required this.chatId});

  final int? userId;
  final int? chatId;
}

/// One page of `getPollVoters`.
@immutable
class PollVotersPage {
  const PollVotersPage({required this.rows, required this.totalCount});

  final List<PollVoterRow> rows;
  final int totalCount;
}

/// One voter with a resolved display name.
@immutable
class PollVoterEntry {
  const PollVoterEntry({required this.displayName, required this.isChat});

  final String displayName;
  final bool isChat;
}

/// One option's voters with resolved names.
@immutable
class ResolvedPollVoters {
  const ResolvedPollVoters({required this.voters, required this.totalCount});

  final List<PollVoterEntry> voters;
  final int totalCount;
}

/// Parses a `getPollVoters` response.
PollVotersPage parsePollVoters(Map<String, dynamic>? response) {
  final total = response?['total_count'] as int? ?? 0;
  final senders = response?['senders'];
  if (senders is! List) {
    return PollVotersPage(rows: const [], totalCount: total);
  }
  return PollVotersPage(
    rows: [
      for (final raw in senders.whereType<Map<String, dynamic>>())
        PollVoterRow(
          userId: raw['user_id'] as int?,
          chatId: raw['chat_id'] as int?,
        ),
    ],
    totalCount: total,
  );
}

/// A poll attached to a message.
@immutable
class PollData {
  const PollData({
    required this.question,
    required this.options,
    required this.totalVoterCount,
    required this.isClosed,
    required this.isAnonymous,
    this.isQuiz = false,
    this.allowMultipleAnswers = false,
  });

  final String question;
  final List<PollOptionData> options;
  final int totalVoterCount;
  final bool isClosed;
  final bool isAnonymous;
  final bool isQuiz;
  final bool allowMultipleAnswers;

  bool get hasVoted => options.any((option) => option.isChosen);
}

/// Computes the `setPollAnswer` option list for tapping [index].
///
/// Regular polls retract on tapping the chosen option; multiple-answer
/// polls toggle; quiz polls always send the tapped option (the server
/// accepts the first answer only).
List<int> resolveVoteOptionIds(PollData? poll, int index) {
  if (poll == null || poll.isQuiz) {
    return [index];
  }
  final chosen = [
    for (var i = 0; i < poll.options.length; i++)
      if (poll.options[i].isChosen) i,
  ];
  if (!poll.allowMultipleAnswers) {
    return chosen.contains(index) ? const [] : [index];
  }
  if (chosen.contains(index)) {
    return chosen.where((i) => i != index).toList(growable: false);
  }
  return [...chosen, index];
}

@immutable
class PollOptionData {
  const PollOptionData({
    required this.text,
    required this.voterCount,
    required this.votePercentage,
    required this.isChosen,
  });

  final String text;
  final int voterCount;
  final int votePercentage;
  final bool isChosen;
}

/// Extracts poll results from a TDLib message content object.
///
/// Returns null for non-poll content and for polls without options.
PollData? parsePoll(Map<String, dynamic>? content) {
  if ((content?['@type'] as String?) != 'messagePoll') {
    return null;
  }
  final poll = content?['poll'] as Map<String, dynamic>?;
  if (poll == null) {
    return null;
  }
  final rawOptions = poll['options'];
  if (rawOptions is! List || rawOptions.isEmpty) {
    return null;
  }
  final question =
      (poll['question'] as Map<String, dynamic>?)?['text'] as String? ?? '';
  final options = <PollOptionData>[];
  for (final raw in rawOptions.whereType<Map<String, dynamic>>()) {
    final text =
        (raw['text'] as Map<String, dynamic>?)?['text'] as String? ?? '';
    options.add(
      PollOptionData(
        text: text,
        voterCount: raw['voter_count'] as int? ?? 0,
        votePercentage: raw['vote_percentage'] as int? ?? 0,
        isChosen: raw['is_chosen'] as bool? ?? false,
      ),
    );
  }
  if (options.isEmpty) {
    return null;
  }
  final type = poll['type'] as Map<String, dynamic>?;
  final isQuiz = type?['@type'] == 'pollTypeQuiz';
  return PollData(
    question: question.trim().isEmpty ? 'Poll' : question.trim(),
    options: options,
    totalVoterCount: poll['total_voter_count'] as int? ?? 0,
    isClosed: poll['is_closed'] as bool? ?? false,
    isAnonymous: poll['is_anonymous'] as bool? ?? true,
    isQuiz: isQuiz,
    allowMultipleAnswers:
        !isQuiz && (type?['allow_multiple_answers'] as bool? ?? false),
  );
}
