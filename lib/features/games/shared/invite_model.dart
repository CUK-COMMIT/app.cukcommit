import 'dart:convert';
import 'package:flutter/material.dart';

/// Prefix used to encode mini-game events inside regular chat messages
/// without changing the database schema.
const String kGameMessagePrefix = '[[CUK_GAME]]:';

enum GameType {
  wouldYouRather,
  guessYourMatch,
  twoTruthsAndALie;

  String get id => name;

  static GameType? fromId(String? value) {
    for (final g in GameType.values) {
      if (g.name == value) return g;
    }
    return null;
  }
}

enum GameAction {
  invite,
  accept,
  decline,
  move;

  static GameAction fromString(String? value) {
    return GameAction.values.firstWhere(
      (a) => a.name == value,
      orElse: () => GameAction.invite,
    );
  }
}

/// Generic envelope owned by the shared invite shell.
/// Game-specific payload lives exclusively in [data].
class GameEvent {
  final String inviteId;
  final GameType gameType;
  final GameAction action;
  final String senderId;
  final int expiresAtMs;
  final bool includeSpicy;
  final Map<String, dynamic> data;

  const GameEvent({
    required this.inviteId,
    required this.gameType,
    required this.action,
    required this.senderId,
    required this.expiresAtMs,
    this.includeSpicy = false,
    this.data = const {},
  });

  DateTime get expiresAt => DateTime.fromMillisecondsSinceEpoch(expiresAtMs);

  Map<String, dynamic> toJson() => {
    'inviteId': inviteId,
    'gameType': gameType.id,
    'action': action.name,
    'senderId': senderId,
    'expiresAtMs': expiresAtMs,
    'includeSpicy': includeSpicy,
    'data': data,
  };

  String encode() => '$kGameMessagePrefix${jsonEncode(toJson())}';

  static bool isGameMessage(String content) =>
      content.startsWith(kGameMessagePrefix);

  static GameEvent? tryParse(String content) {
    if (!isGameMessage(content)) return null;
    try {
      final raw = content.substring(kGameMessagePrefix.length);
      final map = jsonDecode(raw) as Map<String, dynamic>;
      final type = GameType.fromId(map['gameType'] as String?);
      if (type == null) return null;

      final rawData = map['data'];
      final data = rawData is Map
          ? Map<String, dynamic>.from(rawData)
          : <String, dynamic>{};

      return GameEvent(
        inviteId: map['inviteId'] as String? ?? '',
        gameType: type,
        action: GameAction.fromString(map['action'] as String?),
        senderId: map['senderId'] as String? ?? '',
        expiresAtMs: (map['expiresAtMs'] as num?)?.toInt() ?? 0,
        includeSpicy: map['includeSpicy'] == true,
        data: data,
      );
    } catch (_) {
      return null;
    }
  }
}

enum InviteStatus { pending, accepted, declined, expired }

/// Resolved envelope state computed by the shared shell before handing
/// events to a specific game.
class InviteEnvelope {
  final GameEvent invite;
  final InviteStatus status;
  final List<GameEvent> events;

  const InviteEnvelope({
    required this.invite,
    required this.status,
    required this.events,
  });

  bool get isExpired =>
      status == InviteStatus.expired ||
      (status == InviteStatus.pending &&
          DateTime.now().isAfter(invite.expiresAt));
}

/// Callback used by game cards to emit a game-specific `move` event.
typedef SendGameMove = void Function(Map<String, dynamic> data);

/// Context passed from the shell into each game's card builder.
class GameCardContext {
  final InviteEnvelope envelope;
  final String currentUserId;
  final String matchId;
  final String matchName;
  final bool isDarkMode;
  final SendGameMove sendMove;

  const GameCardContext({
    required this.envelope,
    required this.currentUserId,
    required this.matchId,
    required this.matchName,
    required this.isDarkMode,
    required this.sendMove,
  });
}

/// Contract that every game module implements.
/// Games never import other games.
abstract class MiniGameDefinition {
  GameType get type;
  String get title;
  String get subtitle;
  IconData get icon;

  /// Async/turn-based invites stay valid for 24 hours.
  Duration get inviteTtl => const Duration(hours: 24);

  bool get isAvailable => true;

  /// Builds the initial `data` map attached to an `invite` event.
  Map<String, dynamic> createInviteData({required bool includeSpicy});

  /// Builds the game card widget once the invite has been accepted.
  Widget buildActiveCard(BuildContext context, GameCardContext cardContext);

  /// Single-line summary used in chat list previews & notifications.
  String previewText(GameEvent event, {required bool isMe});
}
