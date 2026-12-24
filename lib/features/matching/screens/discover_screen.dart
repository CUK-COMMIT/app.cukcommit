import 'package:cuk_commit/core/constants/color_constants.dart';
import 'package:cuk_commit/core/routes/route_names.dart';
import 'package:cuk_commit/core/services/sharing_service.dart';
import 'package:cuk_commit/core/services/supabase_storage_service.dart';
import 'package:cuk_commit/features/matching/models/match_result.dart';
import 'package:cuk_commit/features/matching/providers/matching_provider.dart';
import 'package:cuk_commit/features/matching/widgets/image_gesture_detector.dart';
import 'package:cuk_commit/features/notifications/providers/notification_provider.dart';
import 'package:cuk_commit/features/profile/providers/profile_provider.dart';
import 'package:cuk_commit/shared/layout/main_layout.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:shimmer/shimmer.dart';
import 'package:cached_network_image/cached_network_image.dart';

class DiscoverSwipeLock extends InheritedWidget {
  final ValueNotifier<bool> lock;

  const DiscoverSwipeLock({
    super.key,
    required this.lock,
    required super.child,
  });

  static ValueNotifier<bool>? of(BuildContext context) {
    return context
        .dependOnInheritedWidgetOfExactType<DiscoverSwipeLock>()
        ?.lock;
  }

  @override
  bool updateShouldNotify(covariant DiscoverSwipeLock oldWidget) => false;
}

class DiscoverScreen extends StatefulWidget {
  const DiscoverScreen({super.key});

  @override
  State<DiscoverScreen> createState() => _DiscoverScreenState();
}

