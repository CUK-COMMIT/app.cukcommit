import 'dart:async';

import 'package:cuk_commit/core/constants/color_constants.dart';
import 'package:cuk_commit/features/games/shared/game_registry.dart';
import 'package:cuk_commit/features/games/shared/invite_model.dart';
import 'package:flutter/material.dart';

/// Shared invite shell card: handles pending countdown, Accept/Decline,
/// Declined/Expired + Re-invite, and delegates to the game's active card
/// once accepted.
class GameInviteShell extends StatefulWidget {
  final InviteEnvelope envelope;
  final String currentUserId;
  final String matchId;
  final String matchName;
  final bool isDarkMode;
  final VoidCallback onAccept;
  final VoidCallback onDecline;
  final VoidCallback onInviteAgain;
  final SendGameMove onSendMove;

  const GameInviteShell({
    super.key,
    required this.envelope,
    required this.currentUserId,
    required this.matchId,
    required this.matchName,
    required this.isDarkMode,
    required this.onAccept,
    required this.onDecline,
    required this.onInviteAgain,
    required this.onSendMove,
  });

  @override
  State<GameInviteShell> createState() => _GameInviteShellState();
}

class _GameInviteShellState extends State<GameInviteShell> {
  Timer? _timer;
  Duration _remaining = Duration.zero;

  @override
  void initState() {
    super.initState();
    _syncRemaining();
    _startTimerIfNeeded();
  }

  @override
  void didUpdateWidget(covariant GameInviteShell oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.envelope.status != widget.envelope.status ||
        oldWidget.envelope.invite.expiresAtMs !=
            widget.envelope.invite.expiresAtMs) {
      _syncRemaining();
      _startTimerIfNeeded();
    }
  }

  void _syncRemaining() {
    final diff = widget.envelope.invite.expiresAt.difference(DateTime.now());
    _remaining = diff.isNegative ? Duration.zero : diff;
  }

  void _startTimerIfNeeded() {
    _timer?.cancel();
    if (widget.envelope.status != InviteStatus.pending ||
        _remaining <= Duration.zero) {
      return;
    }
    _timer = Timer.periodic(const Duration(seconds: 1), (_) {
      if (!mounted) return;
      setState(_syncRemaining);
      if (_remaining == Duration.zero) {
        _timer?.cancel();
      }
    });
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  String _formatRemaining(Duration d) {
    final hours = d.inHours;
    final minutes = d.inMinutes.remainder(60).toString().padLeft(2, '0');
    final seconds = d.inSeconds.remainder(60).toString().padLeft(2, '0');
    if (hours > 0) return '${hours}h ${minutes}m left';
    return '$minutes:$seconds left';
  }

  @override
  Widget build(BuildContext context) {
    final invite = widget.envelope.invite;
    final game = GameRegistry.byType(invite.gameType);
    final isSender = invite.senderId == widget.currentUserId;
    final status = widget.envelope.isExpired
        ? InviteStatus.expired
        : widget.envelope.status;

    if (status == InviteStatus.accepted) {
      return game.buildActiveCard(
        context,
        GameCardContext(
          envelope: widget.envelope,
          currentUserId: widget.currentUserId,
          matchId: widget.matchId,
          matchName: widget.matchName,
          isDarkMode: widget.isDarkMode,
          sendMove: widget.onSendMove,
        ),
      );
    }

    final textColor = widget.isDarkMode ? Colors.white : Colors.black87;
    final mutedColor =
        widget.isDarkMode ? Colors.grey.shade400 : Colors.grey.shade600;

    return Container(
      constraints: const BoxConstraints(maxWidth: 280),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: widget.isDarkMode ? Colors.grey.shade900 : Colors.white,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(
          color: status == InviteStatus.pending
              ? AppColors.primary.withValues(alpha: 0.4)
              : Colors.grey.withValues(alpha: 0.35),
        ),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.06),
            blurRadius: 8,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          Row(
            children: [
              CircleAvatar(
                radius: 16,
                backgroundColor: AppColors.primary.withValues(alpha: 0.14),
                child: Icon(game.icon, color: AppColors.primary, size: 18),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Flexible(
                          child: Text(
                            game.title,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              color: textColor,
                              fontWeight: FontWeight.bold,
                              fontSize: 14,
                            ),
                          ),
                        ),
                        if (invite.includeSpicy) ...[
                          const SizedBox(width: 6),
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 6,
                              vertical: 1,
                            ),
                            decoration: BoxDecoration(
                              color: Colors.redAccent.withValues(alpha: 0.16),
                              borderRadius: BorderRadius.circular(8),
                            ),
                            child: const Text(
                              'Spicy',
                              style: TextStyle(
                                color: Colors.redAccent,
                                fontSize: 10,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ),
                        ],
                      ],
                    ),
                    Text(
                      'Game invite',
                      style: TextStyle(color: mutedColor, fontSize: 11),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          if (status == InviteStatus.pending) ...[
            Row(
              children: [
                Icon(Icons.timer_outlined, size: 14, color: mutedColor),
                const SizedBox(width: 4),
                Text(
                  _formatRemaining(_remaining),
                  style: TextStyle(
                    color: mutedColor,
                    fontSize: 12,
                    fontFeatures: const [FontFeature.tabularFigures()],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 10),
            if (!isSender)
              Row(
                children: [
                  Expanded(
                    child: OutlinedButton(
                      onPressed: widget.onDecline,
                      style: OutlinedButton.styleFrom(
                        visualDensity: VisualDensity.compact,
                        foregroundColor: Colors.redAccent,
                        side: const BorderSide(color: Colors.redAccent),
                      ),
                      child: const Text('Decline'),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: ElevatedButton(
                      onPressed: widget.onAccept,
                      style: ElevatedButton.styleFrom(
                        visualDensity: VisualDensity.compact,
                        backgroundColor: AppColors.primary,
                        foregroundColor: Colors.white,
                      ),
                      child: const Text('Accept'),
                    ),
                  ),
                ],
              )
            else
              Text(
                'Waiting for ${widget.matchName} to accept…',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(color: mutedColor, fontSize: 12),
              ),
          ] else ...[
            Text(
              status == InviteStatus.declined
                  ? 'Invite declined'
                  : 'Invite expired',
              style: TextStyle(
                color: mutedColor,
                fontSize: 13,
                fontWeight: FontWeight.w500,
              ),
            ),
            if (isSender) ...[
              const SizedBox(height: 8),
              OutlinedButton.icon(
                onPressed: widget.onInviteAgain,
                style: OutlinedButton.styleFrom(
                  visualDensity: VisualDensity.compact,
                  foregroundColor: AppColors.primary,
                  side: const BorderSide(color: AppColors.primary),
                ),
                icon: const Icon(Icons.refresh_rounded, size: 16),
                label: const Text('Invite again'),
              ),
            ],
          ],
        ],
      ),
    );
  }
}
