import 'dart:io';
import 'dart:math';

import 'package:cached_network_image/cached_network_image.dart';
import 'package:cuk_commit/core/enums/message_type.dart';
import 'package:cuk_commit/core/routes/route_names.dart';
import 'package:cuk_commit/core/services/supabase_storage_service.dart';
import 'package:cuk_commit/features/chat/widgets/attachment_options.dart';
import 'package:cuk_commit/features/games/shared/game_invite_shell.dart';
import 'package:cuk_commit/features/games/shared/game_registry.dart';
import 'package:cuk_commit/features/games/shared/games_picker_sheet.dart';
import 'package:cuk_commit/features/games/shared/invite_model.dart';
import 'package:cuk_commit/features/games/two_truths/two_truths_game.dart';
import 'package:cuk_commit/features/games/two_truths/two_truths_store.dart';
import 'package:image_picker/image_picker.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:flutter/material.dart';
import 'package:cuk_commit/core/constants/color_constants.dart';
import 'package:cuk_commit/features/chat/models/chat_message.dart';
import 'package:cuk_commit/features/chat/models/chat_room.dart';
import 'package:cuk_commit/features/chat/providers/chat_provider.dart';
import 'package:cuk_commit/features/chat/widgets/sticker_gif_picker_sheet.dart';
// import 'package:cuk_commit/features/chat/utils/media_handler.dart';
// import 'package:cuk_commit/features/chat/widgets/attachment_options.dart';
import 'package:cuk_commit/features/icebreaker/widgets/icebreaker_suggestion_widget.dart';
import 'package:cuk_commit/features/matching/providers/matching_provider.dart';
import 'package:flutter/services.dart';
// import 'package:image_picker/image_picker.dart';
import 'package:provider/provider.dart';
// import 'package:supabase_flutter/supabase_flutter.dart';
// import 'package:video_player/video_player.dart';
import 'package:intl/intl.dart';
import 'package:emoji_picker_flutter/emoji_picker_flutter.dart';

class ChatScreen extends StatefulWidget {
  final ChatRoom chatRoom;

  const ChatScreen({super.key, required this.chatRoom});

  @override
  State<ChatScreen> createState() => _ChatScreenState();
}

class _ChatScreenState extends State<ChatScreen> {
  final TextEditingController _messageController = TextEditingController();
  final ScrollController _scrollController = ScrollController();
  // final ImagePicker _picker = ImagePicker();
  bool _isComposing = false;
  bool _showIcebreakerSuggestion = false;
  bool _isReplying = false;
  bool _showEmojiPicker = false;
  FocusNode _messageFocusNode = FocusNode();
  // Map<String, VideoPlayerController> _videoControllers = {};
  ChatMessage? _replyToMessage;
  // late MediaHandler _mediaHandler;
  late ChatProvider provider;
  bool get _selectionMode => provider.selectedMessages.isNotEmpty;
  int _lastMessageCount = 0;
  bool _isFirstLoad = true;
  bool _isFetchingOlder = false;
  String? _firstUnreadId;
  final GlobalKey _firstUnreadKey = GlobalKey();

  // final _supabase = Supabase.instance.client;

