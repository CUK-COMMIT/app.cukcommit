import 'package:cached_network_image/cached_network_image.dart';
import 'package:cuk_commit/core/constants/color_constants.dart';
import 'package:cuk_commit/core/services/supabase_storage_service.dart';
import 'package:cuk_commit/features/confessions/models/confession.dart';
import 'package:cuk_commit/features/confessions/providers/confession_provider.dart';
import 'package:cuk_commit/features/matching/providers/matching_provider.dart';
import 'package:cuk_commit/features/matching/screens/match_details_screen.dart';
import 'package:cuk_commit/features/profile/providers/profile_provider.dart';
import 'package:cuk_commit/shared/layout/main_layout.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:timeago/timeago.dart' as timeago;

class ConfessionsScreen extends StatefulWidget {
  const ConfessionsScreen({super.key});

  @override
  State<ConfessionsScreen> createState() => _ConfessionsScreenState();
}

class _ConfessionsScreenState extends State<ConfessionsScreen>
    with SingleTickerProviderStateMixin {
  TabController? _tabController;
  final ScrollController _allScrollController = ScrollController();
  final ScrollController _myScrollController = ScrollController();

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 2, vsync: this);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      context.read<ConfessionProvider>().loadConfessions(refresh: true);
      context.read<ConfessionProvider>().loadMyConfessions(refresh: true);
    });
    _allScrollController.addListener(_onAllScroll);
    _myScrollController.addListener(_onMyScroll);
  }

  @override
  void dispose() {
    _tabController?.dispose();
    _allScrollController.dispose();
    _myScrollController.dispose();
    super.dispose();
  }

  void _onAllScroll() {
    if (_allScrollController.position.pixels >=
        _allScrollController.position.maxScrollExtent - 300) {
      context.read<ConfessionProvider>().loadConfessions();
    }
  }

  void _onMyScroll() {
    if (_myScrollController.position.pixels >=
        _myScrollController.position.maxScrollExtent - 300) {
      context.read<ConfessionProvider>().loadMyConfessions();
    }
  }

  void _openPostSheet() {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => const _PostConfessionSheet(),
    );
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final tab = _tabController;
    if (tab == null) {
      return const Scaffold(
        body: Center(child: CircularProgressIndicator(color: AppColors.primary)),
      );
    }

    return MainLayout(
      currentIndex: 2,
      child: Scaffold(
        backgroundColor:
            isDark ? AppColors.backgroundDark : AppColors.backgroundLight,
        body: NestedScrollView(
          headerSliverBuilder: (ctx, innerBoxScrolled) => [
            _buildAppBar(isDark, innerBoxScrolled, tab),
          ],
          body: TabBarView(
            controller: tab,
            children: [
              _AllConfessionsTab(scrollController: _allScrollController),
              _MyConfessionsTab(scrollController: _myScrollController),
            ],
          ),
        ),
        floatingActionButton: _buildFab(),
      ),
    );
  }

  // ─── App bar ────────────────────────────────────────────────────────────────

  SliverAppBar _buildAppBar(bool isDark, bool innerBoxScrolled, TabController tab) {
    return SliverAppBar(
      expandedHeight: 130,
      floating: false,
      pinned: true,
      backgroundColor: isDark ? AppColors.backgroundDark : Colors.white,
      elevation: innerBoxScrolled ? 2 : 0,
      flexibleSpace: FlexibleSpaceBar(
        collapseMode: CollapseMode.pin,
        background: Container(
          decoration: const BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: [AppColors.secondary, AppColors.primary],
            ),
          ),
          child: SafeArea(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(20, 16, 20, 0),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: const [
                      // Icon(Icons.lock_open_rounded, color: Colors.white, size: 24),
                      SizedBox(width: 10),
                      Text(
                        'Confessions',
                        style: TextStyle(
                          color: Colors.white,
                          fontSize: 24,
                          fontWeight: FontWeight.bold,
                          letterSpacing: 0.4,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 4),
                  // const Text(
                  //   'Share your heart — anonymous or not',
                  //   style: TextStyle(color: Colors.white70, fontSize: 12),
                  // ),
                ],
              ),
            ),
          ),
        ),
      ),
      bottom: PreferredSize(
        preferredSize: const Size.fromHeight(48),
        child: Container(
          color: isDark ? AppColors.backgroundDark : Colors.white,
          child: TabBar(
            controller: tab,
            labelColor: AppColors.primary,
            unselectedLabelColor:
                isDark ? Colors.grey.shade500 : Colors.grey.shade600,
            indicatorColor: AppColors.primary,
            indicatorWeight: 2.5,
            labelStyle: const TextStyle(
              fontWeight: FontWeight.w700,
              fontSize: 13.5,
            ),
            unselectedLabelStyle: const TextStyle(
              fontWeight: FontWeight.w500,
              fontSize: 13.5,
            ),
            tabs: const [
              Tab(text: 'All Confessions'),
              Tab(text: ' My Confessions'),
            ],
          ),
        ),
      ),
    );
  }

  // ─── FAB ────────────────────────────────────────────────────────────────────

  Widget _buildFab() {
    return FloatingActionButton.extended(
      onPressed: _openPostSheet,
      backgroundColor: AppColors.primary,
      foregroundColor: Colors.white,
      icon: const Icon(Icons.edit_rounded),
      label: const Text('Confess', style: TextStyle(fontWeight: FontWeight.w600)),
    );
  }
}

