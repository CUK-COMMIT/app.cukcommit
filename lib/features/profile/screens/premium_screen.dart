import 'package:cuk_commit/core/widgets/custom_button.dart';
import 'package:cuk_commit/features/matching/providers/matching_provider.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../providers/profile_provider.dart';
import '../../../core/constants/color_constants.dart';

class PremiumScreen extends StatefulWidget {
  const PremiumScreen({Key? key}) : super(key: key);

  @override
  State<PremiumScreen> createState() => _PremiumScreenState();
}

class _PremiumScreenState extends State<PremiumScreen> {
  bool _isLoading = false;
  int _selectedPlanIndex = 1;

  final List<Map<String, dynamic>> _premiumFeatures = [
    {
      'icon': Icons.rocket_launch,
      'title': 'Profile Boosts',
      'description': 'Get up to 10x more matches with periodic profile boosts',
      'highlight': true,
    },
    {
      'icon': Icons.visibility_off,
      'title': 'Incognito Mode',
      'description': 'Browse profiles privately without being seen',
      'highlight': false,
    },
    {
      'icon': Icons.favorite,
      'title': 'See Who Likes You',
      'description': 'Know your admirers before you swipe',
      'highlight': true,
    },
    {
      'icon': Icons.public,
      'title': 'Global Mode',
      'description': 'Match with people worldwide, not just locally',
      'highlight': false,
    },
    {
      'icon': Icons.support_agent,
      'title': 'Priority Support',
      'description': 'Get faster responses from our dedicated support team',
      'highlight': false,
    },
    {
      'icon': Icons.verified,
      'title': 'Exclusive Badges',
      'description': 'Stand out with premium badges on your profile',
      'highlight': true,
    },
    {
      'icon': Icons.star,
      'title': 'Exclusive Content',
      'description': 'Access premium articles, tips, and events',
      'highlight': false,
    },
  ];

  final List<Map<String, dynamic>> _plans = [
    {
      'name': 'Monthly',
      'price': '100',
      'period': 'per month',
      'savings': '0%',
      'popular': false,
    },
    {
      'name': '6 Months',
      'price': '67',
      'period': 'per month',
      'savings': '33%',
      'popular': true,
    },
    {
      'name': 'Yearly',
      'price': '53',
      'period': 'per month',
      'savings': '47%',
      'popular': false,
    },
  ];

