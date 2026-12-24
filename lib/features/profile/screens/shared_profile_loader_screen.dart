import 'package:cuk_commit/core/constants/color_constants.dart';
import 'package:cuk_commit/core/routes/route_names.dart';
import 'package:cuk_commit/features/matching/providers/matching_provider.dart';
import 'package:cuk_commit/features/matching/screens/match_details_screen.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

/// Opens a shared profile deep link (`com.app.cukcommit://profile?id=<uid>` or
/// `https://cuk-commit.vercel.app/p?id=<uid>`), loads the user's profile, and
/// displays [MatchDetailsScreen] so the visitor can connect.
class SharedProfileLoaderScreen extends StatefulWidget {
  final String userId;

  const SharedProfileLoaderScreen({super.key, required this.userId});

  @override
  State<SharedProfileLoaderScreen> createState() =>
      _SharedProfileLoaderScreenState();
}

class _SharedProfileLoaderScreenState extends State<SharedProfileLoaderScreen> {
  String? _error;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _load());
  }

  Future<void> _load() async {
    setState(() => _error = null);

    final currentUser = Supabase.instance.client.auth.currentUser;
    if (currentUser == null) {
      if (!mounted) return;
      Navigator.pushNamedAndRemoveUntil(
        context,
        RouteNames.login,
        (route) => false,
      );
      return;
    }

    if (currentUser.id == widget.userId) {
      if (!mounted) return;
      Navigator.pushReplacementNamed(context, RouteNames.profile);
      return;
    }

    try {
      final profile = await context
          .read<MatchingProvider>()
          .fetchProfileById(widget.userId);
      if (!mounted) return;

      Navigator.pushReplacement(
        context,
        MaterialPageRoute(
          builder: (_) => MatchDetailsScreen(
            match: profile,
            fromChatRoom: false,
          ),
        ),
      );
    } catch (e) {
      debugPrint('SharedProfileLoaderScreen._load error: $e');
      if (!mounted) return;
      setState(() => _error = 'Could not load this profile.');
    }
  }

  @override
  Widget build(BuildContext context) {
    final isDarkMode = Theme.of(context).brightness == Brightness.dark;

    return Scaffold(
      backgroundColor: isDarkMode ? AppColors.backgroundDark : Colors.white,
      body: Center(
        child: _error == null
            ? const CircularProgressIndicator(color: AppColors.primary)
            : Padding(
                padding: const EdgeInsets.all(24),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Icon(
                      Icons.person_off_outlined,
                      size: 56,
                      color: AppColors.primary,
                    ),
                    const SizedBox(height: 16),
                    Text(
                      _error!,
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        fontSize: 16,
                        color: isDarkMode ? Colors.white : Colors.black87,
                      ),
                    ),
                    const SizedBox(height: 20),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        OutlinedButton(
                          onPressed: () => Navigator.pushNamedAndRemoveUntil(
                            context,
                            RouteNames.discover,
                            (route) => false,
                          ),
                          child: const Text('Go Home'),
                        ),
                        const SizedBox(width: 12),
                        ElevatedButton(
                          onPressed: _load,
                          style: ElevatedButton.styleFrom(
                            backgroundColor: AppColors.primary,
                            foregroundColor: Colors.white,
                          ),
                          child: const Text('Retry'),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
      ),
    );
  }
}
