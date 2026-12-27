import 'package:cuk_commit/core/constants/color_constants.dart';
import 'package:cuk_commit/features/games/shared/game_registry.dart';
import 'package:cuk_commit/features/games/shared/invite_model.dart';
import 'package:flutter/material.dart';

class GamesPickerSheet extends StatefulWidget {
  final void Function(MiniGameDefinition game, {required bool includeSpicy})
      onSelectGame;

  const GamesPickerSheet({super.key, required this.onSelectGame});

  @override
  State<GamesPickerSheet> createState() => _GamesPickerSheetState();
}

class _GamesPickerSheetState extends State<GamesPickerSheet> {
  bool _includeSpicy = false;

  @override
  Widget build(BuildContext context) {
    final isDarkMode = Theme.of(context).brightness == Brightness.dark;
    final bgColor = isDarkMode ? Colors.grey.shade900 : Colors.white;
    final textColor = isDarkMode ? Colors.white : Colors.black87;
    final mutedColor =
        isDarkMode ? Colors.grey.shade400 : Colors.grey.shade600;

    return Material(
      color: bgColor,
      borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
      clipBehavior: Clip.antiAlias,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 20),
      child: SafeArea(
        top: false,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Center(
              child: Container(
                width: 40,
                height: 4,
                decoration: BoxDecoration(
                  color: Colors.grey.shade500.withValues(alpha: 0.4),
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
            ),
            const SizedBox(height: 14),
            Row(
              children: [
                const Icon(
                  Icons.sports_esports_rounded,
                  color: AppColors.primary,
                ),
                const SizedBox(width: 8),
                Text(
                  'Mini-Games',
                  style: TextStyle(
                    color: textColor,
                    fontSize: 18,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                const Spacer(),
                Text(
                  'Optional',
                  style: TextStyle(color: mutedColor, fontSize: 12),
                ),
              ],
            ),
            const SizedBox(height: 8),
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              dense: true,
              title: Text(
                'Include spicy',
                style: TextStyle(color: textColor, fontSize: 14),
              ),
              subtitle: Text(
                'Opt-in only — match must also accept',
                style: TextStyle(color: mutedColor, fontSize: 12),
              ),
              value: _includeSpicy,
              activeThumbColor: AppColors.primary,
              onChanged: (v) => setState(() => _includeSpicy = v),
            ),
            const Divider(height: 12),
            ...GameRegistry.all.map((game) {
              return ListTile(
                contentPadding: const EdgeInsets.symmetric(horizontal: 4),
                leading: CircleAvatar(
                  backgroundColor: AppColors.primary.withValues(alpha: 0.14),
                  child: Icon(game.icon, color: AppColors.primary),
                ),
                title: Text(
                  game.title,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    color: textColor,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                subtitle: Text(
                  game.subtitle,
                  style: TextStyle(color: mutedColor, fontSize: 12),
                ),
                trailing: const Icon(
                  Icons.chevron_right_rounded,
                  color: AppColors.primary,
                ),
                onTap: () {
                  Navigator.pop(context);
                  widget.onSelectGame(game, includeSpicy: _includeSpicy);
                },
              );
            }),
          ],
        ),
      ),
      ),
    );
  }
}
