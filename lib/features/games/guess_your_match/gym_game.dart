import 'dart:math';

import 'package:cuk_commit/features/games/guess_your_match/gym_card.dart';
import 'package:cuk_commit/features/games/guess_your_match/gym_prompts.dart';
import 'package:cuk_commit/features/games/shared/invite_model.dart';
import 'package:flutter/material.dart';

class GymSubmission {
  final List<int> answers;
  final List<int> guesses;

  const GymSubmission({required this.answers, required this.guesses});
}

class GymState {
  final List<GymPrompt> prompts;
  final Map<String, GymSubmission> submissions;

  const GymState({required this.prompts, required this.submissions});

  bool isComplete(String userA, String userB) =>
      prompts.isNotEmpty &&
      submissions.containsKey(userA) &&
      submissions.containsKey(userB);

  int scoreFor(String guesserId, String targetId) {
    final g = submissions[guesserId];
    final t = submissions[targetId];
    if (g == null || t == null) return 0;
    int score = 0;
    for (int i = 0; i < prompts.length; i++) {
      if (i < g.guesses.length &&
          i < t.answers.length &&
          g.guesses[i] == t.answers[i]) {
        score++;
      }
    }
    return score;
  }
}

GymState reduceGymState(InviteEnvelope envelope) {
  final includeSpicy = envelope.invite.includeSpicy;
  final rawIds = envelope.invite.data['promptIds'];
  final prompts = <GymPrompt>[];

  if (rawIds is List) {
    for (final id in rawIds) {
      final p = findGymPromptById(id.toString());
      if (p != null && (includeSpicy || !p.isSpicy)) {
        prompts.add(p);
      }
    }
  }

  final submissions = <String, GymSubmission>{};
  for (final event in envelope.events) {
    if (event.action != GameAction.move) continue;
    // One submission per user; ignore duplicates.
    if (submissions.containsKey(event.senderId)) continue;

    final rawAnswers = event.data['answers'];
    final rawGuesses = event.data['guesses'];
    if (rawAnswers is! List || rawGuesses is! List) continue;
    if (rawAnswers.length != prompts.length ||
        rawGuesses.length != prompts.length) {
      continue;
    }

    final answers = rawAnswers.map((e) => (e as num).toInt()).toList();
    final guesses = rawGuesses.map((e) => (e as num).toInt()).toList();
    submissions[event.senderId] =
        GymSubmission(answers: answers, guesses: guesses);
  }

  return GymState(prompts: prompts, submissions: submissions);
}

class GuessYourMatchGame extends MiniGameDefinition {
  static const int roundSize = 5;

  @override
  GameType get type => GameType.guessYourMatch;

  @override
  String get title => 'Guess Your Match';

  @override
  String get subtitle => 'Pick your answers & guess theirs (5 prompts)';

  @override
  IconData get icon => Icons.psychology_rounded;

  @override
  Map<String, dynamic> createInviteData({required bool includeSpicy}) {
    final pool = kGymPrompts
        .where((p) => includeSpicy || !p.isSpicy)
        .toList()
      ..shuffle(Random());
    return {
      'promptIds': pool.take(roundSize).map((p) => p.id).toList(),
    };
  }

  @override
  Widget buildActiveCard(BuildContext context, GameCardContext cardContext) {
    final state = reduceGymState(cardContext.envelope);
    return GymCard(state: state, cardContext: cardContext);
  }

  @override
  String previewText(GameEvent event, {required bool isMe}) {
    final who = isMe ? 'You' : 'Match';
    switch (event.action) {
      case GameAction.invite:
        return event.includeSpicy
            ? '🔥 Guess Your Match invite (Spicy)'
            : '🎮 Guess Your Match invite';
      case GameAction.accept:
        return '🎮 $who accepted Guess Your Match';
      case GameAction.decline:
        return '🎮 $who declined Guess Your Match';
      case GameAction.move:
        return '🎮 $who finished Guess Your Match';
    }
  }
}
