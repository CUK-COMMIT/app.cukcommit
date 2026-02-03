
import 'package:cuk_commit/core/constants/color_constants.dart';
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';

class AttachmentOptions extends StatelessWidget {
  final Function(ImageSource) onImageSelected;
  final VoidCallback onVideoGallerySelected;
  final VoidCallback onVideoCameraSelected;
  final VoidCallback onEmojiSelected;
  const AttachmentOptions({
    super.key, 
    required this.onImageSelected,
    required this.onVideoGallerySelected,
    required this.onVideoCameraSelected,
    required this.onEmojiSelected,
  });

  @override
  Widget build(BuildContext context) {
    final isDarkMode = Theme.of(context).brightness == Brightness.dark;
    return SafeArea(
      child: Padding(
        padding: EdgeInsets.symmetric(vertical: 20),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Row(
                mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                children: [
                  _buildAttachmentOption(
                    context: context,
                    icon: Icons.camera_alt,
                    label: 'Camera',
                    onTap: () {
                      Navigator.pop(context);
                      onImageSelected(ImageSource.camera);
                    },
                  ),
                  _buildAttachmentOption(
                    context: context,
                    icon: Icons.photo_library,
                    label: 'Gallery',
                    onTap: () {
                      Navigator.pop(context);
                      onImageSelected(ImageSource.gallery);
                    },
                  ),
                  _buildAttachmentOption(
                    context: context,
                    icon: Icons.videocam,
                    label: 'Video',
                    onTap: () {
                      Navigator.pop(context);
                      onVideoGallerySelected();
                    },
                  ),
                  _buildAttachmentOption(
                    context: context,
                    icon: Icons.video_camera_back,
                    label: 'Record Video',
                    onTap: () {
                      Navigator.pop(context);
                      onVideoCameraSelected();
                    },
                  ),
                ],
            ),
            const SizedBox(height: 20),
<<<<<<< HEAD
          ]
        ),
        // decoration: BoxDecoration(
        //   color: isDarkMode ? Colors.grey.shade900 : Colors.white,
        //   borderRadius: const BorderRadius.vertical(top: Radius.circular(20)),
        //   boxShadow: [
        //     BoxShadow(
        //       color: Colors.black.withValues(alpha: 0.1),
        //       blurRadius: 10,
        //       offset: const Offset(0, -2),
        //     ),
        //   ],
        // ),
        // child: Column(
        //   mainAxisSize: MainAxisSize.min,
        //   children: [
        //     // Header
        //     Row(
        //       mainAxisAlignment: MainAxisAlignment.spaceBetween,
        //       children: [
        //         Text(
        //           'Attach Media',
        //           style: TextStyle(
        //             fontSize: 18,
        //             fontWeight: FontWeight.bold,
        //             color: isDarkMode ? Colors.white : Colors.black,
        //           ),
        //         ),
        //         IconButton(
        //           icon: Icon(
        //             Icons.close,
        //             color: isDarkMode ? Colors.white : Colors.black,
        //           ),
        //           onPressed: () => Navigator.pop(context),
        //         ),
        //       ],
        //     ),
        //   ],
        // ),
=======
          ],
        ),
>>>>>>> bfafe5e712ae269e809a3e87232c84fcf2c4f1ce
      ),
    );
  }

  Widget _buildAttachmentOption({
    required BuildContext context,
    required IconData icon,
    required String label,
    required VoidCallback onTap,
  }) {
    final isDarkMode = Theme.of(context).brightness == Brightness.dark;

    return GestureDetector(
      onTap: onTap,
      child: Column(
        children: [
          Container(
            width: 60,
            height: 60,
            decoration: BoxDecoration(
              color: isDarkMode ? Colors.grey.shade800 : Colors.grey.shade200,
              borderRadius: BorderRadius.circular(30),
            ),
            child: Icon(
              icon,
              color: AppColors.primary,
              size: 30,
            ),
          ),
          const SizedBox(height: 8),
          Text(
            label,
            style: TextStyle(
              fontSize: 12,
              color: isDarkMode ? Colors.grey.shade300 : Colors.grey.shade700,
            ),
          ),
        ],
      ),
    );
  }
}

// helper function to show the attachment options modal
Future<void> showAttachmentOptions({
  required BuildContext context,
  required Function(ImageSource) onImageSelected,
  required VoidCallback onVideoGallerySelected,
  required VoidCallback onVideoCameraSelected,
  required VoidCallback onEmojiSelected,
}) {
  final isDarkMode = Theme.of(context).brightness == Brightness.dark;

  return showModalBottomSheet(
    context: context,
    backgroundColor: isDarkMode ? Colors.grey.shade900 : Colors.white,
    shape: RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
    ),
    builder: (context) => AttachmentOptions(
      onImageSelected: onImageSelected,
      onVideoGallerySelected: onVideoGallerySelected,
      onVideoCameraSelected: onVideoCameraSelected,
      onEmojiSelected: onEmojiSelected,
    ),
  );
}

