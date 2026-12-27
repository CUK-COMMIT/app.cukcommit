import 'dart:io';
import 'dart:async';

import 'package:cached_network_image/cached_network_image.dart';
import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:cuk_commit/core/enums/message_type.dart';
import 'package:cuk_commit/features/games/shared/game_registry.dart';
import 'package:intl/intl.dart';

import 'package:cuk_commit/core/constants/color_constants.dart';
import 'package:cuk_commit/core/constants/text_styles.dart';
import 'package:cuk_commit/core/routes/route_names.dart';
import 'package:cuk_commit/features/chat/models/chat_room.dart';
import 'package:cuk_commit/features/chat/providers/chat_provider.dart';
import 'package:cuk_commit/features/matching/models/match_result.dart';
import 'package:cuk_commit/features/matching/providers/matching_provider.dart';

import 'package:cuk_commit/shared/layout/main_layout.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

class ChatListScreen extends StatefulWidget {
  const ChatListScreen({super.key});

  @override
  State<ChatListScreen> createState() => _ChatListScreenState();
}

class _ChatListScreenState extends State<ChatListScreen> {
  StreamSubscription? _connectivitySub;

  @override
  void initState() {
    super.initState();
    context.read<MatchingProvider>().loadMyMatches();

    // Listen for connectivity changes
    _connectivitySub = Connectivity().onConnectivityChanged.listen((results) {
      final isOnline = !results.contains(ConnectivityResult.none);
      if (isOnline && mounted) {
        // Reload when network comes back
        context.read<ChatProvider>().refreshChatRooms();
        context.read<MatchingProvider>().loadMyMatches();
      }
    });
  }

