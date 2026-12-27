import 'package:cuk_commit/core/constants/color_constants.dart';
import 'package:cuk_commit/features/games/shared/invite_model.dart';
import 'package:cuk_commit/features/games/two_truths/two_truths_game.dart';
import 'package:cuk_commit/features/games/two_truths/two_truths_ideas.dart';
import 'package:cuk_commit/features/games/two_truths/two_truths_store.dart';
import 'package:flutter/material.dart';

class TwoTruthsCard extends StatelessWidget {
  final TwoTruthsState state;
  final GameCardContext cardContext;

  const TwoTruthsCard({
    super.key,
    required this.state,
    required this.cardContext,
  });

  @override
  Widget build(BuildContext context) {
    final isDarkMode = cardContext.isDarkMode;
    final textColor = isDarkMode ? Colors.white : Colors.black87;
    final mutedColor =
        isDarkMode ? Colors.grey.shade400 : Colors.grey.shade600;
    final me = cardContext.currentUserId;
    final match = cardContext.matchId;

    final mySub = state.submissions[me];
    final matchSub = state.submissions[match];
    final myGuess = state.guessesByUser[me];
    final matchGuess = state.guessesByUser[match];

    String statusLabel;
    if (mySub == null) {
      statusLabel = 'Write your 3 statements';
    } else if (matchSub == null) {
      statusLabel = 'Waiting for ${cardContext.matchName}\'s statements…';
    } else if (myGuess == null) {
      statusLabel = 'Guess ${cardContext.matchName}\'s lie!';
    } else if (!matchSub.hasReveal || (matchGuess == null)) {
      statusLabel = 'Waiting for reveal…';
    } else {
      final iCaught = matchSub.isRevealValid && myGuess == matchSub.revealedLieIndex;
      final theyCaught =
          mySub.isRevealValid && matchGuess == mySub.revealedLieIndex;
      if (iCaught && theyCaught) {
        statusLabel = 'Both caught each other!';
      } else if (iCaught) {
        statusLabel = 'You fooled ${cardContext.matchName}!';
      } else if (theyCaught) {
        statusLabel = '${cardContext.matchName} fooled you!';
      } else {
        statusLabel = 'You both fooled each other!';
      }
    }

    return Container(
      constraints: const BoxConstraints(maxWidth: 280),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: isDarkMode ? Colors.grey.shade900 : Colors.white,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: AppColors.primary.withValues(alpha: 0.5)),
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
                child: const Icon(
                  Icons.fact_check_rounded,
                  color: AppColors.primary,
                  size: 18,
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Two Truths & a Lie',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        color: textColor,
                        fontWeight: FontWeight.bold,
                        fontSize: 14,
                      ),
                    ),
                    Text(
                      statusLabel,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(color: mutedColor, fontSize: 12),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          SizedBox(
            width: double.infinity,
            child: ElevatedButton.icon(
              onPressed: () => _openSheet(context, mySub, matchSub, myGuess),
              style: ElevatedButton.styleFrom(
                visualDensity: VisualDensity.compact,
                backgroundColor: AppColors.primary,
                foregroundColor: Colors.white,
              ),
              icon: const Icon(Icons.play_arrow_rounded, size: 18),
              label: Text(
                mySub == null
                    ? 'Write statements'
                    : (matchSub != null && myGuess == null
                        ? 'Guess the lie'
                        : 'View'),
              ),
            ),
          ),
        ],
      ),
    );
  }

  void _openSheet(
    BuildContext context,
    TwoTruthsSubmission? mySub,
    TwoTruthsSubmission? matchSub,
    int? myGuess,
  ) {
    showModalBottomSheet<void>(
      context: context,
      backgroundColor: Colors.transparent,
      isScrollControlled: true,
      builder: (_) => mySub == null
          ? _WriteStatementsSheet(cardContext: cardContext)
          : _GuessOrRevealSheet(
              state: state,
              cardContext: cardContext,
            ),
    );
  }
}

class _WriteStatementsSheet extends StatefulWidget {
  final GameCardContext cardContext;

  const _WriteStatementsSheet({required this.cardContext});

  @override
  State<_WriteStatementsSheet> createState() => _WriteStatementsSheetState();
}

