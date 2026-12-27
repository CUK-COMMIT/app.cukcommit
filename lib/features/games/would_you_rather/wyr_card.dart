import 'package:cuk_commit/core/constants/color_constants.dart';
import 'package:cuk_commit/features/games/shared/invite_model.dart';
import 'package:cuk_commit/features/games/would_you_rather/wyr_game.dart';
import 'package:cuk_commit/features/games/would_you_rather/wyr_questions.dart';
import 'package:flutter/material.dart';

class WyrCard extends StatelessWidget {
  final WyrState state;
  final GameCardContext cardContext;

  const WyrCard({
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

    final total = state.questions.length;
    final myAnswered = state.answeredCountFor(me);
    final matchAnswered = state.answeredCountFor(match);
    final complete = state.isComplete(me, match);
    final matched = state.matchedCount(me, match);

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
                  Icons.question_answer_rounded,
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
                      'Would You Rather',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        color: textColor,
                        fontWeight: FontWeight.bold,
                        fontSize: 14,
                      ),
                    ),
                    Text(
                      complete
                          ? 'You matched on $matched/$total'
                          : 'You $myAnswered/$total • ${cardContext.matchName} $matchAnswered/$total',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        color: complete ? AppColors.primary : mutedColor,
                        fontWeight: complete ? FontWeight.w600 : FontWeight.normal,
                        fontSize: 12,
                      ),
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
              onPressed: () => _openSheet(context),
              style: ElevatedButton.styleFrom(
                visualDensity: VisualDensity.compact,
                backgroundColor: AppColors.primary,
                foregroundColor: Colors.white,
              ),
              icon: Icon(
                complete ? Icons.visibility_rounded : Icons.play_arrow_rounded,
                size: 18,
              ),
              label: Text(
                complete
                    ? 'See results'
                    : (myAnswered >= total ? 'View answers' : 'Play round'),
              ),
            ),
          ),
        ],
      ),
    );
  }

  void _openSheet(BuildContext context) {
    showModalBottomSheet<void>(
      context: context,
      backgroundColor: Colors.transparent,
      isScrollControlled: true,
      builder: (_) => _WyrRoundSheet(
        state: state,
        cardContext: cardContext,
      ),
    );
  }
}

class _WyrRoundSheet extends StatefulWidget {
  final WyrState state;
  final GameCardContext cardContext;

  const _WyrRoundSheet({
    required this.state,
    required this.cardContext,
  });

  @override
  State<_WyrRoundSheet> createState() => _WyrRoundSheetState();
}

class _WyrRoundSheetState extends State<_WyrRoundSheet> {
  final Map<String, String> _localPicks = {};