  @override
  void dispose() {
    _connectivitySub?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final isDarkMode = Theme.of(context).brightness == Brightness.dark;
    final chatProvider = Provider.of<ChatProvider>(context);
    final chatRooms = chatProvider.chatRooms;
    // print("chatRooms: $chatRooms");
    final matchingProvider = Provider.of<MatchingProvider>(context);

    //get data for new matches
    final List<MatchResult> newMatches = matchingProvider.myMatches;


    return MainLayout(
      currentIndex: 1,
      child: Scaffold(
        backgroundColor: isDarkMode
            ? AppColors.backgroundDark
            : Colors.grey.shade50,
        appBar: AppBar(
          title: Text(
            'Messages',
            style: TextStyle(
              color: isDarkMode ? Colors.white : AppColors.primaryLight,
              fontWeight: FontWeight.bold,
              fontSize: 24,
            ),
          ),
          centerTitle: true,
          backgroundColor: isDarkMode
              ? AppColors.backgroundDark
              : Colors.grey.shade50,
          elevation: 0,
          actions: [

            //search matches

            // IconButton(
            //   onPressed: () {},
            //   icon: Icon(
            //     Icons.search,
            //     color: isDarkMode ? Colors.white : Colors.grey.shade800,
            //   ),
            // ),
          ],
        ),
        body: (chatProvider.isLoading && chatRooms.isEmpty)
            ? const Center(child: CircularProgressIndicator())
            : CustomScrollView(
                key: const PageStorageKey<String>('chat_list_scroll'),
                slivers: [
                  // New matches section
                  SliverToBoxAdapter(
                    child: Padding(
                      padding: EdgeInsets.fromLTRB(20, 16, 20, 8),
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Text(
                            'New Matches',
                            style: AppTextStyles.h3Light.copyWith(
                              color: isDarkMode
                                  ? Colors.white
                                  : AppColors.textPrimaryLight,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                          TextButton(
                            onPressed: () {
                              // navigates to Matches List screen to see all potential matches
                              Navigator.pushNamed(context, RouteNames.matchList);
                            },
                            child: Text(
                              "See All",
                              style: TextStyle(
                                color: AppColors.primary,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),

                  // new Matches horizontal list
                  if (newMatches.isNotEmpty)
                    SliverToBoxAdapter(
                      child: SizedBox(
                        height: 110,
                        child: ListView.builder(
                          scrollDirection: Axis.horizontal,
                          itemCount: newMatches.length,
                          itemBuilder: (context, index) {
                            final match = newMatches[index];
                            final image = match.images.isNotEmpty
                                ? match.images.first
                                : null;

                            return GestureDetector(
                              onTap: () {
                                Navigator.pushNamed(
                                  context,
                                  RouteNames.matchPreview,
                                  arguments: match,
                                );
                              },
                              child: Padding(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 8,
                                ),
                                child: Column(
                                  children: [
                                    Stack(
                                      children: [
                                        CircleAvatar(
                                          radius: 34,
                                          backgroundColor: isDarkMode
                                              ? Colors.grey.shade800
                                              : Colors.grey.shade200,
                                          child: ClipOval(
                                            child: SizedBox(
                                              width: 68,
                                              height: 68,
                                              child: (image != null &&
                                                      image.trim().isNotEmpty)
                                                  ? CachedNetworkImage(
                                                      imageUrl: image,
                                                      fit: BoxFit.cover,
                                                      memCacheWidth: 200,
                                                      memCacheHeight: 200,
                                                      maxWidthDiskCache: 240,
                                                      maxHeightDiskCache: 240,
                                                      errorWidget:
                                                          (_, __, ___) => Icon(
                                                        Icons.person,
                                                        size: 32,
                                                        color: isDarkMode
                                                            ? Colors
                                                                .grey.shade400
                                                            : Colors
                                                                .grey.shade600,
                                                      ),
                                                    )
                                                  : Icon(
                                                      Icons.person,
                                                      size: 32,
                                                      color: isDarkMode
                                                          ? Colors.grey.shade400
                                                          : Colors
                                                              .grey.shade600,
                                                    ),
                                            ),
                                          ),
                                        ),
                                        // if (match.isOnline)
                                        //   Positioned(
                                        //     right: 0,
                                        //     bottom: 0,
                                        //     child: Container(
                                        //       width: 14,
                                        //       height: 14,
                                        //       decoration: BoxDecoration(
                                        //         shape: BoxShape.circle,
                                        //         color: Colors.green,
                                        //         border: Border.all(
                                        //           color: Colors.white,
                                        //           width: 2,
                                        //         ),
                                        //       ),
                                        //     ),
                                        //   ),
                                      ],
                                    ),
                                    const SizedBox(height: 8),
                                    SizedBox(
                                      width: 74,
                                      child: Text(
                                        match.name,
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        textAlign: TextAlign.center,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            );
                          },
                        ),
                      ),
                    ),
                  if (newMatches.isEmpty)
                    SliverToBoxAdapter(
                      child: Padding(
                        padding: const EdgeInsets.all(20),
                        child: Center(
                          child: Text(
                            "No new matches yet. Like profiles to start matching!",
                            style: TextStyle(
                              color: isDarkMode
                                  ? Colors.grey[400]
                                  : Colors.grey[600],
                            ),
                            textAlign: TextAlign.center,
                          ),
                        ),
                      ),
                    ),

                  // messages section header
                  SliverToBoxAdapter(
                    child: Padding(
                      padding: const EdgeInsets.fromLTRB(20, 24, 20, 12),
                      child: Text(
                        "Messages",
                        style: AppTextStyles.h3Light.copyWith(
                          color: isDarkMode
                              ? Colors.white
                              : AppColors.textPrimaryLight,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                  ),

                  //Message List
                  chatRooms.isEmpty
                      ? SliverFillRemaining(
                          child: Center(
                            child:
                                !chatProvider.isOnline &&
                                    chatProvider.error != null
                                ? Column(
                                    mainAxisAlignment: MainAxisAlignment.center,
                                    children: [
                                      Container(
                                        padding: EdgeInsets.all(20),
                                        decoration: BoxDecoration(
                                          shape: BoxShape.circle,
                                          color: isDarkMode
                                              ? Colors.grey.shade800
                                              : Colors.grey.shade200,
                                        ),
                                        child: Icon(
                                          Icons.wifi_off_rounded,
                                          size: 48,
                                          color: isDarkMode
                                              ? Colors.grey.shade500
                                              : Colors.grey.shade400,
                                        ),
                                      ),
                                      const SizedBox(height: 24),
                                      Text(
                                        "No internet connection",
                                        style: TextStyle(
                                          color: isDarkMode
                                              ? Colors.white
                                              : Colors.grey.shade800,
                                          fontWeight: FontWeight.w500,
                                          fontSize: 18,
                                        ),
                                      ),
                                      const SizedBox(height: 12),
                                      Padding(
                                        padding: EdgeInsets.symmetric(
                                          horizontal: 40,
                                        ),
                                        child: Text(
                                          "Please check your connection and try again",
                                          style: TextStyle(
                                            color: isDarkMode
                                                ? Colors.grey.shade400
                                                : Colors.grey.shade600,
                                            fontSize: 14,
                                          ),
                                          textAlign: TextAlign.center,
                                        ),
                                      ),
                                      const SizedBox(height: 20),
                                      ElevatedButton.icon(
                                        onPressed: () {
                                          chatProvider.refreshChatRooms();
                                          matchingProvider.loadMyMatches();
                                        },
                                        icon: Icon(Icons.refresh),
                                        label: Text("Retry"),
                                        style: ElevatedButton.styleFrom(
                                          backgroundColor: AppColors.primary,
                                          foregroundColor: Colors.white,
                                          padding: const EdgeInsets.symmetric(
                                            vertical: 12,
                                            horizontal: 24,
                                          ),
                                          shape: RoundedRectangleBorder(
                                            borderRadius: BorderRadius.circular(
                                              30,
                                            ),
                                          ),
                                        ),
                                      ),
                                    ],
                                  )
                                : Column(
                                    mainAxisAlignment: MainAxisAlignment.center,
                                    children: [
                                      Container(
                                        padding: EdgeInsets.all(20),
                                        decoration: BoxDecoration(
                                          shape: BoxShape.circle,
                                          color: isDarkMode
                                              ? Colors.grey.shade400
                                              : Colors.grey.shade200,
                                        ),
                                        child: Icon(
                                          Icons.chat_bubble_outline_rounded,
                                          size: 48,
                                          color: isDarkMode
                                              ? Colors.grey.shade500
                                              : Colors.grey.shade400,
                                        ),
                                      ),

                                      const SizedBox(height: 24),
                                      Text(
                                        "No messages yet",
                                        style: TextStyle(
                                          color: isDarkMode
                                              ? Colors.white
                                              : Colors.grey.shade800,
                                          fontWeight: FontWeight.w500,
                                          fontSize: 18,
                                        ),
                                      ),

                                      const SizedBox(height: 12),

                                      Padding(
                                        padding: EdgeInsets.symmetric(
                                          horizontal: 40,
                                        ),
                                        child: Text(
                                          "Start matching with peoples to begin conversations",
                                          style: TextStyle(
                                            color: isDarkMode
                                                ? Colors.grey.shade400
                                                : Colors.grey.shade600,
                                            // fontWeight: FontWeight.w500,
                                            fontSize: 14,
                                          ),
                                          textAlign: TextAlign.center,
                                        ),
                                      ),

                                      const SizedBox(height: 12),

                                      ElevatedButton(
                                        onPressed: () {
                                          Navigator.pushReplacementNamed(
                                            context,
                                            RouteNames.discover,
                                          );
                                        },
                                        style: ElevatedButton.styleFrom(
                                          backgroundColor: AppColors.primary,
                                          foregroundColor: Colors.white,
                                          padding: const EdgeInsets.symmetric(
                                            vertical: 12,
                                            horizontal: 24,
                                          ),
                                          shape: RoundedRectangleBorder(
                                            borderRadius: BorderRadius.circular(
                                              30,
                                            ),
                                          ),
                                        ),
                                        child: const Text("Discover"),
                                      ),
                                    ],
                                  ),
                          ),
                        )
                      : SliverList(
                          delegate: SliverChildBuilderDelegate((
                            context,
                            index,
                          ) {
                            final chatRoom = chatRooms[index];
                            return Dismissible(
                              key: ValueKey('chat-room-${chatRoom.id}'),
                              direction: DismissDirection.endToStart,
                              confirmDismiss: (_) =>
                                  _confirmDeleteConversation(
                                context,
                                chatRoom.id,
                                chatRoom.matchName,
                              ),
                              background: Container(
                                margin: const EdgeInsets.symmetric(
                                  horizontal: 16,
                                  vertical: 6,
                                ),
                                padding: const EdgeInsets.only(right: 24),
                                alignment: Alignment.centerRight,
                                decoration: BoxDecoration(
                                  color: Colors.red.shade600,
                                  borderRadius: BorderRadius.circular(16),
                                ),
                                child: const Icon(
                                  Icons.delete_outline_rounded,
                                  color: Colors.white,
                                  size: 28,
                                ),
                              ),
                              child: Container(
                                margin: EdgeInsets.symmetric(
                                  horizontal: 16,
                                  vertical: 6,
                                ),
                                decoration: BoxDecoration(
                                  color: isDarkMode
                                      ? Colors.grey.shade900
                                      : Colors.white,
                                  borderRadius: BorderRadius.circular(16),
                                  boxShadow: [
                                    BoxShadow(
                                      color: Colors.black.withValues(alpha: 0.05),
                                      offset: const Offset(0, 2),
                                      blurRadius: 10,
                                    ),
                                  ],
                                ),
                                child: InkWell(
                                  onTap: () {
                                    // navigate to chat screen with chatRoom object
                                    Navigator.pushNamed(
                                      context,
                                      RouteNames.chat,
                                      arguments: chatRoom,
                                    );
                                  },
                                  onLongPress: () => _showConversationActions(
                                    context,
                                    chatRoom.id,
                                    chatRoom.matchName,
                                  ),
                                  borderRadius: BorderRadius.circular(16),
                                child: Padding(
                                  padding: EdgeInsets.symmetric(
                                    vertical: 16,
                                    horizontal: 12,
                                  ),
                                  child: Row(
                                    children: [
                                      Stack(
                                        children: [
                                          Container(
                                            decoration: BoxDecoration(
                                              shape: BoxShape.circle,
                                              boxShadow: [
                                                BoxShadow(
                                                  color: Colors.black
                                                      .withValues(alpha: 0.1),
                                                  offset: const Offset(0, 2),
                                                  blurRadius: 8,
                                                ),
                                              ],
                                            ),

                                            child: ClipRRect(
                                              borderRadius:
                                                  BorderRadius.circular(16),
                                              child: SizedBox(
                                                height: 56,
                                                width: 56,
                                                child: buildChatImage(
                                                  chatRoom.matchImage,
                                                ),
                                              ),
                                            ),
                                          ),

                                          if (chatRoom.isMatchOnline)
                                            Positioned(
                                              bottom: 0,
                                              right: 0,
                                              child: Container(
                                                height: 14,
                                                width: 14,
                                                decoration: BoxDecoration(
                                                  shape: BoxShape.circle,
                                                  color: Colors.green,
                                                  border: Border.all(
                                                    color: isDarkMode
                                                        ? Colors.grey.shade900
                                                        : Colors.white,
                                                    width: 2,
                                                  ),
                                                ),
                                              ),
                                            ),
                                        ],
                                      ),

                                      const SizedBox(width: 16),
                                      Expanded(
                                        child: Column(
                                          crossAxisAlignment:
                                              CrossAxisAlignment.start,
                                          children: [
                                            Row(
                                              mainAxisAlignment:
                                                  MainAxisAlignment
                                                      .spaceBetween,
                                              children: [
                                                Expanded(
                                                  child: Text(
                                                    chatRoom.matchName,
                                                    style: TextStyle(
                                                      color: isDarkMode
                                                          ? Colors.white
                                                        : AppColors
                                                              .textPrimaryLight,
                                                    fontSize: 16,
                                                    fontWeight:
                                                        chatRoom.unreadCount > 0
                                                        ? FontWeight.bold
                                                        : FontWeight.w500,
                                                  ),
                                                  overflow: TextOverflow.ellipsis,
                                                  maxLines: 1,
                                                 ),
                                                ),
                                                if (chatRoom.lastMessage !=
                                                    null)
                                                  Text(
                                                    _formatTime(
                                                      chatRoom.lastActivity ??
                                                          chatRoom.createdAt,
                                                    ),
                                                    style: TextStyle(
                                                      fontSize: 12,
                                                      color:
                                                          chatRoom.unreadCount >
                                                              0
                                                          ? AppColors.primary
                                                          : (isDarkMode
                                                                ? Colors
                                                                      .grey
                                                                      .shade500
                                                                : Colors
                                                                      .grey
                                                                      .shade600),
                                                      fontWeight:
                                                          chatRoom.unreadCount >
                                                              0
                                                          ? FontWeight.bold
                                                          : FontWeight.normal,
                                                    ),
                                                  ),
                                              ],
                                            ),

                                            const SizedBox(height: 6),
                                            Row(
                                              children: [
                                                Expanded(
                                                  child: Text(
                                                    _formatLastMessagePreview(
                                                      chatRoom,
                                                    ),
                                                    style: TextStyle(
                                                      fontSize: 14,
                                                      color:
                                                          chatRoom.unreadCount >
                                                              0
                                                          ? (isDarkMode
                                                                ? Colors.white
                                                                : AppColors
                                                                      .textPrimaryLight)
                                                          : (isDarkMode
                                                                ? Colors
                                                                      .grey
                                                                      .shade400
                                                                : Colors
                                                                      .grey
                                                                      .shade700),
                                                      fontWeight:
                                                          chatRoom.unreadCount >
                                                              0
                                                          ? FontWeight.w500
                                                          : FontWeight.normal,
                                                      overflow:
                                                          TextOverflow.ellipsis,
                                                    ),
                                                    maxLines: 1,
                                                  ),
                                                ),

                                                const SizedBox(height: 8),
                                                if (chatRoom.unreadCount > 0)
                                                  Container(
                                                    padding:
                                                        const EdgeInsets.all(6),
                                                    decoration: BoxDecoration(
                                                      color: AppColors.primary,
                                                      shape: BoxShape.circle,
                                                      // borderRadius: BorderRadius.circular(12),
                                                    ),
                                                    child: Text(
                                                      chatRoom.unreadCount
                                                          .toString(),
                                                      style: TextStyle(
                                                        color: Colors.white,
                                                        fontSize: 10,
                                                        fontWeight:
                                                            FontWeight.bold,
                                                      ),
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
                              ),
                            ),
                            );
                          }, childCount: chatRooms.length),
                        ),
                ],
              ),
      ),
    );
  }

  Future<void> _showConversationActions(
    BuildContext context,
    String roomId,
    String matchName,
  ) async {
    final isDarkMode = Theme.of(context).brightness == Brightness.dark;
    await showModalBottomSheet<void>(
      context: context,
      backgroundColor: isDarkMode ? Colors.grey.shade900 : Colors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (sheetContext) {
        return SafeArea(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const SizedBox(height: 8),
              Container(
                width: 40,
                height: 4,
                decoration: BoxDecoration(
                  color: Colors.grey.shade400,
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
              const SizedBox(height: 12),
              ListTile(
                leading: const Icon(
                  Icons.delete_outline_rounded,
                  color: Colors.red,
                ),
                title: Text(
                  'Delete chat with $matchName',
                  style: const TextStyle(
                    color: Colors.red,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                onTap: () async {
                  Navigator.pop(sheetContext);
                  await _confirmDeleteConversation(context, roomId, matchName);
                },
              ),
              ListTile(
                leading: const Icon(Icons.close_rounded),
                title: const Text('Cancel'),
                onTap: () => Navigator.pop(sheetContext),
              ),
              const SizedBox(height: 8),
            ],
          ),
        );
      },
    );
  }

  Future<bool> _confirmDeleteConversation(
    BuildContext context,
    String roomId,
    String matchName,
  ) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Delete chat?'),
        content: Text(
          'This will remove your conversation with $matchName from your Messages list. '
          '$matchName will still keep their copy.',
        ),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: const Text('Cancel'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, true),
            style: TextButton.styleFrom(foregroundColor: Colors.red),
            child: const Text('Delete'),
          ),
        ],
      ),
    );

    if (confirmed != true || !mounted) return false;

    final success =
        await context.read<ChatProvider>().deleteConversation(roomId);

    if (!mounted) return false;
    ScaffoldMessenger.of(this.context).showSnackBar(
      SnackBar(
        content: Text(
          success
              ? 'Chat deleted'
              : 'Could not delete chat. Please try again.',
        ),
      ),
    );
    return success;
  }

  Widget buildChatImage(String path) {
    final trimmed = path.trim();
    if (trimmed.isEmpty) {
      return Container(
        color: Colors.grey.shade300,
        child: Icon(Icons.person, size: 30, color: Colors.grey.shade600),
      );
    }
    if (trimmed.startsWith('http')) {
      return CachedNetworkImage(
        imageUrl: trimmed,
        fit: BoxFit.cover,
        memCacheWidth: 168,
        memCacheHeight: 168,
        maxWidthDiskCache: 200,
        maxHeightDiskCache: 200,
        placeholder: (_, __) => Container(
          color: Colors.grey.shade300,
          child: Icon(Icons.person, size: 30, color: Colors.grey.shade500),
        ),
        errorWidget: (_, __, ___) => Container(
          color: Colors.grey.shade300,
          child: Icon(Icons.person, size: 30, color: Colors.grey.shade600),
        ),
      );
    } else {
      return Image.file(
        File(trimmed),
        fit: BoxFit.cover,
        cacheWidth: 168,
        errorBuilder: (_, __, ___) => Container(
          color: Colors.grey.shade300,
          child: Icon(Icons.person, size: 30, color: Colors.grey.shade600),
        ),
      );
    }
  }

  String _formatLastMessagePreview(ChatRoom room) {
    final msg = room.lastMessage;
    if (msg == null) return 'No messages yet';

    final content = msg.content.trim();
    String preview;
    if (msg.messageType == MessageType.image) {
      if (content.toUpperCase() == 'GIF' ||
          (msg.mediaUrl?.toLowerCase().contains('giphy') ?? false) ||
          (msg.mediaUrl?.toLowerCase().endsWith('.gif') ?? false)) {
        preview = 'GIF';
      } else {
        preview = content.isNotEmpty && content != 'Photo'
            ? '📷 $content'
            : '📷 Photo';
      }
    } else if (msg.messageType == MessageType.video) {
      preview = content.isNotEmpty && content != 'Video'
          ? '🎥 $content'
          : '🎥 Video';
    } else {
      final gamePreview = GameRegistry.previewTextForContent(
        content,
        currentUserId: room.userId,
      );
      if (gamePreview != null) return gamePreview;
      preview = content.isNotEmpty ? content : 'No messages yet';
    }

    if (preview == 'No messages yet') return preview;

    final senderLabel = msg.senderId == room.userId
        ? 'You'
        : room.matchName.trim().split(' ').first;
    return '$senderLabel: $preview';
  }

  String _formatTime(DateTime dateTime) {
    final local = dateTime.toLocal();
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final msgDay = DateTime(local.year, local.month, local.day);
    final dayDiff = today.difference(msgDay).inDays;

    if (dayDiff == 0) {
      return DateFormat('h:mm a').format(local);
    } else if (dayDiff == 1) {
      return 'Yesterday';
    } else if (dayDiff < 7) {
      return DateFormat('EEE').format(local);
    } else if (local.year == now.year) {
      return DateFormat('d MMM').format(local);
    } else {
      return DateFormat('dd/MM/yy').format(local);
    }
  }
}
