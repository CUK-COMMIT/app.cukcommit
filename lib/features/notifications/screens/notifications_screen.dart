import 'package:cached_network_image/cached_network_image.dart';
import 'package:cuk_commit/core/constants/color_constants.dart';
import 'package:cuk_commit/core/routes/route_names.dart';
// import 'package:cuk_commit/features/chat/models/chat_room.dart';
import 'package:cuk_commit/features/matching/providers/matching_provider.dart';
import 'package:cuk_commit/features/matching/screens/like_preview_screen.dart';
import 'package:cuk_commit/features/notifications/models/notification_model.dart';
import 'package:cuk_commit/features/notifications/providers/notification_provider.dart';
import 'package:cuk_commit/shared/layout/main_layout.dart';
import 'package:flutter/foundation.dart';
import 'package:cuk_commit/features/games/shared/game_registry.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

class NotificationsScreen extends StatefulWidget {
  const NotificationsScreen({super.key});

  @override
  State<NotificationsScreen> createState() => _NotificationsScreenState();
}

class _NotificationsScreenState extends State<NotificationsScreen> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) {
        context.read<NotificationProvider>().fetchNotifications();
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final isDarkMode = Theme.of(context).brightness == Brightness.dark;
    final provider = Provider.of<NotificationProvider>(context);
    final notifications = provider.notifications;
    final isLoading = provider.isLoading;
    final error = provider.error;