// ════════════════════════════════════════════════════════════════════════════
// Tab 1 — All Confessions
// ════════════════════════════════════════════════════════════════════════════

class _AllConfessionsTab extends StatelessWidget {
  final ScrollController scrollController;
  const _AllConfessionsTab({required this.scrollController});

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;

    return Consumer<ConfessionProvider>(
      builder: (context, provider, _) {
        if (provider.isLoading && provider.confessions.isEmpty) {
          return const Center(
            child: CircularProgressIndicator(color: AppColors.primary),
          );
        }
        if (provider.error != null && provider.confessions.isEmpty) {
          return _ErrorState(onRetry: () => provider.loadConfessions(refresh: true));
        }
        if (provider.confessions.isEmpty) {
          return _EmptyState(
            isDark: isDark,
            icon: Icons.favorite_border_rounded,
            title: 'No confessions yet',
            subtitle: 'Be the first to confess something',
          );
        }

        return RefreshIndicator(
          color: AppColors.primary,
          onRefresh: () => provider.loadConfessions(refresh: true),
          child: ListView.builder(
            controller: scrollController,
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 100),
            itemCount: provider.confessions.length + (provider.hasMore ? 1 : 0),
            itemBuilder: (ctx, i) {
              if (i == provider.confessions.length) {
                return const Padding(
                  padding: EdgeInsets.all(16),
                  child: Center(
                    child: CircularProgressIndicator(color: AppColors.primary),
                  ),
                );
              }
              return _ConfessionCard(
                confession: provider.confessions[i],
                showDeleteButton: false, // delete shown only in My tab
              );
            },
          ),
        );
      },
    );
  }
}

// ════════════════════════════════════════════════════════════════════════════
// Tab 2 — My Confessions
// ════════════════════════════════════════════════════════════════════════════

class _MyConfessionsTab extends StatelessWidget {
  final ScrollController scrollController;
  const _MyConfessionsTab({required this.scrollController});

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;

