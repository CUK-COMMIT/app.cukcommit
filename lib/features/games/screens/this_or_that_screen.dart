import 'package:cuk_commit/core/constants/color_constants.dart';
import 'package:cuk_commit/features/games/repositories/games_repository.dart';
import 'package:flutter/material.dart';

class ThisOrThatPrompt {
  final String id;
  final String optionA;
  final String optionB;

  const ThisOrThatPrompt({
    required this.id,
    required this.optionA,
    required this.optionB,
  });
}

const List<ThisOrThatPrompt> kThisOrThatPrompts = [
  ThisOrThatPrompt(id: 'tot_1', optionA: 'Chai', optionB: 'Coffee'),
  ThisOrThatPrompt(id: 'tot_2', optionA: 'Early bird', optionB: 'Night owl'),
  ThisOrThatPrompt(id: 'tot_3', optionA: 'Mountains', optionB: 'Beaches'),
  ThisOrThatPrompt(id: 'tot_4', optionA: 'Hostel maggi', optionB: 'Canteen samosa'),
  ThisOrThatPrompt(id: 'tot_5', optionA: 'Texting', optionB: 'Calling'),
  ThisOrThatPrompt(id: 'tot_6', optionA: 'Movies', optionB: 'Web series'),
  ThisOrThatPrompt(id: 'tot_7', optionA: 'Road trip', optionB: 'Flight'),
  ThisOrThatPrompt(id: 'tot_8', optionA: 'Dogs', optionB: 'Cats'),
  ThisOrThatPrompt(id: 'tot_9', optionA: 'Sweet', optionB: 'Spicy'),
  ThisOrThatPrompt(id: 'tot_10', optionA: 'Library study', optionB: 'Room study'),
  ThisOrThatPrompt(id: 'tot_11', optionA: 'Spotify playlists', optionB: 'YouTube rabbit holes'),
  ThisOrThatPrompt(id: 'tot_12', optionA: 'Indoor games', optionB: 'Outdoor sports'),
  ThisOrThatPrompt(id: 'tot_13', optionA: 'Rainy evenings', optionB: 'Sunny mornings'),
  ThisOrThatPrompt(id: 'tot_14', optionA: 'Last-minute plan', optionB: 'Planned weeks ahead'),
  ThisOrThatPrompt(id: 'tot_15', optionA: 'Street food', optionB: 'Fancy cafe'),
  ThisOrThatPrompt(id: 'tot_16', optionA: 'Memes', optionB: 'Reels'),
  ThisOrThatPrompt(id: 'tot_17', optionA: 'Books', optionB: 'Podcasts'),
  ThisOrThatPrompt(id: 'tot_18', optionA: 'Window seat', optionB: 'Aisle seat'),
  ThisOrThatPrompt(id: 'tot_19', optionA: 'Big group hangout', optionB: 'One-on-one chat'),
  ThisOrThatPrompt(id: 'tot_20', optionA: 'Cook at home', optionB: 'Order in'),
];

class ThisOrThatScreen extends StatefulWidget {
  const ThisOrThatScreen({super.key});

  @override
  State<ThisOrThatScreen> createState() => _ThisOrThatScreenState();
}

