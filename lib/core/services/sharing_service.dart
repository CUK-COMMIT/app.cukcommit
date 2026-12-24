import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:cuk_commit/features/matching/models/match_result.dart';
import 'package:share_plus/share_plus.dart';
import 'package:http/http.dart' as http;
import 'package:path_provider/path_provider.dart';

class SharingService {
  // Share a profile card with basic information and images
  static Future<void> shareProfile(
    BuildContext context,
    MatchResult match,
  ) async {
    final BuildContext? safeContext = context;
    final dialogContext = GlobalKey<State>();

    try {
      final text =
          '''
Check out ${match.name}'s profile!

${match.name}, ${match.year} 
${match.department}

"${match.bio}"

Interests: ${match.interests.join(', ')}
''';

      // If there are images, try to share them with the text
      if (match.images.isNotEmpty) {
        _showLoadingDialog(context, dialogContext);

        try {
          final tempDir = await getTemporaryDirectory();
          final List<XFile> files = [];

          // Limit to first 3 images to avoid overwhelming the share
          final imagesToProcess = match.images.length > 3
              ? match.images.sublist(0, 3)
              : match.images;

          for (int i = 0; i < imagesToProcess.length; i++) {
            try {
              final response = await http
                  .get(Uri.parse(imagesToProcess[i]))
                  .timeout(
                    const Duration(seconds: 5),
                    onTimeout: () {
                      throw TimeoutException('Download timed out');
                    },
                  );

              if (response.statusCode == 200 &&
                  response.bodyBytes.isNotEmpty &&
                  _isImageData(response.bodyBytes)) {
                final fileName =
                    'dating_app_${DateTime.now().millisecondsSinceEpoch}_$i.jpg';
                final file = File('${tempDir.path}/$fileName');
                await file.writeAsBytes(response.bodyBytes);
                files.add(XFile(file.path));
              }
            } catch (e) {
              // print('Failed to download image $i: $e');
            }
          }

          _dismissDialog(dialogContext);

          // Share with images if we successfully downloaded any
          if (files.isNotEmpty) {
            await Share.shareXFiles(
              files,
              text: text,
              subject: '${match.name}\'s Dating Profile',
            );
            return;
          }
        } catch (e) {
          // print('Failed to process images: $e');
          _dismissDialog(dialogContext);
        }
      }

      // Fallback to text-only sharing if no images or image download failed
      await Share.share(text, subject: '${match.name}\'s Dating Profile');
    } catch (e) {
      _dismissDialog(dialogContext);
      if (safeContext != null && safeContext.mounted) {
        _showErrorSnackBar(context, 'Failed to share profile: $e');
      }
    }
  }

  // Share a specific image from the profile
  static Future<void> shareImage(
    BuildContext context,
    String filePath,
    String text,
    String profileName,
  ) async {
    final BuildContext? safeContext = context;
    final dialogContext = GlobalKey<State>();

    try {
      _showLoadingDialog(context, dialogContext);

      try {
        final response = await http
            .get(Uri.parse(filePath))
            .timeout(
              const Duration(seconds: 10),
              onTimeout: () {
                throw TimeoutException('Image download timeout');
              },
            );

        if (response.statusCode == 200 && response.bodyBytes.isNotEmpty) {
          if (_isImageData(response.bodyBytes)) {
            final tempDir = await getTemporaryDirectory();
            final fileNmae =
                'dating_app_${DateTime.now().millisecondsSinceEpoch}.jpg';
            final file = File('${tempDir.path}/$fileNmae');

            await file.writeAsBytes(response.bodyBytes);

            _dismissDialog(dialogContext);

            await Share.shareXFiles(
              [XFile(file.path)],
              text: 'Check out $profileName\'s profile!',
              subject: '$profileName\'s Dating Profile Photo',
            );
            return;
          }
        }

        throw Exception('Invalid image data received');
      } catch (downloadError) {
        // print('Failed to download image: $downloadError');
        throw downloadError;
      }
    } catch (e) {
      // print('Error in shareImage: $e');
      _dismissDialog(dialogContext);

      if (safeContext != null && safeContext.mounted) {
        await _shareTextWithFallbackMessage(
          safeContext,
          'Check out $profileName\'s profile!',
          profileName,
        );
      }
    }
  }