  @override
  Widget build(BuildContext context) {
    final isDarkMode = Theme.of(context).brightness == Brightness.dark;

    final provider = Provider.of<ProfileProvider>(context);
    final matchingProvider = Provider.of<MatchingProvider>(context);

    bool isPremium = provider.isPremium;

    return Scaffold(
      backgroundColor: isDarkMode
          ? AppColors.backgroundDark
          : AppColors.backgroundLight,
      appBar: AppBar(
        title: Text(
          'Premium',
          style: TextStyle(
            color: isDarkMode ? Colors.white : AppColors.textPrimaryLight,
            fontWeight: FontWeight.bold,
          ),
        ),
        backgroundColor: isDarkMode ? Colors.grey.shade900 : Colors.white,
        elevation: 0,
        iconTheme: IconThemeData(
          color: isDarkMode ? Colors.white : Colors.grey.shade800,
        ),
      ),
      body: provider.isLoading
          ? const Center(child: CircularProgressIndicator())
          : SingleChildScrollView(
              padding: const EdgeInsets.all(20),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // Premium Icon
                  Center(
                    child: Container(
                      width: 80,
                      height: 80,
                      decoration: BoxDecoration(
                        color: AppColors.primary.withValues(alpha: 0.1),
                        shape: BoxShape.circle,
                      ),
                      child: Icon(
                        Icons.diamond,
                        size: 40,
                        color: AppColors.primary,
                      ),
                    ),
                  ),

                  const SizedBox(height: 24),

                  // Title
                  Center(
                    child: Text(
                      isPremium
                          ? 'You are a Premium Member'
                          : 'Unlock Premium Features',
                      style: TextStyle(
                        color: isDarkMode
                            ? Colors.white
                            : AppColors.primaryLight,
                        fontSize: 24,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ),

                  const SizedBox(height: 8),

                  Center(
                    child: Text(
                      isPremium
                          ? 'Enjoy all premium features'
                          : 'Get the most out of your dating experience',
                      style: TextStyle(
                        color: isDarkMode
                            ? Colors.grey.shade400
                            : Colors.grey.shade700,
                        fontSize: 16,
                      ),
                    ),
                  ),

                  const SizedBox(height: 32),

                  if (isPremium) ...[
                    Text(
                      'Premium Features',
                      style: TextStyle(
                        color: isDarkMode
                            ? Colors.white
                            : AppColors.textPrimaryLight,
                        fontSize: 20,
                        fontWeight: FontWeight.bold,
                      ),
                    ),

                    const SizedBox(height: 16),

                    // Incognito Mode Card
                    Container(
                      padding: const EdgeInsets.all(16),
                      decoration: BoxDecoration(
                        color: isDarkMode
                            ? Colors.grey.shade900
                            : Colors.grey.shade50,
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(
                          color: isDarkMode
                              ? Colors.grey.shade800
                              : Colors.grey.shade200,
                        ),
                      ),
                      child: Row(
                        children: [
                          Container(
                            padding: const EdgeInsets.all(10),
                            decoration: BoxDecoration(
                              color: AppColors.primary.withValues(alpha: 0.1),
                              borderRadius: BorderRadius.circular(12),
                            ),
                            child: Icon(
                              Icons.visibility_off,
                              size: 24,
                              color: AppColors.primary,
                            ),
                          ),

                          const SizedBox(width: 16),

                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  'Incognito Mode',
                                  style: TextStyle(
                                    color: isDarkMode
                                        ? Colors.white
                                        : AppColors.textPrimaryLight,
                                    fontSize: 16,
                                    fontWeight: FontWeight.bold,
                                  ),
                                ),
                                const SizedBox(height: 4),
                                Text(
                                  'Browse profiles privately without being seen by others',
                                  style: TextStyle(
                                    color: isDarkMode
                                        ? Colors.grey.shade400
                                        : Colors.grey.shade600,
                                    fontSize: 14,
                                  ),
                                ),
                              ],
                            ),
                          ),

                          Switch(
                            value: matchingProvider.isIncognito,
                            onChanged: (value) async {
                              try {
                                await matchingProvider.setIncognitoMode(value);

                                if (mounted) {
                                  ScaffoldMessenger.of(context).showSnackBar(
                                    SnackBar(
                                      content: Text(
                                        value
                                            ? 'Incognito mode enabled'
                                            : 'Incognito mode disabled',
                                      ),
                                      backgroundColor: value
                                          ? Colors.green
                                          : Colors.grey,
                                      behavior: SnackBarBehavior.floating,
                                      margin: const EdgeInsets.all(10),
                                    ),
                                  );
                                }
                              } catch (e) {
                                if (mounted) {
                                  ScaffoldMessenger.of(context).showSnackBar(
                                    SnackBar(
                                      content: Text('Error: $e'),
                                      backgroundColor: Colors.red,
                                      behavior: SnackBarBehavior.floating,
                                      margin: const EdgeInsets.all(10),
                                    ),
                                  );
                                }
                              }
                            },
                            activeColor: AppColors.primary,
                            activeTrackColor: AppColors.primary.withValues(
                              alpha: 0.3,
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 16),
                    _buildFeatureItem(
                      icon: Icons.article_outlined,
                      title: 'Exclusive Content',
                      description: 'Access exclusive content and features',
                      isDarkMode: isDarkMode,
                      highlight: true,
                      onTap: () {
                        // Navigate to Exclusive Content screen
                      },
                    ),
                  ],
                  // premium feature list
                  if (!isPremium) ...[
                    ..._premiumFeatures.map(
                      (feature) => _buildFeatureItem(
                        icon: feature['icon'],
                        title: feature['title'],
                        description: feature['description'],
                        isDarkMode: isDarkMode,
                        highlight: feature['highlight'],
                      ),
                    ),
                    const SizedBox(height: 32),
                    Text(
                      "Choose a Plan",
                      style: TextStyle(
                        color: isDarkMode
                            ? Colors.white
                            : AppColors.textPrimaryLight,
                        fontSize: 20,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    const SizedBox(height: 16),
                    // plan cards
                    Row(
                      children: List.generate(_plans.length, (index) {
                        final plan = _plans[index];
                        final isSelected = _selectedPlanIndex == index;

                        return Expanded(
                          child: GestureDetector(
                            onTap: () {
                              setState(() {
                                _selectedPlanIndex = index;
                              });
                            },
                            child: Container(
                              margin: EdgeInsets.only(
                                right: index < _plans.length - 1 ? 8 : 0,
                                left: index > 0 ? 8 : 0,
                              ),
                              padding: EdgeInsets.all(12),
                              decoration: BoxDecoration(
                                color: isSelected
                                    ? AppColors.primary.withValues(
                                        alpha: isDarkMode ? 0.2 : 0.1,
                                      )
                                    : isDarkMode
                                    ? Colors.grey.shade900
                                    : Colors.white,
                                borderRadius: BorderRadius.circular(12),
                                border: Border.all(
                                  color: isSelected
                                      ? AppColors.primary
                                      : isDarkMode
                                      ? Colors.grey.shade800
                                      : Colors.grey.shade300,
                                  width: 2,
                                ), 
                              ), 
                              child: Column(
                                children: [
                                  if (plan['popular'] == true)
                                    Container(
                                      padding: EdgeInsets.symmetric(
                                        horizontal: 8,
                                        vertical: 4,
                                      ),
                                      margin: EdgeInsets.only(bottom: 8),
                                      decoration: BoxDecoration(
                                        color: AppColors.primary,
                                        borderRadius: BorderRadius.circular(12),
                                      ), // BoxDecoration
                                      child: Text(
                                        'POPULAR',
                                        style: TextStyle(
                                          color: Colors.white,
                                          fontSize: 10,
                                          fontWeight: FontWeight.bold,
                                        ), // TextStyle
                                      ), // Text
                                    ), // Container
                                  Text(
                                    plan['name'],
                                    style: TextStyle(
                                      color: isDarkMode
                                          ? Colors.white
                                          : AppColors.textPrimaryLight,
                                      fontWeight: FontWeight.bold,
                                    ), // TextStyle
                                  ), // Text

                                  const SizedBox(height: 8),

                                  RichText(
                                    text: TextSpan(
                                      children: [
                                        TextSpan(
                                          text: '₹${plan['price']} ',
                                          style: TextStyle(
                                            color: isDarkMode
                                                ? Colors.white
                                                : AppColors.textPrimaryLight,
                                            fontSize: 18,
                                            fontWeight: FontWeight.bold,
                                          ), // TextStyle
                                        ), // TextSpan
                                        TextSpan(
                                          text: '${plan['period']}',
                                          style: TextStyle(
                                            color: isDarkMode
                                                ? Colors.grey.shade400
                                                : Colors.grey.shade700,
                                            fontSize: 14,
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                  if (plan['savings'] != '0%') ...[
                                    const SizedBox(height: 4),
                                    Text(
                                      'Save ${plan['savings']}',
                                      style: TextStyle(
                                        color: Colors.green,
                                        fontSize: 12,
                                        fontWeight: FontWeight.w500,
                                      ), 
                                    ),
                                  ]
                                  else ...[
                                    const SizedBox(height: 4),
                                    Text(
                                      'No savings',
                                      style: TextStyle(
                                        color: Colors.redAccent,
                                        fontSize: 12,
                                        fontWeight: FontWeight.w500,
                                      ), 
                                    ),
                                  ],
                                ],
                              ), // Column
                            ), // Container
                          ), // GestureDetector
                        ); // Expanded
                      }), // List.generate
                    ), // Row
                    const SizedBox(height: 32),

                    // Subscribe button
                    CustomButton(
                      text: 'Subscribe Now',
                      onPressed: _isLoading ? null : _upgradeToPremium,
                      isLoading: _isLoading,
                      type: ButtonType.primary,
                    ), // CustomButton

                    const SizedBox(height: 16),

                    // Terms text
                    Center(
                      child: Text(
                        'By subscribing, you agree to our Terms of Service and Privacy Policy',
                        style: TextStyle(
                          color: isDarkMode
                              ? Colors.grey.shade400
                              : Colors.grey.shade700,
                          fontSize: 12,
                        ), // TextStyle
                        textAlign: TextAlign.center,
                      ), // Text
                    ), // Center
                    // ],
                  ] else ...[
                    // Already premium content
                    const SizedBox(height: 32),
                    CustomButton(
                      text: 'Manage Subscription',
                      onPressed: () {
                        // navigate to subscription management
                      },
                      type: ButtonType.secondary,
                    ), // CustomButton
                  ],
                ],
              ),
            ),
    );
  }

  Future<void> _upgradeToPremium() async {
    final isDarkMode = Theme.of(context).brightness == Brightness.dark;

    showDialog(
      context: context,
      builder: (BuildContext context) {
        return AlertDialog(
          backgroundColor: isDarkMode ? Colors.grey.shade900 : Colors.white,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(16),
          ),
          title: Row(
            children: [
              Icon(Icons.construction, color: AppColors.primary, size: 28),
              const SizedBox(width: 12),
              Expanded(
                child: Text(
                  'Coming Soon!',
                  style: TextStyle(
                    color: isDarkMode
                        ? Colors.white
                        : AppColors.textPrimaryLight,
                    fontWeight: FontWeight.bold,
                    fontSize: 20,
                  ),
                ),
              ),
            ],
          ),
          content: Text(
            'Premium subscription feature is still under development. We\'re working hard to bring you the best experience!',
            style: TextStyle(
              color: isDarkMode ? Colors.grey.shade300 : Colors.grey.shade700,
              fontSize: 16,
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context),
              child: Text(
                'Got it',
                style: TextStyle(
                  color: AppColors.primary,
                  fontWeight: FontWeight.w600,
                  fontSize: 16,
                ),
              ),
            ),
          ],
        );
      },
    );
  }

  Widget _buildFeatureItem({
    required IconData icon,
    required String title,
    required String description,
    required bool isDarkMode,
    required bool highlight,
    VoidCallback? onTap,
  }) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(12),
      child: Container(
        padding: EdgeInsets.all(16),
        margin: const EdgeInsets.only(bottom: 16),
        decoration: BoxDecoration(
          color: highlight
              ? AppColors.primary.withValues(alpha: 0.1)
              : isDarkMode
              ? Colors.grey.shade900
              : Colors.grey.shade50,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(
            color: highlight
                ? AppColors.primary
                : isDarkMode
                ? Colors.grey.shade800
                : Colors.grey.shade200,
          ),
        ),
        child: Row(
          children: [
            Container(
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: highlight
                    ? AppColors.primary.withValues(alpha: 0.1)
                    : isDarkMode
                    ? Colors.grey.shade800
                    : Colors.white,
                borderRadius: BorderRadius.circular(12),
              ),
              child: Icon(
                icon,
                color: highlight ? AppColors.primary : Colors.grey,
                size: 24,
              ),
            ),
            const SizedBox(width: 16),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    style: TextStyle(
                      color: isDarkMode
                          ? Colors.white
                          : AppColors.textPrimaryLight,
                      fontSize: 16,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    description,
                    style: TextStyle(
                      color: isDarkMode
                          ? Colors.grey.shade400
                          : Colors.grey.shade600,
                      fontSize: 14,
                    ),
                  ),
                ],
              ),
            ),
            if (onTap != null)
              Icon(
                Icons.chevron_right,
                color: isDarkMode ? Colors.grey.shade400 : Colors.grey.shade600,
              ),
          ],
        ),
      ),
    );
  }
}