class _ThisOrThatScreenState extends State<ThisOrThatScreen> {
  final _repo = GamesRepository();
  Map<String, String> _answers = {};
  bool _loading = true;
  int _index = 0;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final saved = await _repo.loadThisOrThatAnswers();
    if (!mounted) return;
    // Start at the first unanswered prompt if any.
    final firstUnanswered = kThisOrThatPrompts.indexWhere(
      (p) => !saved.containsKey(p.id),
    );
    setState(() {
      _answers = saved;
      _index = firstUnanswered == -1 ? kThisOrThatPrompts.length : firstUnanswered;
      _loading = false;
    });
  }

  Future<void> _pick(String choice) async {
    final prompt = kThisOrThatPrompts[_index];
    await _repo.saveThisOrThatAnswer(prompt.id, choice);
    if (!mounted) return;
    setState(() {
      _answers[prompt.id] = choice;
      _index++;
    });
  }

  void _skip() {
    setState(() => _index++);
  }

  void _replay() {
    setState(() => _index = 0);
  }

  @override
  Widget build(BuildContext context) {
    final isDarkMode = Theme.of(context).brightness == Brightness.dark;
    final bgColor = isDarkMode ? AppColors.backgroundDark : Colors.grey.shade50;
    final textColor = isDarkMode ? Colors.white : Colors.black87;
    final mutedColor =
        isDarkMode ? Colors.grey.shade400 : Colors.grey.shade600;
    final total = kThisOrThatPrompts.length;
    final done = _index >= total;

    return Scaffold(
      backgroundColor: bgColor,
      appBar: AppBar(
        title: const Text('This or That'),
        actions: [
          if (!done && !_loading)
            TextButton(
              onPressed: _skip,
              child: const Text('Skip'),
            ),
        ],
      ),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : Padding(
              padding: const EdgeInsets.all(20),
              child: done
                  ? _buildSummary(isDarkMode, textColor, mutedColor)
                  : _buildPrompt(
                      kThisOrThatPrompts[_index],
                      total,
                      isDarkMode,
                      textColor,
                      mutedColor,
                    ),
            ),
    );
  }

  Widget _buildPrompt(
    ThisOrThatPrompt prompt,
    int total,
    bool isDarkMode,
    Color textColor,
    Color mutedColor,
  ) {
    final progress = (_index + 1) / total;
    final previous = _answers[prompt.id];

    return Column(
      children: [
        ClipRRect(
          borderRadius: BorderRadius.circular(8),
          child: LinearProgressIndicator(
            value: progress,
            minHeight: 6,
            backgroundColor:
                isDarkMode ? Colors.grey.shade800 : Colors.grey.shade200,
            color: AppColors.primary,
          ),
        ),
        const SizedBox(height: 10),
        Text(
          '${_index + 1} of $total  •  ${_answers.length} saved',
          style: TextStyle(color: mutedColor, fontSize: 13),
        ),
        const Spacer(),
        Text(
          'Which one are you?',
          style: TextStyle(
            color: textColor,
            fontSize: 22,
            fontWeight: FontWeight.bold,
          ),
        ),
        const SizedBox(height: 28),
        _choiceCard(
          label: prompt.optionA,
          selected: previous == 'a',
          isDarkMode: isDarkMode,
          textColor: textColor,
          onTap: () => _pick('a'),
        ),
        Padding(
          padding: const EdgeInsets.symmetric(vertical: 14),
          child: Text(
            'OR',
            style: TextStyle(
              color: mutedColor,
              fontWeight: FontWeight.w700,
              letterSpacing: 1.5,
            ),
          ),
        ),
        _choiceCard(
          label: prompt.optionB,
          selected: previous == 'b',
          isDarkMode: isDarkMode,
          textColor: textColor,
          onTap: () => _pick('b'),
        ),
        const Spacer(),
        Text(
          'Optional & skippable — playing does not shorten your match timer.',
          textAlign: TextAlign.center,
          style: TextStyle(color: mutedColor, fontSize: 12),
        ),
        const SizedBox(height: 8),
      ],
    );
  }

  Widget _choiceCard({
    required String label,
    required bool selected,
    required bool isDarkMode,
    required Color textColor,
    required VoidCallback onTap,
  }) {
    return Material(
      color: selected
          ? AppColors.primary.withValues(alpha: 0.16)
          : (isDarkMode ? Colors.grey.shade900 : Colors.white),
      borderRadius: BorderRadius.circular(20),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(20),
        child: Container(
          width: double.infinity,
          padding: const EdgeInsets.symmetric(vertical: 30, horizontal: 20),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(20),
            border: Border.all(
              color: selected
                  ? AppColors.primary
                  : (isDarkMode ? Colors.grey.shade800 : Colors.grey.shade300),
              width: selected ? 2 : 1,
            ),
          ),
          child: Text(
            label,
            textAlign: TextAlign.center,
            style: TextStyle(
              color: selected ? AppColors.primary : textColor,
              fontSize: 22,
              fontWeight: FontWeight.w700,
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildSummary(bool isDarkMode, Color textColor, Color mutedColor) {
    return Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          const Icon(
            Icons.check_circle_rounded,
            size: 64,
            color: AppColors.primary,
          ),
          const SizedBox(height: 16),
          Text(
            'All caught up!',
            style: TextStyle(
              color: textColor,
              fontSize: 22,
              fontWeight: FontWeight.bold,
            ),
          ),
          const SizedBox(height: 8),
          Text(
            'You saved ${_answers.length}/${kThisOrThatPrompts.length} picks.\nThey will be used to compare vibes with matches.',
            textAlign: TextAlign.center,
            style: TextStyle(color: mutedColor, fontSize: 15),
          ),
          const SizedBox(height: 28),
          ElevatedButton.icon(
            onPressed: _replay,
            icon: const Icon(Icons.replay_rounded),
            label: const Text('Review / Update picks'),
            style: ElevatedButton.styleFrom(
              backgroundColor: AppColors.primary,
              foregroundColor: Colors.white,
              padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
            ),
          ),
          const SizedBox(height: 8),
          TextButton(
            onPressed: () => Navigator.of(context).pop(),
            child: const Text('Back to Discover'),
          ),
        ],
      ),
    );
  }
}
