
// chat_list_screen.dart change part-19 1:38-4:32

import 'package:cuk_commit/core/constants/color_constants.dart';
import 'package:cuk_commit/core/routes/route_names.dart';
import 'package:cuk_commit/core/widgets/custom_button.dart';
import 'package:cuk_commit/features/chat/providers/chat_provider.dart';
import 'package:flutter/material.dart';
import 'package:cuk_commit/features/matching/models/match_result.dart';
import 'package:provider/provider.dart';

class MatchPreviewScreen extends StatelessWidget {
  final MatchResult match;
  const MatchPreviewScreen({super.key, required this.match});


  @override
  Widget build(BuildContext context) {
    final size = MediaQuery.of(context).size;
    final isDarkMode = Theme.of(context).brightness == Brightness.dark;

    return Scaffold(
      body: Container(
        decoration: BoxDecoration(
            gradient: LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: [
                    isDarkMode ? Colors.black : Colors.white,
                    isDarkMode ? Colors.grey.shade900 : Colors.grey.shade100,
                ],
                stops: [0.3, 1.0],
            ),
        ),
        child: SafeArea(child: Column(
            children: [
                //close button
                Align(
                    alignment: Alignment.topRight,
                    child: Padding(padding: EdgeInsets.only(right: 16, top: 16),
                    child: IconButton(
                        onPressed: () => Navigator.pop(context),
                        icon: Container(
                            padding: EdgeInsets.all(8),
                            decoration: BoxDecoration(
                                color: isDarkMode ? Colors.grey.shade800 : Colors.grey.shade200,
                                shape: BoxShape.circle,
                            ),
                            child: Icon(
                                Icons.close,
                                color:isDarkMode ? Colors.white : Colors.grey.shade800,
                                size: 20,
                            ),
                        ),
                    ),
                ),
            ),
            
            Expanded(
                child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                        //match text with animated heart icon
                        Row(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                                Icon(
                                    Icons.favorite,
                                    color: AppColors.primary,
                                    size: 32,
                                ),
                                const SizedBox(width: 12),
                                Text(
                                    'It\'s a Match',
                                    style: TextStyle(
                                        color: isDarkMode ? Colors.white : Colors.black,
                                        fontSize: 32,
                                        fontWeight: FontWeight.bold,
                                        letterSpacing: 0.5,
                                    ),
                                ),
                            ],
                        ),
                        const SizedBox(height: 12),
                        Text(
                            'You and ${match.name} have liked each other',
                            style: TextStyle(
                                color: isDarkMode ? Colors.grey.shade300 : Colors.grey.shade700,
                                fontSize: 16,
                                fontWeight: FontWeight.w500,
                            ),
                        ),
                        const SizedBox(height: 40),
                        // Profile images with animated container
                        Stack(
                            alignment: Alignment.center,
                            children: [
                                // Background glow
                                Container(
                                    width: size.width * 0.8,
                                    height: size.width * 0.4,
                                    decoration: BoxDecoration(
                                        shape: BoxShape.circle,
                                        gradient: RadialGradient(
                                            colors: [
                                                AppColors.primary.withValues(alpha: 0.1),
                                                Colors.transparent
                                            ],
                                            radius: 0.8,
                                        ),
                                    ),
                                ),

                                //profile images
                                Row(
                                    mainAxisAlignment: MainAxisAlignment.center,
                                    children: [
                                        Hero(
                                            tag: 'user-profile', 
                                            child: Container(
                                                width: size.width * 0.35,
                                                height: size.width * 0.35,
                                                decoration: BoxDecoration(
                                                    shape: BoxShape.circle,
                                                    border: Border.all(
                                                        color: Colors.white,
                                                        width: 3,
                                                    ),
                                                    boxShadow: [
                                                        BoxShadow(
                                                            color: AppColors.primary.withValues(alpha: 0.1),
                                                            blurRadius: 15,
                                                            spreadRadius: 5,
                                                        ),
                                                    ],
                                                    image: DecorationImage(
                                                        image: AssetImage(
                                                            'assets/images/user52.jpg'
                                                        ),
                                                        fit: BoxFit.cover,
                                                    ),
                                                ),
                                            ),
                                        ),
                                        const SizedBox(width: 20),
                                        // Match image
                                        Hero(
                                            tag: 'match-${match.id}',
                                            child: Container(
                                                width: size.width * 0.35,
                                                height: size.width * 0.35,
                                                decoration: BoxDecoration(
                                                    shape: BoxShape.circle,
                                                    border: Border.all(
                                                        color: Colors.white,
                                                        width: 3,
                                                    ),
                                                    boxShadow: [
                                                        BoxShadow(
                                                            color: AppColors.primary.withValues(alpha: 0.1),
                                                            blurRadius: 15,
                                                            spreadRadius: 5,
                                                        ),
                                                    ],
                                                    image: DecorationImage(
                                                        image: AssetImage(
                                                           match.images[0]
                                                        ),
                                                        fit: BoxFit.cover,
                                                    ),
                                                ),
                                            ),
                                        ),
                                    ],
                                ),

                                // Heart icon in the middle
                                Positioned(
                                    child: Container(
                                        padding: EdgeInsets.all(8),
                                        decoration: BoxDecoration(
                                            color: Colors.white,
                                            shape: BoxShape.circle,
                                            boxShadow: [
                                                BoxShadow(
                                                    color: Colors.black.withValues(alpha: 0.1),
                                                    blurRadius: 5,
                                                    spreadRadius: 1,
                                                ),
                                            ],
                                        ),
                                        child: Icon(
                                            Icons.favorite,
                                            color: AppColors.primary,
                                            size: 24,
                                        ),
                                    ),
                                ),
                            ],
                        ),
                        // Match details
                        const SizedBox(height: 30),
                        Text(
                            match.name,
                            style: TextStyle(
                                color: isDarkMode ? Colors.white : Colors.black,
                                fontSize: 24,
                                fontWeight: FontWeight.bold,
                            ),
                        ),
                        const SizedBox(height: 4),
                        Text(
                            '${match.year} . ${match.department}',
                            style: TextStyle(
                                color: isDarkMode ? Colors.grey.shade400 : Colors.grey.shade600,
                                fontSize: 16,
                            ),
                        ),
                        
                    ],
                ),
            ),

            //action buttons
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 24,vertical: 30),
              child: Column(
                children: [
                  CustomButton(
                    text: 'Send a Message',
                    onPressed: () => _startChat(context),
                    icon: Icons.chat_bubble_outline_rounded,
                    type: ButtonType.primary,
                    size: ButtonSize.large,
                  ),
                  const SizedBox(height: 16),
                   TextButton(
                    onPressed: () => Navigator.pop(context),
                      style: TextButton.styleFrom(
                        foregroundColor: isDarkMode ? Colors.white : Colors.black,
                        // fontSize: 16,
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(
                            Icons.swipe_right_alt,
                            color: isDarkMode ? Colors.white : Colors.black,
                            size: 20,
                          ),
                          const SizedBox(width: 8),
                          Text(
                            'Keep Swiping',
                            style: TextStyle(
                              color: isDarkMode ? Colors.white : Colors.black,
                              fontSize: 16,
                              fontWeight: FontWeight.w500,
                            ),
                          ),
                        ],
                      ),
                  ),
                ],
              ),),
            ],
        ),),
      ),
    );
  }

  void _startChat(BuildContext context) async {
    // TODO: Implement chat functionality
    final chatProvider = Provider.of<ChatProvider>(context, listen: false);

    try{
        // show loading indicator
        showDialog(
          context: context,
          barrierDismissible: false,
          builder: (context) => Center(
            child: Container(
              padding: EdgeInsets.all(20),
              decoration: BoxDecoration(
                color: Colors.white.withValues(alpha: 0.9),
                borderRadius: BorderRadius.circular(10),
              ),
              child: CircularProgressIndicator(
                color: AppColors.primary,
              ),
            ),
          ),
        );

        //Get or create chat room
        final chatRoom = await chatProvider.getOrCreateChatRoomForMatch(
            match.id,
            match.name,
            match.images[0],
            match.isOnline,
        );

        // close loading indicator
        Navigator.pop(context);
        
        // navigate to chat screen
        Navigator.pushReplacementNamed(
          context,
          RouteNames.messages, // maybe error change abhay
          arguments: chatRoom,
        );
    } catch (e){
      // close loading indicator
      Navigator.pop(context);
      
      // show error 
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          backgroundColor: Colors.red,
          behavior: SnackBarBehavior.floating,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(10),
          ),
          margin: EdgeInsets.all(10),
          content: Text('Failed to start chat: $e'),
        ),
      );
    }
  }
}