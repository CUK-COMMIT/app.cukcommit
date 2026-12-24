import 'dart:convert';

import 'package:cached_network_image/cached_network_image.dart';
import 'package:cuk_commit/core/constants/color_constants.dart';
import 'package:flutter/material.dart';
import 'package:flutter_dotenv/flutter_dotenv.dart';
import 'package:http/http.dart' as http;

/// WhatsApp-style bottom sheet picker for **Stickers** (built-in, zero storage)
/// and **GIFs** (powered by GIPHY's free API via `GIPHY_API_KEY` in `.env`,
/// sending only the GIF URL so Supabase Free Storage usage stays near zero).
class StickerGifPickerSheet extends StatefulWidget {
  final ValueChanged<String> onStickerSelected;
  final ValueChanged<String> onGifSelected;

  const StickerGifPickerSheet({
    super.key,
    required this.onStickerSelected,
    required this.onGifSelected,
  });

  @override
  State<StickerGifPickerSheet> createState() => _StickerGifPickerSheetState();
}

class _StickerGifPickerSheetState extends State<StickerGifPickerSheet> {
  final TextEditingController _searchController = TextEditingController();
  List<String> _gifUrls = [];
  bool _loadingGifs = false;
  String? _gifError;

  static const List<String> _stickers = [
    '❤️', '😍', '😘', '🥰', '😊', '😂',
    '🤣', '😎', '🤩', '🥺', '😭', '😅',
    '🔥', '✨', '💯', '🎉', '🫶', '🤝',
    '👋', '🙌', '🤗', '🤭', '😉', '😌',
    '🌹', '💐', '☕', '🍕', '🎬', '🎧',
    '🌙', '⭐', '🦋', '💖', '💕', '💜',
  ];

  String? get _giphyKey {
    final key = dotenv.env['GIPHY_API_KEY']?.trim();
    return (key != null && key.isNotEmpty) ? key : null;
  }

