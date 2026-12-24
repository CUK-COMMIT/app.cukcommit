import 'dart:async';
import 'package:cuk_commit/core/constants/color_constants.dart';
import 'package:cuk_commit/core/providers/theme_provider.dart';
import 'package:cuk_commit/core/routes/route_names.dart';
import 'package:cuk_commit/core/services/analytics_service.dart';
import 'package:cuk_commit/core/services/native_auth_service.dart';
import 'package:cuk_commit/shared/layout/main_layout.dart';
import 'package:cuk_commit/shared/layout/main_shell.dart';
import 'package:cuk_commit/core/utils/network_safe.dart';
import 'package:cuk_commit/features/chat/providers/chat_provider.dart';
import 'package:cuk_commit/features/matching/providers/matching_provider.dart';
import 'package:cuk_commit/features/notifications/providers/notification_provider.dart';
import 'package:cuk_commit/features/profile/providers/profile_provider.dart';
import 'package:cuk_commit/features/updates/providers/updates_provider.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

class SettingsScreen extends StatefulWidget {
  const SettingsScreen({super.key});

  @override
  State<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends State<SettingsScreen> {
  // Track loading state for individual settings
  final Map<String, bool> _loadingStates = {};

  List<UserIdentity> _identities = [];
  bool _isLoadingIdentities = true;

  @override
  void initState() {
    super.initState();
    _fetchIdentities();

    // initialize MatchingProvider with ProfileProvider
    WidgetsBinding.instance.addPostFrameCallback((_) {
      Provider.of<ProfileProvider>(context, listen: false);

      Provider.of<MatchingProvider>(context, listen: false);
    });
  }

  Future<void> _fetchIdentities() async {
    try {
      final identities = await Supabase.instance.client.auth
          .getUserIdentities();
      if (mounted) {
        setState(() {
          _identities = identities;
          _isLoadingIdentities = false;
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _isLoadingIdentities = false;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final isDarkMode = Theme.of(context).brightness == Brightness.dark;
    final provider = Provider.of<ProfileProvider>(context);
    final preferences = provider.profileDetails?.preferences ?? {};

    // Define colors based on theme
    final backgroundColor = isDarkMode
        ? AppColors.backgroundDark
        : Colors.grey.shade50;
    final cardColor = isDarkMode ? Colors.grey.shade900 : Colors.white;
    final textColor = isDarkMode ? Colors.white : AppColors.textPrimaryLight;
    final subtitleColor = isDarkMode
        ? Colors.grey.shade400
        : Colors.grey.shade600;

    return MainLayout(
      currentIndex: 3,
      child: Scaffold(
        backgroundColor: backgroundColor,
        appBar: AppBar(
          title: Text(
            'Settings',
            style: TextStyle(
              color: textColor,
              fontWeight: FontWeight.bold,
              fontSize: 20,
            ),
          ),
          backgroundColor: cardColor,
          elevation: 0,
          iconTheme: IconThemeData(
            color: isDarkMode ? Colors.white : Colors.grey.shade800,
          ),
        ),
        body: provider.isLoading && _loadingStates.isEmpty
            ? Center(child: CircularProgressIndicator())
            : ListView(
                padding: EdgeInsets.symmetric(horizontal: 16, vertical: 24),
                children: [
                  // Account setting section
                  _buildSectionCard(
                    context,
                    icon: Icons.person_outlined,
                    title: 'Account Setting',
                    isDarkMode: isDarkMode,
                    cardColor: cardColor,
                    children: [
                      _buildSettingItem(
                        context,
                        icon: Icons.person_outline,
                        title: 'Edit Profile',
                        subtitle: 'Update your profile information',
                        isDarkMode: isDarkMode,
                        onTap: () {
                          // navigate to profile edit screen
                          Navigator.pushNamed(context, RouteNames.editProfile);
                        },
                      ),
                      _buildDivider(isDarkMode),
                      _buildSettingItem(
                        context,
                        icon: Icons.photo_library_outlined,
                        title: 'Manage Photos',
                        subtitle: 'Add, remove or reorder your photos',
                        isDarkMode: isDarkMode,
                        onTap: () {
                          // navigate to photo upload screen with fromSettings flag
                          Navigator.pushNamed(
                            context,
                            RouteNames.photoUpload,
                            arguments: {'fromSettings': true},
                          );
                        },
                      ),
                      _buildDivider(isDarkMode),
                      _buildSettingItem(
                        context,
                        icon: Icons.interests_outlined,
                        title: 'Edit Interests',
                        subtitle: 'Upadte your interests and hobbies ',
                        isDarkMode: isDarkMode,
                        onTap: () {
                          // navigate to interests screen with fromSettings flag
                          Navigator.pushNamed(
                            context,
                            RouteNames.interests,
                            arguments: {'fromSettings': true},
                          );
                        },
                      ),
                      _buildDivider(isDarkMode),
                      _buildSettingItem(
                        context,
                        icon: Icons.diamond_outlined,
                        title: 'Premium Membership',
                        subtitle: provider.isPremium
                            ? 'Your membership is active'
                            : 'Upgrade to Premium for more features',
                        isDarkMode: isDarkMode,
                        onTap: () {
                          // navigate to premium screen
                          Navigator.pushNamed(context, RouteNames.premium);
                        },
                      ),

                      // const SizedBox(height: 20),
                      // privacy settings section
                      // _buildSectionCard(
                      //   context,
                      //   icon: Icons.shield_outlined,
                      //   title: 'Privacy Settings',
                      //   isDarkMode: isDarkMode,
                      //   cardColor: cardColor,
                      //   children: [
                      //     _buildSwitchItem(
                      //       key: 'showDepartment',
                      //       icon: Icons.location_on_outlined,
                      //       title: 'Show Department',
                      //       subtitle: 'Allow others to see your department',
                      //       value: preferences['showDepartment'] ?? true,
                      //       isLoading: _loadingStates['showDepartment'] ?? false,
                      //       onChanged: (value) async {
                      //         await _updatePreference(
                      //           provider,
                      //           preferences,
                      //           'showDepartment',
                      //           value,
                      //         );
                      //       },
                      //       isDarkMode: isDarkMode,
                      //     ),
                      //     _buildDivider(isDarkMode),
                      //     _buildSwitchItem(
                      //       key: 'showYear',
                      //       icon: Icons.calendar_today_outlined,
                      //       title: 'Show Year',
                      //       subtitle: 'Display your year on your profile',
                      //       value: preferences['showYear'] ?? true,
                      //       isLoading: _loadingStates['showYear'] ?? false,
                      //       onChanged: (value) async {
                      //         await _updatePreference(
                      //           provider,
                      //           preferences,
                      //           'showYear',
                      //           value,
                      //         );
                      //       },
                      //       isDarkMode: isDarkMode,
                      //     ),
                      //   ],
                      // ),
                      // const SizedBox(height: 20),
                      // notification settings section
                      // _buildSectionCard(
                      //   context,
                      //   icon: Icons.notifications_outlined,
                      //   title: 'Notification Settings',
                      //   isDarkMode: isDarkMode,
                      //   cardColor: cardColor,
                      //   children: [
                      //     _buildSwitchItem(
                      //       key: 'showNotifications',
                      //       icon: Icons.notifications_outlined,
                      //       title: 'Push Notifications',
                      //       subtitle: 'Recieve notifications for new messages',
                      //       value: preferences['notications'] ?? true,
                      //       isLoading: _loadingStates['notications'] ?? false,
                      //       onChanged: (value) async {
                      //         await _updatePreference(
                      //           provider,
                      //           preferences,
                      //           'notifications',
                      //           value,
                      //         );
                      //       },
                      //       isDarkMode: isDarkMode,
                      //     ),
                      //     _buildDivider(isDarkMode),
                      //     _buildSwitchItem(
                      //       key: 'matchAlerts',
                      //       icon: Icons.favorite_border,
                      //       title: 'Match Alerts',
                      //       subtitle: 'Get notified when you match with someone',
                      //       value: preferences['matchAlerts'] ?? true,
                      //       isLoading: _loadingStates['matchAlerts'] ?? false,
                      //       onChanged: (value) async {
                      //         await _updatePreference(
                      //           provider,
                      //           preferences,
                      //           'matchAlerts',
                      //           value,
                      //         );
                      //       },
                      //       isDarkMode: isDarkMode,
                      //     ),
                      //     _buildDivider(isDarkMode),
                      //     _buildSwitchItem(
                      //       key: 'messageAlerts',
                      //       icon: Icons.message_outlined,
                      //       title: 'Message Notifications',
                      //       subtitle: 'Get notified when you recieve messages',
                      //       value: preferences['messageAlerts'] ?? true,
                      //       isLoading: _loadingStates['messageAlerts'] ?? false,
                      //       onChanged: (value) async {
                      //         await _updatePreference(
                      //           provider,
                      //           preferences,
                      //           'messageAlerts',
                      //           value,
                      //         );
                      //       },
                      //       isDarkMode: isDarkMode,
                      //     ),
                      //   ],
                      // ),
                      const SizedBox(height: 20),

                      // Linked Accounts section
                      _buildSectionCard(
                        context,
                        icon: Icons.link_outlined,
                        title: 'Linked Accounts',
                        isDarkMode: isDarkMode,
                        cardColor: cardColor,
                        children: [
                          if (_isLoadingIdentities)
                            const Padding(
                              padding: EdgeInsets.all(16.0),
                              child: Center(child: CircularProgressIndicator()),
                            )
                          else
                            _buildGoogleLinkItem(isDarkMode),
                        ],
                      ),

                      const SizedBox(height: 20),
                      // App Settings section
                      _buildSectionCard(
                        context,
                        icon: Icons.settings_outlined,
                        title: 'App Settings',
                        isDarkMode: isDarkMode,
                        cardColor: cardColor,
                        children: [
                          _buildSwitchItem(
                            key: 'darkMode',
                            icon: Icons.dark_mode_outlined,
                            title: 'Dark Mode',
                            subtitle: 'Toogle between light and dark mode',
                            value: Provider.of<ThemeProvider>(
                              context,
                            ).isDarkMode,
                            isLoading: _loadingStates['darkMode'] ?? true,
                            onChanged: (value) async {
                              Provider.of<ThemeProvider>(
                                context,
                                listen: false,
                              ).setDarkMode(value);
                              await _updatePreference(
                                provider,
                                preferences,
                                'darkMode',
                                value,
                              );
                            },
                            isDarkMode: isDarkMode,
                          ),
                          _buildDivider(isDarkMode),
                          Consumer<UpdatesProvider>(
                            builder: (context, updatesProvider, _) {
                              return _buildSettingItemWithBadge(
                                context,
                                icon: Icons.new_releases_outlined,
                                title: 'App Updates',
                                subtitle: 'See what\'s new in the app',
                                badgeCount: updatesProvider.unreadCount,
                                isDarkMode: isDarkMode,
                                onTap: () {
                                  Navigator.pushNamed(
                                    context,
                                    RouteNames.updates,
                                  );
                                },
                              );
                            },
                          ),
                        ],
                      ),
                      const SizedBox(height: 20),

                      // account actions section
                      _buildSectionCard(
                        context,
                        icon: Icons.admin_panel_settings_outlined,
                        title: 'Account Actions',
                        isDarkMode: isDarkMode,
                        cardColor: cardColor,
                        children: [
                          _buildSettingItem(
                            context,
                            icon: Icons.help_outline_rounded,
                            title: 'App Tutorial & Gestures',
                            subtitle: 'Replay the walkthrough and accessibility tips',
                            isDarkMode: isDarkMode,
                            onTap: () async {
                              final startSpotlight = await Navigator.pushNamed(
                                context,
                                RouteNames.tutorial,
                                arguments: {'fromSettings': true},
                              );
                              if (startSpotlight == true && mounted) {
                                MainShellScope.maybeOf(context)?.startTour();
                              }
                            },
                          ),
                          _buildSettingItem(
                            context,
                            icon: Icons.logout,
                            title: 'Log Out',
                            subtitle: 'Sign out of your account',
                            isDarkMode: isDarkMode,
                            onTap: () {
                              // show confirmation dialog
                              showDialog(
                                context: context,
                                builder: (context) => AlertDialog(
                                  title: Text('Logout'),
                                  content: Text(
                                    'Are you sure you want to logout?',
                                  ),
                                  shape: RoundedRectangleBorder(
                                    borderRadius: BorderRadius.circular(16),
                                  ), // RoundedRectangleBorder
                                  backgroundColor: cardColor,
                                  titleTextStyle: TextStyle(
                                    color: textColor,
                                    fontSize: 18,
                                    fontWeight: FontWeight.bold,
                                  ), // TextStyle
                                  contentTextStyle: TextStyle(
                                    color: subtitleColor,
                                    fontSize: 16,
                                  ), // TextStyle
                                  actions: [
                                    TextButton(
                                      onPressed: () => Navigator.pop(context),
                                      child: Text(
                                        'Cancel',
                                        style: TextStyle(
                                          color: isDarkMode
                                              ? Colors.grey.shade400
                                              : Colors.grey.shade700,
                                        ),
                                      ),
                                    ),
                                    TextButton(
                                      onPressed: () {
                                        Navigator.pop(context);
                                        _signOutUser();
                                      },
                                      child: Text(
                                        'Log Out',
                                        style: TextStyle(
                                          color: AppColors.primary,
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                              );
                            },
                          ),
                        
                          _buildSettingItem(
                            context,
                            icon: Icons.delete_outline,
                            title: 'Delete Account',
                            subtitle: 'Permanently delete your account and data',
                            isDarkMode: isDarkMode,
                            isDestructive: true,
                            onTap: () {
                              // show confirmation dialog
                              showDialog(
                                context: context,
                                builder: (context) => AlertDialog(
                                  title: Text('Delete Account'),
                                  content: Text(
                                    'Are you sure you want to delete your account?',
                                  ),
                                  shape: RoundedRectangleBorder(
                                    borderRadius: BorderRadius.circular(16),
                                  ),
                                  backgroundColor: cardColor,
                                  titleTextStyle: TextStyle(
                                    color: Colors.red,
                                    fontSize: 18,
                                    fontWeight: FontWeight.bold,
                                  ),
                                  contentTextStyle: TextStyle(
                                    color: subtitleColor,
                                    fontSize: 16,
                                  ),
                                  actions: [
                                    TextButton(
                                      onPressed: () => Navigator.pop(context),
                                      child: Text(
                                        'Cancel',
                                        style: TextStyle(
                                          color: isDarkMode
                                              ? Colors.grey.shade400
                                              : Colors.grey.shade700,
                                        ),
                                      ),
                                    ),

                                    TextButton(
                                      onPressed: () {
                                        Navigator.pop(context);

                                        // show success message
                                        ScaffoldMessenger.of(context).showSnackBar(
                                          SnackBar(
                                            content: Text(
                                              'Account deletion requested',
                                            ),
                                            backgroundColor: Colors.red.shade800,
                                            behavior: SnackBarBehavior.floating,
                                            shape: RoundedRectangleBorder(
                                              borderRadius: BorderRadius.circular(
                                                10,
                                              ),
                                            ),
                                            margin: EdgeInsets.all(16),
                                          ),
                                        );
                                        // Request account deletion and navigate to Login
                                        _handleAccountDelete();
                                      },
                                      child: Text(
                                        'Delete',
                                        style: TextStyle(color: Colors.red),
                                      ),
                                    ),
                                  ],
                                ),
                              );
                            },
                          ),
                        ],
                      ),
                      _buildDivider(isDarkMode),
                    ],
                  ),
                  const SizedBox(height: 40),
                ],
              ),
      ),
    );
  }

  Future<void> _signOutUser() async {
    try {
      debugPrint('Signing out user...');
      final userId = Supabase.instance.client.auth.currentUser?.id;

      // Track sign-out before resetting analytics identity
      await AnalyticsService.instance.trackSignOut();
      await AnalyticsService.instance.reset();
      await NativeAuthService.signOutGoogle();

      // Sign out first (invalidates session)
      await safeApi(() async {
        await Supabase.instance.client.auth.signOut(scope: SignOutScope.global);
      });

      // Navigate immediately after session is invalidated
      if (mounted) {
        Navigator.of(
          context,
        ).pushNamedAndRemoveUntil(RouteNames.welcome, (route) => false);
      }

      // Fire-and-forget cleanup (runs after nav)
      unawaited(
        Future(() async {
          try {
            await FirebaseMessaging.instance.unsubscribeFromTopic('all');
            await FirebaseMessaging.instance.deleteToken();
            if (userId != null) {
              await Supabase.instance.client
                  .from('user_push_tokens')
                  .delete()
                  .eq('user_id', userId);
            }
          } catch (e) {
            debugPrint('Background cleanup error: $e');
          }
        }),
      );

      // Provider clears are cheap/sync, do them after nav too
      if (mounted) {
        context.read<ProfileProvider>().clear();
        context.read<MatchingProvider>().clear();
        context.read<ChatProvider>().clear();
        context.read<NotificationProvider>().clear();
        context.read<UpdatesProvider>().clear();
      }

    debugPrint("User signed out successfully");

    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text('Failed to logout')));
      }
    }
  }

  Future<void> _handleAccountDelete() async {
    final userId = Supabase.instance.client.auth.currentUser?.id;

    try {
      await FirebaseMessaging.instance.deleteToken();

      // Remove FCM token mapping
      if (userId != null) {
        await Supabase.instance.client
            .from('user_push_tokens')
            .delete()
            .eq('user_id', userId);

        await Supabase.instance.client.auth.admin.deleteUser(userId);
      }
    } catch (e) {
      debugPrint('Account deletion error: $e');
    }

    if (mounted) {
      Navigator.pushNamedAndRemoveUntil(
        context,
        RouteNames.welcome,
        (route) => false,
      );
    }
  }

  Future<void> _updatePreference(
    ProfileProvider provider,
    Map<String, dynamic> preferences,
    String key,
    bool value,
  ) async {
    // create a new Map<String, bool> with only boolean values
    final Map<String, bool> boolPreferences = {};

    // copy existing boolean preferences
    preferences.forEach((k, v) {
      if (v is bool) {
        boolPreferences[k] = v;
      }
    });

    // Add or update the new preference
    boolPreferences[key] = value;

    // update preferences
    await provider.updatePreferences(boolPreferences);
  }

  Widget _buildGoogleLinkItem(bool isDarkMode) {
    // Check if Google is linked
    final isGoogleLinked = _identities.any(
      (identity) => identity.provider == 'google',
    );

    return _buildSettingItem(
      context,
      icon: Icons.g_mobiledata_rounded,
      title: 'Google Account',
      subtitle: isGoogleLinked ? 'Connected' : 'Not Connected',
      isDarkMode: isDarkMode,
      onTap: () async {
        if (isGoogleLinked) {
          // unlink
          if (_identities.length < 2) {
            ScaffoldMessenger.of(context).showSnackBar(
              const SnackBar(
                content: Text(
                  'You must have at least one other linked identity to unlink Google.',
                ),
              ),
            );
            return;
          }

          try {
            final googleIdentity = _identities.singleWhere(
              (identity) => identity.provider == 'google',
            );
            await Supabase.instance.client.auth.unlinkIdentity(googleIdentity);
            await _fetchIdentities();
            if (mounted) {
              ScaffoldMessenger.of(context).showSnackBar(
                const SnackBar(content: Text('Google account unlinked')),
              );
            }
          } catch (e) {
            if (mounted) {
              ScaffoldMessenger.of(
                context,
              ).showSnackBar(SnackBar(content: Text('Failed to unlink: $e')));
            }
          }
        } else {
          // link
          try {
            final success = await Supabase.instance.client.auth.linkIdentity(
              OAuthProvider.google,
              redirectTo: "com.app.cukcommit://login-callback/",
            );
            if (success) {
              await _fetchIdentities();
              if (mounted) {
                ScaffoldMessenger.of(context).showSnackBar(
                  const SnackBar(content: Text('Google account linked')),
                );
              }
            }
          } catch (e) {
            if (mounted) {
              ScaffoldMessenger.of(
                context,
              ).showSnackBar(SnackBar(content: Text('Failed to link: $e')));
            }
          }
        }
      },
    );
  }

  Widget _buildSwitchItem({
    required String key,
    required IconData icon,
    required String title,
    required String subtitle,
    required bool value,
    required bool isDarkMode,
    required bool isLoading,
    required Function(bool) onChanged,
  }) {
    return Padding(
      padding: EdgeInsets.symmetric(vertical: 12, horizontal: 4),
      child: Row(
        children: [
          Container(
            width: 40,
            height: 40,
            decoration: BoxDecoration(
              color: AppColors.primary.withValues(alpha: 0.1),
              borderRadius: BorderRadius.circular(10),
            ),
            child: Icon(icon, size: 20, color: AppColors.primary),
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
                    fontWeight: FontWeight.w600,
                    fontSize: 16,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  subtitle,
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
            value: value,
            onChanged: (value) async {
              setState(() {
                _loadingStates[key] = true;
              });
              await onChanged(value);
              setState(() {
                _loadingStates[key] = false;
              });
            },
            activeThumbColor: AppColors.primary,
            activeTrackColor: AppColors.primary.withValues(alpha: 0.3),
            inactiveThumbColor: isDarkMode
                ? Colors.grey.shade400
                : Colors.grey.shade300,
            inactiveTrackColor: isDarkMode
                ? Colors.grey.shade800
                : Colors.grey.shade200,
          ),
        ],
      ),
    );
  }

  _buildDivider(bool isDarkMode) {
    return Divider(
      height: 1,
      color: isDarkMode
          ? Colors.grey.shade800.withValues(alpha: 0.5)
          : Colors.grey.shade300,
      thickness: 0.5,
      indent: 56,
    );
  }

  Widget _buildSettingItem(
    BuildContext context, {
    required IconData icon,
    required String title,
    required String subtitle,
    required bool isDarkMode,
    required VoidCallback onTap,
    bool isDestructive = false,
  }) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(12),
      splashColor: AppColors.primary.withValues(alpha: 0.1),
      highlightColor: AppColors.primary.withValues(alpha: 0.05),
      child: Padding(
        padding: EdgeInsets.symmetric(vertical: 12, horizontal: 4),
        child: Row(
          children: [
            Container(
              width: 40,
              height: 40,
              decoration: BoxDecoration(
                color: isDestructive
                    ? Colors.red.withValues(alpha: 0.1)
                    : AppColors.primary.withValues(alpha: 0.1),
                borderRadius: BorderRadius.circular(10),
              ),
              child: Icon(
                icon,
                size: 20,
                color: isDestructive ? Colors.red : AppColors.primary,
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
                      color: isDestructive
                          ? Colors.red
                          : (isDarkMode
                                ? Colors.white
                                : AppColors.textPrimaryLight),
                      fontWeight: FontWeight.w600,
                      fontSize: 16,
                    ), // TextStyle
                  ), // Text
                  const SizedBox(height: 2),
                  Text(
                    subtitle,
                    style: TextStyle(
                      color: isDarkMode
                          ? Colors.grey.shade400
                          : Colors.grey.shade600,
                      fontSize: 14,
                    ), // TextStyle
                  ), // Text
                ],
              ),
            ),
            Icon(
              Icons.chevron_right,
              color: isDestructive
                  ? Colors.red.withValues(alpha: 0.7)
                  : isDarkMode
                  ? Colors.grey.shade400
                  : Colors.grey.shade600,
              size: 20,
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildSettingItemWithBadge(
    BuildContext context, {
    required IconData icon,
    required String title,
    required String subtitle,
    required int badgeCount,
    required bool isDarkMode,
    required VoidCallback onTap,
  }) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(12),
      splashColor: AppColors.primary.withValues(alpha: 0.1),
      highlightColor: AppColors.primary.withValues(alpha: 0.05),
      child: Padding(
        padding: EdgeInsets.symmetric(vertical: 12, horizontal: 4),
        child: Row(
          children: [
            Container(
              width: 40,
              height: 40,
              decoration: BoxDecoration(
                color: AppColors.primary.withValues(alpha: 0.1),
                borderRadius: BorderRadius.circular(10),
              ),
              child: Icon(icon, size: 20, color: AppColors.primary),
            ),
            const SizedBox(width: 16),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Text(
                        title,
                        style: TextStyle(
                          color: isDarkMode
                              ? Colors.white
                              : AppColors.textPrimaryLight,
                          fontWeight: FontWeight.w600,
                          fontSize: 16,
                        ),
                      ),
                      if (badgeCount > 0) ...[
                        const SizedBox(width: 8),
                        Container(
                          padding: EdgeInsets.symmetric(
                            horizontal: 8,
                            vertical: 2,
                          ),
                          decoration: BoxDecoration(
                            color: AppColors.primary,
                            borderRadius: BorderRadius.circular(12),
                          ),
                          child: Text(
                            badgeCount.toString(),
                            style: TextStyle(
                              color: Colors.white,
                              fontSize: 12,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                        ),
                      ],
                    ],
                  ),
                  const SizedBox(height: 2),
                  Text(
                    subtitle,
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
            Icon(
              Icons.chevron_right,
              color: isDarkMode ? Colors.grey.shade400 : Colors.grey.shade600,
              size: 20,
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildSectionCard(
    BuildContext context, {
    required IconData icon,
    required String title,
    required bool isDarkMode,
    required Color cardColor,
    required List<Widget> children,
  }) {
    return Card(
      elevation: 0.5,
      margin: EdgeInsets.zero,
      color: cardColor,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: BorderSide(
          color: isDarkMode ? Colors.grey.shade800 : Colors.grey.shade200,
          width: 0.5,
        ), // BorderSide
      ), // RoundedRectangleBorder
      child: Padding(
        padding: EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // section header
            Row(
              children: [
                Icon(icon, size: 20, color: AppColors.primary),
                const SizedBox(width: 8),
                Text(
                  title,
                  style: TextStyle(
                    color: isDarkMode
                        ? Colors.white
                        : AppColors.textPrimaryLight,
                    fontWeight: FontWeight.bold,
                    fontSize: 16,
                  ), // TextStyle
                ), // Text
              ],
            ), // Row

            const SizedBox(height: 16),

            // Section content
            ...children,
          ],
        ), // Column
      ), // Padding
    ); // Card
  }
}
