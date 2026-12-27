// matching/screens
import 'package:cached_network_image/cached_network_image.dart';
import 'package:cuk_commit/core/enums/message_type.dart';
import 'package:cuk_commit/core/services/sharing_service.dart';
import 'package:cuk_commit/features/chat/models/chat_message.dart';
import 'package:cuk_commit/features/chat/repositories/chat_repository.dart';
// import 'package:cuk_commit/features/matching/providers/matching_provider.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../../core/constants/color_constants.dart';
import '../../icebreaker/models/icebreaker.dart';
import '../../icebreaker/providers/icebreaker_provider.dart';
import '../models/match_result.dart';

class MatchDetailsScreen extends StatefulWidget {
  final MatchResult match;
  final bool fromChatRoom;
  final String? roomId;

  const MatchDetailsScreen({
    super.key,
    required this.match,
    this.fromChatRoom = false,
    this.roomId,
  });

  @override
  State<MatchDetailsScreen> createState() => _MatchDetailsScreenState();
}

class _MatchDetailsScreenState extends State<MatchDetailsScreen> {
  late PageController _pageController;
  int _currentPage = 0;
  List<ChatMessage> _sharedMedia = [];
  bool _loadingMedia = false;

  @override
  void initState() {
    super.initState();
    _pageController = PageController(initialPage: _currentPage);
    Future.microtask(() {
      if (mounted) {
        Provider.of<IcebreakerProvider>(
          context,
          listen: false,
        ).loadMatchAnswers(widget.match.id);
      }
    });
    if (widget.fromChatRoom && widget.roomId != null) {
      _loadSharedMedia();
    }
  }

  Future<void> _loadSharedMedia() async {
    final userId = Supabase.instance.client.auth.currentUser?.id;
    final roomId = widget.roomId;
    if (userId == null || roomId == null) return;

    setState(() => _loadingMedia = true);
    final media = await ChatRepository().getRoomMedia(roomId, userId);
    if (!mounted) return;
    setState(() {
      _sharedMedia = media;
      _loadingMedia = false;
    });
  }

  Future<void> _openMediaItem(ChatMessage item) async {
    final url = item.mediaUrl;
    if (url == null || url.isEmpty) return;

    if (item.messageType == MessageType.video) {
      final uri = Uri.tryParse(url);
      if (uri != null) {
        await launchUrl(uri, mode: LaunchMode.externalApplication);
      }
      return;
    }

    if (!mounted) return;
    showDialog<void>(
      context: context,
      builder: (dialogCtx) => Dialog(
        backgroundColor: Colors.black,
        insetPadding: const EdgeInsets.all(12),
        child: Stack(
          children: [
            InteractiveViewer(
              child: Center(
                child: CachedNetworkImage(
                  imageUrl: url,
                  fit: BoxFit.contain,
                ),
              ),
            ),
            Positioned(
              top: 8,
              right: 8,
              child: IconButton(
                icon: const Icon(Icons.close, color: Colors.white),
                onPressed: () => Navigator.pop(dialogCtx),
              ),
            ),
          ],
        ),
      ),
    );
  }

