class GymPrompt {
  final String id;
  final String question;
  final List<String> options;
  final bool isSpicy;

  const GymPrompt({
    required this.id,
    required this.question,
    required this.options,
    this.isSpicy = false,
  });
}

const List<GymPrompt> kGymPrompts = [
  GymPrompt(id: 'gym_1', question: 'Ideal Sunday', options: ['Sleep in', 'Go out', 'Hobby']),
  GymPrompt(id: 'gym_2', question: 'Exam prep', options: ['Weeks early', 'Night before', 'Hope']),
  GymPrompt(id: 'gym_3', question: 'Comfort food', options: ['Maggi', 'Biryani', 'Sweets']),
  GymPrompt(id: 'gym_4', question: 'When upset', options: ['Talk', 'Go quiet', 'Distract myself']),
  GymPrompt(id: 'gym_5', question: 'Trip', options: ['Mountains', 'Beach', 'City']),
  GymPrompt(id: 'gym_6', question: 'At a party', options: ['Dance floor', 'Food corner', 'Leave early']),
  GymPrompt(id: 'gym_7', question: 'Replies', options: ['Instantly', 'In hours', 'Next day']),
  GymPrompt(id: 'gym_8', question: 'Free period', options: ['Canteen', 'Library', 'Hostel bed']),
  GymPrompt(id: 'gym_9', question: 'Music mood', options: ['Romantic', 'Hype', 'Lo-fi']),
  GymPrompt(id: 'gym_10', question: 'Plans', options: ['I organise', 'I follow', 'I cancel']),
  GymPrompt(id: 'gym_11', question: 'Gift I\'d love', options: ['Handmade', 'Useful', 'Experience']),
  GymPrompt(id: 'gym_12', question: 'Superpower', options: ['Fly', 'Invisible', 'Time travel']),
  GymPrompt(id: 'gym_13', question: 'Movie pick', options: ['Comedy', 'Thriller', 'Romance']),
  GymPrompt(id: 'gym_14', question: 'Morning', options: ['Chai', 'Coffee', 'Nothing till noon']),
  GymPrompt(id: 'gym_15', question: 'In group projects', options: ['Lead', 'Do the work', 'Vanish']),
  // Spicy (opt-in)
  GymPrompt(id: 'gym_s1', question: 'What gets your attention first', options: ['Smile', 'Eyes', 'Humour'], isSpicy: true),
  GymPrompt(id: 'gym_s2', question: 'Ideal first date', options: ['Walk', 'Cafe', 'Long drive'], isSpicy: true),
  GymPrompt(id: 'gym_s3', question: 'Flirting style', options: ['Teasing', 'Compliments', 'Shy glances'], isSpicy: true),
  GymPrompt(id: 'gym_s4', question: 'When you like someone', options: ['Tell them', 'Hint', 'Wait'], isSpicy: true),
  GymPrompt(id: 'gym_s5', question: 'Love language', options: ['Touch', 'Words', 'Time'], isSpicy: true),
  GymPrompt(id: 'gym_s6', question: 'Who texts first', options: ['Me', 'Them', 'Depends on my ego'], isSpicy: true),
  GymPrompt(id: 'gym_s7', question: 'Turn-on in a chat', options: ['Wit', 'Attention', 'Confidence'], isSpicy: true),
  GymPrompt(id: 'gym_s8', question: 'Jealousy level', options: ['None', 'A little', 'A lot'], isSpicy: true),
];

GymPrompt? findGymPromptById(String id) {
  for (final p in kGymPrompts) {
    if (p.id == id) return p;
  }
  return null;
}