class _WriteStatementsSheetState extends State<_WriteStatementsSheet> {
  final List<TextEditingController> _controllers =
      List.generate(3, (_) => TextEditingController());
  int _lieIndex = 0;

  @override
  void dispose() {
    for (final c in _controllers) {
      c.dispose();
    }
    super.dispose();
  }

  Future<void> _submit() async {
    final texts = _controllers.map((c) => c.text.trim()).toList();
    if (texts.any((t) => t.isEmpty)) return;

    final salt = TwoTruthsStore.generateSalt();
    final hash = TwoTruthsStore.computeHash(_lieIndex, salt);
    await TwoTruthsStore.saveSecret(
      widget.cardContext.envelope.invite.inviteId,
      _lieIndex,
      salt,
    );

    widget.cardContext.sendMove({
      'statements': texts,
      'hash': hash,
    });
    if (mounted) Navigator.pop(context);
  }

  @override
  Widget build(BuildContext context) {
    final isDarkMode = widget.cardContext.isDarkMode;
    final bgColor = isDarkMode ? Colors.grey.shade900 : Colors.white;
    final textColor = isDarkMode ? Colors.white : Colors.black87;
    final mutedColor =
        isDarkMode ? Colors.grey.shade400 : Colors.grey.shade600;
    final includeSpicy = widget.cardContext.envelope.invite.includeSpicy;
    final ideas = [
      ...kTwoTruthsStarterIdeas,
      if (includeSpicy) ...kTwoTruthsSpicyIdeas,
    ];

    return Padding(
      padding: EdgeInsets.only(
        bottom: MediaQuery.of(context).viewInsets.bottom,
      ),
      child: Container(
        decoration: BoxDecoration(
          color: bgColor,
          borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
        ),
        padding: const EdgeInsets.fromLTRB(20, 14, 20, 20),
        child: SafeArea(
          top: false,
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(
                  'Write 2 truths & 1 lie',
                  style: TextStyle(
                    color: textColor,
                    fontSize: 18,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  'Tap the radio button next to your lie (hidden with SHA-256).',
                  style: TextStyle(color: mutedColor, fontSize: 12),
                ),
                const SizedBox(height: 12),
                ...List.generate(3, (i) {
                  return Padding(
                    padding: const EdgeInsets.only(bottom: 10),
                    child: Row(
                      children: [
                        Radio<int>(
                          value: i,
                          groupValue: _lieIndex,
                          activeColor: AppColors.primary,
                          onChanged: (v) {
                            if (v != null) setState(() => _lieIndex = v);
                          },
                        ),
                        Expanded(
                          child: TextField(
                            controller: _controllers[i],
                            maxLength: 100,
                            decoration: InputDecoration(
                              counterText: '',
                              hintText: _lieIndex == i
                                  ? 'Statement ${i + 1} (Lie)'
                                  : 'Statement ${i + 1} (Truth)',
                              isDense: true,
                              border: OutlineInputBorder(
                                borderRadius: BorderRadius.circular(12),
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                  );
                }),
                const SizedBox(height: 8),
                Text(
                  'Starter ideas',
                  style: TextStyle(
                    color: mutedColor,
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                const SizedBox(height: 6),
                Wrap(
                  spacing: 6,
                  runSpacing: 6,
                  children: ideas.map((idea) {
                    return ActionChip(
                      label: Text(idea, style: const TextStyle(fontSize: 11)),
                      visualDensity: VisualDensity.compact,
                      onPressed: () {
                        final emptyIdx = _controllers
                            .indexWhere((c) => c.text.trim().isEmpty);
                        if (emptyIdx != -1) {
                          _controllers[emptyIdx].text = '$idea: ';
                        }
                      },
                    );
                  }).toList(),
                ),
                const SizedBox(height: 16),
                ElevatedButton(
                  onPressed: _submit,
                  style: ElevatedButton.styleFrom(
                    backgroundColor: AppColors.primary,
                    foregroundColor: Colors.white,
                    padding: const EdgeInsets.symmetric(vertical: 14),
                  ),
                  child: const Text('Lock in & send'),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _GuessOrRevealSheet extends StatelessWidget {
  final TwoTruthsState state;
  final GameCardContext cardContext;

  const _GuessOrRevealSheet({
    required this.state,
    required this.cardContext,
  });

  @override
  Widget build(BuildContext context) {
    final isDarkMode = cardContext.isDarkMode;
    final bgColor = isDarkMode ? Colors.grey.shade900 : Colors.white;
    final textColor = isDarkMode ? Colors.white : Colors.black87;
    final mutedColor =
        isDarkMode ? Colors.grey.shade400 : Colors.grey.shade600;
    final me = cardContext.currentUserId;
    final match = cardContext.matchId;
    final matchSub = state.submissions[match];
    final myGuess = state.guessesByUser[me];

    return Container(
      decoration: BoxDecoration(
        color: bgColor,
        borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
      ),
      padding: const EdgeInsets.fromLTRB(20, 14, 20, 24),
      child: SafeArea(
        top: false,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              'Two Truths & a Lie',
              style: TextStyle(
                color: textColor,
                fontSize: 18,
                fontWeight: FontWeight.bold,
              ),
            ),
            const SizedBox(height: 10),
            if (matchSub == null)
              Text(
                'Your statements are locked in! Waiting for ${cardContext.matchName} to write theirs.',
                style: TextStyle(color: mutedColor, fontSize: 14),
              )
            else ...[
              Text(
                myGuess == null
                    ? 'Tap the statement you think is ${cardContext.matchName}\'s lie (1 guess only):'
                    : (matchSub.hasReveal
                        ? (matchSub.isRevealValid
                            ? (myGuess == matchSub.revealedLieIndex
                                ? 'Nice! You spotted ${cardContext.matchName}\'s lie!'
                                : '${cardContext.matchName} fooled you!')
                            : 'Reveal unavailable (hash mismatch)')
                        : 'Guess sent! Reveal will arrive automatically when ${cardContext.matchName} opens the chat.'),
                style: TextStyle(color: mutedColor, fontSize: 13),
              ),
              const SizedBox(height: 12),
              ...List.generate(matchSub.statements.length, (i) {
                final isMyGuess = myGuess == i;
                final isLie = matchSub.hasReveal &&
                    matchSub.isRevealValid &&
                    matchSub.revealedLieIndex == i;

                return Padding(
                  padding: const EdgeInsets.only(bottom: 10),
                  child: Material(
                    color: isLie
                        ? Colors.redAccent.withValues(alpha: 0.16)
                        : (isMyGuess
                            ? AppColors.primary.withValues(alpha: 0.14)
                            : (isDarkMode
                                ? Colors.grey.shade800
                                : Colors.grey.shade100)),
                    borderRadius: BorderRadius.circular(14),
                    child: InkWell(
                      onTap: myGuess == null
                          ? () {
                              cardContext.sendMove({'guess': i});
                              Navigator.pop(context);
                            }
                          : null,
                      borderRadius: BorderRadius.circular(14),
                      child: Container(
                        padding: const EdgeInsets.all(14),
                        decoration: BoxDecoration(
                          borderRadius: BorderRadius.circular(14),
                          border: Border.all(
                            color: isLie
                                ? Colors.redAccent
                                : (isMyGuess
                                    ? AppColors.primary
                                    : Colors.grey.withValues(alpha: 0.25)),
                          ),
                        ),
                        child: Row(
                          children: [
                            Expanded(
                              child: Text(
                                matchSub.statements[i],
                                style: TextStyle(color: textColor, fontSize: 14),
                              ),
                            ),
                            if (isLie)
                              const Text(
                                'LIE',
                                style: TextStyle(
                                  color: Colors.redAccent,
                                  fontWeight: FontWeight.bold,
                                  fontSize: 11,
                                ),
                              )
                            else if (isMyGuess)
                              const Text(
                                'Your guess',
                                style: TextStyle(
                                  color: AppColors.primary,
                                  fontWeight: FontWeight.bold,
                                  fontSize: 11,
                                ),
                              ),
                          ],
                        ),
                      ),
                    ),
                  ),
                );
              }),
            ],
          ],
        ),
      ),
    );
  }
}