  static Future<void> shareImages(
    BuildContext context,
    List<String> imageUrls,
    String profileName,
  ) async {
    final BuildContext? safeContext = context;
    final dialogContext = GlobalKey<State>();

    try {
      if (imageUrls.isEmpty) {
        _showErrorSnackBar(context, 'No images to share');
        return;
      }

      _showLoadingDialog(context, dialogContext);

      try {
        final tempDir = await getTemporaryDirectory();
        final List<XFile> files = [];

        final imagesToProcess = imageUrls.length > 5
            ? imageUrls.sublist(0, 5)
            : imageUrls;

        for (int i = 0; i < imagesToProcess.length; i++) {
          try {
            final response = await http
                .get(Uri.parse(imagesToProcess[i]))
                .timeout(
                  const Duration(seconds: 5),
                  onTimeout: () {
                    throw TimeoutException('Download timed out');
                  },
                );

            if (response.statusCode == 200 &&
                response.bodyBytes.isNotEmpty &&
                _isImageData(response.bodyBytes)) {
              final fileName =
                  'dating_app_${DateTime.now().millisecondsSinceEpoch}_$i.jpg';
              final file = File('${tempDir.path}/$fileName');
              await file.writeAsBytes(response.bodyBytes);
              files.add(XFile(file.path));
            }
          } catch (e) {
            // print('Failed to download image $i: $e');
          }
        }

        _dismissDialog(dialogContext);

        if (files.isNotEmpty) {
          await Share.shareXFiles(
            files,
            text: 'Check out ${profileName}\'s profile photos!',
            subject: '${profileName}\'s Dating Profile Photos',
          );
          return;
        } else {
          throw Exception('No valid images could be downloaded');
        }
      } catch (e) {
        // print('Failed to process images: $e');
        throw e;
      }
    } catch (e) {
      _dismissDialog(dialogContext);

      if (safeContext != null && safeContext.mounted) {
        await _shareTextWithFallbackMessage(
          safeContext,
          'Check out ${profileName}\'s profile photos!',
          profileName,
        );
      }
    }
  }

  // Check if data is actually an image and not HTML or other content
  static bool _isImageData(Uint8List bytes) {
    if (bytes.length < 12) return false;

    if (bytes[0] == 0xFF && bytes[1] == 0xD8 && bytes[2] == 0xFF) {
      return true;
    }

    if (bytes[0] == 0x89 &&
        bytes[1] == 0x50 &&
        bytes[2] == 0x4E &&
        bytes[3] == 0x47) {
      return true;
    }

    if (bytes[0] == 0x47 &&
        bytes[1] == 0x49 &&
        bytes[2] == 0x46 &&
        bytes[3] == 0x38) {
      return true;
    }

    String header = String.fromCharCodes(
      bytes.sublist(0, bytes.length > 100 ? 100 : bytes.length),
    );

    if (header.toLowerCase().contains('<!doctype html>') ||
        header.toLowerCase().contains('<html>')) {
      return false;
    }

    return true;
  }

  static Future<void> _shareTextWithFallbackMessage(
    BuildContext context,
    String originalMessage,
    String profileName,
  ) async {
    final message =
        '''
$originalMessage

(Note: This is a demo app with mock data. The image couldn't be shared because it's not a real file.)

${profileName}'s profile looks great!
''';

    await Share.share(message, subject: "${profileName}'s Dating Profile");
  }

  static void _showLoadingDialog(BuildContext context, GlobalKey dialogKey) {
    if (context.mounted) {
      showDialog(
        context: context,
        barrierDismissible: false,
        builder: (BuildContext dialogContext) {
          return Dialog(
            key: dialogKey,
            backgroundColor: Theme.of(context).brightness == Brightness.dark
                ? Colors.grey.shade900
                : Colors.white,
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 20),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  CircularProgressIndicator(
                    color: Theme.of(context).primaryColor,
                  ),
                  const SizedBox(height: 16),
                  Text(
                    'Preparing to share...',
                    style: TextStyle(
                      color: Theme.of(context).brightness == Brightness.dark
                          ? Colors.white
                          : Colors.black,
                    ),
                  ),
                ],
              ),
            ),
          );
        },
      );
    }
  }

  static void _dismissDialog(GlobalKey dialogKey) {
    try {
      if (dialogKey.currentContext != null &&
          Navigator.canPop(dialogKey.currentContext!)) {
        Navigator.pop(dialogKey.currentContext!);
      }
    } catch (e) {
      // print('Error dismissing dialog: $e');
    }
  }

  static void _showErrorSnackBar(BuildContext context, String message) {
    try {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(message),
            backgroundColor: Colors.red,
            behavior: SnackBarBehavior.floating,
            margin: const EdgeInsets.all(10),
            duration: const Duration(seconds: 3),
          ),
        );
      }
    } catch (e) {
      // print('Error showing snackbar: $e');
    }
  }
}

class TimeoutException implements Exception {
  final String message;
  TimeoutException(this.message);

  @override
  String toString() => message;
}
