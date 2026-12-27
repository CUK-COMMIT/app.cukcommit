import 'package:cached_network_image/cached_network_image.dart';
import 'package:cuk_commit/core/constants/color_constants.dart';
import 'package:cuk_commit/core/routes/route_names.dart';
import 'package:cuk_commit/features/chat/repositories/chat_repository.dart';
import 'package:cuk_commit/features/matching/models/match_result.dart';
import 'package:cuk_commit/features/matching/providers/matching_provider.dart';
import 'package:cuk_commit/features/matching/repositories/matching_repository.dart';
import 'package:cuk_commit/features/notifications/providers/notification_provider.dart';
import 'package:cuk_commit/features/notifications/repositories/notification_repository.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

/// Displays the profile of someone who liked the current user and lets them
/// choose either **Chat** (records mutual like + opens chat) or **Move On**.
class LikePreviewScreen extends StatefulWidget {
  final String likerUserId;
  final String? notificationId;

  const LikePreviewScreen({
    super.key,
    required this.likerUserId,
    this.notificationId,
  });

  @override
  State<LikePreviewScreen> createState() => _LikePreviewScreenState();
}

class _LikePreviewScreenState extends State<LikePreviewScreen> {
  MatchResult? _profile;
  bool _loading = true;
  bool _acting = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _loadProfile();
  }

  Future<void> _loadProfile() async {
    setState(() {
      _loading = true;
      _error = null;
    });

    try {
      final profile = await context
          .read<MatchingProvider>()
          .fetchProfileById(widget.likerUserId);
      if (!mounted) return;
      setState(() {
        _profile = profile;
        _loading = false;
      });
    } catch (e) {
      debugPrint('LikePreviewScreen._loadProfile error: $e');
      if (!mounted) return;
      setState(() {
        _error = 'Could not load this profile.';
        _loading = false;
      });
    }
  }

  Future<void> _chatWithLiker() async {
    final profile = _profile;
    final currentUser = Supabase.instance.client.auth.currentUser;
    if (profile == null || currentUser == null || _acting) return;

    setState(() => _acting = true);
    try {
      // 1. Record mutual like (creates match if backend RPC matches)
      await MatchingRepository().likeProfile(targetUserId: profile.id);

      // 2. Create or fetch the chat room
      final chatRepo = ChatRepository();
      final roomId = await chatRepo.createRoomIfNotExists(
        currentUser.id,
        profile.id,
      );

      // 3. Remove the like notification once acted on
      if (widget.notificationId != null && mounted) {
        await context
            .read<NotificationProvider>()
            .deleteNotification(widget.notificationId!);
      }

      if (roomId.isEmpty) {
        throw Exception('Could not create chat room');
      }

      final room = await NotificationRepository().getChatRoomById(roomId);
      if (!mounted) return;

      if (room != null) {
        Navigator.pushReplacementNamed(
          context,
          RouteNames.chat,
          arguments: room,
        );
      } else {
        Navigator.pushReplacementNamed(context, RouteNames.messages);
      }
    } catch (e) {
      debugPrint('LikePreviewScreen._chatWithLiker error: $e');
      if (!mounted) return;
      setState(() => _acting = false);
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Could not start chat. Please try again.'),
        ),
      );
    }
  }

  Future<void> _moveOn() async {
    final profile = _profile;
    if (_acting) return;

    setState(() => _acting = true);
    try {
      if (profile != null) {
        await MatchingRepository().dislikeProfile(targetUserId: profile.id);
      }
      if (widget.notificationId != null && mounted) {
        await context
            .read<NotificationProvider>()
            .deleteNotification(widget.notificationId!);
      }
      if (!mounted) return;
      Navigator.pop(context);
    } catch (e) {
      debugPrint('LikePreviewScreen._moveOn error: $e');
      if (!mounted) return;
      setState(() => _acting = false);
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Action failed. Please try again.')),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final isDarkMode = Theme.of(context).brightness == Brightness.dark;
    final bgColor =
        isDarkMode ? AppColors.backgroundDark : Colors.grey.shade50;
    final textColor = isDarkMode ? Colors.white : AppColors.textPrimaryLight;
    final subColor = isDarkMode ? Colors.grey.shade400 : Colors.grey.shade600;

    return Scaffold(
      backgroundColor: bgColor,
      appBar: AppBar(
        backgroundColor: isDarkMode ? AppColors.backgroundDark : Colors.white,
        elevation: 0,
        title: const Text('Someone liked you'),
      ),
      body: _loading
          ? const Center(
              child: CircularProgressIndicator(color: AppColors.primary),
            )
          : _error != null || _profile == null
              ? Center(
                  child: Padding(
                    padding: const EdgeInsets.all(24),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        const Icon(
                          Icons.person_off_outlined,
                          size: 56,
                          color: AppColors.primary,
                        ),
                        const SizedBox(height: 12),
                        Text(
                          _error ?? 'Profile unavailable.',
                          style: TextStyle(color: textColor, fontSize: 16),
                          textAlign: TextAlign.center,
                        ),
                        const SizedBox(height: 16),
                        ElevatedButton(
                          onPressed: _loadProfile,
                          style: ElevatedButton.styleFrom(
                            backgroundColor: AppColors.primary,
                            foregroundColor: Colors.white,
                          ),
                          child: const Text('Retry'),
                        ),
                      ],
                    ),
                  ),
                )
              : Column(
                  children: [
                    Expanded(
                      child: SingleChildScrollView(
                        padding: const EdgeInsets.all(16),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            // Hero photo
                            ClipRRect(
                              borderRadius: BorderRadius.circular(20),
                              child: AspectRatio(
                                aspectRatio: 4 / 5,
                                child: _profile!.images.isNotEmpty
                                    ? CachedNetworkImage(
                                        imageUrl: _profile!.images.first,
                                        fit: BoxFit.cover,
                                        memCacheWidth: 900,
                                        errorWidget: (_, __, ___) => Container(
                                          color: Colors.grey.shade300,
                                          child: const Icon(
                                            Icons.person,
                                            size: 72,
                                            color: Colors.grey,
                                          ),
                                        ),
                                      )
                                    : Container(
                                        color: Colors.grey.shade300,
                                        child: const Icon(
                                          Icons.person,
                                          size: 72,
                                          color: Colors.grey,
                                        ),
                                      ),
                              ),
                            ),
                            const SizedBox(height: 20),

                            Text(
                              _profile!.name,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                fontSize: 26,
                                fontWeight: FontWeight.bold,
                                color: textColor,
                              ),
                            ),
                            const SizedBox(height: 4),
                            Text(
                              [
                                if (_profile!.program != null &&
                                    _profile!.program!.isNotEmpty)
                                  _profile!.program!,
                                if (_profile!.year.isNotEmpty)
                                  '${_profile!.year} Year',
                                if (_profile!.department.isNotEmpty)
                                  _profile!.department,
                              ].join(' · '),
                              style: TextStyle(color: subColor, fontSize: 15),
                            ),
                            if (_profile!.bio.trim().isNotEmpty) ...[
                              const SizedBox(height: 16),
                              Text(
                                _profile!.bio,
                                style: TextStyle(
                                  color: textColor,
                                  fontSize: 15,
                                  height: 1.45,
                                ),
                              ),
                            ],
                            if (_profile!.interests.isNotEmpty) ...[
                              const SizedBox(height: 16),
                              Wrap(
                                spacing: 8,
                                runSpacing: 8,
                                children: _profile!.interests
                                    .map(
                                      (i) => Chip(
                                        label: Text(i),
                                        backgroundColor: AppColors.primary
                                            .withValues(alpha: 0.12),
                                        labelStyle: const TextStyle(
                                          color: AppColors.primary,
                                          fontWeight: FontWeight.w500,
                                        ),
                                        side: BorderSide.none,
                                      ),
                                    )
                                    .toList(),
                              ),
                            ],
                          ],
                        ),
                      ),
                    ),

                    // Action bar: Move On vs Chat
                    SafeArea(
                      top: false,
                      child: Padding(
                        padding: const EdgeInsets.fromLTRB(16, 8, 16, 16),
                        child: Row(
                          children: [
                            Expanded(
                              child: OutlinedButton.icon(
                                onPressed: _acting ? null : _moveOn,
                                icon: const Icon(Icons.close_rounded),
                                label: const Text('Move On'),
                                style: OutlinedButton.styleFrom(
                                  minimumSize: const Size(0, 52),
                                  foregroundColor: Colors.red,
                                  side: const BorderSide(color: Colors.red),
                                  shape: RoundedRectangleBorder(
                                    borderRadius: BorderRadius.circular(14),
                                  ),
                                ),
                              ),
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              child: ElevatedButton.icon(
                                onPressed: _acting ? null : _chatWithLiker,
                                icon: _acting
                                    ? const SizedBox(
                                        width: 18,
                                        height: 18,
                                        child: CircularProgressIndicator(
                                          strokeWidth: 2,
                                          color: Colors.white,
                                        ),
                                      )
                                    : const Icon(Icons.chat_bubble_rounded),
                                label: const Text('Chat'),
                                style: ElevatedButton.styleFrom(
                                  minimumSize: const Size(0, 52),
                                  backgroundColor: AppColors.primary,
                                  foregroundColor: Colors.white,
                                  shape: RoundedRectangleBorder(
                                    borderRadius: BorderRadius.circular(14),
                                  ),
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ],
                ),
    );
  }
}