  @override
  void initState() {
    super.initState();
    _fetchGifs();
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  Future<void> _fetchGifs([String query = '']) async {
    final apiKey = _giphyKey;
    if (apiKey == null) {
      setState(() {
        _gifError = 'missing_key';
        _gifUrls = [];
      });
      return;
    }

    setState(() {
      _loadingGifs = true;
      _gifError = null;
    });

    try {
      final trimmed = query.trim();
      final uri = trimmed.isEmpty
          ? Uri.https('api.giphy.com', '/v1/gifs/trending', {
              'api_key': apiKey,
              'limit': '24',
              'rating': 'pg-13',
            })
          : Uri.https('api.giphy.com', '/v1/gifs/search', {
              'api_key': apiKey,
              'q': trimmed,
              'limit': '24',
              'rating': 'pg-13',
            });

      final res = await http.get(uri).timeout(const Duration(seconds: 10));
      if (res.statusCode != 200) {
        throw Exception('GIPHY status ${res.statusCode}');
      }

      final body = jsonDecode(res.body) as Map<String, dynamic>;
      final data = (body['data'] as List?) ?? [];
      final urls = data
          .map((item) {
            final images = item['images'] as Map<String, dynamic>?;
            final fixed = images?['fixed_height'] as Map<String, dynamic>?;
            final downsized =
                images?['fixed_height_small'] as Map<String, dynamic>?;
            return (downsized?['url'] ?? fixed?['url']) as String?;
          })
          .whereType<String>()
          .toList();

      if (!mounted) return;
      setState(() {
        _gifUrls = urls;
        _loadingGifs = false;
      });
    } catch (e) {
      debugPrint('StickerGifPickerSheet._fetchGifs error: $e');
      if (!mounted) return;
      setState(() {
        _loadingGifs = false;
        _gifError = 'Could not load GIFs. Please try again.';
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final isDarkMode = Theme.of(context).brightness == Brightness.dark;
    final bgColor = isDarkMode ? Colors.grey.shade900 : Colors.white;
    final textColor = isDarkMode ? Colors.white : AppColors.textPrimaryLight;

    return DefaultTabController(
      length: 2,
      child: Container(
        height: MediaQuery.of(context).size.height * 0.52,
        decoration: BoxDecoration(
          color: bgColor,
          borderRadius: const BorderRadius.vertical(top: Radius.circular(20)),
        ),
        child: SafeArea(
          top: false,
          child: Column(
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
              TabBar(
                labelColor: AppColors.primary,
                unselectedLabelColor:
                    isDarkMode ? Colors.grey.shade400 : Colors.grey.shade600,
                indicatorColor: AppColors.primary,
                tabs: const [
                  Tab(icon: Icon(Icons.sentiment_very_satisfied), text: 'Stickers'),
                  Tab(icon: Icon(Icons.gif_box_outlined), text: 'GIFs'),
                ],
              ),
              Expanded(
                child: TabBarView(
                  children: [
                    // Tab 1: Built-in Stickers (zero storage / offline ready)
                    GridView.builder(
                      padding: const EdgeInsets.all(16),
                      gridDelegate:
                          const SliverGridDelegateWithFixedCrossAxisCount(
                        crossAxisCount: 6,
                        mainAxisSpacing: 12,
                        crossAxisSpacing: 12,
                      ),
                      itemCount: _stickers.length,
                      itemBuilder: (context, index) {
                        final sticker = _stickers[index];
                        return Semantics(
                          button: true,
                          label: 'Send sticker $sticker',
                          child: InkWell(
                            borderRadius: BorderRadius.circular(12),
                            onTap: () {
                              Navigator.pop(context);
                              widget.onStickerSelected(sticker);
                            },
                            child: Center(
                              child: Text(
                                sticker,
                                style: const TextStyle(fontSize: 32),
                              ),
                            ),
                          ),
                        );
                      },
                    ),

                    // Tab 2: Live GIF Search (GIPHY Free API)
                    Column(
                      children: [
                        if (_gifError != 'missing_key')
                          Padding(
                            padding: const EdgeInsets.fromLTRB(12, 12, 12, 8),
                            child: TextField(
                              controller: _searchController,
                              textInputAction: TextInputAction.search,
                              onSubmitted: _fetchGifs,
                              style: TextStyle(color: textColor),
                              decoration: InputDecoration(
                                hintText: 'Search GIFs...',
                                prefixIcon: const Icon(Icons.search),
                                suffixIcon: IconButton(
                                  icon: const Icon(Icons.send_rounded),
                                  onPressed: () =>
                                      _fetchGifs(_searchController.text),
                                ),
                                filled: true,
                                fillColor: isDarkMode
                                    ? Colors.grey.shade800
                                    : Colors.grey.shade100,
                                contentPadding: const EdgeInsets.symmetric(
                                  horizontal: 14,
                                  vertical: 10,
                                ),
                                border: OutlineInputBorder(
                                  borderRadius: BorderRadius.circular(12),
                                  borderSide: BorderSide.none,
                                ),
                              ),
                            ),
                          ),
                        Expanded(
                          child: _buildGifBody(isDarkMode, textColor),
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
    );
  }

  Widget _buildGifBody(bool isDarkMode, Color textColor) {
    if (_gifError == 'missing_key') {
      return Padding(
        padding: const EdgeInsets.all(24),
        child: Center(
          child: Text(
            'GIF search is ready — add a free GIPHY_API_KEY to your .env '
            'file to browse and send trending GIFs (uses zero Supabase storage).',
            textAlign: TextAlign.center,
            style: TextStyle(
              color: isDarkMode ? Colors.grey.shade300 : Colors.grey.shade700,
              fontSize: 14,
              height: 1.45,
            ),
          ),
        ),
      );
    }

    if (_loadingGifs) {
      return const Center(child: CircularProgressIndicator());
    }

    if (_gifError != null) {
      return Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(_gifError!, style: TextStyle(color: textColor)),
            const SizedBox(height: 8),
            TextButton(
              onPressed: () => _fetchGifs(_searchController.text),
              child: const Text('Retry'),
            ),
          ],
        ),
      );
    }

    if (_gifUrls.isEmpty) {
      return Center(
        child: Text(
          'No GIFs found.',
          style: TextStyle(
            color: isDarkMode ? Colors.grey.shade400 : Colors.grey.shade600,
          ),
        ),
      );
    }

    return GridView.builder(
      padding: const EdgeInsets.all(10),
      gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
        crossAxisCount: 3,
        mainAxisSpacing: 8,
        crossAxisSpacing: 8,
      ),
      itemCount: _gifUrls.length,
      itemBuilder: (context, index) {
        final url = _gifUrls[index];
        return InkWell(
          borderRadius: BorderRadius.circular(10),
          onTap: () {
            Navigator.pop(context);
            widget.onGifSelected(url);
          },
          child: ClipRRect(
            borderRadius: BorderRadius.circular(10),
            child: CachedNetworkImage(
              imageUrl: url,
              fit: BoxFit.cover,
              memCacheWidth: 260,
              placeholder: (_, __) => Container(
                color: isDarkMode ? Colors.grey.shade800 : Colors.grey.shade200,
              ),
              errorWidget: (_, __, ___) => const Icon(Icons.broken_image),
            ),
          ),
        );
      },
    );
  }
}