    return Consumer<ConfessionProvider>(
      builder: (context, provider, _) {
        if (provider.isLoadingMy && provider.myConfessions.isEmpty) {
          return const Center(
            child: CircularProgressIndicator(color: AppColors.primary),
          );
        }

        final mine = provider.myConfessions;

        if (mine.isEmpty && !provider.isLoadingMy) {
          return _EmptyState(
            isDark: isDark,
            icon: Icons.edit_note_rounded,
            title: 'No confessions yet',
            subtitle: 'Tap "Confess" to share something',
          );
        }

        return RefreshIndicator(
          color: AppColors.primary,
          onRefresh: () => provider.loadMyConfessions(refresh: true),
          child: ListView(
            controller: scrollController,
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 100),
            children: [
              // ─── Section header ──────────────────────────────────────────
              Container(
                margin: const EdgeInsets.only(bottom: 14),
                padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    colors: [
                      AppColors.secondary.withOpacity(isDark ? 0.25 : 0.12),
                      AppColors.primary.withOpacity(isDark ? 0.20 : 0.08),
                    ],
                  ),
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(
                    color: AppColors.primary.withOpacity(0.2),
                  ),
                ),
                child: Row(
                  children: [
                    const Icon(Icons.lock_person_rounded,
                        color: AppColors.primary, size: 18),
                    const SizedBox(width: 10),
                    Text(
                      '${mine.length} confession${mine.length == 1 ? "" : "s"} posted by you',
                      style: TextStyle(
                        fontWeight: FontWeight.w600,
                        fontSize: 13,
                        color: isDark ? Colors.white70 : AppColors.textPrimaryLight,
                      ),
                    ),
                  ],
                ),
              ),

              // ─── My confession cards ─────────────────────────────────────
              ...mine.map(
                (c) => _ConfessionCard(
                  confession: c,
                  showDeleteButton: true, // always show on My tab
                ),
              ),

              if (provider.isLoadingMy)
                const Padding(
                  padding: EdgeInsets.all(16),
                  child: Center(
                    child: CircularProgressIndicator(color: AppColors.primary),
                  ),
                ),
            ],
          ),
        );
      },
    );
  }
}

// ════════════════════════════════════════════════════════════════════════════
// Shared — Confession Card
// ════════════════════════════════════════════════════════════════════════════

class _ConfessionCard extends StatelessWidget {
  final Confession confession;

  /// When true, renders the delete icon button regardless of ownership.
  /// When false, delete button is always hidden.
  final bool showDeleteButton;

  const _ConfessionCard({
    required this.confession,
    required this.showDeleteButton,
  });

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final cardColor = isDark ? AppColors.cardDark : Colors.white;
    final textColor = isDark ? Colors.white : AppColors.textPrimaryLight;
    final subColor = isDark ? Colors.grey.shade400 : Colors.grey.shade600;