  @override
  void initState() {
    super.initState();

    provider = context.read<ChatProvider>();
    _scrollController.addListener(_onScroll);

    Future.microtask(() async {
      await provider.loadMessages(widget.chatRoom.id);

      if (!mounted) return;

      _firstUnreadId = provider.firstUnreadMessageId(widget.chatRoom.id);
      provider.enterRoom(widget.chatRoom.id);

      // Single post-frame positioning with zero stutter animation
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted && _isFirstLoad) {
          _isFirstLoad = false;
          _scrollToInitialPosition();
        }
      });
    });

    _messageFocusNode.addListener(_onFocusChange);
  }

  void _onScroll() {
    if (!_scrollController.hasClients || _isFetchingOlder) return;
    // In a reversed ListView, scrolling UP toward older messages increases pixels
    if (_scrollController.position.pixels >=
            _scrollController.position.maxScrollExtent - 120 &&
        provider.hasMoreMessages(widget.chatRoom.id)) {
      _loadOlderMessagesKeepingPosition();
    }
  }

  Future<void> _loadOlderMessagesKeepingPosition() async {
    _isFetchingOlder = true;
    // In a reversed ListView, prepending older messages preserves scroll
    // position automatically with zero jump math.
    await provider.loadOlderMessages(widget.chatRoom.id);
    _isFetchingOlder = false;
  }

  void _scrollToInitialPosition() {
    if (!_scrollController.hasClients) return;

    final msgs = provider.getMessagesForChatRoom(widget.chatRoom.id);
    if (msgs.isEmpty) return;

    if (_firstUnreadId != null) {
      final unreadIdx = msgs.indexWhere((m) => m.id == _firstUnreadId);
      if (unreadIdx != -1) {
        // Estimate offset from bottom (reversed list: 0.0 is newest)
        final maxExtent = _scrollController.position.maxScrollExtent;
        final ratioFromBottom =
            msgs.length > 1 ? 1.0 - (unreadIdx / (msgs.length - 1)) : 0.0;
        _scrollController.jumpTo(
          (maxExtent * ratioFromBottom).clamp(0.0, maxExtent),
        );

        WidgetsBinding.instance.addPostFrameCallback((_) {
          final unreadCtx = _firstUnreadKey.currentContext;
          if (unreadCtx != null && mounted) {
            Scrollable.ensureVisible(
              unreadCtx,
              alignment: 0.05,
              duration: Duration.zero,
            );
          }
        });
        return;
      }
    }

    // Reversed ListView opens at bottom (offset 0.0) naturally — no jump needed!
    _scrollController.jumpTo(0.0);
  }


  void _onFocusChange() {
    if (_messageFocusNode.hasFocus) {
      setState(() {
        _showEmojiPicker = false;
      });
      // Scroll to bottom (offset 0.0 in reversed list) when keyboard appears
      WidgetsBinding.instance.addPostFrameCallback((_) {
        _scrollToBottom();
      });
    }
  }

  void _scrollToBottom() {
    if (_scrollController.hasClients) {
      _scrollController.animateTo(
        0.0,
        duration: const Duration(milliseconds: 250),
        curve: Curves.easeOut,
      );
    }
  }

  // void _jumpToBottom() {
  //   if (_scrollController.hasClients) {
  //     _scrollController.jumpTo(0.0);
  //   }
  // }

  void _checkAndScroll(int currentCount) {
    if (!_isFirstLoad && currentCount > _lastMessageCount) {
      bool isAtBottom = true;
      if (_scrollController.hasClients) {
        // In reversed ListView, bottom is pixels <= 150
        isAtBottom = _scrollController.position.pixels <= 150;
      }

      if (!_isFetchingOlder && (isAtBottom || _messageFocusNode.hasFocus)) {
        WidgetsBinding.instance.addPostFrameCallback((_) {
          _scrollToBottom();
        });
      }
    }
    _lastMessageCount = currentCount;
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();

    provider = context.read<ChatProvider>();

    // WidgetsBinding.instance.addPostFrameCallback((_) async {
    //   await provider.loadMessages(widget.chatRoom.id);

      // if (!mounted) return;

      // provider.enterRoom(widget.chatRoom.id);

    //   Future.delayed(const Duration(milliseconds: 100), () {
    //     if (mounted) _jumpToBottom();
    //   });
    // });
  }


  @override
  void deactivate() {
    provider.exitRoom();
    super.deactivate();
  }

  @override
  void dispose() {
    FocusManager.instance.primaryFocus?.unfocus();
    SystemChannels.textInput.invokeMethod('TextInput.hide');
    _messageFocusNode.dispose();
    _messageController.dispose();
    super.dispose();
  }



  @override
  Widget build(BuildContext context) {
    final isDarkMode = Theme.of(context).brightness == Brightness.dark;
    final chatProvider = Provider.of<ChatProvider>(context);
    final messages = chatProvider.getMessagesForChatRoom(widget.chatRoom.id);
    final rooms = context.watch<ChatProvider>().chatRooms;
    final room = rooms.where((r) => r.id == widget.chatRoom.id).isNotEmpty
        ? rooms.firstWhere((r) => r.id == widget.chatRoom.id)
        : null;

    if (room == null) {
      // Room no longer exists → exit screen safely
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) Navigator.of(context).pop();
      });
      return const SizedBox.shrink();
    }

    _checkAndScroll(messages.length);

    return Scaffold(
      backgroundColor: isDarkMode
          ? AppColors.backgroundDark
          : Colors.grey.shade50,
      appBar: _selectionMode
          ? AppBar(
              backgroundColor: isDarkMode ? Colors.grey.shade900 : AppColors.primary,
              leading: IconButton(
                icon: Icon(Icons.close),
                onPressed: () => chatProvider.clearSelection(),
              ),
              title: Text('${chatProvider.selectedMessages.length} selected'),
              actions: [
                IconButton(
                  icon: Icon(
                    Icons.delete_outline,
                    color: chatProvider.isOnline ? null : Colors.grey.shade400,
                  ),
                  onPressed: chatProvider.isOnline ? _showDeleteOptions : null,
                ),
              ],
            )
          : AppBar(
              backgroundColor: isDarkMode ? Colors.grey.shade900 : Colors.white,
              elevation: 0,
              leading: IconButton(
                onPressed: () => Navigator.pop(context),
                icon: Icon(
                  Icons.arrow_back_ios,
                  color: isDarkMode ? Colors.white : Colors.grey.shade800,
                  size: 20,
                ),
              ),

              title: InkWell(
                onTap: () => _viewMatchProfile(fromMenu: false),
                borderRadius: BorderRadius.circular(12),
                child: Padding(
                  padding: const EdgeInsets.symmetric(vertical: 4),
                  child: Row(
                    children: [
                      Stack(
                        children: [
                          ClipRRect(
                            borderRadius: BorderRadius.circular(18),
                            child: SizedBox(
                              width: 36,
                              height: 36,
                              child: CachedNetworkImage(
                                imageUrl: widget.chatRoom.matchImage,
                                fit: BoxFit.cover,
                                memCacheWidth: 120,
                                memCacheHeight: 120,
                                errorWidget: (_, __, ___) =>
                                    const Icon(Icons.person, size: 20),
                              ),
                            ),
                          ),
                          if (room.isMatchOnline)
                            Positioned(
                              bottom: 0,
                              right: 0,
                              child: Container(
                                width: 12,
                                height: 12,
                                decoration: BoxDecoration(
                                  color: Colors.green,
                                  shape: BoxShape.circle,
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

                      const SizedBox(width: 12),
                      Flexible(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            const SizedBox(height: 2),
                            Text(
                              widget.chatRoom.matchName,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                color: isDarkMode
                                    ? Colors.white
                                    : AppColors.textPrimaryLight,
                                fontSize: 16,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                            Text(
                              room.isMatchOnline ? 'Online' : 'Offline',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                color: room.isMatchOnline
                                    ? Colors.green
                                    : (isDarkMode
                                        ? Colors.grey.shade400
                                        : Colors.grey.shade600),
                                fontSize: 12,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              actions: [
                IconButton(
                  onPressed: () {
                    // show options menu
                    showModalBottomSheet(
                      context: context,
                      backgroundColor: isDarkMode
                          ? isDarkMode
                                ? Colors.grey.shade900
                                : Colors.white
                          : Colors.grey.shade300,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.vertical(
                          top: Radius.circular(20),
                        ),
                      ),
                      builder: (context) => Container(
                        padding: EdgeInsets.all(16),
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            ListTile(
                              leading: Icon(
                                Icons.person,
                                color: isDarkMode
                                    ? Colors.white
                                    : Colors.grey.shade800,
                              ),
                              title: Text(
                                'View Profile',
                                style: TextStyle(
                                  color: isDarkMode
                                      ? Colors.white
                                      : Colors.grey.shade800,
                                ),
                              ),
                              onTap: _viewMatchProfile,
                            ),
                            ListTile(
                              leading: Icon(
                                Icons.block,
                                color: Colors.red.shade400,
                              ),
                              title: Text(
                                'Block User',
                                style: TextStyle(color: Colors.red.shade400),
                              ),
                              onTap: _blockUser,
                            ),
                            ListTile(
                              leading: Icon(
                                Icons.report,
                                color: Colors.orange.shade400,
                              ),
                              title: Text(
                                'Report User',
                                style: TextStyle(color: Colors.orange.shade400),
                              ),
                              onTap: () async {
                                // close bottomsheet first
                                Navigator.pop(context);

                                // get the current theme
                                final bgColor = isDarkMode
                                    ? Colors.grey.shade900
                                    : Colors.white;
                                final textColor = isDarkMode
                                    ? Colors.white
                                    : Colors.black87;

                                //show reason selection dialog with enhanced UI
                                final String? reason = await showDialog<String>(
                                  context: context,
                                  builder: (context) => Dialog(
                                    backgroundColor: bgColor,
                                    shape: RoundedRectangleBorder(
                                      borderRadius: BorderRadius.circular(15),
                                    ),
                                    child: Padding(
                                      padding: EdgeInsets.all(16.0),
                                      child: Column(
                                        mainAxisSize: MainAxisSize.min,
                                        crossAxisAlignment:
                                            CrossAxisAlignment.start,
                                        children: [
                                          Row(
                                            mainAxisAlignment:
                                                MainAxisAlignment.center,
                                            children: [
                                              Icon(
                                                Icons.report_problem,
                                                color: Colors.orange.shade600,
                                                size: 28,
                                              ),
                                              const SizedBox(width: 10),
                                              Text(
                                                'Report ${widget.chatRoom.matchName}',
                                                style: TextStyle(
                                                  fontSize: 18,
                                                  fontWeight: FontWeight.bold,
                                                  color: textColor,
                                                ),
                                              ),
                                            ],
                                          ),
                                          const SizedBox(height: 16),
                                          Text(
                                            'Why are you reporting this user?',
                                            style: TextStyle(
                                              color: isDarkMode
                                                  ? Colors.grey.shade300
                                                  : Colors.grey.shade700,
                                              fontWeight: FontWeight.w600,
                                            ),
                                          ),
                                          const SizedBox(height: 16),
                                          _buildReasonOption(
                                            context,
                                            isDarkMode,
                                            'Inappropriate content',
                                            Icons.image_not_supported,
                                          ),
                                          _buildReasonOption(
                                            context,
                                            isDarkMode,
                                            'Harassment',
                                            Icons.face,
                                          ),
                                          _buildReasonOption(
                                            context,
                                            isDarkMode,
                                            'Fake profile',
                                            Icons.person_off,
                                          ),
                                          _buildReasonOption(
                                            context,
                                            isDarkMode,
                                            'Spam',
                                            Icons.mark_chat_unread,
                                          ),
                                          _buildReasonOption(
                                            context,
                                            isDarkMode,
                                            'Other',
                                            Icons.more_horiz,
                                          ),
                                          const SizedBox(height: 8),
                                          Align(
                                            alignment: Alignment.centerRight,
                                            child: TextButton(
                                              onPressed: () =>
                                                  Navigator.pop(context),
                                              child: Text(
                                                'Cancel',
                                                style: TextStyle(
                                                  color: isDarkMode
                                                      ? Colors.grey.shade300
                                                      : Colors.grey.shade700,
                                                ),
                                              ),
                                            ),
                                          ),
                                        ],
                                      ),
                                    ),
                                  ),
                                );

                                if (reason != null) {
                                  // show enhanced loading indicator
                                  _reportUser(reason);
                                }
                              },
                            ),
                            // ListTile(
                            //   leading: Icon(Icons.file_upload),
                            //   title: Text('File'),
                            //   onTap: () {
                            //     Navigator.pop(context);
                            //   },
                            // ),
                          ],
                        ),
                      ),
                    );
                  },
                  icon: Icon(
                    Icons.more_vert,
                    color: isDarkMode ? Colors.white : Colors.grey.shade800,
                  ),
                ),
              ],
            ),
      body: Column(
        children: [
          // Messages List
          Expanded(
            child: chatProvider.isLoading
                ? Center(child: CircularProgressIndicator())
                : messages.isEmpty
                ? Center(
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Icon(
                          Icons.chat_bubble_outline,
                          size: 60,
                          color: isDarkMode
                              ? Colors.grey.shade700
                              : Colors.grey.shade400,
                        ),
                        const SizedBox(height: 16),
                        Text(
                          'No messages yet',
                          textAlign: TextAlign.center,
                          style: TextStyle(
                            fontSize: 16,
                            color: isDarkMode
                                ? Colors.grey.shade400
                                : Colors.grey.shade700,
                          ),
                        ),
                        const SizedBox(height: 8),
                        Text(
                          'Say hi to ${widget.chatRoom.matchName}!',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          textAlign: TextAlign.center,
                          style: TextStyle(
                            fontSize: 14,
                            color: isDarkMode
                                ? Colors.grey.shade500
                                : Colors.grey.shade600,
                          ),
                        ),
                      ],
                    ),
                  )
                : ListView.builder(
                    controller: _scrollController,
                    reverse: true,
                    padding: EdgeInsets.symmetric(vertical: 20, horizontal: 16),
                    itemCount: messages.length +
                        (chatProvider.isLoadingOlder(widget.chatRoom.id)
                            ? 1
                            : 0),
                    itemBuilder: (context, index) {
                      final showingLoader =
                          chatProvider.isLoadingOlder(widget.chatRoom.id);
                      // In reversed list, oldest item (loader) sits at the last index
                      if (showingLoader && index == messages.length) {
                        return const Padding(
                          padding: EdgeInsets.symmetric(vertical: 12),
                          child: Center(
                            child: SizedBox(
                              width: 22,
                              height: 22,
                              child: CircularProgressIndicator(strokeWidth: 2),
                            ),
                          ),
                        );
                      }

                      final msgIndex = messages.length - 1 - index;
                      final message = messages[msgIndex];
                      final isMe =
                          message.senderId == chatProvider.currentUserId;
                      final showDate =
                          msgIndex == 0 ||
                          !_isSameDay(
                            messages[msgIndex - 1].timestamp.toLocal(),
                            message.timestamp.toLocal(),
                          );
                      final isFirstUnread =
                          _firstUnreadId != null && message.id == _firstUnreadId;

                      return Column(
                        key: isFirstUnread ? _firstUnreadKey : null,
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          if (showDate)
                            Padding(
                              padding: EdgeInsets.symmetric(vertical: 16),
                              child: Center(
                                child: Container(
                                  padding: EdgeInsets.symmetric(
                                    vertical: 6,
                                    horizontal: 12,
                                  ),
                                  decoration: BoxDecoration(
                                    color: isDarkMode
                                        ? Colors.grey.shade800
                                        : Colors.grey.shade200,
                                    borderRadius: BorderRadius.circular(12),
                                  ),
                                  child: Text(
                                    _formatMessageDate(
                                      message.timestamp.toLocal(),
                                    ),
                                    style: TextStyle(
                                      color: isDarkMode
                                          ? Colors.grey.shade300
                                          : Colors.grey.shade700,
                                      fontSize: 12,
                                    ),
                                  ),
                                ),
                              ),
                            ),
                          if (isFirstUnread)
                            Padding(
                              padding: const EdgeInsets.symmetric(vertical: 8),
                              child: Center(
                                child: Container(
                                  padding: const EdgeInsets.symmetric(
                                    vertical: 4,
                                    horizontal: 12,
                                  ),
                                  decoration: BoxDecoration(
                                    color: AppColors.primary
                                        .withValues(alpha: 0.14),
                                    borderRadius: BorderRadius.circular(12),
                                  ),
                                  child: const Text(
                                    'Unread messages',
                                    style: TextStyle(
                                      color: AppColors.primary,
                                      fontSize: 12,
                                      fontWeight: FontWeight.w600,
                                    ),
                                  ),
                                ),
                              ),
                            ),
                          _buildMessageItem(message, isMe, isDarkMode),
                        ],
                      );
                    },
                  ),
          ),

          //Icebreaker Suggestion
          if (_showIcebreakerSuggestion)
            Padding(
              padding: EdgeInsets.symmetric(horizontal: 16, vertical: 8),
              child: IcebreakerSuggestionWidget(
                matchId: widget.chatRoom.matchId,
                onSendIcebreaker: (question) {
                  if (chatProvider.isOnline) {
                    _handleSubmitted(question);
                  }
                  setState(() {
                    _showIcebreakerSuggestion = false;
                  });
                },
              ),
            ),

          // reply preview
          _buildReplyPreview(),
          // message input
          Container(
            decoration: BoxDecoration(
              color: isDarkMode ? Colors.grey.shade900 : Colors.white,
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withValues(alpha: 0.05),
                  blurRadius: 5,
                  offset: Offset(0, -1),
                ),
              ],
            ),
            padding: const EdgeInsets.fromLTRB(8, 4, 8, 8),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                // Action toolbar above input field
                Row(
                  children: [
                    // Emoji button
                    IconButton(
                      onPressed: _toggleEmojiPicker,
                      tooltip: 'Emojis',
                      visualDensity: VisualDensity.compact,
                      icon: Icon(
                        _showEmojiPicker
                            ? Icons.keyboard
                            : Icons.emoji_emotions_outlined,
                        color: AppColors.primary,
                      ),
                    ),

                    // Stickers & GIFs button
                    IconButton(
                      onPressed: _openStickerGifPicker,
                      tooltip: 'Stickers & GIFs',
                      visualDensity: VisualDensity.compact,
                      icon: const Icon(
                        Icons.gif_box_outlined,
                        color: AppColors.primary,
                      ),
                    ),

                    // Icebreaker suggestion button
                    IconButton(
                      onPressed: chatProvider.isOnline
                          ? _toggleIcebreakerSuggestion
                          : null,
                      tooltip: 'Get Icebreaker Suggestions',
                      visualDensity: VisualDensity.compact,
                      icon: Icon(
                        Icons.lightbulb_outline,
                        color: !chatProvider.isOnline
                            ? Colors.grey.shade400
                            : (_showIcebreakerSuggestion
                                  ? AppColors.primary
                                  : Colors.grey),
                      ),
                    ),

                    // Attachment button (images & videos)
                    IconButton(
                      onPressed:
                          chatProvider.isOnline ? _openAttachmentSheet : null,
                      tooltip: 'Send photo or video',
                      visualDensity: VisualDensity.compact,
                      icon: const Icon(Icons.attach_file),
                      color: AppColors.primary,
                    ),

                    const Spacer(),

                    // Mini-games button
                    IconButton(
                      onPressed:
                          chatProvider.isOnline ? _openGamesPicker : null,
                      tooltip: 'Mini-Games',
                      visualDensity: VisualDensity.compact,
                      icon: const Icon(
                        Icons.sports_esports_rounded,
                        color: AppColors.primary,
                      ),
                    ),
                  ],
                ),

                const SizedBox(height: 2),

                // Input field & send button
                Row(
                  children: [
                    Expanded(
                      child: TextField(
                        autofocus: false,
                        controller: _messageController,
                        focusNode: _messageFocusNode,
                        maxLines: null,
                        textInputAction: TextInputAction.newline,
                        keyboardType: TextInputType.multiline,
                        decoration: InputDecoration(
                          hintText: chatProvider.isOnline
                              ? 'Type a message...'
                              : 'Offline - Sending disabled',
                          hintStyle: TextStyle(
                            color: chatProvider.isOnline
                                ? Colors.grey
                                : Colors.grey.shade400,
                            fontSize: 14,
                          ),
                          border: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(20.0),
                            borderSide: BorderSide.none,
                          ),
                          filled: true,
                          fillColor: isDarkMode
                              ? Colors.grey.shade800
                              : Colors.grey.shade200,
                          contentPadding: const EdgeInsets.symmetric(
                            horizontal: 16,
                            vertical: 8,
                          ),
                        ),
                        onChanged: (text) {
                          setState(() {
                            _isComposing = text.isNotEmpty;
                          });
                        },
                      ),
                    ),

                    // Send button
                    IconButton(
                      onPressed: (_isComposing && chatProvider.isOnline)
                          ? _sendMessage
                          : null,
                      color: (_isComposing && chatProvider.isOnline)
                          ? AppColors.primary
                          : Colors.grey.shade400,
                      icon: const Icon(Icons.send),
                    ),
                  ],
                ),
              ],
            ),
          ),

          // emoji picker
          if (_showEmojiPicker) _buildEmojiPicker(),
        ],
      ),
    );
  }

  void _toggleIcebreakerSuggestion() {
    setState(() {
      _showIcebreakerSuggestion = !_showIcebreakerSuggestion;
    });
  }

  // void _showAttachmentOptions() {
  //   showAttachmentOptions(
  //     context: context,
  //     onImageSelected: (source) => _pickImage(source),
  //     onVideoGallerySelected: _pickVideo,
  //     onVideoCameraSelected: _captureVideo,
  //     onEmojiSelected: _toggleEmojiPicker,
  //   );
  // }

  // Future<void> _pickImage(ImageSource source) async {
  //   await _mediaHandler.pickImage(context, source);
  // }

  // Future<void> _pickVideo() async {
  //   await _mediaHandler.pickVideo();
  // }

  // Future<void> _captureVideo() async {
  //   await _mediaHandler.captureVideo();
  // }

  void _toggleEmojiPicker() {
    setState(() {
      _showEmojiPicker = !_showEmojiPicker;
      if (_showEmojiPicker) {
        _messageFocusNode.unfocus();
      } else {
        Future.delayed(const Duration(milliseconds: 50), () {
          if (mounted) _messageFocusNode.requestFocus();
        });
      }
    });
  }

  void _blockUser() async {
    if(!context.mounted) return;
    // close bottom sheet
    Navigator.pop(context);

    // get the current theme
    final isDarkMode = Theme.of(context).brightness == Brightness.dark;
    final bgColor = isDarkMode ? Colors.grey.shade900 : Colors.white;
    final textColor = isDarkMode ? Colors.white : Colors.black87;

    // show confirmation dialog with enhanced UI
    final bool confirm =
        await showDialog(
          context: context,
          builder: (context) => AlertDialog(
            backgroundColor: bgColor,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(15),
            ),
            icon: Icon(Icons.block, color: Colors.red, size: 40),
            title: Text(
              'Block ${widget.chatRoom.matchName}',
              style: TextStyle(color: textColor, fontWeight: FontWeight.bold),
            ),
            content: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'When you block someone:',
                  style: TextStyle(
                    color: textColor,
                    fontWeight: FontWeight.w500,
                  ),
                ),
                const SizedBox(height: 12),
                _buildBlockInfoRow(
                  isDarkMode,
                  Icons.block,
                  'They can\'t message you anymore',
                ),
                const SizedBox(height: 8),
                _buildBlockInfoRow(
                  isDarkMode,
                  Icons.person_off,
                  'Your chat will be removed from your inbox',
                ),
                const SizedBox(height: 8),
                _buildBlockInfoRow(
                  isDarkMode,
                  Icons.visibility_off,
                  'They won\'t be notified that you blocked them',
                ),
              ],
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(context, false),
                child: Text(
                  'Cancel',
                  style: TextStyle(
                    color: isDarkMode
                        ? Colors.grey.shade300
                        : Colors.grey.shade700,
                  ),
                ),
              ),

              ElevatedButton(
                onPressed: () => Navigator.pop(context, true),
                style: ElevatedButton.styleFrom(
                  backgroundColor: Colors.red,
                  foregroundColor: Colors.white,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(8),
                  ),
                ),
                child: Text('Block'),
              ),
            ],
          ),
        ) ??
        false;

    if (confirm) {
      // use a separate method to handle the blocking process
      _processBlockUser();
    }
  }

  void _processBlockUser() async {
    if(!context.mounted) return;
    final isDarkMode = Theme.of(context).brightness == Brightness.dark;
    final textColor = isDarkMode ? Colors.white : Colors.black87;

    // show enhanced loading indicator
    BuildContext? dialogContext;
    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (BuildContext context) {
        dialogContext = context;
        return Material(
          type: MaterialType.transparency,
          child: Center(
            child: Container(
              width: 200,
              padding: EdgeInsets.symmetric(vertical: 24, horizontal: 24),
              decoration: BoxDecoration(
                color: isDarkMode ? Colors.grey.shade900 : Colors.white,
                borderRadius: BorderRadius.circular(16),
                boxShadow: [
                  BoxShadow(
                    color: Colors.black.withValues(alpha: 0.12),
                    blurRadius: 15,
                    spreadRadius: 1,
                  ),
                ],
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Container(
                    padding: EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: Colors.red.withValues(alpha: 0.1),
                      shape: BoxShape.circle,
                    ),
                    child: SizedBox(
                      width: 32,
                      height: 32,
                      child: CircularProgressIndicator(
                        strokeWidth: 3,
                        valueColor: AlwaysStoppedAnimation<Color>(Colors.red),
                      ),
                    ),
                  ),
                  const SizedBox(width: 20),
                  Material(
                    color: Colors.transparent,
                    child: Text(
                      'Blocking user...',
                      style: TextStyle(
                        color: textColor,
                        fontSize: 16,
                        fontWeight: FontWeight.w500,
                        decoration: TextDecoration.none,
                      ),
                    ),
                  ),
                  const SizedBox(height: 8),
                  Material(
                    color: Colors.transparent,
                    child: Text(
                      'This may take a moment',
                      style: TextStyle(
                        color: isDarkMode
                            ? Colors.grey.shade400
                            : Colors.grey.shade600,
                        fontSize: 13,
                        decoration: TextDecoration.none,
                      ),
                      textAlign: TextAlign.center,
                    ),
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );
    try {
      //call provider method to block user
      await Provider.of<ChatProvider>(
        context,
        listen: false,
      ).blockUser(widget.chatRoom.matchId);

      //close loading dialog if its's still showing
      if (dialogContext != null && mounted) {
        Navigator.pop(dialogContext!);
      }

      //show success message with enhanced UI
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Row(
              children: [
                Icon(Icons.check_circle, color: Colors.white),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    '${widget.chatRoom.matchName} has been blocked',
                    style: TextStyle(fontWeight: FontWeight.w500),
                  ),
                ),
              ],
            ),
            backgroundColor: Colors.green.shade600,
            behavior: SnackBarBehavior.floating,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(10),
            ),
            margin: EdgeInsets.all(10),
            duration: Duration(seconds: 3),
          ),
        );

        //navigate back to chat list after successful block
        Future.delayed(Duration(milliseconds: 500), () {
          if (mounted) {
            Navigator.pushNamedAndRemoveUntil(
              context,
              RouteNames.messages,
              (route) => false,
            );
          }
        });
      }
    } catch (e) {
      //close loading dialog if its's still showing
      if (dialogContext != null && mounted) {
        Navigator.pop(dialogContext!);
      }

      //show error message with enhanced UI
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Row(
              children: [
                Icon(Icons.error, color: Colors.white),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    'Failed to block user: $e',
                    style: TextStyle(fontWeight: FontWeight.w500),
                  ),
                ),
              ],
            ),
            backgroundColor: Colors.red.shade600,
            behavior: SnackBarBehavior.floating,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(10),
            ),
            margin: EdgeInsets.all(10),
            duration: Duration(seconds: 4),
          ),
        );
      }
    }
  }

  Widget _buildBlockInfoRow(bool isDarkMode, IconData icon, String text) {
    return Row(
      children: [
        Icon(
          icon,
          size: 16,
          color: isDarkMode ? Colors.grey.shade400 : Colors.grey.shade700,
        ),
        const SizedBox(width: 8),
        Expanded(
          child: Text(
            text,
            style: TextStyle(
              color: isDarkMode ? Colors.grey.shade300 : Colors.grey.shade800,
              fontSize: 13,
            ),
          ),
        ),
      ],
    );
  }

  final ImagePicker _chatMediaPicker = ImagePicker();

  void _openAttachmentSheet() {
    FocusScope.of(context).unfocus();
    setState(() => _showEmojiPicker = false);

    showAttachmentOptions(
      context: context,
      onImageSelected: (source) => _pickAndSendChatImage(source),
      onVideoGallerySelected: () => _pickAndSendChatVideo(ImageSource.gallery),
      onVideoCameraSelected: () => _pickAndSendChatVideo(ImageSource.camera),
      onEmojiSelected: _toggleEmojiPicker,
    );
  }

  Future<void> _pickAndSendChatImage(ImageSource source) async {
    try {
      final picked = await _chatMediaPicker.pickImage(
        source: source,
        imageQuality: 70,
        maxWidth: 1080,
      );
      if (picked == null || !mounted) return;

      final uid = Supabase.instance.client.auth.currentUser?.id;
      if (uid == null) return;

      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Uploading image...'),
          duration: Duration(seconds: 2),
        ),
      );

      final url = await SupabaseStorageService.uploadChatMedia(
        file: File(picked.path),
        uid: uid,
        roomId: widget.chatRoom.id,
      );

      if (!mounted) return;
      await context.read<ChatProvider>().sendMessage(
            widget.chatRoom.id,
            'Photo',
            mediaUrl: url,
            messageType: MessageType.image,
            replyTo: _replyToMessage,
          );
      setState(() => _replyToMessage = null);
      _scrollToBottom();
    } catch (e, st) {
      debugPrint('ChatScreen._pickAndSendChatImage error: $e\n$st');
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Could not send image. Please try again.')),
      );
    }
  }

  Future<void> _pickAndSendChatVideo(ImageSource source) async {
    try {
      final picked = await _chatMediaPicker.pickVideo(
        source: source,
        maxDuration: const Duration(seconds: 60),
      );
      if (picked == null || !mounted) return;

      final file = File(picked.path);
      final sizeMb = (await file.length()) / (1024 * 1024);
      if (sizeMb > 10) {
        if (!mounted) return;
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Video must be under 10 MB.'),
          ),
        );
        return;
      }

      final uid = Supabase.instance.client.auth.currentUser?.id;
      if (uid == null) return;

      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Uploading video...'),
          duration: Duration(seconds: 3),
        ),
      );

      final url = await SupabaseStorageService.uploadChatMedia(
        file: file,
        uid: uid,
        roomId: widget.chatRoom.id,
      );

      if (!mounted) return;
      await context.read<ChatProvider>().sendMessage(
            widget.chatRoom.id,
            'Video',
            mediaUrl: url,
            messageType: MessageType.video,
            replyTo: _replyToMessage,
          );
      setState(() => _replyToMessage = null);
      _scrollToBottom();
    } catch (e, st) {
      debugPrint('ChatScreen._pickAndSendChatVideo error: $e\n$st');
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Could not send video. Please try again.')),
      );
    }
  }

  void _openStickerGifPicker() {
    FocusScope.of(context).unfocus();
    setState(() => _showEmojiPicker = false);

    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => StickerGifPickerSheet(
        onStickerSelected: (sticker) {
          _handleSubmitted(sticker);
        },
        onGifSelected: (gifUrl) {
          context.read<ChatProvider>().sendMessage(
                widget.chatRoom.id,
                'GIF',
                mediaUrl: gifUrl,
                messageType: MessageType.image,
                replyTo: _replyToMessage,
              );
          setState(() => _replyToMessage = null);
          _scrollToBottom();
        },
      ),
    );
  }

  void _viewMatchProfile({bool fromMenu = true}) async {
    // Close options bottom sheet only when triggered from menu
    if (fromMenu) {
      Navigator.of(context).pop();
    }

    final profileProvider = Provider.of<MatchingProvider>(
      context,
      listen: false,
    );

    // show loading dialog
    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (context) => Center(child: CircularProgressIndicator()),
    );

    final profile = await profileProvider.fetchProfileById(
      widget.chatRoom.matchId,
    );

    // close loading dialog
    if (context.mounted) {
      Navigator.of(context).pop();
    }

    Navigator.pushNamed(context, RouteNames.matchDetails, arguments: {
      'match': profile,
      'fromChatRoom': true,
      'roomId': widget.chatRoom.id,
    });
  }

  void _reportUser(String reason) async {
    if(!context.mounted) return;
    final isDarkMode = Theme.of(context).brightness == Brightness.dark;
    final textColor = isDarkMode ? Colors.white : Colors.black87;

    // show loading indicator
    BuildContext? dialogContext;
    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (BuildContext context) {
        dialogContext = context;
        return Material(
          type: MaterialType.transparency,
          child: Center(
            child: Container(
              width: 200,
              padding: EdgeInsets.symmetric(vertical: 24, horizontal: 34),
              decoration: BoxDecoration(
                color: isDarkMode ? Colors.grey.shade900 : Colors.white,
                borderRadius: BorderRadius.circular(16),
                boxShadow: [
                  BoxShadow(
                    color: Colors.black.withValues(alpha: 0.12),
                    blurRadius: 15,
                    spreadRadius: 1,
                  ),
                ],
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Container(
                    padding: EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: Colors.orange.withValues(alpha: 0.1),
                      shape: BoxShape.circle,
                    ),
                    child: SizedBox(
                      width: 32,
                      height: 32,
                      child: CircularProgressIndicator(
                        valueColor: AlwaysStoppedAnimation<Color>(
                          Colors.orange,
                        ),
                        strokeWidth: 3,
                      ),
                    ),
                  ),
                  const SizedBox(height: 20),
                  Material(
                    color: Colors.transparent,
                    child: Text(
                      'Submitting report....',
                      style: TextStyle(
                        color: textColor,
                        fontWeight: FontWeight.w600,
                        fontSize: 16,
                        decoration: TextDecoration.none,
                      ),
                    ),
                  ),
                  const SizedBox(height: 8),
                  Material(
                    color: Colors.transparent,
                    child: Text(
                      'This may take a moment',
                      style: TextStyle(
                        color: isDarkMode
                            ? Colors.grey.shade400
                            : Colors.grey.shade600,
                        fontSize: 13,
                        decoration: TextDecoration.none,
                      ),
                      textAlign: TextAlign.center,
                    ),
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );

    try {
      // call provider method to report user
      await Provider.of<ChatProvider>(
        context,
        listen: false,
      ).reportUser(widget.chatRoom.id, reason);

      // close loading indicator
      if (dialogContext != null && mounted) {
        Navigator.pop(dialogContext!);
      }

      //show success message with enhaced ui
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Row(
            children: [
              Icon(Icons.check_circle, color: Colors.white),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Thankyou for your report',
                      style: TextStyle(fontWeight: FontWeight.w500),
                    ),
                    SizedBox(height: 2),
                    Text(
                      'Our team will review it shortly',
                      style: TextStyle(fontSize: 12),
                    ),
                  ],
                ),
              ),
            ],
          ),
          backgroundColor: Colors.green.shade600,
          behavior: SnackBarBehavior.floating,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(10),
          ),
          margin: EdgeInsets.all(10),
          duration: Duration(seconds: 3),
        ),
      );
    } catch (e) {
      // close loading indicator if it's still showing
      if (dialogContext != null && mounted) {
        Navigator.pop(dialogContext!);
      }

      // show error message with enhanced ui
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Row(
            children: [
              Icon(Icons.error, color: Colors.white),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  'Failed to submit report: $e',
                  style: TextStyle(fontWeight: FontWeight.w500),
                ),
              ),
            ],
          ),
          backgroundColor: Colors.red.shade600,
          behavior: SnackBarBehavior.floating,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(10),
          ),
          margin: EdgeInsets.all(10),
          duration: Duration(seconds: 4),
        ),
      );
    }
  }

  Widget _buildReasonOption(
    BuildContext context,
    bool isDarkMode,
    String reason,
    IconData icon,
  ) {
    return InkWell(
      onTap: () => Navigator.pop(context, reason),
      borderRadius: BorderRadius.circular(8),
      child: Padding(
        padding: EdgeInsets.symmetric(vertical: 10, horizontal: 4),
        child: Row(
          children: [
            Icon(
              icon,
              color: isDarkMode
                  ? Colors.orange.shade300
                  : Colors.orange.shade600,
              size: 18,
            ),
            const SizedBox(width: 12),
            Text(
              reason,
              style: TextStyle(
                color: isDarkMode ? Colors.white : Colors.black87,
                fontWeight: FontWeight.w400,
              ),
            ),
          ],
        ),
      ),
    );
  }

  void _sendMessage() {
    final content = _messageController.text.trim();
    if (content.isEmpty) return;

    _messageController.clear();

    setState(() {
      _isComposing = false;
    });

    if (_isReplying && _replyToMessage != null) {
      //send as reply
      Provider.of<ChatProvider>(
        context,
        listen: false,
      ).sendReplyMessage(widget.chatRoom.id, content, _replyToMessage!);

      //reset reply state
      setState(() {
        _isReplying = false;
        _replyToMessage = null;
      });
    } else {
      //send as normal message
      Provider.of<ChatProvider>(
        context,
        listen: false,
      ).sendMessage(widget.chatRoom.id, content);
    }

    //scroll to bottom after sending
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _scrollToBottom();
    });
  }

  void _onEmojiSelected(Emoji emoji) {
    final text = _messageController.text;
    final textSelection = _messageController.selection;
    final newText = text.replaceRange(
      textSelection.start,
      textSelection.end,
      emoji.emoji,
    );

    final newSelection = TextSelection.collapsed(
      offset: textSelection.start + emoji.emoji.length,
    );

    setState(() {
      _messageController.text = newText;
      _messageController.selection = newSelection;
      _isComposing = _messageController.text.isNotEmpty;
    });
  }

  Widget _buildEmojiPicker() {
    final isDarkMode = Theme.of(context).brightness == Brightness.dark;
    return SizedBox(
      height: 300,
      child: EmojiPicker(
        onBackspacePressed: _closeEmojiPicker,
        onEmojiSelected: (category, emoji) {
          _onEmojiSelected(emoji);
        },
        config: Config(
          emojiViewConfig: EmojiViewConfig(
            columns: 7,
            emojiSizeMax: 32,
            verticalSpacing: 0,
            horizontalSpacing: 0,
            gridPadding: EdgeInsets.zero,
            backgroundColor: isDarkMode ? Colors.black : Colors.white,
          ),
          categoryViewConfig: CategoryViewConfig(
            indicatorColor: AppColors.primary,
            initCategory: Category.RECENT,
            backgroundColor: isDarkMode ? Colors.black : Colors.white,
            iconColor: Colors.grey,
            iconColorSelected: AppColors.primary,
            tabIndicatorAnimDuration: kTabScrollDuration,
            categoryIcons: CategoryIcons(),
          ),
          bottomActionBarConfig: BottomActionBarConfig(
            backgroundColor: isDarkMode ? Colors.black : Colors.white,
            buttonColor: AppColors.primary,
          ),
          skinToneConfig: SkinToneConfig(
            dialogBackgroundColor: isDarkMode ? Colors.black : Colors.white,
            indicatorColor: Colors.grey,
          ),
          searchViewConfig: SearchViewConfig(
            backgroundColor: isDarkMode ? Colors.black : Colors.white,
            buttonIconColor: AppColors.primary,
          ),
        ),
      ),
    );
  }

  void _closeEmojiPicker() {
    setState(() {
      _showEmojiPicker = false;
    });
  }

  Widget _buildReplyPreview() {
    if (!_isReplying || _replyToMessage == null) {
      return SizedBox.shrink();
    }

    final isDarkMode = Theme.of(context).brightness == Brightness.dark;
    final isMyMessage =
        _replyToMessage!.senderId ==
        Provider.of<ChatProvider>(context, listen: false).currentUserId;

    return Container(
      padding: EdgeInsets.symmetric(vertical: 8, horizontal: 16),
      decoration: BoxDecoration(
        color: isDarkMode ? Colors.grey.shade800 : Colors.grey.shade200,
        border: Border(left: BorderSide(color: AppColors.primary, width: 4)),
      ),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  isMyMessage ? 'You' : widget.chatRoom.matchName,
                  style: TextStyle(
                    fontWeight: FontWeight.bold,
                    color: isMyMessage
                        ? AppColors.primary
                        : Colors.grey.shade700,
                    fontSize: 12,
                  ),
                ),
                const SizedBox(height: 4),
                if (_replyToMessage!.messageType == MessageType.text)
                  Text(
                    _replyToMessage!.content,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      color: isDarkMode
                          ? Colors.grey.shade300
                          : Colors.grey.shade700,
                      fontSize: 14,
                    ),
                  ),
                if (_replyToMessage!.messageType == MessageType.image)
                  Row(
                    children: [
                      Icon(Icons.image, size: 16, color: Colors.grey.shade600),
                      const SizedBox(width: 4),
                      Text(
                        'Photo',
                        style: TextStyle(
                          color: isDarkMode
                              ? Colors.grey.shade300
                              : Colors.grey.shade700,
                        ),
                      ),
                    ],
                  ),
                if (_replyToMessage!.messageType == MessageType.video)
                  Row(
                    children: [
                      Icon(
                        Icons.videocam,
                        size: 16,
                        color: Colors.grey.shade600,
                      ),
                      const SizedBox(width: 4),
                      Text(
                        'Video',
                        style: TextStyle(
                          color: isDarkMode
                              ? Colors.grey.shade300
                              : Colors.grey.shade700,
                        ),
                      ),
                    ],
                  ),
              ],
            ),
          ),
          IconButton(
            onPressed: _cancelReply,
            icon: Icon(Icons.close),
            color: isDarkMode ? Colors.grey.shade400 : Colors.grey.shade700,
            iconSize: 20,
          ), //IconButton
        ],
      ), //Row
    );
  }

  void _cancelReply() {
    setState(() {
      _replyToMessage = null;
      _isReplying = false;
    });
  }

  void _showReplyUI(ChatMessage message) {
    setState(() {
      _replyToMessage = message;
      _isReplying = true;
    });

    // Focus the text field
    // FocusScope.of(context).requestFocus(FocusNode);
    FocusScope.of(context).requestFocus(_messageFocusNode);
    FocusScope.of(context).requestFocus();
  }

  void _handleSubmitted(String text) {
    if (text.trim().isEmpty) {
      return;
    }

    _messageController.clear();
    setState(() {
      _isComposing = false;
    });
    //send message
    Provider.of<ChatProvider>(
      context,
      listen: false,
    ).sendMessage(widget.chatRoom.id, text);

    //scroll to bottom after sending
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _scrollToBottom();
    });
  }

  Widget _buildMessageItem(ChatMessage message, bool isMe, bool isDarkMode) {
    final chatProvider = Provider.of<ChatProvider>(context);
    final isSelected = chatProvider.selectedMessages.contains(message.id);

    // Mini-game messages: render a single evolving invite shell per inviteId
    // and hide follow-up accept/decline/move control messages.
    final gameEvent = GameEvent.tryParse(message.content);
    if (gameEvent != null) {
      if (gameEvent.action != GameAction.invite) {
        return const SizedBox.shrink();
      }
      final roomMessages = chatProvider.getMessagesForChatRoom(
        widget.chatRoom.id,
      );
      final allEvents = roomMessages
          .map((m) => GameEvent.tryParse(m.content))
          .whereType<GameEvent>()
          .toList();
      final envelope = GameRegistry.resolveEnvelope(
        invite: gameEvent,
        allEvents: allEvents,
        userA: widget.chatRoom.userId,
        userB: widget.chatRoom.matchId,
      );

      // Auto-reveal Two Truths & a Lie hash once match has submitted a guess
      if (gameEvent.gameType == GameType.twoTruthsAndALie &&
          envelope.status == InviteStatus.accepted) {
        _maybeAutoRevealTwoTruths(envelope);
      }

      return Padding(
        padding: const EdgeInsets.symmetric(vertical: 6, horizontal: 16),
        child: Row(
          mainAxisAlignment:
              isMe ? MainAxisAlignment.end : MainAxisAlignment.start,
          crossAxisAlignment: CrossAxisAlignment.end,
          children: [
            if (!isMe) _buildAvatar(isDarkMode),
            if (!isMe) const SizedBox(width: 8),
            Flexible(
              child: GameInviteShell(
                envelope: envelope,
                currentUserId: widget.chatRoom.userId,
                matchId: widget.chatRoom.matchId,
                matchName: widget.chatRoom.matchName.trim().split(' ').first,
                isDarkMode: isDarkMode,
                onAccept: () => _sendGameEvent(
                  gameEvent,
                  GameAction.accept,
                ),
                onDecline: () => _sendGameEvent(
                  gameEvent,
                  GameAction.decline,
                ),
                onInviteAgain: () => _sendGameInvite(
                  GameRegistry.byType(gameEvent.gameType),
                  includeSpicy: gameEvent.includeSpicy,
                ),
                onSendMove: (data) => _sendGameEvent(
                  gameEvent,
                  GameAction.move,
                  data: data,
                ),
              ),
            ),
          ],
        ),
      );
    }

    return Padding(
      padding: EdgeInsets.symmetric(vertical: 4, horizontal: 16),
      child: Row(
        mainAxisAlignment: isMe
            ? MainAxisAlignment.end
            : MainAxisAlignment.start,
        crossAxisAlignment: CrossAxisAlignment.end,
        children: [
          if (!isMe) _buildAvatar(isDarkMode),
          const SizedBox(width: 8),
          Flexible(
            child: Dismissible(
              key: ValueKey(message.id),
              direction: DismissDirection.startToEnd,
              confirmDismiss: (_) async {
                _showReplyUI(message);
                return false;
              },
              background: Container(
                alignment: Alignment.centerLeft,
                padding: EdgeInsets.only(left: 20),
                child: Icon(Icons.reply, color: Colors.grey),
              ),
              child: GestureDetector(
                onLongPress: () {
                  chatProvider.toggleSelection(message.id);
                },
                onTap: () {
                  if (_selectionMode) {
                    chatProvider.toggleSelection(message.id);
                  }
                },
                child: Container(
                  decoration: BoxDecoration(
                    color: isSelected
                        ? Colors.blue.withValues(alpha: 0.15)
                        : Colors.transparent,
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Column(
                    crossAxisAlignment: isMe
                        ? CrossAxisAlignment.end
                        : CrossAxisAlignment.start,
                    children: [
                      if (message.replyToId != null)
                        _buildReplyContent(message, isMe, isDarkMode),

                      if (message.messageType == MessageType.image &&
                          message.mediaUrl != null &&
                          message.mediaUrl!.startsWith('http'))
                        _buildGifMessage(message, isDarkMode)
                      else if (message.messageType == MessageType.video &&
                          message.mediaUrl != null &&
                          message.mediaUrl!.startsWith('http'))
                        _buildVideoBubble(message, isDarkMode)
                      else if (message.messageType == MessageType.text)
                        _buildTextMessage(message, isMe, isDarkMode),

                      Padding(
                        padding: EdgeInsets.only(top: 4),
                        child: isMe
                            ? _buildMessageStatus(message, isDarkMode)
                            : Text(
                                DateFormat(
                                  'h:mm a',
                                ).format(message.timestamp.toLocal()),
                                style: TextStyle(fontSize: 10),
                              ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  final Set<String> _autoRevealingInvites = {};

  void _openGamesPicker() {
    showModalBottomSheet(
      context: context,
      backgroundColor: Colors.transparent,
      isScrollControlled: true,
      builder: (_) => GamesPickerSheet(
        onSelectGame: (game, {required bool includeSpicy}) {
          _sendGameInvite(game, includeSpicy: includeSpicy);
        },
      ),
    );
  }

  void _sendGameInvite(
    MiniGameDefinition game, {
    required bool includeSpicy,
  }) {
    final inviteId =
        '${DateTime.now().microsecondsSinceEpoch}_${Random().nextInt(9999)}';
    final expiresAt = DateTime.now().add(game.inviteTtl).millisecondsSinceEpoch;

    final payload = GameEvent(
      inviteId: inviteId,
      gameType: game.type,
      action: GameAction.invite,
      senderId: widget.chatRoom.userId,
      expiresAtMs: expiresAt,
      includeSpicy: includeSpicy,
      data: game.createInviteData(includeSpicy: includeSpicy),
    );

    _handleSubmitted(payload.encode());
  }

  void _sendGameEvent(
    GameEvent invite,
    GameAction action, {
    Map<String, dynamic> data = const {},
  }) {
    final payload = GameEvent(
      inviteId: invite.inviteId,
      gameType: invite.gameType,
      action: action,
      senderId: widget.chatRoom.userId,
      expiresAtMs: invite.expiresAtMs,
      includeSpicy: invite.includeSpicy,
      data: data,
    );

    Provider.of<ChatProvider>(
      context,
      listen: false,
    ).sendMessage(widget.chatRoom.id, payload.encode());
  }

  Future<void> _maybeAutoRevealTwoTruths(InviteEnvelope envelope) async {
    final inviteId = envelope.invite.inviteId;
    if (_autoRevealingInvites.contains(inviteId)) return;

    final state = reduceTwoTruthsState(envelope);
    final me = widget.chatRoom.userId;
    final match = widget.chatRoom.matchId;
    final mySub = state.submissions[me];
    final matchGuessed = state.guessesByUser.containsKey(match);

    if (mySub == null || mySub.hasReveal || !matchGuessed) return;

    _autoRevealingInvites.add(inviteId);
    final secret = await TwoTruthsStore.loadSecret(inviteId);
    if (secret == null || secret.revealedSent || !mounted) return;

    await TwoTruthsStore.markRevealSent(inviteId);
    if (!mounted) return;
    _sendGameEvent(
      envelope.invite,
      GameAction.move,
      data: {'lieIndex': secret.lieIndex, 'salt': secret.salt},
    );
  }

  Widget _buildGifMessage(ChatMessage message, bool isDarkMode) {
    final url = message.mediaUrl!;
    return GestureDetector(
      onTap: () {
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
      },
      child: ClipRRect(
        borderRadius: BorderRadius.circular(14),
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 220, maxHeight: 220),
          child: CachedNetworkImage(
            imageUrl: url,
            fit: BoxFit.cover,
            memCacheWidth: 440,
            placeholder: (_, __) => Container(
              width: 180,
              height: 150,
              color: isDarkMode ? Colors.grey.shade800 : Colors.grey.shade200,
              child: const Center(
                child: CircularProgressIndicator(strokeWidth: 2),
              ),
            ),
            errorWidget: (_, __, ___) => Container(
              width: 180,
              height: 120,
              color: isDarkMode ? Colors.grey.shade800 : Colors.grey.shade200,
              child: const Icon(Icons.broken_image_outlined),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildVideoBubble(ChatMessage message, bool isDarkMode) {
    return InkWell(
      borderRadius: BorderRadius.circular(14),
      onTap: () async {
        final uri = Uri.tryParse(message.mediaUrl!);
        if (uri != null) {
          await launchUrl(uri, mode: LaunchMode.externalApplication);
        }
      },
      child: Container(
        width: 220,
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: isDarkMode ? Colors.grey.shade800 : Colors.grey.shade200,
          borderRadius: BorderRadius.circular(14),
        ),
        child: Row(
          children: [
            Container(
              width: 44,
              height: 44,
              decoration: const BoxDecoration(
                color: AppColors.primary,
                shape: BoxShape.circle,
              ),
              child: const Icon(
                Icons.play_arrow_rounded,
                color: Colors.white,
                size: 28,
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Text(
                'Video message\nTap to play',
                style: TextStyle(
                  color: isDarkMode ? Colors.white : AppColors.textPrimaryLight,
                  fontSize: 13,
                  fontWeight: FontWeight.w500,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  void _showDeleteOptions() {
    showModalBottomSheet(
      context: context,
      builder: (_) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (provider.canUnsendSelected())
              ListTile(
                leading: Icon(
                  Icons.delete_forever,
                  color: provider.isOnline ? null : Colors.grey,
                ),
                title: Text(
                  "Unsend",
                  style: TextStyle(
                    color: provider.isOnline ? null : Colors.grey,
                  ),
                ),
                enabled: provider.isOnline,
                onTap: () async {
                  Navigator.pop(context);
                  await provider.unsendSelected();
                },
              ),
            ListTile(
              leading: Icon(
                Icons.delete_outline,
                color: provider.isOnline ? null : Colors.grey,
              ),
              title: Text(
                "Delete for me",
                style: TextStyle(color: provider.isOnline ? null : Colors.grey),
              ),
              enabled: provider.isOnline,
              onTap: () async {
                Navigator.pop(context);
                await provider.deleteSelectedForMe();
              },
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildMessageStatus(ChatMessage message, bool isDarkMode) {
    final statusColor = isDarkMode
        ? Colors.blue.shade400
        : Colors.grey.shade600;

    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(
          message.isRead ? Icons.done_all : Icons.done,
          size: 16,
          color: statusColor,
        ),
        const SizedBox(width: 4),
        Text(
          DateFormat('h:mm a').format(message.timestamp.toLocal()),
          style: TextStyle(color: statusColor, fontSize: 10),
        ),
      ],
    );
  }

  // Widget _buildVideoMessage(ChatMessage message, bool isMe, bool isDarkMode) {
  //   // initialize video controller if not already initialized
  //   if (!_videoControllers.containsKey(message.id)) {
  //     final controller = VideoPlayerController.file(File(message.mediaUrl!));
  //     controller.initialize().then((_) {
  //       setState(() {});
  //     });
  //     _videoControllers[message.id] = controller;
  //   }

  //   final controller = _videoControllers[message.id]!;

  //   return GestureDetector(
  //     onTap: () {
  //       //navigate to full screen video player
  //     },
  //     child: Stack(
  //       alignment: Alignment.center,
  //       children: [
  //         Container(
  //           decoration: BoxDecoration(
  //             color: isMe
  //                 ? AppColors.primary
  //                 : (isDarkMode ? Colors.grey.shade800 : Colors.grey.shade200),
  //             borderRadius: BorderRadius.circular(12),
  //           ),
  //           child: Column(
  //             crossAxisAlignment: CrossAxisAlignment.start,
  //             children: [
  //               ClipRRect(
  //                 borderRadius: BorderRadius.vertical(top: Radius.circular(12)),
  //                 child: Container(
  //                   width: MediaQuery.of(context).size.width * 0.6,
  //                   height: 300,
  //                   color: Colors.black,
  //                   child: controller.value.isInitialized
  //                       ? AspectRatio(
  //                           aspectRatio: controller.value.aspectRatio,
  //                           child: VideoPlayer(controller),
  //                         )
  //                       : Center(
  //                           child: CircularProgressIndicator(
  //                             color: Colors.white,
  //                           ),
  //                         ),
  //                 ),
  //               ),
  //               if (message.content.isNotEmpty) //only show if caption exists
  //                 Container(
  //                   width: MediaQuery.of(context).size.width * 0.6 - 20,
  //                   padding: EdgeInsets.all(10),
  //                   child: Text(
  //                     message.content,
  //                     style: TextStyle(
  //                       color: isDarkMode ? Colors.white : Colors.black87,
  //                       fontSize: 14,
  //                     ),
  //                   ),
  //                 ),
  //             ],
  //           ),
  //         ),
  //         if (controller.value.isInitialized)
  //           Container(
  //             width: 50,
  //             height: 50,
  //             decoration: BoxDecoration(
  //               color: Colors.black.withValues(alpha: 0.5),
  //               shape: BoxShape.circle,
  //             ),
  //             child: Icon(Icons.play_arrow, color: Colors.white, size: 30),
  //           ), //Container
  //       ],
  //     ), //Stack
  //   ); //GestureDetector
  // }

  // Widget _buildImageMessage(ChatMessage message, bool isMe, bool isDarkMode) {
  //   return GestureDetector(
  //     onTap: () {
  //       // show full screen image viewer
  //     },
  //     child: Container(
  //       padding: EdgeInsets.all(4),
  //       decoration: BoxDecoration(
  //         color: isMe
  //             ? AppColors.primary
  //             : (isDarkMode ? Colors.grey.shade800 : Colors.grey.shade200),
  //         borderRadius: BorderRadius.circular(12),
  //       ),
  //       child: Column(
  //         crossAxisAlignment: CrossAxisAlignment.start,
  //         children: [
  //           ClipRRect(
  //             borderRadius: BorderRadius.vertical(top: Radius.circular(12)),
  //             child: Image.file(
  //               File(message.mediaUrl!),
  //               width: MediaQuery.of(context).size.width * 0.6,
  //               height: 200,
  //               fit: BoxFit.cover,
  //             ),
  //           ),
  //           if (message.content.isNotEmpty) //only show if captaion exists
  //             Container(
  //               width: MediaQuery.of(context).size.width * 0.6 - 20,
  //               padding: EdgeInsets.all(10),
  //               child: Text(
  //                 message.content,
  //                 style: TextStyle(
  //                   color: isDarkMode ? Colors.white : Colors.black87,
  //                   fontSize: 14,
  //                 ),
  //               ),
  //             ),
  //         ],
  //       ),
  //     ),
  //   ); //Container
  // }

  Widget _buildTextMessage(ChatMessage message, bool isMe, bool isDarkMode) {
    return Container(
      padding: EdgeInsets.symmetric(vertical: 10, horizontal: 16),
      decoration: BoxDecoration(
        color: isMe
            ? AppColors.primary
            : (isDarkMode ? Colors.grey.shade800 : Colors.grey.shade200),
        borderRadius: BorderRadius.circular(18).copyWith(
          bottomLeft: isMe ? null : Radius.circular(0),
          bottomRight: isMe ? Radius.circular(0) : null,
        ),
      ),
      child: Text(
        message.content,
        style: TextStyle(
          color: isMe
              ? Colors.white
              : (isDarkMode ? Colors.white : Colors.black),
          fontSize: 14,
        ),
      ),
    );
  }

  Widget _buildReplyContent(ChatMessage message, bool isMe, bool isDarkMode) {
    if (message.replyToId == null) return SizedBox.shrink();

    final isReplyToMe =
        message.replyToSenderId ==
        Provider.of<ChatProvider>(context, listen: false).currentUserId;

    return GestureDetector(
      onTap: () {
        // scroll to the original message
        _scrollToMessage(message.replyToId!);
      },
      child: Container(
        margin: EdgeInsets.only(bottom: 4),
        padding: EdgeInsets.symmetric(vertical: 8, horizontal: 12),
        decoration: BoxDecoration(
          color: isDarkMode
              ? Colors.grey.shade800.withValues(alpha: 0.5)
              : Colors.grey.shade200.withValues(alpha: 0.7),
          borderRadius: BorderRadius.circular(8),
          border: Border(left: BorderSide(color: AppColors.primary, width: 2)),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(
                  Icons.replay,
                  size: 14,
                  color: isReplyToMe
                      ? AppColors.primary
                      : (isDarkMode
                            ? Colors.grey.shade400
                            : Colors.grey.shade600),
                ), //Icon
                const SizedBox(width: 4),
                Text(
                  isReplyToMe ? 'You' : widget.chatRoom.matchName,
                  style: TextStyle(
                    color: isReplyToMe
                        ? AppColors.primary
                        : (isDarkMode
                              ? Colors.grey.shade300
                              : Colors.grey.shade700),
                    fontSize: 12,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 2),
            Text(
              message.replyToContent ?? '',
              style: TextStyle(
                color: isDarkMode ? Colors.grey.shade400 : Colors.grey.shade700,
                fontSize: 14,
              ),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
          ],
        ),
      ),
    );
  }

  void _scrollToMessage(String messageId) {
    final messages = Provider.of<ChatProvider>(
      context,
      listen: false,
    ).getMessagesForChatRoom(widget.chatRoom.id);
    final index = messages.indexWhere((msg) => msg.id == messageId);
    if (index != -1) {
      final itemHeight = 70.0;
      final position = index * itemHeight;

      _scrollController.animateTo(
        position,
        duration: Duration(milliseconds: 300),
        curve: Curves.easeOut,
      );
    }
  }

  Widget _buildAvatar(bool isDarkMode) {
    return ClipRRect(
      borderRadius: BorderRadius.circular(12),
      child: SizedBox(
        width: 32,
        height: 32,
        child: CachedNetworkImage(
          imageUrl: widget.chatRoom.matchImage,
          fit: BoxFit.cover,
          memCacheWidth: 120,
          memCacheHeight: 120,
          errorWidget: (_, __, ___) => const Icon(Icons.person, size: 18),
        ),
      ), //SizedBox
    ); //ClipRRect
  }

  String _formatMessageDate(DateTime date) {
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final yesterday = DateTime(now.year, now.month, now.day - 1);
    final messageDate = DateTime(date.year, date.month, date.day);
    // final difference = now.difference(date);

    if (messageDate == today) {
      return 'Today';
    } else if (messageDate == yesterday) {
      return 'Yesterday';
    } else {
      return DateFormat('MMM d, yyyy').format(date);
    }
  }

  bool _isSameDay(DateTime date1, DateTime date2) {
    return date1.year == date2.year &&
        date1.month == date2.month &&
        date1.day == date2.day;
  }
}
