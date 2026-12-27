import 'package:cuk_commit/features/games/guess_your_match/gym_game.dart';
import 'package:cuk_commit/features/games/shared/invite_model.dart';
import 'package:cuk_commit/features/games/two_truths/two_truths_game.dart';
import 'package:cuk_commit/features/games/would_you_rather/wyr_game.dart';

/// Central registry. Adding a game = one new folder + one line here.
class GameRegistry {
  GameRegistry._();

  static final List<MiniGameDefinition> all = [
    WouldYouRatherGame(),
    GuessYourMatchGame(),
    TwoTruthsGame(),
  ];

  static MiniGameDefinition byType(GameType type) {
    return all.firstWhere((g) => g.type == type);
  }

  /// Resolves an invite envelope from all raw messages in a room, enforcing:
  /// - Only the two people in the chat can act.
  /// - Only the invited person can accept or decline.
  /// - First accept/decline wins; duplicates are ignored.
  /// - Events arriving after expiry are ignored while pending.
  static InviteEnvelope resolveEnvelope({
    required GameEvent invite,
    required List<GameEvent> allEvents,
    required String userA,
    required String userB,
  }) {
    final allowedUsers = {userA, userB};
    final related = <GameEvent>[];
    InviteStatus status = InviteStatus.pending;

    for (final event in allEvents) {
      if (event.inviteId != invite.inviteId) continue;
      if (!allowedUsers.contains(event.senderId)) continue;

      if (event.action == GameAction.invite) {
        related.add(event);
        continue;
      }

      final afterExpiry = DateTime.now().isAfter(invite.expiresAt) &&
          status == InviteStatus.pending;
      if (afterExpiry) continue;

      if (event.action == GameAction.accept) {
        if (status == InviteStatus.pending &&
            event.senderId != invite.senderId) {
          status = InviteStatus.accepted;
          related.add(event);
        }
      } else if (event.action == GameAction.decline) {
        if (status == InviteStatus.pending &&
            event.senderId != invite.senderId) {
          status = InviteStatus.declined;
          related.add(event);
        }
      } else if (event.action == GameAction.move) {
        if (status == InviteStatus.accepted) {
          related.add(event);
        }
      }
    }

    if (status == InviteStatus.pending &&
        DateTime.now().isAfter(invite.expiresAt)) {
      status = InviteStatus.expired;
    }

    return InviteEnvelope(
      invite: invite,
      status: status,
      events: related,
    );
  }

  /// Returns a friendly single-line preview for any encoded game message,
  /// or `null` if [content] is not a game message.
  static String? previewTextForContent(
    String content, {
    String? currentUserId,
  }) {
    final event = GameEvent.tryParse(content);
    if (event == null) return null;
    final game = byType(event.gameType);
    final isMe = currentUserId != null && event.senderId == currentUserId;
    return game.previewText(event, isMe: isMe);
  }
}