class _DiscoverScreenState extends State<DiscoverScreen>
    with SingleTickerProviderStateMixin {
  late AnimationController _animationController;
  late Animation<double> _scaleAnimation;
  late PageController _imagePageController;
  late ValueNotifier<bool> _swipeLock;
  int _currentImagePage = 0;
  String? _lastProfileId;

  @override
  void initState() {
    super.initState();
    if (kDebugMode) {
      debugPrint("context.read<MatchingProvider>().currentMatch: ${context.read<MatchingProvider>().currentMatch}");
    }

    _animationController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 500),
    );

    _scaleAnimation = Tween<double>(begin: 1.0, end: 0.8).animate(
      CurvedAnimation(parent: _animationController, curve: Curves.easeOutQuint),
    );

    _imagePageController = PageController();
    _swipeLock = ValueNotifier(false);

    // Refresh matches when screen loads
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      final provider = context.read<MatchingProvider>();
      await provider.loadDiscoverMatches(); // NEW method
    });
  }

  @override
  void dispose() {
    _animationController.dispose();
    _imagePageController.dispose();
    _swipeLock.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final isDarkMode = Theme.of(context).brightness == Brightness.dark;
    // final textColor = isDarkMode ? Colors.white : Colors.black;
    final matchingProvider = context.watch<MatchingProvider>();
    final currentProfile = matchingProvider.currentMatch;
    final profileProvider = context.watch<ProfileProvider>();
    final photos = profileProvider.userPhotos;
    final photoUrl = (photos != null && photos.isNotEmpty)
        ? (photos.firstWhere(
            (p) => p.isPrimary == true,
            orElse: () => photos.first,
          )).url
        : null;

    final ImageProvider profileAvatar = photoUrl != null 
        ? CachedNetworkImageProvider(SupabaseStorageService.publicUrl(photoUrl))
        : const AssetImage('assets/images/cukcommit_screen.jpeg') as ImageProvider;

    if (currentProfile != null && currentProfile.id != _lastProfileId) {
      _lastProfileId = currentProfile.id;
      _currentImagePage = 0;
      if (_imagePageController.hasClients) {
        _imagePageController.jumpToPage(0);
      }
    }

    Widget bodyContent;

    if (matchingProvider.isLoading) {
      bodyContent = Column(
        children: [
          Expanded(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 16),
              child: Shimmer.fromColors(
                baseColor: isDarkMode ? Colors.grey.shade800 : Colors.grey.shade300,
                highlightColor: isDarkMode ? Colors.grey.shade700 : Colors.grey.shade100,
                child: Container(
                  decoration: BoxDecoration(
                    color: Colors.white, // Needs a color to render the shape in Shimmer
                    borderRadius: BorderRadius.circular(24),
                  ),
                ),
              ),
            ),
          ),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 40, vertical: 20),
            decoration: BoxDecoration(
              color: isDarkMode ? Colors.grey.shade900 : Colors.white,
              borderRadius: const BorderRadius.only(
                topLeft: Radius.circular(30),
                topRight: Radius.circular(30),
              ),
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withValues(alpha: 0.05),
                  blurRadius: 10,
                  offset: const Offset(0, -5),
                ),
              ],
            ),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceAround,
              children: [
                Shimmer.fromColors(
                  baseColor: isDarkMode ? Colors.grey.shade800 : Colors.grey.shade300,
                  highlightColor: isDarkMode ? Colors.grey.shade700 : Colors.grey.shade100,
                  child: Container(
                    width: 65,
                    height: 65,
                    decoration: const BoxDecoration(
                      color: Colors.white,
                      shape: BoxShape.circle,
                    ),
                  ),
                ),
                const SizedBox(width: 20),
                Shimmer.fromColors(
                  baseColor: isDarkMode ? Colors.grey.shade800 : Colors.grey.shade300,
                  highlightColor: isDarkMode ? Colors.grey.shade700 : Colors.grey.shade100,
                  child: Container(
                    width: 65,
                    height: 65,
                    decoration: const BoxDecoration(
                      color: Colors.white,
                      shape: BoxShape.circle,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      );
    } else if (!matchingProvider.hasMatches) {
      bodyContent = Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(Icons.hourglass_empty, size: 60, color: Colors.grey),
            SizedBox(height: 16),
            Text(
              "No new matches.\nCome back later.",
              textAlign: TextAlign.center,
              style: TextStyle(
                color: isDarkMode ? Colors.white : Colors.black,
                fontSize: 18,
              ),
            ),
          ],
        ),
      );
    } else {
      final profile = matchingProvider.currentMatch!;

      // Safety check: ensure profile has images
      if (profile.images.isEmpty) {
        bodyContent = Center(
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(Icons.image_not_supported, size: 60, color: Colors.grey),
              SizedBox(height: 16),
              Text(
                "This profile has no photos",
                textAlign: TextAlign.center,
                style: TextStyle(
                  color: isDarkMode ? Colors.white : Colors.black,
                  fontSize: 18,
                ),
              ),
              SizedBox(height: 24),
              ElevatedButton(
                onPressed: () =>
                    context.read<MatchingProvider>().dislikeCurrent(),

                child: Text("Skip"),
              ),
            ],
          ),
        );
      } else {
        bodyContent = Column(
          children: [
            Expanded(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(16, 8, 16, 16),
                child: ScaleTransition(
                  scale: _scaleAnimation,
                  child: ImageGestureDetector(
                    onHorizontalDragStart: (_) => _swipeLock.value = true,
                    onTap: () async {
                      final result = await Navigator.pushNamed(
                        context,
                        RouteNames.matchDetails,
                        arguments: {'match': profile, 'fromChatRoom': false},
                      );

                      //handle the result
                      if (!mounted) return;
                      if (result == "like") {
                        await context.read<MatchingProvider>().likeCurrent();
                      } else if (result == "dislike") {
                        await context.read<MatchingProvider>().dislikeCurrent();
                        // } else if (result == "superlike") {
                        //   await context
                        //       .read<MatchingProvider>()
                        //       .superLikeCurrent();
                        // if (!mounted) return;
                        // ScaffoldMessenger.of(context).showSnackBar(
                        //   SnackBar(
                        //     content: const Text("Superlike!"),
                        //     backgroundColor: Colors.amber,
                        //     behavior: SnackBarBehavior.floating,
                        //     shape: RoundedRectangleBorder(
                        //       borderRadius: BorderRadius.circular(16),
                        //     ),
                        //     margin: const EdgeInsets.all(10),
                        //     duration: const Duration(seconds: 1),
                        //   ),
                        // );
                      } else if (result == "report") {
                        await context.read<MatchingProvider>().reportCurrent();
                      }
                    },
                    onTapLeft: () {
                      if (_currentImagePage > 0) {
                        _imagePageController.previousPage(
                          duration: const Duration(milliseconds: 300),
                          curve: Curves.easeInOut,
                        );
                      }
                    },
                    onTapRight: () {
                      if (_currentImagePage < profile.images.length - 1) {
                        _imagePageController.nextPage(
                          duration: const Duration(milliseconds: 300),
                          curve: Curves.easeOut,
                        );
                      }
                    },
                    onHorizontalDragEnd: (details) {
                      _swipeLock.value = false;
                      if (details.primaryVelocity! > 0) {
                        if (_currentImagePage > 0) {
                          _imagePageController.previousPage(
                            duration: const Duration(milliseconds: 300),
                            curve: Curves.easeInOut,
                          );
                        }
                      } else if (details.primaryVelocity! < 0) {
                        if (_currentImagePage < profile.images.length - 1) {
                          _imagePageController.nextPage(
                            duration: const Duration(milliseconds: 300),
                            curve: Curves.easeOut,
                          );
                        }
                      }
                    },
                    onLongPress: () {
                      //show share options
                      _showPhotoShareOptions(
                        context,
                        profile,
                        _currentImagePage,
                      );
                    },
                    child: Hero(
                      tag: "profile-${profile.id}-0",
                      child: Container(
                        decoration: BoxDecoration(
                          borderRadius: BorderRadius.circular(24),
                          boxShadow: [
                            BoxShadow(
                              color: Colors.black.withOpacity(0.1),
                              spreadRadius: 2,
                              blurRadius: 20,
                              offset: const Offset(0, 10),
                            ),
                          ],
                          image: DecorationImage(
                            image: CachedNetworkImageProvider(
                              profile.images[_currentImagePage],
                            ),
                            fit: BoxFit.cover,
                          ),
                        ),
                        child: ClipRRect(
                          borderRadius: BorderRadius.circular(24),
                          child: Stack(
                            children: [
                              //profile image
                              Positioned.fill(
                                child: NotificationListener<ScrollNotification>(
                                  onNotification: (n) {
                                    if (n is ScrollStartNotification)
                                      _swipeLock.value = true;
                                    if (n is ScrollEndNotification)
                                      _swipeLock.value = false;
                                    return false;
                                  },
                                  child: PageView.builder(
                                    controller: _imagePageController,
                                    onPageChanged: (index) {
                                      setState(() {
                                        _currentImagePage = index;
                                      });
                                    },
                                    itemCount: profile.images.length,

                                    itemBuilder: (context, index) {
                                      return CachedNetworkImage(
                                        imageUrl: profile.images[index],
                                        fit: BoxFit.cover,
                                        placeholder: (context, url) => Container(
                                          color: Colors.grey.shade300,
                                        ),
                                        errorWidget: (context, url, error) => const Icon(
                                          Icons.error,
                                          color: Colors.grey,
                                          size: 40,
                                        ),
                                      );
                                    },
                                  ),
                                ),
                              ),

                              // gradient overaly
                              Positioned.fill(
                                child: Container(
                                  decoration: BoxDecoration(
                                    gradient: LinearGradient(
                                      begin: Alignment.topCenter,
                                      end: Alignment.bottomCenter,
                                      colors: [
                                        Colors.transparent,
                                        Colors.black.withOpacity(0.8),
                                      ],
                                      stops: const [0.6, 1.0],
                                    ),
                                  ),
                                ),
                              ),

                              //profile info
                              Positioned(
                                left: 20,
                                right: 20,
                                bottom: 20,
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Row(
                                      children: [
                                        Expanded(
                                          child: Text(
                                            '${profile.name}, ${profile.program ?? "Not Specified"}',
                                            style: TextStyle(
                                              color: Colors.white,
                                              fontSize: 28,
                                              fontWeight: FontWeight.bold,
                                            ),
                                            maxLines: 1,
                                            overflow: TextOverflow.ellipsis,
                                          ),
                                        ),
                                        // const SizedBox(width: 8),
                                        // Container(
                                        //   width: 10,
                                        //   height: 10,
                                        //   decoration: BoxDecoration(
                                        //     shape: BoxShape.circle,
                                        //     color: Colors.green,
                                        //   ),
                                        // ),
                                      ],
                                    ),
                                    const SizedBox(height: 4),
                                    Row(
                                      children: [
                                        Icon(
                                          Icons.apartment,
                                          color: Colors.white,
                                          size: 16,
                                        ),
                                        const SizedBox(width: 4),
                                        Text(
                                          profile.department,
                                          style: TextStyle(
                                            color: Colors.white,
                                            fontSize: 16,
                                          ),
                                        ),
                                      ],
                                    ),
                                    const SizedBox(height: 16),
                                    Text(
                                      profile.bio,
                                      maxLines: 3,
                                      overflow: TextOverflow.ellipsis,
                                      style: TextStyle(
                                        color: Colors.white,
                                        fontSize: 15,
                                      ),
                                    ),
                                    const SizedBox(height: 16),
                                    Wrap(
                                      spacing: 8,
                                      runSpacing: 8,
                                      children: profile.interests.map((
                                        interest,
                                      ) {
                                        return Container(
                                          padding: const EdgeInsets.symmetric(
                                            horizontal: 12,
                                            vertical: 6,
                                          ),
                                          decoration: BoxDecoration(
                                            color: Colors.white.withValues(
                                              alpha: 0.2,
                                            ),
                                            borderRadius: BorderRadius.circular(
                                              20,
                                            ),
                                            border: Border.all(
                                              color: Colors.white.withValues(
                                                alpha: 0.3,
                                              ),
                                              width: 1,
                                            ),
                                          ),
                                          child: Text(
                                            interest,
                                            style: TextStyle(
                                              color: Colors.white,
                                              fontSize: 14,
                                              fontWeight: FontWeight.w500,
                                            ),
                                          ),
                                        );
                                      }).toList(),
                                    ),
                                  ],
                                ),
                              ),

                              // swipe indicators
                              Positioned.fill(
                                child: Row(
                                  children: [
                                    GestureDetector(
                                      onTap: () => context
                                          .read<MatchingProvider>()
                                          .dislikeCurrent(),
                                      behavior: HitTestBehavior.translucent,
                                      child: Container(
                                        color: Colors.transparent,
                                        width:
                                            MediaQuery.of(context).size.width *
                                            0.3,
                                        height:
                                            MediaQuery.of(context).size.height *
                                            0.3,
                                      ),
                                    ),
                                    const Spacer(),
                                    GestureDetector(
                                      onTap: () => context
                                          .read<MatchingProvider>()
                                          .likeCurrent(),
                                      behavior: HitTestBehavior.translucent,
                                      child: Container(
                                        color: Colors.transparent,
                                        width:
                                            MediaQuery.of(context).size.width *
                                            0.3,
                                        height:
                                            MediaQuery.of(context).size.height *
                                            0.3,
                                      ),
                                    ),
                                  ],
                                ),
                              ),

                              // page indicator
                              Positioned(
                                top: 16,
                                left: 0,
                                right: 0,
                                child: Row(
                                  mainAxisAlignment: MainAxisAlignment.center,
                                  children: List.generate(
                                    profile.images.length,
                                    (index) => Container(
                                      margin: const EdgeInsets.symmetric(
                                        horizontal: 4,
                                      ),
                                      width: 8,
                                      height: 8,
                                      decoration: BoxDecoration(
                                        shape: BoxShape.circle,
                                        color: _currentImagePage == index
                                            ? Colors.white
                                            : Colors.white.withValues(
                                                alpha: 0.5,
                                              ),
                                      ),
                                    ),
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ),

            // action button
            Container(
              padding: EdgeInsets.symmetric(horizontal: 40, vertical: 20),
              decoration: BoxDecoration(
                color: isDarkMode ? Colors.grey.shade900 : Colors.white,
                borderRadius: BorderRadius.only(
                  topLeft: Radius.circular(30),
                  topRight: Radius.circular(30),
                ),
                boxShadow: [
                  BoxShadow(
                    color: Colors.black.withValues(alpha: 0.05),
                    blurRadius: 10,
                    offset: const Offset(0, -5),
                  ),
                ],
              ),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceAround,
                children: [
                  _actionButton(
                    icon: Icons.close_rounded,
                    color: AppColors.primary,
                    onPressed: () =>
                        context.read<MatchingProvider>().dislikeCurrent(),
                    isDarkMode: isDarkMode,
                  ),
                  const SizedBox(width: 20),
                  _actionButton(
                    icon: Icons.favorite_rounded,
                    color: AppColors.primary,
                    onPressed: () =>
                        context.read<MatchingProvider>().likeCurrent(),
                    isDarkMode: isDarkMode,
                  ),
                  // _actionButton(
                  //   icon: Icons.star_rounded,
                  //   color: Colors.amber,
                  //   onPressed: () {
                  //     //super like
                  //     ScaffoldMessenger.of(context).showSnackBar(
                  //       SnackBar(
                  //         content: Text("You super liked ${profile.name}!"),
                  //         backgroundColor: Colors.amber,
                  //         behavior: SnackBarBehavior.floating,
                  //         shape: RoundedRectangleBorder(
                  //           borderRadius: BorderRadiusGeometry.circular(10),
                  //         ),
                  //         margin: EdgeInsets.all(10),
                  //         duration: Duration(seconds: 1),
                  //       ),
                  //     );
                  //     context.read<MatchingProvider>().superLikeCurrent();
                  //   },
                  //   isDarkMode: isDarkMode,
                  // ),
                ],
              ),
            ),
          ],
        );
      }
    }

    // final profile = matchingProvider.currentMatch;

    return DiscoverSwipeLock(
      lock: _swipeLock,
      child: MainLayout(
        currentIndex: 0,
        child: Scaffold(
          backgroundColor: isDarkMode
              ? AppColors.backgroundDark
              : Colors.grey.shade50,
          appBar: AppBar(
            backgroundColor: isDarkMode
                ? AppColors.backgroundDark
                : Colors.grey.shade50,
            elevation: 0,
            leading: IconButton(
                onPressed: () {
                  Navigator.pushNamed(context, RouteNames.profile);
                },
                icon: CircleAvatar(
                  radius: 34,
                  backgroundImage: profileAvatar,
                ),
              ),
            title: Text(
              "Discover",
              style: TextStyle(
                color: isDarkMode ? Colors.white : AppColors.textPrimaryLight,
                fontSize: 24,
                fontWeight: FontWeight.bold,
              ),
            ),
            actions: [
              Consumer<NotificationProvider>(
                builder: (context, notificationProvider, child) {
                  final hasUnread = notificationProvider.unreadCount > 0;
                  return IconButton(
                    onPressed: () {
                      Navigator.pushNamed(context, RouteNames.notifications);
                    },
                    icon: Stack(
                      children: [
                        Icon(
                          Icons.notifications_none_rounded,
                          color: isDarkMode ? Colors.white70 : Colors.grey.shade700,
                          size: 30,
                        ),
                        if (hasUnread)
                          Positioned(
                            right: 2,
                            top: 2,
                            child: Container(
                              padding: const EdgeInsets.all(2),
                              decoration: BoxDecoration(
                                color: Colors.red,
                                shape: BoxShape.circle,
                                border: Border.all(
                                  color: isDarkMode
                                      ? AppColors.backgroundDark
                                      : Colors.grey.shade50,
                                  width: 1.5,
                                ),
                              ),
                              constraints: const BoxConstraints(
                                minWidth: 10,
                                minHeight: 10,
                              ),
                            ),
                          ),
                      ],
                    ),
                  );
                },
              ),
            ],
          ),
          body: bodyContent,
        ),
      ),
    );
  }

  Widget _actionButton({
    required IconData icon,
    required Color color,
    required VoidCallback onPressed,
    required bool isDarkMode,
    double size = 65,
  }) {
    return Container(
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        boxShadow: [
          BoxShadow(
            color: color.withValues(alpha: 0.2),
            blurRadius: 10,
            offset: const Offset(0, 5),
            spreadRadius: 5,
          ),
        ],
      ),
      child: Material(
        color: isDarkMode ? Colors.grey.shade800 : Colors.white,
        shape: CircleBorder(),
        child: InkWell(
          onTap: onPressed,
          customBorder: CircleBorder(),
          child: Container(
            width: size,
            height: size,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              // color: isDarkMode ? Colors.grey.shade800 : Colors.white,
            ),
            child: Icon(icon, color: color, size: size * 0.65),
          ),
        ),
      ),
    );
  }

  // void _showShareOptions(
  //   BuildContext context,
  //   MatchResult profile,
  //   int currentImage,
  // ) {
  //   final isDarkMode = Theme.of(context).brightness == Brightness.dark;

  //   showModalBottomSheet(
  //     context: context,
  //     backgroundColor: isDarkMode ? Colors.grey.shade900 : Colors.white,
  //     shape: const RoundedRectangleBorder(
  //       borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
  //     ),
  //     builder: (context) => Padding(
  //       padding: EdgeInsets.symmetric(vertical: 20),
  //       child: Column(
  //         mainAxisSize: MainAxisSize.min,
  //         children: [
  //           Text(
  //             "Share ${profile.name}'s profile",
  //             style: TextStyle(
  //               color: isDarkMode ? Colors.white : AppColors.textPrimaryLight,
  //               fontSize: 18,
  //               fontWeight: FontWeight.bold,
  //             ),
  //           ),
  //           const SizedBox(height: 20),
  //           ListTile(
  //             leading: Icon(
  //               Icons.person,
  //               color: isDarkMode ? Colors.white : Colors.black87,
  //             ),
  //             title: Text(
  //               "Share profile info",
  //               style: TextStyle(
  //                 color: isDarkMode ? Colors.white : Colors.black87,
  //               ),
  //             ),
  //             onTap: () {
  //               Navigator.pop(context);
  //               //call sharing service
  //               SharingService.shareProfile(context, profile);
  //             },
  //           ),
  //           ListTile(
  //             leading: Icon(
  //               Icons.photo,
  //               color: isDarkMode ? Colors.white : Colors.black87,
  //             ),
  //             title: Text(
  //               "Share current photo",
  //               style: TextStyle(
  //                 color: isDarkMode ? Colors.white : Colors.black87,
  //               ),
  //             ),
  //             onTap: () {
  //               Navigator.pop(context);
  //               //call sharing service
  //               SharingService.shareImage(
  //                 context,
  //                 profile.images[currentImage],
  //                 "Check out ${profile.name}'s profile",
  //                 profile.name,
  //               );
  //             },
  //           ),
  //           ListTile(
  //             leading: Icon(
  //               Icons.photo_library,
  //               color: isDarkMode ? Colors.white : Colors.black87,
  //             ),
  //             title: Text(
  //               "View all photos",
  //               style: TextStyle(
  //                 color: isDarkMode ? Colors.white : Colors.black87,
  //               ),
  //             ),
  //             onTap: () {
  //               Navigator.pop(context);
  //               Navigator.pushNamed(
  //                 context,
  //                 RouteNames.matchDetails,
  //                 arguments: profile,
  //               );
  //             },
  //           ),
  //         ],
  //       ),
  //     ),
  //   );
  // }

  void _showPhotoShareOptions(
    BuildContext context,
    MatchResult profile,
    int currentImage,
  ) {
    final isDarkMode = Theme.of(context).brightness == Brightness.dark;

    showModalBottomSheet(
      context: context,
      backgroundColor: isDarkMode ? Colors.grey.shade900 : Colors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (context) => Padding(
        padding: EdgeInsets.symmetric(vertical: 20),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              "Photo Options",
              style: TextStyle(
                color: isDarkMode ? Colors.white : AppColors.textPrimaryLight,
                fontSize: 18,
                fontWeight: FontWeight.bold,
              ),
            ),
            const SizedBox(height: 20),
            ListTile(
              leading: Icon(
                Icons.share,
                color: isDarkMode ? Colors.white : Colors.black87,
              ),
              title: Text(
                "Share this photo",
                style: TextStyle(
                  color: isDarkMode ? Colors.white : Colors.black87,
                ),
              ),
              onTap: () {
                Navigator.pop(context);
                //call sharing service
                SharingService.shareImage(
                  context,
                  profile.images[currentImage],
                  "Check out ${profile.name}'s profile",
                  profile.name,
                );
              },
            ),
            ListTile(
              leading: Icon(
                Icons.person,
                color: isDarkMode ? Colors.white : Colors.black87,
              ),
              title: Text(
                "View profile details",
                style: TextStyle(
                  color: isDarkMode ? Colors.white : Colors.black87,
                ),
              ),
              onTap: () {
                Navigator.pop(context);
                Navigator.pushNamed(
                  context,
                  RouteNames.matchDetails,
                  arguments: profile,
                );
              },
            ),
            ListTile(
              leading: Icon(
                Icons.close,
                color: isDarkMode ? Colors.white : Colors.black87,
              ),
              title: Text(
                "Cancel",
                style: TextStyle(
                  color: isDarkMode ? Colors.white : Colors.black87,
                ),
              ),
              onTap: () {
                Navigator.pop(context);
              },
            ),
          ],
        ),
      ),
    );
  }
}