    return MainLayout(
      currentIndex: 3,
      child: Scaffold(
        appBar: AppBar(
          title: const Text('Activity'),
          backgroundColor: isDarkMode ? AppColors.backgroundDark : Colors.white,
          elevation: 0,
          titleTextStyle: TextStyle(
            color: isDarkMode ? Colors.white : AppColors.textSecondaryLight,
            fontSize: 20,
            fontWeight: FontWeight.bold,
          ),
          actions: [
            // if (provider.unreadCount > 0)
            //   TextButton(
            //     onPressed: () {
            //       provider.markAllAsRead();
            //     },
            //     child: Text(
            //       'Mark all as read',
            //       style: TextStyle(
            //         color: AppColors.primary,
            //         fontWeight: FontWeight.w500,
            //       ),
            //     ),
            //   ),
            if (provider.notifications.isNotEmpty)
              TextButton(
                onPressed: () {
                  provider.deleteAllNotification();
                },
                child: Text(
                  'Delete all',
                  style: TextStyle(
                    color: AppColors.primary,
                    fontWeight: FontWeight.w500,
                  ),
                ),
              ),
          ],
          
        ),
        body: isLoading
            ? Center(child: CircularProgressIndicator())
            : error != null
            ? Center(
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Icon(
                      Icons.error_outline,
                      size: 60,
                      color: Colors.red.shade300,
                    ),
                    const SizedBox(height: 16),
                    Text(
                      'Something went wrong',
                      style: TextStyle(
                        color: isDarkMode
                            ? Colors.grey.shade400
                            : Colors.grey.shade700,
                        fontSize: 16,
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                    const SizedBox(height: 8),
                    ElevatedButton(
                      onPressed: () => provider.fetchNotifications(),
                      child: Text('Retry'),
                    ),
                  ],
                ),
              )
            : notifications.isEmpty
            ? Center(
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Icon(
                      Icons.notifications_off_outlined,
                      size: 80,
                      color: isDarkMode
                          ? Colors.grey.shade700
                          : Colors.grey.shade400,
                    ),
                    const SizedBox(height: 16),
                    Text(
                      'No notifications yet',
                      style: TextStyle(
                        color: isDarkMode
                            ? Colors.grey.shade400
                            : Colors.grey.shade700,
                        fontSize: 18,
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                  ],
                ),
              )
            : RefreshIndicator(
                onRefresh: () => provider.fetchNotifications(),
                child: ListView.builder(
                  itemCount: notifications.length,
                  itemBuilder: (context, index) {
                    final notification = notifications[index];
                    return Dismissible(
                      key: Key(notification.id),
                      background: Container(
                        color: Colors.red,
                        alignment: Alignment.centerRight,
                        padding: EdgeInsets.only(right: 20),
                        child: const Icon(Icons.delete, color: Colors.white),
                      ),
                      direction: DismissDirection.endToStart,
                      onDismissed: (direction) {
                        provider.deleteNotification(notification.id);
                        ScaffoldMessenger.of(context).showSnackBar(
                          SnackBar(
                            content: Text(
                              'Notification deleted',
                              style: TextStyle(
                                color: isDarkMode ? Colors.white : AppColors.primary.withValues(alpha: 0.05),
                              ),
                            ),
                            // action: SnackBarAction(
                            //   label: "Undo",
                            //   onPressed: () {
                            //     // implement undo functionality if needed
                            //   },
                            // ),
                            duration: const Duration(seconds: 1),
                            showCloseIcon: true,
                            closeIconColor: isDarkMode ? Colors.white : AppColors.primary.withValues(alpha: 0.05),
                            backgroundColor: isDarkMode ? Colors.grey.shade900 : Colors.white,
                          ),
                        );
                      },
                      child: Container(
                        margin: EdgeInsets.symmetric(
                          horizontal: 16,
                          vertical: 8,
                        ),
                        decoration: BoxDecoration(
                          color: notification.isRead
                              ? (isDarkMode
                                    ? Colors.grey.shade900
                                    : Colors.white)
                              : (isDarkMode
                                    ? AppColors.primary.withValues(alpha: 0.15)
                                    : AppColors.primary.withValues(
                                        alpha: 0.05,
                                      )),
                          borderRadius: BorderRadius.circular(12),
                          boxShadow: [
                            BoxShadow(
                              color: Colors.black.withValues(alpha: 0.05),
                              spreadRadius: 1,
                              blurRadius: 10,
                              offset: const Offset(0, 5),
                            ),
                          ],
                        ),
                        child: Material(
                          color: Colors.transparent,
                          borderRadius: BorderRadius.circular(12),
                          clipBehavior: Clip.antiAlias,
                          child: ListTile(
                          contentPadding: EdgeInsets.symmetric(
                            horizontal: 16,
                            vertical: 8,
                          ),
                          leading: _getNotificationIcon(
                            notification,
                            isDarkMode,
                          ),
                          title: Text(
                            notification.title,
                            style: TextStyle(
                              color: isDarkMode
                                  ? Colors.white
                                  : AppColors.textPrimaryLight,
                              fontSize: 16,
                              fontWeight: notification.isRead
                                  ? FontWeight.normal
                                  : FontWeight.bold,
                            ),
                          ),
                          subtitle: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              const SizedBox(height: 8),
                              Text(
                                GameRegistry.previewTextForContent(
                                      notification.message,
                                    ) ??
                                    notification.message,
                                style: TextStyle(
                                  color: isDarkMode
                                      ? Colors.grey.shade400
                                      : Colors.grey.shade700,
                                  fontSize: 14,
                                  fontWeight: notification.isRead
                                      ? FontWeight.normal
                                      : FontWeight.bold,
                                ),
                              ),
                              const SizedBox(height: 8),
                              Text(
                                notification.time,
                                style: TextStyle(
                                  color: isDarkMode
                                      ? Colors.grey.shade500
                                      : Colors.grey.shade600,
                                  fontSize: 12,
                                  fontWeight: notification.isRead
                                      ? FontWeight.normal
                                      : FontWeight.bold,
                                ),
                              ),
                            ],
                          ),
                          trailing: !notification.isRead
                              ? Container(
                                  width: 12,
                                  height: 12,
                                  decoration: BoxDecoration(
                                    shape: BoxShape.circle,
                                    color: AppColors.primary,
                                  ),
                                )
                              : null,
                          onTap: () {
                            // mark as read on tap
                            try {
                              if (!notification.isRead) {
                                provider.markAsRead(notification.id);
                              }
                            } catch (e) {
                              if (kDebugMode) debugPrint("Error marking notification as read: $e");
                            }

                            // handle notificastion based on type
                            _handleNotification(context, notification);
                          },
                        ),
                        ),
                      ),
                    );
                  },
                ),
              ),
      ),
    );
  }

  void _handleNotification(BuildContext context, NotificationModel n) async {
    final provider = context.read<NotificationProvider>();

    if (!n.isRead) provider.markAsRead(n.id);

    switch (n.type) {

      case NotificationType.match:
        final userId = n.targetUserId; // REQUIRED FIELD
        if (userId == null) return;

        final match =
            await context.read<MatchingProvider>().fetchProfileById(userId);
        if (!context.mounted) return;

        Navigator.pushNamed(
          context,
          RouteNames.matchDetails,
          arguments: {
            'match': match,
            'fromChatRoom': false,
          },
        );
        break;

      case NotificationType.like:
        final likerId = n.targetUserId;
        if (likerId != null && likerId.isNotEmpty) {
          Navigator.push(
            context,
            MaterialPageRoute(
              builder: (_) => LikePreviewScreen(
                likerUserId: likerId,
                notificationId: n.id,
              ),
            ),
          );
        } else {
          Navigator.pushNamed(context, RouteNames.discover);
        }
        break;

      case NotificationType.message:
        final roomId = n.roomId; // REQUIRED FIELD
        if (roomId == null) return;

        final room = await provider.getChatRoomForNotification(n);
        if (!context.mounted) return;

        if (room != null) {
          Navigator.pushNamed(
            context,
            RouteNames.chat,
            arguments: room,
          );
        } else {
          Navigator.pushNamed(context, RouteNames.messages);
        }
        break;

      case NotificationType.system:
        _showSystemNotification(context, n);
        break;
    }
  }


  void _showSystemNotification(
    BuildContext context,
    NotificationModel notification,
  ) {
    final isDarkMode = Theme.of(context).brightness == Brightness.dark;

    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        backgroundColor: isDarkMode ? Colors.grey.shade900 : Colors.white,
        title: Text(
          notification.title,
          style: TextStyle(
            color: isDarkMode ? Colors.white : Colors.black,
            fontWeight: FontWeight.bold,
          ),
        ),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              GameRegistry.previewTextForContent(notification.message) ??
                  notification.message,
              style: TextStyle(
                color: isDarkMode ? Colors.grey.shade500 : Colors.grey.shade800,
              ),
            ),
            const SizedBox(height: 16),
            Text(
              notification.time,
              style: TextStyle(
                fontSize: 12,
                color: isDarkMode ? Colors.grey.shade500 : Colors.grey.shade800,
              ),
            ),
          ],
        ),
        actions: [
          TextButton(
            child: Text('Close', style: TextStyle(color: AppColors.primary)),
            onPressed: () => Navigator.pop(context),
          ),
        ],
      ),
    );
  }

  Widget _getNotificationIcon(NotificationModel notification, bool isDarkMode) {
    IconData iconData;
    Color iconColor;

    switch (notification.type) {
      case NotificationType.match:
        iconData = Icons.favorite;
        iconColor = Colors.red;
        break;
      case NotificationType.like:
        iconData = Icons.thumb_up;
        iconColor = Colors.blue;
        break;
      case NotificationType.message:
        iconData = Icons.chat_bubble;
        iconColor = Colors.green;
        break;
      case NotificationType.system:
        iconData = Icons.notifications;
        iconColor = Colors.amber;
        break;
    }

    if (notification.image != null) {
      return CircleAvatar(
        radius: 24,
        backgroundImage: CachedNetworkImageProvider(
          notification.image!,
          maxWidth: 200,
          maxHeight: 200,
        ),
        backgroundColor: isDarkMode
            ? Colors.grey.shade800
            : Colors.grey.shade200,
      );
    }

    return CircleAvatar(
      radius: 24,
      backgroundColor: iconColor.withValues(alpha: 0.2),
      child: Icon(iconData, color: iconColor),
    );
  }
}