  void _openAllSharedMedia() {
    Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => _SharedMediaScreen(
          matchName: widget.match.name,
          media: _sharedMedia,
          onTapItem: _openMediaItem,
        ),
      ),
    );
  }

  Widget _buildMediaThumbnail(ChatMessage item, bool isDarkMode, {double? size}) {
    final isVideo = item.messageType == MessageType.video;
    final url = item.mediaUrl ?? '';

    return GestureDetector(
      onTap: () => _openMediaItem(item),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(10),
        child: Container(
          width: size,
          height: size,
          color: isDarkMode ? Colors.grey.shade800 : Colors.grey.shade200,
          child: isVideo
              ? Stack(
                  fit: StackFit.expand,
                  children: [
                    Container(
                      color: isDarkMode
                          ? Colors.grey.shade800
                          : Colors.grey.shade300,
                    ),
                    const Center(
                      child: CircleAvatar(
                        radius: 18,
                        backgroundColor: Colors.black54,
                        child: Icon(
                          Icons.play_arrow_rounded,
                          color: Colors.white,
                          size: 24,
                        ),
                      ),
                    ),
                    const Positioned(
                      left: 6,
                      bottom: 6,
                      child: Icon(
                        Icons.videocam_rounded,
                        color: Colors.white70,
                        size: 14,
                      ),
                    ),
                  ],
                )
              : CachedNetworkImage(
                  imageUrl: url,
                  fit: BoxFit.cover,
                  memCacheWidth: 300,
                  placeholder: (_, __) => Container(
                    color: isDarkMode
                        ? Colors.grey.shade800
                        : Colors.grey.shade200,
                  ),
                  errorWidget: (_, __, ___) => const Icon(
                    Icons.broken_image_outlined,
                    size: 24,
                  ),
                ),
        ),
      ),
    );
  }

  Widget _buildSharedMediaSection(bool isDarkMode, TextTheme textTheme) {
    if (!widget.fromChatRoom || widget.roomId == null) {
      return const SizedBox.shrink();
    }

    return Padding(
      padding: const EdgeInsets.only(bottom: 24),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          InkWell(
            onTap: _sharedMedia.isNotEmpty ? _openAllSharedMedia : null,
            borderRadius: BorderRadius.circular(8),
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 4),
              child: Row(
                children: [
                  Text(
                    'Shared Media',
                    style: textTheme.titleLarge?.copyWith(
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  const Spacer(),
                  if (!_loadingMedia) ...[
                    Text(
                      '${_sharedMedia.length}',
                      style: textTheme.bodyMedium?.copyWith(
                        color: isDarkMode
                            ? Colors.grey.shade400
                            : Colors.grey.shade600,
                      ),
                    ),
                    if (_sharedMedia.isNotEmpty)
                      Icon(
                        Icons.chevron_right_rounded,
                        color: isDarkMode
                            ? Colors.grey.shade400
                            : Colors.grey.shade600,
                      ),
                  ],
                ],
              ),
            ),
          ),
          const SizedBox(height: 10),
          if (_loadingMedia)
            const SizedBox(
              height: 88,
              child: Center(
                child: CircularProgressIndicator(strokeWidth: 2),
              ),
            )
          else if (_sharedMedia.isEmpty)
            Text(
              'No photos or videos shared yet.',
              style: textTheme.bodyMedium?.copyWith(
                color: isDarkMode
                    ? Colors.grey.shade400
                    : Colors.grey.shade600,
              ),
            )
          else
            SizedBox(
              height: 88,
              child: ListView.separated(
                scrollDirection: Axis.horizontal,
                itemCount: _sharedMedia.length > 10 ? 10 : _sharedMedia.length,
                separatorBuilder: (_, __) => const SizedBox(width: 8),
                itemBuilder: (_, index) {
                  final item = _sharedMedia[index];
                  return _buildMediaThumbnail(item, isDarkMode, size: 88);
                },
              ),
            ),
        ],
      ),
    );
  }

  @override
  void dispose() {
    _pageController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final isDarkMode = Theme.of(context).brightness == Brightness.dark;
    final textTheme = Theme.of(context).textTheme;

    return Scaffold(
      backgroundColor: isDarkMode
          ? AppColors.backgroundDark
          : Colors.grey.shade50,
      extendBodyBehindAppBar: true,
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        elevation: 0,
        systemOverlayStyle: const SystemUiOverlayStyle(
          statusBarColor: Colors.transparent,
          statusBarIconBrightness: Brightness.light,
        ),
        leading: GestureDetector(
          onTap: () => Navigator.of(context).pop(),
          child: Container(
            margin: const EdgeInsets.all(8),
            decoration: BoxDecoration(
              color: Colors.black.withValues(alpha: 0.3),
              shape: BoxShape.circle,
            ),
            child: const Icon(Icons.arrow_back_rounded, color: Colors.white),
          ),
        ),
        actions: [
          Container(
            margin: const EdgeInsets.all(8),
            decoration: BoxDecoration(
              color: Colors.black.withValues(alpha: 0.3),
              shape: BoxShape.circle,
            ),
            child: IconButton(
              onPressed: _showSharedOptions,
              icon: const Icon(Icons.share, color: Colors.white),
            ),
          ),
        ],
      ),
      body: SingleChildScrollView(
        physics: const BouncingScrollPhysics(),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Image slider
            SizedBox(
              height: 520,
              child: Stack(
                children: [
                  GestureDetector(
                    onLongPress: _showPhotoShareOptions,
                    child: PageView.builder(
                      controller: _pageController,
                      onPageChanged: (index) {
                        setState(() {
                          _currentPage = index;
                        });
                      },
                      itemCount: widget.match.images.length,
                      itemBuilder: (context, index) {
                        return Hero(
                          tag: 'profile-${widget.match.id}',
                          child: CachedNetworkImage(
                            imageUrl: widget.match.images[index],
                            fit: BoxFit.cover,
                            memCacheWidth: 900,
                            fadeInDuration: const Duration(milliseconds: 150),
                            errorWidget: (_, __, ___) =>
                                const Icon(Icons.broken_image, size: 48),
                          ),
                        );
                      },
                    ),
                  ),

                  // Gradient overlay
                  Positioned(
                    bottom: 0,
                    left: 0,
                    right: 0,
                    height: 150,
                    child: Container(
                      decoration: BoxDecoration(
                        gradient: LinearGradient(
                          begin: Alignment.topCenter,
                          end: Alignment.bottomCenter,
                          colors: [
                            Colors.transparent,
                            Colors.black.withValues(alpha: 0.7),
                          ],
                        ),
                      ),
                    ),
                  ),

                  // Page indicator
                  Positioned(
                    bottom: 16,
                    left: 0,
                    right: 0,
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: List.generate(
                        widget.match.images.length,
                        (index) => AnimatedContainer(
                          duration: const Duration(milliseconds: 300),
                          margin: const EdgeInsets.symmetric(horizontal: 4),
                          height: 8,
                          width: _currentPage == index ? 24 : 8,
                          decoration: BoxDecoration(
                            color: _currentPage == index
                                ? AppColors.primary
                                : Colors.white.withValues(alpha: 0.5),
                            borderRadius: BorderRadius.circular(4),
                          ),
                        ),
                      ),
                    ),
                  ),

                  // Gallery indicator
                  // Positioned(
                  //   top: 26,
                  //   left: 16,
                  //   child: Container(
                  //     padding: const EdgeInsets.symmetric(
                  //       horizontal: 12,
                  //       vertical: 6,
                  //     ),
                  //     decoration: BoxDecoration(
                  //       color:
                  //           Colors.black.withValues(alpha: 0.6),
                  //       borderRadius:
                  //           BorderRadius.circular(20),
                  //     ),
                  //     child: Row(
                  //       children: const [
                  //         Icon(
                  //           Icons.photo_library_rounded,
                  //           color: Colors.white,
                  //           size: 16,
                  //         ),
                  //         SizedBox(width: 4),
                  //         Text(
                  //           'View All',
                  //           style: TextStyle(
                  //             color: Colors.white,
                  //             fontSize: 12,
                  //             fontWeight: FontWeight.w500,
                  //           ),
                  //         ),
                  //       ],
                  //     ),
                  //   ),
                  // ),

                  // Online status
                  // Positioned(
                  //   top: 26,
                  //   right: 16,
                  //   child: Container(
                  //     padding: const EdgeInsets.symmetric(
                  //       horizontal: 12,
                  //       vertical: 6,
                  //     ),
                  //     decoration: BoxDecoration(
                  //       color: Colors.black.withValues(alpha: 0.6),
                  //       borderRadius: BorderRadius.circular(20),
                  //     ),
                  //     child: Row(
                  //       children: [
                  //         Container(
                  //           width: 8,
                  //           height: 8,
                  //           decoration: BoxDecoration(
                  //             color: widget.match.isOnline
                  //                 ? Colors.green
                  //                 : Colors.grey,
                  //             shape: BoxShape.circle,
                  //           ),
                  //         ),
                  //         const SizedBox(width: 6),
                  //         Text(
                  //           widget.match.isOnline ? 'Online' : 'Offline',
                  //           style: const TextStyle(
                  //             color: Colors.white,
                  //             fontSize: 12,
                  //             fontWeight: FontWeight.w500,
                  //           ),
                  //         ),
                  //       ],
                  //     ),
                  //   ),
                  // ),
                ],
              ),
            ),

            // User Info
            Padding(
              padding: const EdgeInsets.all(20),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          '${widget.match.name}, ${widget.match.program != null ? widget.match.program : "Not Specified"}',
                          style: textTheme.headlineMedium?.copyWith(
                            fontWeight: FontWeight.bold,
                          ),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                      // if (widget.match.isOnline) ...[
                      //   const SizedBox(width: 10),
                      //   Container(
                      //     width: 10,
                      //     height: 10,
                      //     decoration: const BoxDecoration(
                      //       color: Colors.green,
                      //       shape: BoxShape.circle,
                      //     ),
                      //   ),
                      // ],
                    ],
                  ),

                  if (widget.match.department.isNotEmpty) ...[
                    const SizedBox(height: 6),
                    Text(
                      widget.match.department,
                      style: textTheme.titleMedium?.copyWith(
                        color: isDarkMode
                            ? Colors.grey.shade300
                            : Colors.grey.shade700,
                      ),
                    ),
                  ],

                  const SizedBox(height: 10),

                  Row(
                    children: [
                      Icon(
                        Icons.calendar_today,
                        size: 18,
                        color: isDarkMode
                            ? Colors.grey.shade400
                            : Colors.grey.shade700,
                      ),
                      const SizedBox(width: 4),
                      Expanded(
                        child: Text(
                          widget.match.year,
                          style: textTheme.bodyMedium?.copyWith(
                            color: isDarkMode
                                ? Colors.grey.shade400
                                : Colors.grey.shade700,
                          ),
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                    ],
                  ),

                  const SizedBox(height: 20),

                  Text(
                    'About',
                    style: textTheme.titleLarge?.copyWith(
                      fontWeight: FontWeight.bold,
                    ),
                  ),

                  const SizedBox(height: 10),

                  Text(widget.match.bio, style: textTheme.bodyLarge),

                  const SizedBox(height: 24),

                  _buildSharedMediaSection(isDarkMode, textTheme),

                  if (widget.match.badges.isNotEmpty) ...[
                    Text(
                      'Badges',
                      style: textTheme.titleLarge?.copyWith(
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    const SizedBox(height: 12),
                    Wrap(
                      spacing: 10,
                      runSpacing: 10,
                      children: widget.match.badges.map((badge) {
                        return Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 12,
                            vertical: 6,
                          ),
                          decoration: BoxDecoration(
                            color: badge.color.withValues(alpha: 0.1),
                            borderRadius: BorderRadius.circular(20),
                            border: Border.all(
                              color: badge.color.withValues(alpha: 0.5),
                            ),
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Icon(badge.icon, size: 16, color: badge.color),
                              const SizedBox(width: 6),
                              Text(
                                badge.name,
                                style: TextStyle(
                                  color: badge.color,
                                  fontWeight: FontWeight.w500,
                                ),
                              ),
                            ],
                          ),
                        );
                      }).toList(),
                    ),
                    const SizedBox(height: 24),
                  ],

                  Text(
                    'Interests',
                    style: textTheme.titleLarge?.copyWith(
                      fontWeight: FontWeight.bold,
                    ),
                  ),

                  const SizedBox(height: 12),

                  Wrap(
                    spacing: 10,
                    runSpacing: 10,
                    children: widget.match.interests.map((interest) {
                      return Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 16,
                          vertical: 8,
                        ),
                        decoration: BoxDecoration(
                          color: isDarkMode
                              ? Colors.grey.shade800
                              : Colors.grey.shade200,
                          borderRadius: BorderRadius.circular(20),
                          border: Border.all(
                            color: isDarkMode
                                ? Colors.grey.shade700
                                : Colors.grey.shade300,
                          ),
                        ),
                        child: Text(
                          interest,
                          style: textTheme.bodyMedium?.copyWith(
                            fontWeight: FontWeight.w500,
                          ),
                        ),
                      );
                    }).toList(),
                  ),

                  const SizedBox(height: 24),

                  Consumer<IcebreakerProvider>(
                    builder: (context, provider, child) {
                      final matchAnswers = provider.matchAnswers;
                      if (matchAnswers.isEmpty) return const SizedBox.shrink();

                      final icebreakers = provider.icebreakers;

                      return Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Icebreakers',
                            style: textTheme.titleLarge?.copyWith(
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                          const SizedBox(height: 12),
                          ...matchAnswers.entries.map((entry) {
                            final icebreakerId = entry.key;
                            final answers = entry.value;
                            final icebreaker = icebreakers.firstWhere(
                              (i) => i.id == icebreakerId,
                              orElse: () => Icebreaker(
                                id: icebreakerId,
                                question: 'Question',
                                category: 'General',
                              ),
                            );

                            return Container(
                              margin: const EdgeInsets.only(bottom: 12),
                              padding: const EdgeInsets.all(16),
                              width: double.infinity,
                              decoration: BoxDecoration(
                                color: isDarkMode
                                    ? AppColors.primary.withValues(alpha: 0.1)
                                    : AppColors.primary.withValues(alpha: 0.05),
                                borderRadius: BorderRadius.circular(16),
                                border: Border.all(
                                  color: AppColors.primary.withValues(
                                    alpha: 0.2,
                                  ),
                                ),
                              ),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    icebreaker.question,
                                    style: textTheme.titleMedium?.copyWith(
                                      fontWeight: FontWeight.bold,
                                      color: AppColors.primary,
                                    ),
                                  ),
                                  const SizedBox(height: 8),
                                  ...answers.map(
                                    (ans) => Text(
                                      ans.answer,
                                      style: textTheme.bodyLarge,
                                    ),
                                  ),
                                ],
                              ),
                            );
                          }),
                        ],
                      );
                    },
                  ),
                ],
              ),
            ),
            if (!widget.fromChatRoom) ...[
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 10),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                  children: [
                    Expanded(
                      child: _actionButton(
                        context: context,
                        icon: Icons.close_rounded,
                        color: Colors.red,
                        label: 'Pass',
                        onTap: () => Navigator.pop(context, 'dislike'),
                      ),
                    ),
                    // _actionButton(
                    //   context: context,
                    //   icon: Icons.star_rounded,
                    //   color: Colors.amber,
                    //   label: 'Super Like',
                    //   onTap: () => Navigator.pop(context, 'superlike'),
                    // ),
                    Expanded(
                      child: _actionButton(
                        context: context,
                        icon: Icons.favorite_rounded,
                        color: AppColors.primary,
                        label: 'Like',
                        onTap: () => Navigator.pop(context, 'like'),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }

  void _showPhotoShareOptions() {
    final isDarkMode = Theme.of(context).brightness == Brightness.dark;

    showModalBottomSheet(
      context: context,
      backgroundColor: isDarkMode ? Colors.grey.shade900 : Colors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (_) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 20),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Text(
              'Photo Options',
              style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 20),
            ListTile(
              leading: Icon(
                Icons.share,
                color: isDarkMode ? Colors.white : Colors.black,
              ),
              title: const Text('Share this Photo'),
              onTap: () {
                Navigator.pop(context);
                SharingService.shareImage(
                  context,
                  widget.match.images[_currentPage],
                  'Check out ${widget.match.name}\'s photo!',
                  widget.match.name,
                );
              },
            ),
          ],
        ),
      ),
    );
  }

  void _showSharedOptions() {
    final isDarkMode = Theme.of(context).brightness == Brightness.dark;

    showModalBottomSheet(
      context: context,
      backgroundColor: isDarkMode ? Colors.grey.shade900 : Colors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (_) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 20),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              'Share ${widget.match.name}\'s Profile',
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 20),
            ListTile(
              leading: Icon(
                Icons.link_rounded,
                color: isDarkMode ? Colors.white : Colors.black,
              ),
              title: const Text('Share Profile Link'),
              onTap: () {
                Navigator.pop(context);
                SharingService.shareProfile(context, widget.match);
              },
            ),
          ],
        ),
      ),
    );
  }

  Widget _actionButton({
    required IconData icon,
    required Color color,
    required String label,
    required BuildContext context,
    required VoidCallback onTap,
  }) {
    final isDarkMode = Theme.of(context).brightness == Brightness.dark;

    return Column(
      children: [
        InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(30),
          child: Container(
            width: 60,
            height: 60,
            decoration: BoxDecoration(
              color: isDarkMode ? Colors.grey.shade800 : Colors.white,
              shape: BoxShape.circle,
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withValues(alpha: 0.2),
                  blurRadius: 10,
                  offset: const Offset(0, 4),
                ),
              ],
            ),
            child: Icon(icon, color: color, size: 30),
          ),
        ),
        const SizedBox(height: 6),
        Text(
          label,
          style: TextStyle(
            fontSize: 12,
            color: isDarkMode ? Colors.grey.shade300 : Colors.grey.shade700,
            fontWeight: FontWeight.w500,
          ),
        ),
      ],
    );
  }
}