    return Container(
      margin: const EdgeInsets.only(bottom: 14),
      decoration: BoxDecoration(
        color: cardColor,
        borderRadius: BorderRadius.circular(16),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(isDark ? 0.25 : 0.06),
            blurRadius: 12,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // ─── Header ──────────────────────────────────────────────────
            Row(
              children: [
                GestureDetector(
                  onTap: () => _openProfile(context),
                  child: _buildAvatar(),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Text(
                            confession.isAnonymous
                                ? 'Anonymous'
                                : (confession.authorName ?? 'Someone'),
                            style: TextStyle(
                              fontWeight: FontWeight.w700,
                              fontSize: 14,
                              color: confession.isAnonymous
                                  ? AppColors.secondary
                                  : textColor,
                            ),
                          ),
                          if (showDeleteButton) ...[
                            const SizedBox(width: 6),
                            Container(
                              padding: const EdgeInsets.symmetric(
                                  horizontal: 7, vertical: 2),
                              decoration: BoxDecoration(
                                color: confession.isAnonymous
                                    ? AppColors.secondary.withOpacity(0.12)
                                    : AppColors.primary.withOpacity(0.10),
                                borderRadius: BorderRadius.circular(20),
                              ),
                              child: Text(
                                confession.isAnonymous ? 'Anon' : 'Public',
                                style: TextStyle(
                                  fontSize: 10,
                                  fontWeight: FontWeight.w600,
                                  color: confession.isAnonymous
                                      ? AppColors.secondary
                                      : AppColors.primary,
                                ),
                              ),
                            ),
                          ],
                        ],
                      ),
                      const SizedBox(height: 2),
                      Text(
                        timeago.format(confession.createdAt),
                        style: TextStyle(fontSize: 12, color: subColor),
                      ),
                    ],
                  ),
                ),
                // ─── Delete — only on My tab ──────────────────────────────
                if (showDeleteButton)
                  IconButton(
                    icon: Icon(Icons.delete_outline,
                        color: Colors.red.shade300, size: 20),
                    onPressed: () => _confirmDelete(context),
                    tooltip: 'Delete confession',
                    splashRadius: 20,
                  ),
              ],
            ),

            const SizedBox(height: 12),

            // ─── Content ─────────────────────────────────────────────────
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: isDark
                    ? Colors.white.withOpacity(0.04)
                    : AppColors.backgroundLight,
                borderRadius: BorderRadius.circular(10),
                border: Border.all(
                  color: isDark
                      ? Colors.white.withOpacity(0.06)
                      : Colors.grey.shade200,
                ),
              ),
              child: Text(
                confession.content,
                style: TextStyle(fontSize: 15, height: 1.55, color: textColor),
              ),
            ),

            const SizedBox(height: 12),

            // ─── Like ─────────────────────────────────────────────────────
            Row(
              mainAxisAlignment: MainAxisAlignment.end,
              children: [_LikeButton(confession: confession)],
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildAvatar() {
    if (confession.isAnonymous || confession.authorAvatarUrl == null) {
      return CircleAvatar(
        radius: 20,
        backgroundColor: AppColors.secondary.withOpacity(0.15),
        child: const Icon(
          Icons.person_outline_rounded,
          color: AppColors.secondary,
          size: 20,
        ),
      );
    }
    final url = SupabaseStorageService.publicUrl(confession.authorAvatarUrl!);
    return CircleAvatar(
      radius: 20,
      backgroundImage: CachedNetworkImageProvider(url),
    );
  }

  Future<void> _openProfile(BuildContext context) async {
    if (confession.isAnonymous || confession.userId == null) return;
    
    // Show a loading indicator
    showDialog(
      context: context, 
      barrierDismissible: false,
      builder: (ctx) => const Center(
        child: CircularProgressIndicator(color: AppColors.primary),
      ),
    );
    
    try {
      final provider = context.read<MatchingProvider>();
      final matchResult = await provider.fetchProfileById(confession.userId!);
      
      if (context.mounted) {
        Navigator.pop(context); // close loading dialog
        Navigator.push(
          context,
          MaterialPageRoute(
            builder: (_) => MatchDetailsScreen(match: matchResult),
          ),
        );
      }
    } catch (e) {
      if (context.mounted) {
        Navigator.pop(context); // close loading dialog
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Could not load profile. It may have been removed.')),
        );
      }
    }
  }

  Future<void> _confirmDelete(BuildContext context) async {
    final confirm = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Delete Confession?'),
        content: const Text('This cannot be undone.'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Cancel'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(ctx, true),
            child:
                const Text('Delete', style: TextStyle(color: Colors.red)),
          ),
        ],
      ),
    );
    if (confirm == true && context.mounted) {
      context.read<ConfessionProvider>().deleteConfession(confession.id);
    }
  }
}

// ════════════════════════════════════════════════════════════════════════════
// Like Button
// ════════════════════════════════════════════════════════════════════════════

class _LikeButton extends StatelessWidget {
  final Confession confession;
  const _LikeButton({required this.confession});

