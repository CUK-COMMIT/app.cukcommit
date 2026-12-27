import 'package:cached_network_image/cached_network_image.dart';
import 'package:cuk_commit/core/constants/color_constants.dart';
import 'package:cuk_commit/core/constants/text_styles.dart';
import 'package:cuk_commit/core/routes/route_names.dart';
import 'package:cuk_commit/features/matching/models/match_result.dart';
import 'package:cuk_commit/features/matching/providers/matching_provider.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

class MatchesScreen extends StatelessWidget {
  const MatchesScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final isDarkMode = Theme.of(context).brightness == Brightness.dark;
    final matches = context.watch<MatchingProvider>().myMatches;


    return Scaffold(
      backgroundColor:
          isDarkMode ? AppColors.backgroundDark : Colors.grey.shade50,
      appBar: AppBar(
        title: const Text("All Matches"),
        centerTitle: true,
        elevation: 0,
        backgroundColor:
            isDarkMode ? AppColors.backgroundDark : Colors.grey.shade50,
      ),
      body: matches.isEmpty
          ? Center(
              child: Text(
                "No matches yet",
                style: TextStyle(
                  color: isDarkMode ? Colors.white : Colors.grey.shade800,
                  fontSize: 16,
                ),
              ),
            )
          : GridView.builder(
              padding: const EdgeInsets.all(16),
              itemCount: matches.length,
              gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                crossAxisCount: 2,
                crossAxisSpacing: 14,
                mainAxisSpacing: 14,
                childAspectRatio: 0.78,
              ),
              itemBuilder: (context, index) {
                final MatchResult match = matches[index];
                final image =
                    match.images.isNotEmpty ? match.images.first : null;

                return GestureDetector(
                  onTap: () {
                    Navigator.pushNamed(
                      context,
                      RouteNames.matchPreview,
                      arguments: match,
                    );
                  },
                  child: Container(
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(18),
                      color: isDarkMode ? Colors.grey.shade900 : Colors.white,
                      boxShadow: [
                        BoxShadow(
                          color: Colors.black.withValues(alpha: 0.05),
                          blurRadius: 10,
                          offset: const Offset(0, 3),
                        )
                      ],
                    ),
                    child: Column(
                      children: [
                        Expanded(
                          child: Stack(
                            children: [
                              ClipRRect(
                                borderRadius: const BorderRadius.vertical(
                                  top: Radius.circular(18),
                                ),
                                child: image != null
                                    ? CachedNetworkImage(
                                        imageUrl: image,
                                        width: double.infinity,
                                        fit: BoxFit.cover,
                                        memCacheWidth: 500,
                                        fadeInDuration:
                                            const Duration(milliseconds: 120),
                                        errorWidget: (_, __, ___) => Container(
                                          color: Colors.grey.shade300,
                                          child: const Icon(Icons.person,
                                              size: 40),
                                        ),
                                      )
                                    : Container(
                                        color: Colors.grey.shade300,
                                        child: const Icon(Icons.person, size: 40),
                                      ),
                              ),
                              // if (match.isOnline)
                              //   Positioned(
                              //     top: 10,
                              //     right: 10,
                              //     child: Container(
                              //       height: 12,
                              //       width: 12,
                              //       decoration: const BoxDecoration(
                              //         color: Colors.green,
                              //         shape: BoxShape.circle,
                              //       ),
                              //     ),
                              //   ),
                            ],
                          ),
                        ),
                        Padding(
                          padding: const EdgeInsets.symmetric(
                              horizontal: 12, vertical: 10),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                match.name,
                                style: AppTextStyles.bodyLargeLight.copyWith(
                                  color: isDarkMode
                                      ? Colors.white
                                      : AppColors.textPrimaryLight,
                                  fontWeight: FontWeight.w600,
                                ),
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                              ),
                              const SizedBox(height: 4),
                              Text(
                                match.program ?? "",
                                style: TextStyle(
                                  fontSize: 13,
                                  color: isDarkMode
                                      ? Colors.grey.shade400
                                      : Colors.grey.shade600,
                                ),
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                );
              },
            ),
    );
  }
}
