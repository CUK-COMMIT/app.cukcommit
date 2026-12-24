import 'package:cuk_commit/core/enums/message_type.dart';
import 'package:cuk_commit/core/routes/route_names.dart';
import 'package:flutter/material.dart';
import 'package:cuk_commit/core/constants/color_constants.dart';
import 'package:cuk_commit/features/chat/models/chat_message.dart';
import 'package:cuk_commit/features/chat/models/chat_room.dart';
import 'package:cuk_commit/features/chat/providers/chat_provider.dart';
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

  // final _supabase = Supabase.instance.client;

  @override
  void initState() {
    super.initState();

    provider = context.read<ChatProvider>();

    Future.microtask(() async {
      await provider.loadMessages(widget.chatRoom.id);

      if (!mounted) return;

      provider.enterRoom(widget.chatRoom.id);

      await Future.delayed(const Duration(milliseconds: 100));
      if (mounted) _jumpToBottom();
    });

    _messageFocusNode.addListener(_onFocusChange);
  }


  void _onFocusChange() {
    if (_messageFocusNode.hasFocus) {
      setState(() {
        _showEmojiPicker = false;
      });
      // Scroll to bottom when keyboard appears
      WidgetsBinding.instance.addPostFrameCallback((_) {
        _scrollToBottom();
      });
    }
  }

  void _scrollToBottom() {
    if (_scrollController.hasClients) {
      _scrollController.animateTo(
        _scrollController.position.maxScrollExtent,
        duration: const Duration(milliseconds: 300),
        curve: Curves.easeOut,
      );
    }
  }

  void _jumpToBottom() {
    if (_scrollController.hasClients) {
      _scrollController.jumpTo(_scrollController.position.maxScrollExtent);
    }
  }

  void _checkAndScroll(int currentCount) {
    if (currentCount > _lastMessageCount) {
      bool isAtBottom = true;
      if (_scrollController.hasClients) {
        // threshold 150 pixels for better detection
        isAtBottom =
            _scrollController.position.pixels >=
            _scrollController.position.maxScrollExtent - 150;
      }

      // If it's the very first load of messages, jump to bottom
      if (_isFirstLoad && currentCount > 0) {
        _isFirstLoad = false;
        WidgetsBinding.instance.addPostFrameCallback((_) {
          // Small delay helps to ensure all items have calculated their height (images, etc)
          Future.delayed(
            const Duration(milliseconds: 50),
            () => _jumpToBottom(),
          );
        });
      } else if (isAtBottom || _messageFocusNode.hasFocus) {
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

              title: Row(
                children: [
                  Stack(
                    children: [
                      ClipRRect(
                        borderRadius: BorderRadius.circular(18),
                        child: SizedBox(
                          width: 36,
                          height: 36,
                          child: Image.network(
                            widget.chatRoom.matchImage,
                            fit: BoxFit.cover,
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
                    padding: EdgeInsets.symmetric(vertical: 20, horizontal: 16),
                    itemCount: messages.length,
                    itemBuilder: (context, index) {
                      final message = messages[index];
                      final isMe =
                          message.senderId == chatProvider.currentUserId;
                      final showDate =
                          index == 0 ||
                          !_isSameDay(
                            messages[index - 1].timestamp.toLocal(),
                            message.timestamp.toLocal(),
                          );
                      return Column(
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
            padding: EdgeInsets.symmetric(horizontal: 8, vertical: 8),
            child: Row(
              children: [
                //Emoji button
                IconButton(
                  onPressed: _toggleEmojiPicker,
                  icon: Icon(
                    _showEmojiPicker
                        ? Icons.keyboard
                        : Icons.emoji_emotions_outlined,
                    color: AppColors.primary,
                  ),
                ),

                //icebreaker suggestion button
                IconButton(
                  onPressed: chatProvider.isOnline
                      ? _toggleIcebreakerSuggestion
                      : null,
                  tooltip: 'Get Icebreaker Suggestions',
                  icon: Icon(
                    Icons.lightbulb_outline,
                    color: !chatProvider.isOnline
                        ? Colors.grey.shade400
                        : (_showIcebreakerSuggestion
                              ? AppColors.primary
                              : Colors.grey),
                  ),
                ),

                // attachment button
                // IconButton(
                //   onPressed: _showAttachmentOptions,
                //   icon: Icon(Icons.attach_file),
                //   color: AppColors.primary,
                // ),

                //Text input field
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
                      contentPadding: EdgeInsets.symmetric(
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

                //Send button
                IconButton(
                  onPressed: (_isComposing && chatProvider.isOnline)
                      ? _sendMessage
                      : null,
                  color: (_isComposing && chatProvider.isOnline)
                      ? AppColors.primary
                      : Colors.grey.shade400,
                  icon: Icon(Icons.send),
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

  void _viewMatchProfile() async {
    // navigate to match profile
    Navigator.of(context).pop();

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

                      if (message.messageType == MessageType.text)
                        _buildTextMessage(message, isMe, isDarkMode),
                      // else if (message.messageType == MessageType.image)
                      //   _buildImageMessage(message, isMe, isDarkMode)
                      // else if (message.messageType == MessageType.video)
                      //   _buildVideoMessage(message, isMe, isDarkMode),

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
        child: Image.network(
          widget.chatRoom.matchImage,
          fit: BoxFit.cover,
        ), //image.asset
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