  @override
  Widget build(BuildContext context) {
    final liked = confession.likedByMe;
    return GestureDetector(
      onTap: () =>
          context.read<ConfessionProvider>().toggleLike(confession.id),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 200),
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 7),
        decoration: BoxDecoration(
          color: liked ? AppColors.primary.withOpacity(0.12) : Colors.transparent,
          borderRadius: BorderRadius.circular(20),
          border: Border.all(
            color: liked ? AppColors.primary : Colors.grey.withOpacity(0.35),
          ),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              liked ? Icons.favorite_rounded : Icons.favorite_border_rounded,
              color: liked ? AppColors.primary : Colors.grey,
              size: 16,
            ),
            const SizedBox(width: 6),
            Text(
              '${confession.likes}',
              style: TextStyle(
                color: liked ? AppColors.primary : Colors.grey,
                fontWeight: FontWeight.w600,
                fontSize: 13,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

// ════════════════════════════════════════════════════════════════════════════
// Shared empty / error states
// ════════════════════════════════════════════════════════════════════════════

class _EmptyState extends StatelessWidget {
  final bool isDark;
  final IconData icon;
  final String title;
  final String subtitle;
  const _EmptyState({
    required this.isDark,
    required this.icon,
    required this.title,
    required this.subtitle,
  });

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon,
              size: 72, color: AppColors.primary.withOpacity(0.35)),
          const SizedBox(height: 16),
          Text(
            title,
            style: TextStyle(
              fontSize: 20,
              fontWeight: FontWeight.bold,
              color: isDark ? Colors.white : Colors.black87,
            ),
          ),
          const SizedBox(height: 8),
          Text(
            subtitle,
            style: TextStyle(
              fontSize: 14,
              color: isDark ? Colors.grey.shade400 : Colors.grey.shade600,
            ),
          ),
        ],
      ),
    );
  }
}

class _ErrorState extends StatelessWidget {
  final VoidCallback onRetry;
  const _ErrorState({required this.onRetry});

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Icon(Icons.cloud_off_rounded, size: 56, color: Colors.grey),
          const SizedBox(height: 12),
          const Text(
            'Could not load confessions',
            style: TextStyle(fontSize: 16, fontWeight: FontWeight.w600),
          ),
          const SizedBox(height: 8),
          TextButton.icon(
            onPressed: onRetry,
            icon: const Icon(Icons.refresh),
            label: const Text('Retry'),
          ),
        ],
      ),
    );
  }
}

// ════════════════════════════════════════════════════════════════════════════
// Post Confession Bottom Sheet
// ════════════════════════════════════════════════════════════════════════════

class _PostConfessionSheet extends StatefulWidget {
  const _PostConfessionSheet();

  @override
  State<_PostConfessionSheet> createState() => _PostConfessionSheetState();
}

class _PostConfessionSheetState extends State<_PostConfessionSheet> {
  final _controller = TextEditingController();
  bool _isAnonymous = true;
  static const int _maxChars = 500;

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    final text = _controller.text.trim();
    if (text.isEmpty) return;

    final success = await context.read<ConfessionProvider>().postConfession(
          content: text,
          isAnonymous: _isAnonymous,
        );

    if (!mounted) return;
    Navigator.pop(context);
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(success ? 'Confession posted' : 'Failed to post. Try again.'),
        backgroundColor: success ? null : Colors.red,
        behavior: SnackBarBehavior.floating,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final sheetBg = isDark ? AppColors.cardDark : Colors.white;
    final profile = context.watch<ProfileProvider>().profileDetails;

