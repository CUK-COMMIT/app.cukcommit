import 'dart:math';

import 'package:cuk_commit/features/games/shared/invite_model.dart';
import 'package:cuk_commit/features/games/would_you_rather/wyr_card.dart';
import 'package:cuk_commit/features/games/would_you_rather/wyr_questions.dart';
import 'package:flutter/material.dart';

class WyrState {
  final List<WyrQuestion> questions;
  /// questionId -> (userId -> 'a' | 'b')
  final Map<String, Map<String, String>> answers;

  const WyrState({
    required this.questions,
    required this.answers,
  });

  int matchedCount(String userA, String userB) {
    int matched = 0;
    for (final q in questions) {
      final map = answers[q.id];
      if (map == null) continue;
      final a = map[userA];
      final b = map[userB];
      if (a != null && b != null && a == b) matched++;
    }
    return matched;
  }

  int answeredCountFor(String userId) {
    int count = 0;
    for (final q in questions) {
      if (answers[q.id]?.containsKey(userId) == true) count++;
    }
    return count;
  }

  bool isComplete(String userA, String userB) {
    return questions.isNotEmpty &&
        answeredCountFor(userA) >= questions.length &&
        answeredCountFor(userB) >= questions.length;
  }
}

WyrState reduceWyrState(InviteEnvelope envelope) {
  final includeSpicy = envelope.invite.includeSpicy;
  final rawIds = envelope.invite.data['questionIds'];
  final questions = <WyrQuestion>[];

  if (rawIds is List) {
    for (final id in rawIds) {
      final q = findWyrQuestionById(id.toString());
      if (q != null && (includeSpicy || !q.isSpicy)) {
        questions.add(q);
      }
    }
  }

  final validIds = questions.map((q) => q.id).toSet();
  final answers = <String, Map<String, String>>{};

  for (final event in envelope.events) {
    if (event.action != GameAction.move) continue;
    final qId = event.data['questionId']?.toString();
    final choice = event.data['choice']?.toString();
    if (qId == null || !validIds.contains(qId)) continue;
    if (choice != 'a' && choice != 'b') continue;

    final perQuestion = answers.putIfAbsent(qId, () => {});
    // One response per user per question; ignore duplicates.
    if (choice != null) {
      perQuestion.putIfAbsent(event.senderId, () => choice);
    }
  }

  return WyrState(questions: questions, answers: answers);
}

class WouldYouRatherGame extends MiniGameDefinition {
  static const int roundSize = 5;

  @override
  GameType get type => GameType.wouldYouRather;

  @override
  String get title => 'Would You Rather';

  @override
  String get subtitle => '5 quick questions to spark a convo (spicy opt-in)';

  @override
  IconData get icon => Icons.question_answer_rounded;

  @override
  Map<String, dynamic> createInviteData({required bool includeSpicy}) {
    final pool = kWyrQuestions
        .where((q) => includeSpicy || !q.isSpicy)
        .toList()
      ..shuffle(Random());
    return {
      'questionIds': pool.take(roundSize).map((q) => q.id).toList(),
    };
  }

  @override
  Widget buildActiveCard(BuildContext context, GameCardContext cardContext) {
    final state = reduceWyrState(cardContext.envelope);
    return WyrCard(
      state: state,
      cardContext: cardContext,
    );
  }

  @override
  String previewText(GameEvent event, {required bool isMe}) {
    final who = isMe ? 'You' : 'Match';
    switch (event.action) {
      case GameAction.invite:
        return event.includeSpicy
            ? '🔥 Would You Rather invite (Spicy)'
            : '🎮 Would You Rather invite';
      case GameAction.accept:
        return '🎮 $who accepted Would You Rather';
      case GameAction.decline:
        return '🎮 $who declined Would You Rather';
      case GameAction.move:
        return '🎮 $who answered in Would You Rather';
    }
  }
}
