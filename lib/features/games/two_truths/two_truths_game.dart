import 'package:cuk_commit/features/games/shared/invite_model.dart';
import 'package:cuk_commit/features/games/two_truths/two_truths_card.dart';
import 'package:cuk_commit/features/games/two_truths/two_truths_store.dart';
import 'package:flutter/material.dart';

class TwoTruthsSubmission {
  final List<String> statements;
  final String hash;
  final int? revealedLieIndex;
  final String? revealedSalt;

  const TwoTruthsSubmission({
    required this.statements,
    required this.hash,
    this.revealedLieIndex,
    this.revealedSalt,
  });

  bool get hasReveal => revealedLieIndex != null && revealedSalt != null;

  bool get isRevealValid {
    if (!hasReveal) return false;
    return TwoTruthsStore.computeHash(revealedLieIndex!, revealedSalt!) == hash;
  }
}

class TwoTruthsState {
  final Map<String, TwoTruthsSubmission> submissions;
  /// guesserUserId -> guessed statement index (0..2)
  final Map<String, int> guessesByUser;

  const TwoTruthsState({
    required this.submissions,
    required this.guessesByUser,
  });
}

TwoTruthsState reduceTwoTruthsState(InviteEnvelope envelope) {
  final submissions = <String, TwoTruthsSubmission>{};
  final guesses = <String, int>{};

  for (final event in envelope.events) {
    if (event.action != GameAction.move) continue;
    final data = event.data;

    // 1. Author submits statements + SHA-256 hash (first submission wins)
    if (data['statements'] is List && data['hash'] is String) {
      if (!submissions.containsKey(event.senderId)) {
        final list = (data['statements'] as List)
            .map((e) => e.toString())
            .toList();
        if (list.length == 3) {
          submissions[event.senderId] = TwoTruthsSubmission(
            statements: list,
            hash: data['hash'] as String,
          );
        }
      }
      continue;
    }

    // 2. Match submits a single guess (0..2)
    if (data['guess'] is num) {
      final g = (data['guess'] as num).toInt();
      if (g >= 0 && g <= 2) {
        guesses.putIfAbsent(event.senderId, () => g);
      }
      continue;
    }

    // 3. Author reveals lieIndex + salt (must match committed hash)
    if (data['lieIndex'] is num && data['salt'] is String) {
      final existing = submissions[event.senderId];
      if (existing != null && !existing.hasReveal) {
        final lieIndex = (data['lieIndex'] as num).toInt();
        final salt = data['salt'] as String;
        if (TwoTruthsStore.computeHash(lieIndex, salt) == existing.hash) {
          submissions[event.senderId] = TwoTruthsSubmission(
            statements: existing.statements,
            hash: existing.hash,
            revealedLieIndex: lieIndex,
            revealedSalt: salt,
          );
        }
      }
    }
  }

  return TwoTruthsState(submissions: submissions, guessesByUser: guesses);
}

class TwoTruthsGame extends MiniGameDefinition {
  @override
  GameType get type => GameType.twoTruthsAndALie;

  @override
  String get title => 'Two Truths & a Lie';

  @override
  String get subtitle => 'Write 3 statements & spot each other\'s lie';

  @override
  IconData get icon => Icons.fact_check_rounded;

  @override
  Map<String, dynamic> createInviteData({required bool includeSpicy}) => {};

  @override
  Widget buildActiveCard(BuildContext context, GameCardContext cardContext) {
    final state = reduceTwoTruthsState(cardContext.envelope);
    return TwoTruthsCard(state: state, cardContext: cardContext);
  }

  @override
  String previewText(GameEvent event, {required bool isMe}) {
    final who = isMe ? 'You' : 'Match';
    switch (event.action) {
      case GameAction.invite:
        return event.includeSpicy
            ? '🔥 Two Truths & a Lie invite (Spicy)'
            : '🎮 Two Truths & a Lie invite';
      case GameAction.accept:
        return '🎮 $who accepted Two Truths & a Lie';
      case GameAction.decline:
        return '🎮 $who declined Two Truths & a Lie';
      case GameAction.move:
        return '🎮 $who played in Two Truths & a Lie';
    }
  }
}