class _SharedMediaScreen extends StatelessWidget {
  final String matchName;
  final List<ChatMessage> media;
  final Future<void> Function(ChatMessage item) onTapItem;

  const _SharedMediaScreen({
    required this.matchName,
    required this.media,
    required this.onTapItem,
  });

  @override
  Widget build(BuildContext context) {
    final isDarkMode = Theme.of(context).brightness == Brightness.dark;
    final photos =
        media.where((m) => m.messageType == MessageType.image).toList();
    final videos =
        media.where((m) => m.messageType == MessageType.video).toList();

    return DefaultTabController(
      length: 3,
      child: Scaffold(
        backgroundColor: isDarkMode
            ? AppColors.backgroundDark
            : Colors.grey.shade50,
        appBar: AppBar(
          title: Text(
            '$matchName\'s Media',
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
          bottom: const TabBar(
            tabs: [
              Tab(text: 'All'),
              Tab(text: 'Photos'),
              Tab(text: 'Videos'),
            ],
          ),
        ),
        body: TabBarView(
          children: [
            _buildGrid(media, isDarkMode, 'No shared media yet.'),
            _buildGrid(photos, isDarkMode, 'No shared photos yet.'),
            _buildGrid(videos, isDarkMode, 'No shared videos yet.'),
          ],
        ),
      ),
    );
  }

  Widget _buildGrid(
    List<ChatMessage> items,
    bool isDarkMode,
    String emptyLabel,
  ) {
    if (items.isEmpty) {
      return Center(
        child: Text(
          emptyLabel,
          style: TextStyle(
            color: isDarkMode ? Colors.grey.shade400 : Colors.grey.shade600,
          ),
        ),
      );
    }

    return GridView.builder(
      padding: const EdgeInsets.all(6),
      gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
        crossAxisCount: 3,
        crossAxisSpacing: 4,
        mainAxisSpacing: 4,
      ),
      itemCount: items.length,
      itemBuilder: (_, index) {
        final item = items[index];
        final isVideo = item.messageType == MessageType.video;
        final url = item.mediaUrl ?? '';

        return GestureDetector(
          onTap: () => onTapItem(item),
          child: ClipRRect(
            borderRadius: BorderRadius.circular(6),
            child: Container(
              color: isDarkMode ? Colors.grey.shade800 : Colors.grey.shade200,
              child: isVideo
                  ? Stack(
                      fit: StackFit.expand,
                      children: [
                        Container(
                          color: isDarkMode
                              ? Colors.grey.shade800
                              : Colors.grey.shade300,
                        ),
                        const Center(
                          child: CircleAvatar(
                            radius: 20,
                            backgroundColor: Colors.black54,
                            child: Icon(
                              Icons.play_arrow_rounded,
                              color: Colors.white,
                              size: 26,
                            ),
                          ),
                        ),
                        const Positioned(
                          left: 6,
                          bottom: 6,
                          child: Icon(
                            Icons.videocam_rounded,
                            color: Colors.white70,
                            size: 16,
                          ),
                        ),
                      ],
                    )
                  : CachedNetworkImage(
                      imageUrl: url,
                      fit: BoxFit.cover,
                      memCacheWidth: 360,
                      placeholder: (_, __) => Container(
                        color: isDarkMode
                            ? Colors.grey.shade800
                            : Colors.grey.shade200,
                      ),
                      errorWidget: (_, __, ___) => const Icon(
                        Icons.broken_image_outlined,
                        size: 24,
                      ),
                    ),
            ),
          ),
        );
      },
    );
  }
}
