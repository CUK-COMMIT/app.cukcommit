class WyrQuestion {
  final String id;
  final String optionA;
  final String optionB;
  final bool isSpicy;

  const WyrQuestion({
    required this.id,
    required this.optionA,
    required this.optionB,
    this.isSpicy = false,
  });
}

const List<WyrQuestion> kWyrQuestions = [
  WyrQuestion(
    id: 'wyr_1',
    optionA: 'Know when someone is lying',
    optionB: 'Always get away with a white lie',
  ),
  WyrQuestion(
    id: 'wyr_2',
    optionA: 'No music for a year',
    optionB: 'No movies or shows for a year',
  ),
  WyrQuestion(
    id: 'wyr_3',
    optionA: 'Free campus food forever',
    optionB: 'Skip every 8 AM class with full attendance',
  ),
  WyrQuestion(
    id: 'wyr_4',
    optionA: 'Visit 100 years ago',
    optionB: 'Visit 100 years ahead',
  ),
  WyrQuestion(
    id: 'wyr_5',
    optionA: 'Teleport anywhere',
    optionB: 'Read minds 10 seconds a day',
  ),
  WyrQuestion(
    id: 'wyr_6',
    optionA: 'Road trip tonight',
    optionB: 'Movie marathon with snacks',
  ),
  WyrQuestion(
    id: 'wyr_7',
    optionA: 'Only whisper',
    optionB: 'Only shout',
  ),
  WyrQuestion(
    id: 'wyr_8',
    optionA: 'Relive your best day',
    optionB: 'Erase your most embarrassing memory',
  ),
  WyrQuestion(
    id: 'wyr_9',
    optionA: '10/10 CGPA with no social life',
    optionB: '7.5 with the best memories',
  ),
  WyrQuestion(
    id: 'wyr_10',
    optionA: 'No phone for a week',
    optionB: 'No friends visiting for a week',
  ),
  WyrQuestion(
    id: 'wyr_11',
    optionA: 'Present unprepared to 500 people',
    optionB: 'Sing in the canteen',
  ),
  WyrQuestion(
    id: 'wyr_12',
    optionA: 'Always be 10 minutes late',
    optionB: 'Always be 1 hour early',
  ),
  WyrQuestion(
    id: 'wyr_13',
    optionA: 'Mess food forever',
    optionB: 'Cook every meal yourself',
  ),
  WyrQuestion(
    id: 'wyr_14',
    optionA: 'Famous on campus',
    optionB: 'Completely unnoticed',
  ),
  WyrQuestion(
    id: 'wyr_15',
    optionA: 'Exam tomorrow you studied for',
    optionB: 'Surprise holiday with an exam next week',
  ),
  // Spicy (opt-in)
  WyrQuestion(
    id: 'wyr_s1',
    optionA: 'Make the first move in person',
    optionB: 'Over text at 2 AM',
    isSpicy: true,
  ),
  WyrQuestion(
    id: 'wyr_s2',
    optionA: 'Bold first date',
    optionB: 'Late-night talk till sunrise',
    isSpicy: true,
  ),
  WyrQuestion(
    id: 'wyr_s3',
    optionA: 'Share an untold secret',
    optionB: 'Let your match pick a dare',
    isSpicy: true,
  ),
  WyrQuestion(
    id: 'wyr_s4',
    optionA: 'Complimented on your looks',
    optionB: 'On your vibe',
    isSpicy: true,
  ),
  WyrQuestion(
    id: 'wyr_s5',
    optionA: 'Be flirted with openly',
    optionB: 'Drop hints and be chased',
    isSpicy: true,
  ),
  WyrQuestion(
    id: 'wyr_s6',
    optionA: 'Slow dance in the rain',
    optionB: 'Long drive holding hands',
    isSpicy: true,
  ),
  WyrQuestion(
    id: 'wyr_s7',
    optionA: 'Admit your crush first',
    optionB: 'Make them confess',
    isSpicy: true,
  ),
  WyrQuestion(
    id: 'wyr_s8',
    optionA: 'Forehead kiss',
    optionB: 'Surprise hug from behind',
    isSpicy: true,
  ),
  WyrQuestion(
    id: 'wyr_s9',
    optionA: 'Match who gets a little jealous',
    optionB: 'Who never does',
    isSpicy: true,
  ),
  WyrQuestion(
    id: 'wyr_s10',
    optionA: 'Send a cheesy pickup line',
    optionB: 'Receive one',
    isSpicy: true,
  ),
];

WyrQuestion? findWyrQuestionById(String id) {
  for (final q in kWyrQuestions) {
    if (q.id == id) return q;
  }
  return null;
}