    return Padding(
      padding: EdgeInsets.only(bottom: MediaQuery.of(context).viewInsets.bottom),
      child: Container(
        decoration: BoxDecoration(
          color: sheetBg,
          borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
        ),
        child: SafeArea(
          top: false,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(20, 14, 20, 20),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // Handle bar
                Center(
                  child: Container(
                    width: 40,
                    height: 4,
                    decoration: BoxDecoration(
                      color: Colors.grey.shade400,
                      borderRadius: BorderRadius.circular(2),
                    ),
                  ),
                ),
                const SizedBox(height: 16),

                // Title
                Row(
                  children: [
                    ShaderMask(
                      shaderCallback: (bounds) => const LinearGradient(
                        colors: [AppColors.secondary, AppColors.primary],
                      ).createShader(bounds),
                      child: const Icon(Icons.lock_open_rounded,
                          color: Colors.white, size: 22),
                    ),
                    const SizedBox(width: 8),
                    const Text(
                      'New Confession',
                      style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
                    ),
                  ],
                ),
                const SizedBox(height: 16),

                // Text field
                ValueListenableBuilder<TextEditingValue>(
                  valueListenable: _controller,
                  builder: (ctx, value, _) {
                    final remaining = _maxChars - value.text.length;
                    return Column(
                      crossAxisAlignment: CrossAxisAlignment.end,
                      children: [
                        TextField(
                          controller: _controller,
                          maxLength: _maxChars,
                          maxLines: 5,
                          style: TextStyle(
                            color: isDark ? Colors.white : Colors.black87,
                            fontSize: 15,
                            height: 1.5,
                          ),
                          decoration: InputDecoration(
                            hintText:
                                "What's on your heart? Confess your feelings...",
                            hintStyle: TextStyle(
                              color: Colors.grey.shade500,
                              fontSize: 14,
                            ),
                            counterText: '',
                            filled: true,
                            fillColor: isDark
                                ? Colors.white.withOpacity(0.06)
                                : AppColors.backgroundLight,
                            border: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(14),
                              borderSide: BorderSide(
                                color: isDark
                                    ? Colors.white12
                                    : Colors.grey.shade300,
                              ),
                            ),
                            enabledBorder: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(14),
                              borderSide: BorderSide(
                                color: isDark
                                    ? Colors.white12
                                    : Colors.grey.shade300,
                              ),
                            ),
                            focusedBorder: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(14),
                              borderSide: const BorderSide(
                                color: AppColors.primary,
                                width: 1.5,
                              ),
                            ),
                          ),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          '$remaining chars left',
                          style: TextStyle(
                            fontSize: 11,
                            color: remaining < 50
                                ? Colors.orange
                                : Colors.grey.shade500,
                          ),
                        ),
                      ],
                    );
                  },
                ),
                const SizedBox(height: 16),

                // Anonymous toggle
                Container(
                  decoration: BoxDecoration(
                    color: isDark
                        ? Colors.white.withOpacity(0.05)
                        : Colors.grey.shade50,
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(
                      color: _isAnonymous
                          ? AppColors.secondary.withOpacity(0.5)
                          : Colors.grey.shade300,
                    ),
                  ),
                  child: SwitchListTile.adaptive(
                    value: _isAnonymous,
                    onChanged: (val) => setState(() => _isAnonymous = val),
                    activeColor: AppColors.secondary,
                    title: Text(
                      _isAnonymous ? 'Posting anonymously' : 'Posting as yourself',
                      style: TextStyle(
                        fontWeight: FontWeight.w600,
                        fontSize: 14,
                        color: isDark ? Colors.white : Colors.black87,
                      ),
                    ),
                    subtitle: Text(
                      _isAnonymous
                          ? 'Your identity will be hidden'
                          : '${profile?.name ?? "Your name"} will be shown',
                      style: TextStyle(
                        fontSize: 12,
                        color: isDark
                            ? Colors.grey.shade400
                            : Colors.grey.shade600,
                      ),
                    ),
                    secondary: AnimatedSwitcher(
                      duration: const Duration(milliseconds: 300),
                      child: Icon(
                        _isAnonymous
                            ? Icons.person_off_outlined
                            : Icons.person_rounded,
                        key: ValueKey(_isAnonymous),
                        color: _isAnonymous
                            ? AppColors.secondary
                            : AppColors.primary,
                      ),
                    ),
                  ),
                ),
                const SizedBox(height: 20),

                // Submit button
                Consumer<ConfessionProvider>(
                  builder: (ctx, provider, _) => SizedBox(
                    width: double.infinity,
                    child: ElevatedButton(
                      onPressed: provider.isPosting ? null : _submit,
                      style: ElevatedButton.styleFrom(
                        backgroundColor: AppColors.primary,
                        foregroundColor: Colors.white,
                        disabledBackgroundColor:
                            AppColors.primary.withOpacity(0.5),
                        padding: const EdgeInsets.symmetric(vertical: 15),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(14),
                        ),
                      ),
                      child: provider.isPosting
                          ? const SizedBox(
                              height: 20,
                              width: 20,
                              child: CircularProgressIndicator(
                                color: Colors.white,
                                strokeWidth: 2,
                              ),
                            )
                          : const Text(
                              'Post Confession',
                              style: TextStyle(
                                fontSize: 16,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