  @override
  Widget build(BuildContext context) {
    final isDarkMode = widget.cardContext.isDarkMode;
    final bgColor = isDarkMode ? Colors.grey.shade900 : Colors.white;
    final textColor = isDarkMode ? Colors.white : Colors.black87;
    final mutedColor =
        isDarkMode ? Colors.grey.shade400 : Colors.grey.shade600;
    final me = widget.cardContext.currentUserId;
    final match = widget.cardContext.matchId;

    return DraggableScrollableSheet(
      initialChildSize: 0.78,
      minChildSize: 0.45,
      maxChildSize: 0.92,
      expand: false,
      builder: (_, scrollController) {
        return Container(
          decoration: BoxDecoration(
            color: bgColor,
            borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
          ),
          child: Column(
            children: [
              const SizedBox(height: 10),
              Container(
                width: 40,
                height: 4,
                decoration: BoxDecoration(
                  color: Colors.grey.shade500.withValues(alpha: 0.4),
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 14, 20, 8),
                child: Row(
                  children: [
                    Text(
                      'Would You Rather',
                      style: TextStyle(
                        color: textColor,
                        fontSize: 18,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    const Spacer(),
                    if (widget.state.isComplete(me, match))
                      Text(
                        'Matched ${widget.state.matchedCount(me, match)}/${widget.state.questions.length}',
                        style: const TextStyle(
                          color: AppColors.primary,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                  ],
                ),
              ),
              const Divider(height: 1),
              Expanded(
                child: ListView.builder(
                  controller: scrollController,
                  padding: const EdgeInsets.all(16),
                  itemCount: widget.state.questions.length,
                  itemBuilder: (_, index) {
                    final q = widget.state.questions[index];
                    final perQ = widget.state.answers[q.id] ?? {};
                    final myPick = _localPicks[q.id] ?? perQ[me];
                    final matchPick = perQ[match];
                    return _buildQuestionCard(
                      index: index,
                      question: q,
                      myPick: myPick,
                      matchPick: matchPick,
                      isDarkMode: isDarkMode,
                      textColor: textColor,
                      mutedColor: mutedColor,
                    );
                  },
                ),
              ),
            ],
          ),
        );
      },
    );
  }

  Widget _buildQuestionCard({
    required int index,
    required WyrQuestion question,
    required String? myPick,
    required String? matchPick,
    required bool isDarkMode,
    required Color textColor,
    required Color mutedColor,
  }) {
    final revealMatch = myPick != null && matchPick != null;

    return Container(
      margin: const EdgeInsets.only(bottom: 14),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: isDarkMode ? Colors.black26 : Colors.grey.shade50,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: isDarkMode ? Colors.grey.shade800 : Colors.grey.shade200,
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Text(
                'Q${index + 1}',
                style: const TextStyle(
                  color: AppColors.primary,
                  fontWeight: FontWeight.bold,
                ),
              ),
              if (question.isSpicy) ...[
                const SizedBox(width: 8),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 6,
                    vertical: 1,
                  ),
                  decoration: BoxDecoration(
                    color: Colors.redAccent.withValues(alpha: 0.15),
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
              const Spacer(),
              if (revealMatch)
                Text(
                  myPick == matchPick ? 'Same pick!' : 'Different',
                  style: TextStyle(
                    color: myPick == matchPick ? Colors.green : mutedColor,
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                  ),
                ),
            ],
          ),
          const SizedBox(height: 10),
          _optionRow(
            label: question.optionA,
            choiceKey: 'a',
            questionId: question.id,
            myPick: myPick,
            matchPick: revealMatch ? matchPick : null,
            isDarkMode: isDarkMode,
            textColor: textColor,
          ),
          const SizedBox(height: 8),
          _optionRow(
            label: question.optionB,
            choiceKey: 'b',
            questionId: question.id,
            myPick: myPick,
            matchPick: revealMatch ? matchPick : null,
            isDarkMode: isDarkMode,
            textColor: textColor,
          ),
          if (myPick != null && matchPick == null) ...[
            const SizedBox(height: 6),
            Text(
              'Waiting for ${widget.cardContext.matchName}…',
              style: TextStyle(color: mutedColor, fontSize: 11),
            ),
          ],
        ],
      ),
    );
  }

  Widget _optionRow({
    required String label,
    required String choiceKey,
    required String questionId,
    required String? myPick,
    required String? matchPick,
    required bool isDarkMode,
    required Color textColor,
  }) {
    final pickedByMe = myPick == choiceKey;
    final pickedByMatch = matchPick == choiceKey;
    final highlighted = pickedByMe || pickedByMatch;

    return Material(
      color: highlighted
          ? AppColors.primary.withValues(alpha: 0.14)
          : (isDarkMode ? Colors.grey.shade800 : Colors.white),
      borderRadius: BorderRadius.circular(12),
      child: InkWell(
        onTap: myPick == null
            ? () {
                setState(() => _localPicks[questionId] = choiceKey);
                widget.cardContext.sendMove({
                  'questionId': questionId,
                  'choice': choiceKey,
                });
              }
            : null,
        borderRadius: BorderRadius.circular(12),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 11),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(12),
            border: Border.all(
              color: highlighted
                  ? AppColors.primary
                  : Colors.grey.withValues(alpha: 0.25),
              width: highlighted ? 1.5 : 1,
            ),
          ),
          child: Row(
            children: [
              Expanded(
                child: Text(
                  label,
                  style: TextStyle(
                    color: textColor,
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
              if (pickedByMe) _chip('You'),
              if (pickedByMatch) ...[
                const SizedBox(width: 4),
                _chip(widget.cardContext.matchName),
              ],
            ],
          ),
        ),
      ),
    );
  }

  Widget _chip(String label) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
      decoration: BoxDecoration(
        color: AppColors.primary,
        borderRadius: BorderRadius.circular(8),
      ),
      child: Text(
        label,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: const TextStyle(
          color: Colors.white,
          fontSize: 10,
          fontWeight: FontWeight.w600,
        ),
      ),
    );
  }
}
