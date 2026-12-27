import 'package:cuk_commit/core/constants/color_constants.dart';
import 'package:cuk_commit/features/games/word_game/word_game_repository.dart';
import 'package:flutter/material.dart';
import 'package:share_plus/share_plus.dart';

class WordGameScreen extends StatefulWidget {
  const WordGameScreen({super.key});

  @override
  State<WordGameScreen> createState() => _WordGameScreenState();
}

class _WordGameScreenState extends State<WordGameScreen> {
  final _repo = WordGameRepository();

  WordGame? _game;
  bool _loading = true;
  String? _error;
  String _current = '';
  bool _submitting = false;

  static const _keyboardRows = [
    ['Q', 'W', 'E', 'R', 'T', 'Y', 'U', 'I', 'O', 'P'],
    ['A', 'S', 'D', 'F', 'G', 'H', 'J', 'K', 'L'],
    ['ENTER', 'Z', 'X', 'C', 'V', 'B', 'N', 'M', 'DEL'],
  ];

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final game = await _repo.load();
      if (!mounted) return;
      setState(() {
        _game = game;
        _loading = false;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _error = 'Could not load today\'s word. Check your connection and try again.';
        _loading = false;
      });
    }
  }

  void _onKey(String key) {
    final game = _game;
    if (game == null || game.status != 'playing' || _submitting) return;

    if (key == 'DEL') {
      if (_current.isNotEmpty) {
        setState(() => _current = _current.substring(0, _current.length - 1));
      }
      return;
    }

    if (key == 'ENTER') {
      if (_current.length != 5) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Enter a 5-letter word'),
            duration: Duration(seconds: 1),
          ),
        );
        return;
      }
      _submitGuess();
      return;
    }

    if (_current.length < 5) {
      setState(() => _current += key.toLowerCase());
    }
  }

  Future<void> _submitGuess() async {
    final word = _current;
    setState(() => _submitting = true);
    try {
      final updated = await _repo.guess(word);
      if (!mounted) return;
      setState(() {
        _game = updated;
        _current = '';
        _submitting = false;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() => _submitting = false);
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Something went wrong. Try again.')),
      );
    }
  }

  Map<String, String> _keyStates(WordGame game) {
    const priority = {'g': 3, 'y': 2, 'x': 1};
    final map = <String, String>{};
    for (final guess in game.guesses) {
      for (int i = 0; i < guess.word.length && i < guess.marks.length; i++) {
        final letter = guess.word[i].toUpperCase();
        final mark = guess.marks[i];
        final prev = map[letter];
        if (prev == null || (priority[mark] ?? 0) > (priority[prev] ?? 0)) {
          map[letter] = mark;
        }
      }
    }
    return map;
  }

  Color _markColor(String mark, bool isDarkMode) {
    switch (mark) {
      case 'g':
        return const Color(0xFF2E7D32);
      case 'y':
        return const Color(0xFFC79100);
      case 'x':
        return isDarkMode ? Colors.grey.shade800 : Colors.grey.shade500;
      default:
        return Colors.transparent;
    }
  }

  @override
  Widget build(BuildContext context) {
    final isDarkMode = Theme.of(context).brightness == Brightness.dark;
    final bgColor = isDarkMode ? AppColors.backgroundDark : Colors.grey.shade50;
    final textColor = isDarkMode ? Colors.white : Colors.black87;
    final mutedColor =
        isDarkMode ? Colors.grey.shade400 : Colors.grey.shade600;

    return Scaffold(
      backgroundColor: bgColor,
      appBar: AppBar(
        title: const Text('Spark Word'),
        actions: [
          if (_game != null)
            Padding(
              padding: const EdgeInsets.only(right: 12),
              child: Center(
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 4,
                  ),
                  decoration: BoxDecoration(
                    color: AppColors.primary.withValues(alpha: 0.14),
                    borderRadius: BorderRadius.circular(14),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const Icon(
                        Icons.local_fire_department_rounded,
                        size: 16,
                        color: AppColors.primary,
                      ),
                      const SizedBox(width: 4),
                      Text(
                        '${_game!.streak}',
                        style: const TextStyle(
                          color: AppColors.primary,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
        ],
      ),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : _error != null
              ? _buildError(textColor, mutedColor)
              : _buildGame(_game!, isDarkMode, textColor, mutedColor),
    );
  }

  Widget _buildError(Color textColor, Color mutedColor) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(Icons.cloud_off_rounded, size: 52, color: mutedColor),
            const SizedBox(height: 12),
            Text(
              _error!,
              textAlign: TextAlign.center,
              style: TextStyle(color: textColor, fontSize: 15),
            ),
            const SizedBox(height: 16),
            ElevatedButton.icon(
              onPressed: _load,
              icon: const Icon(Icons.refresh_rounded),
              label: const Text('Retry'),
              style: ElevatedButton.styleFrom(
                backgroundColor: AppColors.primary,
                foregroundColor: Colors.white,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildGame(
    WordGame game,
    bool isDarkMode,
    Color textColor,
    Color mutedColor,
  ) {
    final keyStates = _keyStates(game);

    return SafeArea(
      child: Column(
        children: [
          const SizedBox(height: 8),
          Text(
            'Daily word • ${game.day}',
            style: TextStyle(color: mutedColor, fontSize: 12),
          ),
          const SizedBox(height: 12),
          Expanded(
            child: Center(
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 24),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: List.generate(6, (row) {
                    return Padding(
                      padding: const EdgeInsets.only(bottom: 8),
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: List.generate(5, (col) {
                          String letter = '';
                          String? mark;
                          if (row < game.guesses.length) {
                            final g = game.guesses[row];
                            letter = g.word[col].toUpperCase();
                            mark = g.marks[col];
                          } else if (row == game.guesses.length &&
                              col < _current.length) {
                            letter = _current[col].toUpperCase();
                          }

                          final filled = mark != null;
                          final tileColor = filled
                              ? _markColor(mark, isDarkMode)
                              : Colors.transparent;

                          return Container(
                            width: 52,
                            height: 52,
                            margin: const EdgeInsets.symmetric(horizontal: 4),
                            alignment: Alignment.center,
                            decoration: BoxDecoration(
                              color: tileColor,
                              borderRadius: BorderRadius.circular(10),
                              border: Border.all(
                                color: filled
                                    ? tileColor
                                    : (letter.isNotEmpty
                                        ? AppColors.primary
                                        : (isDarkMode
                                            ? Colors.grey.shade700
                                            : Colors.grey.shade300)),
                                width: letter.isNotEmpty && !filled ? 2 : 1.5,
                              ),
                            ),
                            child: Text(
                              letter,
                              style: TextStyle(
                                color: filled ? Colors.white : textColor,
                                fontSize: 22,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                          );
                        }),
                      ),
                    );
                  }),
                ),
              ),
            ),
          ),
          if (game.status != 'playing') ...[
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 8),
              child: Column(
                children: [
                  Text(
                    game.status == 'won'
                        ? 'You got it in ${game.guesses.length}/6!'
                        : 'Word was: ${game.answer?.toUpperCase() ?? ''}',
                    style: TextStyle(
                      color: game.status == 'won'
                          ? const Color(0xFF2E7D32)
                          : textColor,
                      fontSize: 18,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  const SizedBox(height: 8),
                  ElevatedButton.icon(
                    onPressed: () => Share.share(game.shareText()),
                    icon: const Icon(Icons.share_rounded, size: 18),
                    label: const Text('Share result'),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: AppColors.primary,
                      foregroundColor: Colors.white,
                    ),
                  ),
                ],
              ),
            ),
          ] else
            Padding(
              padding: const EdgeInsets.fromLTRB(6, 4, 6, 12),
              child: Column(
                children: _keyboardRows.map((row) {
                  return Padding(
                    padding: const EdgeInsets.only(bottom: 6),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: row.map((key) {
                        final isSpecial = key == 'ENTER' || key == 'DEL';
                        final mark = isSpecial ? null : keyStates[key];
                        final keyBg = mark != null
                            ? _markColor(mark, isDarkMode)
                            : (isDarkMode
                                ? Colors.grey.shade800
                                : Colors.grey.shade200);
                        final keyFg = mark != null ? Colors.white : textColor;

                        return Expanded(
                          flex: isSpecial ? 3 : 2,
                          child: Padding(
                            padding: const EdgeInsets.symmetric(horizontal: 2),
                            child: Material(
                              color: keyBg,
                              borderRadius: BorderRadius.circular(8),
                              child: InkWell(
                                onTap: () => _onKey(key),
                                borderRadius: BorderRadius.circular(8),
                                child: Container(
                                  height: 46,
                                  alignment: Alignment.center,
                                  child: key == 'DEL'
                                      ? Icon(
                                          Icons.backspace_outlined,
                                          size: 18,
                                          color: keyFg,
                                        )
                                      : Text(
                                          key,
                                          style: TextStyle(
                                            color: keyFg,
                                            fontSize: isSpecial ? 11 : 14,
                                            fontWeight: FontWeight.bold,
                                          ),
                                        ),
                                ),
                              ),
                            ),
                          ),
                        );
                      }).toList(),
                    ),
                  );
                }).toList(),
              ),
            ),
        ],
      ),
    );
  }
}
