import 'package:cuk_commit/core/constants/color_constants.dart';
import 'package:cuk_commit/core/constants/text_styles.dart';
import 'package:cuk_commit/core/routes/route_names.dart';
import 'package:cuk_commit/core/services/supabase_storage_service.dart';
import 'package:cuk_commit/features/icebreaker/providers/icebreaker_provider.dart';
import 'package:cuk_commit/features/icebreaker/screens/icebreaker_detail_screen.dart';
import 'package:cuk_commit/features/icebreaker/widgets/icebreaker_card.dart';
// import 'package:cuk_commit/features/matching/providers/matching_provider.dart';
import 'package:cuk_commit/features/profile/providers/profile_provider.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:cached_network_image/cached_network_image.dart';
import 'package:share_plus/share_plus.dart';

class ProfileScreen extends StatelessWidget {
  const ProfileScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final isDarkMode = Theme.of(context).brightness == Brightness.dark;

    return Consumer<ProfileProvider>(
        builder: (context, profileProvider, child) {
          // Show loading state
          if (profileProvider.isLoading &&
              profileProvider.profileDetails == null) {
            return Scaffold(
              body: Center(
                child: CircularProgressIndicator(color: AppColors.primary),
              ),
            );
          }

          // Show error state
          if (profileProvider.error != null &&
              profileProvider.profileDetails == null) {
            final isProfileNotSetup = profileProvider.error!.contains('Profile not set up yet') || 
                                      profileProvider.error!.contains('Student Id under verification');

            return Scaffold(
              appBar: AppBar(
                title: Text('Profile'),
                backgroundColor: isDarkMode
                    ? AppColors.backgroundDark
                    : Colors.white,
              ),
              body: Center(
                child: Padding(
                  padding: EdgeInsets.all(24.0),
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Icon(
                        isProfileNotSetup
                            ? Icons.person_add_outlined
                            : Icons.error_outline,
                        size: 64,
                        color: isProfileNotSetup
                            ? AppColors.primary
                            : Colors.red,
                      ),
                      SizedBox(height: 16),
                      Text(
                        isProfileNotSetup
                            ? 'Student Id under verification'
                            : 'Failed to load profile',
                        style: TextStyle(
                          fontSize: 20,
                          fontWeight: FontWeight.bold,
                          color: isDarkMode ? Colors.white : Colors.black,
                        ),
                      ),
                      SizedBox(height: 8),
                      Text(
                        profileProvider.error ?? '',
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          color: isDarkMode
                              ? Colors.grey.shade400
                              : Colors.grey.shade600,
                        ),
                      ),
                      SizedBox(height: 24),
                      if (isProfileNotSetup)
                        ElevatedButton.icon(
                          onPressed: () {
                            Navigator.pushNamed(
                              context,
                              RouteNames.editProfile,
                            );
                          },
                          icon: Icon(Icons.edit),
                          label: Text('Verifying Student Id'),
                          style: ElevatedButton.styleFrom(
                            backgroundColor: AppColors.primary,
                            foregroundColor: Colors.white,
                            padding: EdgeInsets.symmetric(
                              horizontal: 32,
                              vertical: 16,
                            ),
                          ),
                        )
                      else
                        ElevatedButton(
                          onPressed: () => profileProvider.refreshProfile(),
                          style: ElevatedButton.styleFrom(
                            backgroundColor: AppColors.primary,
                            foregroundColor: Colors.white,
                            padding: EdgeInsets.symmetric(
                              horizontal: 32,
                              vertical: 16,
                            ),
                          ),
                          child: Text('Retry'),
                        ),
                    ],
                  ),
                ),
              ),
            );
          }

          final profile = profileProvider.profileDetails;
          final photos = profileProvider.userPhotos ?? [];

          // Fallback if no profile data
          if (profile == null) {
            return Scaffold(
              body: Center(child: Text('Student Id under verification')),
            );
          }

          // Get primary photo or first photo
          final primaryPhotoPath = photos.isNotEmpty
              ? photos
                    .firstWhere(
                      (p) => p.isPrimary == true,
                      orElse: () => photos.first,
                    )
                    .url
              : null;

          final primaryPhoto = primaryPhotoPath != null
              ? SupabaseStorageService.publicUrl(primaryPhotoPath)
              : null;

          // debugPrint('ProfileScreen: primaryPhotoPath=$primaryPhotoPath');
          // debugPrint('ProfileScreen: primaryPhoto=$primaryPhoto');

          // print("primaryPhoto: $primaryPhoto");
          // final primaryPhoto = photos.isNotEmpty
          //     ? photos
          //           .firstWhere(
          //             (p) => p.isPrimary == true,
          //             orElse: () => photos.first,
          //           )
          //           .url
          //     : null;

          return Scaffold(
            body: CustomScrollView(
              slivers: [
                // App bar
                SliverAppBar(
                  expandedHeight: 300,
                  pinned: true,
                  backgroundColor: isDarkMode
                      ? AppColors.backgroundDark
                      : Colors.white,
                  flexibleSpace: FlexibleSpaceBar(
                    background: Stack(
                      fit: StackFit.expand,
                      children: [
                        // profile image
                        if (primaryPhoto != null)
                          CachedNetworkImage(
                            imageUrl: primaryPhoto,
                            fit: BoxFit.cover,
                            errorWidget: (context, url, error) {
                              return Container(
                                color: Colors.grey.shade300,
                                child: Center(
                                  child: Icon(
                                    Icons.person,
                                    size: 64,
                                    color: Colors.grey,
                                  ),
                                ),
                              );
                            },
                            placeholder: (context, url) {
                              return Container(
                                color: Colors.grey.shade300,
                                child: Center(
                                  child: CircularProgressIndicator(),
                                ),
                              );
                            },
                          )
                        else
                          Container(
                            color: Colors.grey.shade300,
                            child: Center(
                              child: Icon(
                                Icons.person,
                                size: 64,
                                color: Colors.grey,
                              ),
                            ),
                          ),

                        // gradient overlay
                        Container(
                          decoration: BoxDecoration(
                            gradient: LinearGradient(
                              begin: Alignment.topCenter,
                              end: Alignment.bottomCenter,
                              stops: [0.7, 1.0],
                              colors: [
                                Colors.transparent,
                                Colors.black.withValues(alpha: 0.7),
                              ],
                            ),
                          ),
                        ),

                        // profile info at bottom
                        Positioned(
                          bottom: 20,
                          left: 20,
                          right: 20,
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                '${profile.name ?? "Unknown"}, ${profile.program ?? ""}',
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  color: Colors.white,
                                  fontWeight: FontWeight.bold,
                                ),
                              ),
                              const SizedBox(height: 8),
                              Row(
                                children: [
                                  Icon(
                                    Icons.apartment,
                                    size: 16,
                                    color: Colors.white70,
                                  ),
                                  const SizedBox(width: 4),
                                  Text(
                                    profile.department ?? 'Not specified',
                                    style: TextStyle(
                                      color: Colors.white70,
                                      fontSize: 14,
                                    ),
                                  ),
                                ],
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                  actions: [
                    Semantics(
                      button: true,
                      label: 'Share your profile link',
                      child: IconButton(
                        tooltip: 'Share Profile',
                        icon: const Icon(Icons.share_rounded),
                        onPressed: () {
                          final shareUrl =
                              'https://cuk-commit.vercel.app/p?id=${profile.id}';
                          final displayName = (profile.name ?? 'me').trim();
                          Share.share(
                            'Connect with $displayName on CUK Commit!\n$shareUrl',
                            subject: 'CUK Commit Profile',
                          );
                        },
                      ),
                    ),
                    IconButton(
                      icon: const Icon(Icons.settings_outlined),
                      onPressed: () {
                        Navigator.pushNamed(context, RouteNames.settings);
                      },
                    ),
                  ],
                ),

                // profile content
                SliverToBoxAdapter(
                  child: Padding(
                    padding: EdgeInsets.all(20.0),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        // edit profile button
                        ElevatedButton.icon(
                          onPressed: () {
                            Navigator.pushNamed(
                              context,
                              RouteNames.editProfile,
                            );
                          },
                          label: Text("Edit Profile"),
                          icon: Icon(Icons.edit),
                          style: ElevatedButton.styleFrom(
                            backgroundColor: AppColors.primary,
                            foregroundColor: Colors.white,
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(8),
                            ),
                            padding: EdgeInsets.symmetric(
                              vertical: 12,
                              horizontal: 16,
                            ),
                          ),
                        ),
                        const SizedBox(height: 24),
                        // Badges section
                        // Consumer<MatchingProvider>(
                        //   builder: (context, matchingProvider, child) {
                        //     final badges = matchingProvider.getPremiumBadges();
                        //     if (badges.isEmpty) {
                        //       return const SizedBox.shrink();
                        //     }
                        //     return Column(
                        //       crossAxisAlignment: CrossAxisAlignment.start,
                        //       children: [
                        //         Text(
                        //           'Premium Badges',
                        //           style: AppTextStyles.h3Light.copyWith(
                        //             color: isDarkMode
                        //                 ? Colors.white
                        //                 : AppColors.textPrimaryLight,
                        //             fontWeight: FontWeight.bold,
                        //           ),
                        //         ),
                        //         const SizedBox(height: 12),
                        //         Wrap(
                        //           spacing: 8,
                        //           runSpacing: 8,
                        //           children: badges.map((badge) {
                        //             return Container(
                        //               padding: EdgeInsets.symmetric(
                        //                 horizontal: 12,
                        //                 vertical: 6,
                        //               ),
                        //               decoration: BoxDecoration(
                        //                 color: badge.color.withValues(
                        //                   alpha: 0.1,
                        //                 ),
                        //                 borderRadius: BorderRadius.circular(20),
                        //                 border: Border.all(
                        //                   color: badge.color.withValues(
                        //                     alpha: 0.5,
                        //                   ),
                        //                   width: 1,
                        //                 ),
                        //               ),
                        //               child: Row(
                        //                 mainAxisSize: MainAxisSize.min,
                        //                 children: [
                        //                   Icon(
                        //                     badge.icon,
                        //                     size: 16,
                        //                     color: badge.color,
                        //                   ),
                        //                   Text(
                        //                     badge.name,
                        //                     style: TextStyle(
                        //                       color: badge.color,
                        //                       fontWeight: FontWeight.w500,
                        //                     ),
                        //                   ),
                        //                 ],
                        //               ),
                        //             );
                        //           }).toList(),
                        //         ),
                        //         const SizedBox(height: 24),
                        //       ],
                        //     );
                        //   },
                        // ),

                        // about section
                        Text(
                          "About",
                          style: AppTextStyles.h3Light.copyWith(
                            color: isDarkMode
                                ? Colors.white
                                : AppColors.textPrimaryLight,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                        const SizedBox(height: 8),
                        Text(
                          profile.bio ?? "No bio",
                          style: TextStyle(
                            color: isDarkMode
                                ? Colors.grey.shade300
                                : Colors.grey.shade800,
                            height: 1.5,
                          ),
                        ),
                        const SizedBox(height: 24),

                        // Basic info section
                        Text(
                          "Basic Info",
                          style: AppTextStyles.h3Light.copyWith(
                            color: isDarkMode
                                ? Colors.white
                                : AppColors.textPrimaryLight,
                            fontWeight: FontWeight.bold,
                          ),
                        ),

                        const SizedBox(height: 12),
                        _infoItem(
                          icon: Icons.person_rounded,
                          label: "Gender",
                          value: profile.gender ?? "Not specified",
                          isDarkMode: isDarkMode,
                        ),

                        const SizedBox(height: 8),
                        _infoItem(
                          icon: Icons.apartment,
                          label: "Department",
                          value: profile.department ?? "Not specified",
                          isDarkMode: isDarkMode,
                        ),

                        const SizedBox(height: 8),
                        _infoItem(
                          icon: Icons.school,
                          label: "Program",
                          value: profile.program ?? "Not specified",
                          isDarkMode: isDarkMode,
                        ),

                        const SizedBox(height: 8),
                        _infoItem(
                          icon: Icons.calendar_today,
                          label: "Year",
                          value: profile.year ?? "Not specified",
                          isDarkMode: isDarkMode,
                        ),

                        const SizedBox(height: 8),
                        _infoItem(
                          icon: Icons.favorite,
                          label: "Match Preference",
                          value: profile.matchPreference ?? "Not specified",
                          isDarkMode: isDarkMode,
                        ),

                        // const SizedBox(height: 32),

                        // OutlinedButton.icon(
                        //   onPressed: () {
                        //     // navigate to settings
                        //     Navigator.pushNamed(context, RouteNames.settings);
                        //   },
                        //   label: Text("Settings"),
                        //   icon: Icon(Icons.settings_outlined),
                        //   style: OutlinedButton.styleFrom(
                        //     foregroundColor: isDarkMode
                        //         ? Colors.white
                        //         : AppColors.textPrimaryLight,
                        //     side: BorderSide(
                        //       color: isDarkMode
                        //           ? Colors.grey.shade700
                        //           : Colors.grey.shade300,
                        //     ),
                        //     padding: EdgeInsets.symmetric(
                        //       horizontal: 16,
                        //       vertical: 12,
                        //     ),
                        //   ),
                        // ),

                        const SizedBox(height: 50),
                      ],
                    ),
                  ),
                ),

                // Icebreakers section
                SliverToBoxAdapter(
                  child: Consumer<IcebreakerProvider>(
                    builder: (context, icebreakerProvider, child) {
                      final answeredIcebreakers = icebreakerProvider
                          .getAnsweredIcebreakers();
                      final unansweredIcebreakers = icebreakerProvider
                          .getUnansweredIcebreakers();

                      return Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Padding(
                            padding: EdgeInsets.symmetric(
                              horizontal: 16,
                              vertical: 8,
                            ),
                            child: Row(
                              mainAxisAlignment: MainAxisAlignment.spaceBetween,
                              children: [
                                Text(
                                  "Icebreakers",
                                  style: AppTextStyles.h3Light.copyWith(
                                    color: isDarkMode
                                        ? Colors.white
                                        : Colors.black,
                                    fontWeight: FontWeight.bold,
                                    fontSize: 18,
                                  ),
                                ),
                                TextButton(
                                  onPressed: () {
                                    Navigator.pushNamed(
                                      context,
                                      RouteNames.icebreakers,
                                    );
                                  },
                                  child: Text("See all"),
                                ),
                              ],
                            ),
                          ),

                          // ================= ANSWERED =================
                          if (answeredIcebreakers.isNotEmpty) ...[
                            SizedBox(
                              height: 300,
                              child: ListView.builder(
                                scrollDirection: Axis.horizontal,
                                padding: EdgeInsets.symmetric(horizontal: 16),
                                itemCount: answeredIcebreakers.length > 3
                                    ? 3
                                    : answeredIcebreakers.length,
                                itemBuilder: (context, index) {
                                  final icebreaker = answeredIcebreakers[index];
                                  final answers =
                                      icebreakerProvider.userAnswers[icebreaker
                                          .id] ??
                                      [];

                                  return Container(
                                    width: 250,
                                    margin: EdgeInsets.only(right: 16),
                                    decoration: BoxDecoration(
                                      color: isDarkMode
                                          ? Colors.grey.shade800
                                          : Colors.white,
                                      borderRadius: BorderRadius.circular(12),
                                      border: Border.all(
                                        color: isDarkMode
                                            ? Colors.grey.shade700
                                            : Colors.grey.shade300,
                                      ),
                                    ),
                                    child: IcebreakerCard(
                                      icebreaker: icebreaker,
                                      answer: answers.isNotEmpty
                                          ? answers.first.answer
                                          : null,
                                      isCompact: true,
                                      onTap: () {
                                        Navigator.push(
                                          context,
                                          MaterialPageRoute(
                                            builder: (context) =>
                                                IcebreakerDetailScreen(
                                                  icebreaker: icebreaker,
                                                ),
                                          ),
                                        );
                                      },
                                    ),
                                  );
                                },
                              ),
                            ),
                          ],

                          // ================= NO ANSWERS STATE =================
                          if (answeredIcebreakers.isEmpty) ...[
                            Padding(
                              padding: EdgeInsets.symmetric(
                                horizontal: 16,
                                vertical: 8,
                              ),
                              child: Text(
                                "No answered icebreakers yet",
                                style: TextStyle(
                                  color: isDarkMode
                                      ? Colors.grey.shade400
                                      : Colors.grey.shade700,
                                  fontSize: 14,
                                ),
                              ),
                            ),
                            SizedBox(
                              height: 250,
                              child: ListView.builder(
                                scrollDirection: Axis.horizontal,
                                padding: EdgeInsets.symmetric(horizontal: 16),
                                itemCount: unansweredIcebreakers.length > 6
                                    ? 6
                                    : unansweredIcebreakers.length,
                                itemBuilder: (context, index) {
                                  final icebreaker =
                                      unansweredIcebreakers[index];

                                  return Container(
                                    width: 250,
                                    margin: EdgeInsets.only(right: 16),
                                    decoration: BoxDecoration(
                                      color: isDarkMode
                                          ? Colors.grey.shade800
                                          : Colors.white,
                                      borderRadius: BorderRadius.circular(12),
                                      border: Border.all(
                                        color: isDarkMode
                                            ? Colors.grey.shade700
                                            : Colors.grey.shade300,
                                      ),
                                    ),
                                    child: IcebreakerCard(
                                      icebreaker: icebreaker,
                                      answer: null,
                                      isCompact: true,
                                      onTap: () {
                                        Navigator.push(
                                          context,
                                          MaterialPageRoute(
                                            builder: (context) =>
                                                IcebreakerDetailScreen(
                                                  icebreaker: icebreaker,
                                                ),
                                          ),
                                        );
                                      },
                                    ),
                                  );
                                },
                              ),
                            ),
                          ],
                        ],
                      );
                    },
                  ),
                ),
              ],
            ),
          );
        }
      );
  }

  Widget _infoItem({
    required IconData icon,
    required String label,
    required String value,
    required bool isDarkMode,
  }) {
    return Row(
      children: [
        Icon(
          icon,
          size: 20,
          color: isDarkMode ? Colors.grey.shade400 : Colors.grey.shade600,
        ),
        const SizedBox(width: 8),
        Text(
          '$label: ',
          style: TextStyle(
            color: isDarkMode ? Colors.grey.shade400 : Colors.grey.shade600,
            fontWeight: FontWeight.w500,
          ),
        ),
        const SizedBox(width: 8),
        Text(
          value,
          style: TextStyle(
            color: isDarkMode ? Colors.white : AppColors.textPrimaryLight,
            // fontWeight: FontWeight.w500,
          ),
        ),
      ],
    );
  }
}
