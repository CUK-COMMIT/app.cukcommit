import 'package:cuk_commit/core/constants/color_constants.dart';
import 'package:cuk_commit/features/games/guess_your_match/gym_game.dart';
import 'package:cuk_commit/features/games/shared/invite_model.dart';
import 'package:flutter/material.dart';

class GymCard extends StatelessWidget {
  final GymState state;
  final GameCardContext cardContext;

  const GymCard({super.key, required this.state, required this.cardContext});

  @override
  Widget build(BuildContext context) {
    final isDarkMode = cardContext.isDarkMode;
    final textColor = isDarkMode ? Colors.white : Colors.black87;
    final mutedColor =
        isDarkMode ? Colors.grey.shade400 : Colors.grey.shade600;
    final me = cardContext.currentUserId;
    final match = cardContext.matchId;

    final myDone = state.submissions.containsKey(me);
    final complete = state.isComplete(me, match);
    final myScore = state.scoreFor(me, match);
    final matchScore = state.scoreFor(match, me);
    final total = state.prompts.length;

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
                  Icons.psychology_rounded,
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
                      'Guess Your Match',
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
                          ? 'You $myScore/$total • ${cardContext.matchName} $matchScore/$total'
                          : (myDone
                              ? 'Waiting for ${cardContext.matchName}…'
                              : 'Answer $total prompts & guess theirs'),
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
              onPressed: () {
                showModalBottomSheet<void>(
                  context: context,
                  backgroundColor: Colors.transparent,
                  isScrollControlled: true,
                  builder: (_) => complete
                      ? _GymResultsSheet(state: state, cardContext: cardContext)
                      : _GymPlaySheet(
                          state: state,
                          cardContext: cardContext,
                          alreadySubmitted: myDone,
                        ),
                );
              },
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
                    ? 'View reveal'
                    : (myDone ? 'Submitted' : 'Play round'),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _GymPlaySheet extends StatefulWidget {
  final GymState state;
  final GameCardContext cardContext;
  final bool alreadySubmitted;

  const _GymPlaySheet({
    required this.state,
    required this.cardContext,
    required this.alreadySubmitted,
  });

  @override
  State<_GymPlaySheet> createState() => _GymPlaySheetState();
}

class _GymPlaySheetState extends State<_GymPlaySheet> {
  late final List<int?> _answers =
      List<int?>.filled(widget.state.prompts.length, null);
  late final List<int?> _guesses =
      List<int?>.filled(widget.state.prompts.length, null);
  int _index = 0;

  bool get _pickingMine => _answers[_index] == null;
  bool get _allDone =>
      _answers.every((e) => e != null) && _guesses.every((e) => e != null);

  void _pickOption(int optionIndex) {
    setState(() {
      if (_pickingMine) {
        _answers[_index] = optionIndex;
      } else {
        _guesses[_index] = optionIndex;
        if (_index < widget.state.prompts.length - 1) {
          _index++;
        }
      }
    });
  }

  void _submit() {
    if (!_allDone) return;
    widget.cardContext.sendMove({
      'answers': _answers.cast<int>(),
      'guesses': _guesses.cast<int>(),
    });
    Navigator.pop(context);
  }

  @override
  Widget build(BuildContext context) {
    final isDarkMode = widget.cardContext.isDarkMode;
    final bgColor = isDarkMode ? Colors.grey.shade900 : Colors.white;
    final textColor = isDarkMode ? Colors.white : Colors.black87;
    final mutedColor =
        isDarkMode ? Colors.grey.shade400 : Colors.grey.shade600;

    if (widget.alreadySubmitted) {
      return Container(
        decoration: BoxDecoration(
          color: bgColor,
          borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
        ),
        padding: const EdgeInsets.all(24),
        child: SafeArea(
          top: false,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(Icons.hourglass_top_rounded,
                  size: 40, color: AppColors.primary),
              const SizedBox(height: 12),
              Text(
                'Waiting for ${widget.cardContext.matchName} to finish all ${widget.state.prompts.length} prompts!',
                textAlign: TextAlign.center,
                style: TextStyle(color: textColor, fontSize: 15),
              ),
              const SizedBox(height: 12),
            ],
          ),
        ),
      );
    }

    final prompt = widget.state.prompts[_index];
    final total = widget.state.prompts.length;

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
            Center(
              child: Container(
                width: 40,
                height: 4,
                decoration: BoxDecoration(
                  color: Colors.grey.shade500.withValues(alpha: 0.4),
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
            ),
            const SizedBox(height: 14),
            Text(
              'Prompt ${_index + 1} of $total',
              style: const TextStyle(
                color: AppColors.primary,
                fontWeight: FontWeight.bold,
              ),
            ),
            const SizedBox(height: 6),
            Text(
              prompt.question,
              style: TextStyle(
                color: textColor,
                fontSize: 20,
                fontWeight: FontWeight.bold,
              ),
            ),
            const SizedBox(height: 6),
            Text(
              _pickingMine
                  ? 'Step 1: Pick YOUR answer'
                  : 'Step 2: Guess ${widget.cardContext.matchName}\'s answer',
              style: TextStyle(color: mutedColor, fontSize: 13),
            ),
            const SizedBox(height: 16),
            ...List.generate(prompt.options.length, (i) {
              final isMyPick = _answers[_index] == i;
              final isMyGuess = _guesses[_index] == i;
              return Padding(
                padding: const EdgeInsets.only(bottom: 10),
                child: Material(
                  color: (isMyPick && _pickingMine) || (isMyGuess && !_pickingMine)
                      ? AppColors.primary.withValues(alpha: 0.16)
                      : (isDarkMode ? Colors.grey.shade800 : Colors.grey.shade100),
                  borderRadius: BorderRadius.circular(14),
                  child: InkWell(
                    onTap: () => _pickOption(i),
                    borderRadius: BorderRadius.circular(14),
                    child: Container(
                      padding: const EdgeInsets.all(14),
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(14),
                        border: Border.all(
                          color: Colors.grey.withValues(alpha: 0.25),
                        ),
                      ),
                      child: Row(
                        children: [
                          Expanded(
                            child: Text(
                              prompt.options[i],
                              style: TextStyle(
                                color: textColor,
                                fontSize: 15,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ),
                          if (isMyPick)
                            const Text(
                              'You',
                              style: TextStyle(
                                color: AppColors.primary,
                                fontSize: 11,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                        ],
                      ),
                    ),
                  ),
                ),
              );
            }),
            if (_allDone) ...[
              const SizedBox(height: 8),
              ElevatedButton(
                onPressed: _submit,
                style: ElevatedButton.styleFrom(
                  backgroundColor: AppColors.primary,
                  foregroundColor: Colors.white,
                  padding: const EdgeInsets.symmetric(vertical: 14),
                ),
                child: const Text('Submit & lock in'),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class _GymResultsSheet extends StatelessWidget {
  final GymState state;
  final GameCardContext cardContext;

  const _GymResultsSheet({required this.state, required this.cardContext});

  @override
  Widget build(BuildContext context) {
    final isDarkMode = cardContext.isDarkMode;
    final bgColor = isDarkMode ? Colors.grey.shade900 : Colors.white;
    final textColor = isDarkMode ? Colors.white : Colors.black87;
    final mutedColor =
        isDarkMode ? Colors.grey.shade400 : Colors.grey.shade600;
    final me = cardContext.currentUserId;
    final match = cardContext.matchId;
    final mySub = state.submissions[me]!;
    final matchSub = state.submissions[match]!;
    final total = state.prompts.length;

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
                child: Column(
                  children: [
                    Text(
                      'Guess Your Match Reveal',
                      style: TextStyle(
                        color: textColor,
                        fontSize: 18,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      'You ${state.scoreFor(me, match)}/$total  •  ${cardContext.matchName} ${state.scoreFor(match, me)}/$total',
                      style: const TextStyle(
                        color: AppColors.primary,
                        fontWeight: FontWeight.w600,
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
                  itemCount: total,
                  itemBuilder: (_, i) {
                    final p = state.prompts[i];
                    final iGuessedRight = mySub.guesses[i] == matchSub.answers[i];
                    final matchGuessedRight =
                        matchSub.guesses[i] == mySub.answers[i];
                    final highlightOpener = !iGuessedRight || !matchGuessedRight;

                    return Container(
                      margin: const EdgeInsets.only(bottom: 12),
                      padding: const EdgeInsets.all(14),
                      decoration: BoxDecoration(
                        color: highlightOpener
                            ? Colors.orange.withValues(alpha: 0.1)
                            : (isDarkMode ? Colors.black26 : Colors.grey.shade50),
                        borderRadius: BorderRadius.circular(14),
                        border: Border.all(
                          color: highlightOpener
                              ? Colors.orange.withValues(alpha: 0.5)
                              : Colors.grey.withValues(alpha: 0.25),
                        ),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              Expanded(
                                child: Text(
                                  p.question,
                                  style: TextStyle(
                                    color: textColor,
                                    fontWeight: FontWeight.bold,
                                  ),
                                ),
                              ),
                              if (highlightOpener)
                                const Text(
                                  'Chat opener',
                                  style: TextStyle(
                                    color: Colors.orange,
                                    fontSize: 11,
                                    fontWeight: FontWeight.bold,
                                  ),
                                ),
                            ],
                          ),
                          const SizedBox(height: 6),
                          Text(
                            'Your answer: ${p.options[mySub.answers[i]]}',
                            style: TextStyle(color: textColor, fontSize: 13),
                          ),
                          Text(
                            '${cardContext.matchName}\'s answer: ${p.options[matchSub.answers[i]]}',
                            style: TextStyle(color: textColor, fontSize: 13),
                          ),
                          const SizedBox(height: 4),
                          Text(
                            'You guessed ${p.options[mySub.guesses[i]]} (${iGuessedRight ? "✓" : "✗"})  •  ${cardContext.matchName} guessed ${p.options[matchSub.guesses[i]]} (${matchGuessedRight ? "✓" : "✗"})',
                            style: TextStyle(color: mutedColor, fontSize: 12),
                          ),
                        ],
                      ),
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
}
