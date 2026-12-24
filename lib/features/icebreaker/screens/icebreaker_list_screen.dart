
// Edit profile_screen part-20 time->1:20

import 'package:cuk_commit/core/routes/route_names.dart';
import 'package:cuk_commit/features/icebreaker/models/icebreaker.dart';
import 'package:cuk_commit/features/icebreaker/providers/icebreaker_provider.dart';
import 'package:cuk_commit/features/icebreaker/widgets/icebreaker_card.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

class IcebreakerListScreen extends StatefulWidget {
  const IcebreakerListScreen({super.key});

  @override
  State<IcebreakerListScreen> createState() => _IcebreakerListScreenState();
}

class _IcebreakerListScreenState extends State<IcebreakerListScreen> with SingleTickerProviderStateMixin{
    late TabController _tabController;

    void initState() {
      super.initState();
      _tabController = TabController(length: 2, vsync: this);
      _tabController.addListener(() {
        setState(() {}); 
      });
    }

    @override
    void dispose() {
      _tabController.dispose();
      super.dispose();
    }
  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDarkMode = theme.brightness == Brightness.dark;

    return Scaffold(
      appBar: AppBar(
        title: Text(
            'Icebreaker',
        ),
        backgroundColor: theme.appBarTheme.backgroundColor,
        foregroundColor: theme.appBarTheme.foregroundColor,
        elevation: theme.appBarTheme.elevation,
        leading: IconButton(
          icon: Icon(
            Icons.arrow_back
          ),
          onPressed: () {
            Navigator.pop(context);
          },
        ),
      ),
      body: Consumer<IcebreakerProvider>(
        builder: (context, provider, child) {
            if (provider.isLoading) {
              return Center(
                child: CircularProgressIndicator(
                    color: theme.colorScheme.primary,
                ),
              );
            }

            if (provider.error != null) {
              return Center(
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                        Text(
                            'Error loading icebreakers',
                            style: theme.textTheme.bodyLarge,
                        ),
                        const SizedBox(height: 8),
                        ElevatedButton(
                          onPressed: () {
                            provider.clearError();
                          },
                          child: Text('Retry'),
                        ),
                    ],
                ),
              );
            }   

            final answeredIcebreakers = provider.getAnsweredIcebreakers();
            final unansweredIcebreaker = provider.getUnansweredIcebreakers();

          return Column(
            children: [
              // Custom styled tabbar
              Container(
                margin: EdgeInsets.fromLTRB(16, 16,16, 8),
                height: 48,
                decoration: BoxDecoration(
                  color: isDarkMode ? Colors.grey.shade800 : Colors.grey.shade200,
                  borderRadius: BorderRadius.circular(24),
                ),
                child: Material(
                  color: Colors.transparent,
                  elevation: 0,
                  child: TabBar(
                    controller: _tabController,
                    indicator: BoxDecoration(
                      borderRadius: BorderRadius.circular(24),
                      color: theme.colorScheme.primary,
                      boxShadow:[
                        BoxShadow(
                          color: theme.colorScheme.primary.withValues(alpha: 0.3),
                          blurRadius: 8,
                          offset: Offset(0, 2),
                        ),
                      ],
                    ),
                    indicatorSize: TabBarIndicatorSize.tab,
                    indicatorWeight: 0,
                    indicatorPadding: EdgeInsets.all(2),
                    dividerColor: Colors.transparent,
                    labelColor: Colors.white,
                    unselectedLabelColor: isDarkMode ? Colors.white70 : Colors.black54,
                    labelStyle: TextStyle(
                      fontWeight: FontWeight.bold,
                      fontSize: 14,
                    ),
                    unselectedLabelStyle: TextStyle(
                      fontWeight: FontWeight.w500,
                      fontSize: 14,
                    ),
                    tabs: [
                      Tab(
                        child: Row(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Icon(
                              Icons.not_interested,
                              size: 16,
                              color: _tabController.index == 1
                                  ? (isDarkMode ? Colors.white54 : Colors.black54)
                                  : Colors.white,
                            ),
                            SizedBox(width: 6),
                            const Text('Not Answered',),
                          ],
                        ),
                      ),

                      Tab(
                        child: Row(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Icon(
                              Icons.check_circle_outline,
                              size: 16,
                              color: _tabController.index == 0
                                  ? (isDarkMode ? Colors.white54 : Colors.black54)
                                  : Colors.white,
                            ),
                            SizedBox(width: 6),
                            const Text('Answered',),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ),

              // Tab content
              Expanded(
                child: TabBarView(
                  controller: _tabController,
                  children: [
                    ///Unanswered Icebreakers
                    AnimatedOpacity(
                      opacity: _tabController.index == 0 ? 1.0 : 0.0,
                      duration: Duration(milliseconds: 250),
                      child: unansweredIcebreaker.isEmpty 
                      ? Center(
                        child: Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Icon(
                              Icons.question_mark_outlined,
                              size: 64,
                              color: isDarkMode ? Colors.grey.shade700 : Colors.grey.shade300,
                            ),
                            const SizedBox(height: 16),
                            Text(
                              'No icebreakers to answer',
                              style: theme.textTheme.bodyLarge?.copyWith(
                                color: isDarkMode ? Colors.grey.shade400 : Colors.grey.shade600,
                              ),
                            ),
                          ],
                        ),
                      ) 
                      : ListView.builder(
                        padding: EdgeInsets.all(16),
                        itemCount: unansweredIcebreaker.length,
                        itemBuilder: (context, index) {
                          final icebreaker = unansweredIcebreaker[index];
                          return IcebreakerCard( // check
                            icebreaker: icebreaker,
                            onTap: () => _navigateToIcebreakerDetail(context, icebreaker),
                            isCompact: false,
                          );
                        },
                      ),
                    ),

                    ///Answered Icebreakers
                    AnimatedOpacity(
                      opacity: _tabController.index == 1 ? 1.0 : 0.0,
                      duration: Duration(milliseconds: 250),
                      child: answeredIcebreakers.isEmpty
                      ? Center(
                        child: Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Icon(
                              Icons.check_circle_outline,
                              size: 64,
                              color: isDarkMode ? Colors.grey.shade700 : Colors.grey.shade300,
                            ),
                            const SizedBox(height: 16),
                            Text(
                              'You haven\'t answered any icebreakers yet',
                              style: theme.textTheme.bodyLarge?.copyWith(
                                color: isDarkMode ? Colors.grey.shade400 : Colors.grey.shade600,
                              ),
                            ),
                          ],
                        ),
                      )
                      : ListView.builder(
                        padding: EdgeInsets.all(16),
                        itemCount: answeredIcebreakers.length,
                        itemBuilder: (context, index) {
                          final icebreaker = answeredIcebreakers[index];
                          final answers = provider.userAnswers[icebreaker.id] ?? [];
                          return IcebreakerCard(
                            icebreaker: icebreaker,
                            answer: answers.isNotEmpty ? answers.first.answer : null,
                            onTap: () => _navigateToIcebreakerDetail(context, icebreaker),
                            // isCompact: false,
                          );
                        },
                      ),
                    ),
                  ],
                ),
              ),
            ],
          );
        },
      ),
    );
  }
  void _navigateToIcebreakerDetail(BuildContext context, Icebreaker icebreaker) {
    // navigate to icebreaker detail page
    Navigator.pushNamed(
      context,
      RouteNames.icebreakerDetail,
      arguments: icebreaker,
    );
  }
}