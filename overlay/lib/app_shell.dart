import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'brand.dart';
import 'career_profile.dart';
import 'job_data.dart';
import 'portfolio.dart';
import 'sathi.dart';
import 'setup.dart';

class OliveAppShell extends StatefulWidget {
  const OliveAppShell({super.key, this.initialDestination = 0});

  final int initialDestination;

  @override
  State<OliveAppShell> createState() => _OliveAppShellState();
}

class _OliveAppShellState extends State<OliveAppShell> {
  late int selected;
  late final List<Widget> destinations;

  static const labels = <String>[
    'Home',
    'Discover',
    'Applications',
    'Career Tools',
    'Profile',
  ];

  static const icons = <IconData>[
    Icons.home_outlined,
    Icons.travel_explore_outlined,
    Icons.assignment_outlined,
    Icons.auto_awesome_mosaic_outlined,
    Icons.person_outline_rounded,
  ];

  static const selectedIcons = <IconData>[
    Icons.home_rounded,
    Icons.travel_explore_rounded,
    Icons.assignment_rounded,
    Icons.auto_awesome_mosaic_rounded,
    Icons.person_rounded,
  ];

  @override
  void initState() {
    super.initState();
    selected = widget.initialDestination.clamp(0, labels.length - 1);
    destinations = <Widget>[
      _HomeDestination(onDiscover: () => select(1)),
      const JobListPage(key: PageStorageKey('discover-destination')),
      const ApplicationsPage(key: PageStorageKey('applications-destination')),
      const _CareerToolsDestination(key: PageStorageKey('tools-destination')),
      const _ProfileDestination(key: PageStorageKey('profile-destination')),
    ];
    if (!store.ready) {
      store.load().then((_) {
        if (mounted) store.refresh();
      });
    }
  }

  void select(int value) {
    if (value == selected) return;
    HapticFeedback.selectionClick();
    setState(() => selected = value);
  }

  @override
  Widget build(BuildContext context) => PopScope(
        canPop: selected == 0,
        onPopInvokedWithResult: (didPop, _) {
          if (!didPop && selected != 0) select(0);
        },
        child: LayoutBuilder(
          builder: (context, constraints) {
            final showRail = constraints.maxWidth >= 840;
            final extendRail = constraints.maxWidth >= 1180;
            final content = IndexedStack(
              index: selected,
              sizing: StackFit.expand,
              children: destinations,
            );
            return Scaffold(
              body: SafeArea(
                top: false,
                child: Row(
                  children: [
                    if (showRail)
                      NavigationRail(
                        selectedIndex: selected,
                        extended: extendRail,
                        labelType: extendRail ? NavigationRailLabelType.none : NavigationRailLabelType.all,
                        onDestinationSelected: select,
                        leading: Padding(
                          padding: EdgeInsets.fromLTRB(12, MediaQuery.paddingOf(context).top + 16, 12, 22),
                          child: const OliveWordmark(width: 92),
                        ),
                        destinations: [
                          for (var i = 0; i < labels.length; i++)
                            NavigationRailDestination(
                              icon: Icon(icons[i]),
                              selectedIcon: Icon(selectedIcons[i]),
                              label: Text(labels[i]),
                            ),
                        ],
                      ),
                    Expanded(child: content),
                  ],
                ),
              ),
              bottomNavigationBar: showRail
                  ? null
                  : NavigationBar(
                      selectedIndex: selected,
                      onDestinationSelected: select,
                      destinations: [
                        for (var i = 0; i < labels.length; i++)
                          NavigationDestination(
                            icon: Icon(icons[i]),
                            selectedIcon: Icon(selectedIcons[i]),
                            label: labels[i],
                            tooltip: labels[i],
                          ),
                      ],
                    ),
            );
          },
        ),
      );
}

class _HomeDestination extends StatefulWidget {
  const _HomeDestination({required this.onDiscover});

  final VoidCallback onDiscover;

  @override
  State<_HomeDestination> createState() => _HomeDestinationState();
}

class _HomeDestinationState extends State<_HomeDestination>
    with AutomaticKeepAliveClientMixin {
  @override
  bool get wantKeepAlive => true;

  String get firstName {
    final fullName = (store.profile['Full name'] ?? '').toString().trim();
    return fullName.isEmpty ? 'there' : fullName.split(RegExp(r'\s+')).first;
  }

  @override
  Widget build(BuildContext context) {
    super.build(context);
    return AnimatedBuilder(
      animation: store,
      builder: (context, _) {
        final matching = store.jobs.where(store.matches).toList(growable: false);
        final government = matching.where((job) => job.sector == 'Government').length;
        final private = matching.length - government;
        final activeApplications = store.applied.values
            .where((status) => !const {'Selected', 'Rejected', 'Withdrawn'}.contains(status))
            .length;
        return RefreshIndicator(
          onRefresh: store.refresh,
          child: CustomScrollView(
            key: const PageStorageKey('home-scroll'),
            physics: const AlwaysScrollableScrollPhysics(),
            slivers: [
              SliverAppBar.large(
                pinned: true,
                title: const OliveWordmark(width: 102),
                actions: [
                  IconButton(
                    tooltip: 'Notifications',
                    onPressed: () => go(context, const AlertPage()),
                    icon: Badge(
                      isLabelVisible: store.alerts.isNotEmpty,
                      label: Text(store.alerts.length > 9 ? '9+' : '${store.alerts.length}'),
                      child: const Icon(Icons.notifications_none_rounded),
                    ),
                  ),
                  const SizedBox(width: 8),
                ],
              ),
              SliverPadding(
                padding: const EdgeInsets.fromLTRB(20, 4, 20, 32),
                sliver: SliverList.list(
                  children: [
                    _WelcomeHero(
                      name: firstName,
                      jobCount: matching.length,
                      onDiscover: widget.onDiscover,
                    ),
                    const SizedBox(height: 16),
                    Semantics(
                      button: true,
                      label: 'Search all government and private jobs',
                      child: SearchBar(
                        readOnly: true,
                        onTap: widget.onDiscover,
                        leading: const Icon(Icons.search_rounded),
                        hintText: 'Search roles, exams or employers',
                        trailing: const [Icon(Icons.tune_rounded)],
                      ),
                    ),
                    if (store.loading) ...[
                      const SizedBox(height: 16),
                      const LinearProgressIndicator(),
                    ],
                    if (store.error.isNotEmpty) ...[
                      const SizedBox(height: 16),
                      _InlineStatus(
                        icon: Icons.cloud_off_outlined,
                        message: store.error,
                        action: 'Retry',
                        onAction: store.refresh,
                      ),
                    ],
                    if (store.savingFailed) ...[
                      const SizedBox(height: 12),
                      _InlineStatus(
                        icon: Icons.sync_problem_outlined,
                        message: 'Recent changes are not saved on this device yet.',
                        action: 'Retry save',
                        onAction: store.update,
                      ),
                    ],
                    const SizedBox(height: 24),
                    Text('Your career at a glance', style: Theme.of(context).textTheme.headlineSmall),
                    const SizedBox(height: 12),
                    LayoutBuilder(
                      builder: (context, constraints) {
                        final width = (constraints.maxWidth - 12) / 2;
                        return Wrap(
                          spacing: 12,
                          runSpacing: 12,
                          children: [
                            _MetricCard(width: width, value: '$government', label: 'Government matches', icon: Icons.account_balance_outlined),
                            _MetricCard(width: width, value: '$private', label: 'Private matches', icon: Icons.business_center_outlined),
                            _MetricCard(width: width, value: '${store.saved.length}', label: 'Saved opportunities', icon: Icons.bookmark_outline_rounded),
                            _MetricCard(width: width, value: '$activeApplications', label: 'Active applications', icon: Icons.track_changes_outlined),
                          ],
                        );
                      },
                    ),
                    const SizedBox(height: 28),
                    _SectionTitle(title: 'Recommended for you', onSeeAll: widget.onDiscover),
                    const SizedBox(height: 12),
                    if (matching.isEmpty)
                      _EmptyState(
                        icon: Icons.radar_rounded,
                        title: 'No matching opportunities yet',
                        message: 'Refresh the sources or adjust your career preferences. Olive will not pad this feed with unrelated jobs.',
                        action: 'Edit preferences',
                        onAction: () => go(context, const CareerSetup(editing: true)),
                      )
                    else
                      for (final job in matching.take(5)) jobTile(context, job),
                    const SizedBox(height: 16),
                    _ToolkitCard(
                      onApplications: () => go(context, const ApplicationsPage()),
                      onResume: () => go(context, const ResumePage()),
                      onAts: () => go(context, const AtsPage()),
                    ),
                  ],
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}

class _WelcomeHero extends StatelessWidget {
  const _WelcomeHero({required this.name, required this.jobCount, required this.onDiscover});

  final String name;
  final int jobCount;
  final VoidCallback onDiscover;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Container(
      padding: const EdgeInsets.fromLTRB(24, 26, 24, 22),
      decoration: BoxDecoration(
        color: scheme.primaryContainer,
        borderRadius: const BorderRadius.only(
          topLeft: Radius.circular(38),
          topRight: Radius.circular(38),
          bottomLeft: Radius.circular(38),
          bottomRight: Radius.circular(14),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('HELLO, ${name.toUpperCase()}', style: Theme.of(context).textTheme.labelMedium?.copyWith(color: scheme.onPrimaryContainer, letterSpacing: 1.1)),
          const SizedBox(height: 10),
          Text('Make your next\nmove count.', style: Theme.of(context).textTheme.displaySmall?.copyWith(color: scheme.onPrimaryContainer, fontWeight: FontWeight.w800)),
          const SizedBox(height: 12),
          Text(
            jobCount == 0 ? 'Your personalized feed is ready for its next source refresh.' : '$jobCount opportunities currently match your profile and preferences.',
            style: Theme.of(context).textTheme.bodyLarge?.copyWith(color: scheme.onPrimaryContainer.withValues(alpha: .82)),
          ),
          const SizedBox(height: 20),
          FilledButton.icon(
            style: FilledButton.styleFrom(backgroundColor: scheme.onPrimaryContainer, foregroundColor: scheme.primaryContainer),
            onPressed: onDiscover,
            icon: const Icon(Icons.arrow_forward_rounded),
            label: const Text('Explore matches'),
          ),
        ],
      ),
    );
  }
}

class _MetricCard extends StatelessWidget {
  const _MetricCard({required this.width, required this.value, required this.label, required this.icon});

  final double width;
  final String value;
  final String label;
  final IconData icon;

  @override
  Widget build(BuildContext context) => SizedBox(
        width: width,
        child: Card(
          child: Padding(
            padding: const EdgeInsets.all(18),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Icon(icon, color: Theme.of(context).colorScheme.primary),
                const SizedBox(height: 14),
                Text(value, style: Theme.of(context).textTheme.headlineMedium),
                const SizedBox(height: 3),
                Text(label, style: Theme.of(context).textTheme.bodySmall),
              ],
            ),
          ),
        ),
      );
}

class _SectionTitle extends StatelessWidget {
  const _SectionTitle({required this.title, required this.onSeeAll});

  final String title;
  final VoidCallback onSeeAll;

  @override
  Widget build(BuildContext context) => Row(
        children: [
          Expanded(child: Text(title, style: Theme.of(context).textTheme.headlineSmall)),
          TextButton(onPressed: onSeeAll, child: const Text('See all')),
        ],
      );
}

class _InlineStatus extends StatelessWidget {
  const _InlineStatus({required this.icon, required this.message, required this.action, required this.onAction});

  final IconData icon;
  final String message;
  final String action;
  final VoidCallback onAction;

  @override
  Widget build(BuildContext context) => Card(
        child: ListTile(
          leading: Icon(icon),
          title: Text(message),
          trailing: TextButton(onPressed: onAction, child: Text(action)),
        ),
      );
}

class _EmptyState extends StatelessWidget {
  const _EmptyState({required this.icon, required this.title, required this.message, required this.action, required this.onAction});

  final IconData icon;
  final String title;
  final String message;
  final String action;
  final VoidCallback onAction;

  @override
  Widget build(BuildContext context) => Card(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            children: [
              Icon(icon, size: 42, color: Theme.of(context).colorScheme.primary),
              const SizedBox(height: 14),
              Text(title, textAlign: TextAlign.center, style: Theme.of(context).textTheme.titleLarge),
              const SizedBox(height: 8),
              Text(message, textAlign: TextAlign.center),
              const SizedBox(height: 16),
              OutlinedButton(onPressed: onAction, child: Text(action)),
            ],
          ),
        ),
      );
}

class _ToolkitCard extends StatelessWidget {
  const _ToolkitCard({required this.onApplications, required this.onResume, required this.onAts});

  final VoidCallback onApplications;
  final VoidCallback onResume;
  final VoidCallback onAts;

  @override
  Widget build(BuildContext context) => Card(
        color: Theme.of(context).colorScheme.secondaryContainer,
        child: Padding(
          padding: const EdgeInsets.all(22),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text('Keep your search moving', style: Theme.of(context).textTheme.titleLarge),
              const SizedBox(height: 6),
              const Text('Track applications, improve your resume and check its readiness from one place.'),
              const SizedBox(height: 14),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  ActionChip(avatar: const Icon(Icons.assignment_outlined), label: const Text('Applications'), onPressed: onApplications),
                  ActionChip(avatar: const Icon(Icons.description_outlined), label: const Text('Resume'), onPressed: onResume),
                  ActionChip(avatar: const Icon(Icons.fact_check_outlined), label: const Text('ATS check'), onPressed: onAts),
                ],
              ),
            ],
          ),
        ),
      );
}

class _CareerToolsDestination extends StatefulWidget {
  const _CareerToolsDestination({super.key});

  @override
  State<_CareerToolsDestination> createState() => _CareerToolsDestinationState();
}

class _CareerToolsDestinationState extends State<_CareerToolsDestination>
    with AutomaticKeepAliveClientMixin {
  @override
  bool get wantKeepAlive => true;

  @override
  Widget build(BuildContext context) {
    super.build(context);
    const tools = <_ToolEntry>[
      _ToolEntry(Icons.description_outlined, 'Resume studio', 'Build, import and export truthful resume versions.', ResumePage()),
      _ToolEntry(Icons.fact_check_outlined, 'ATS readiness', 'Review sections, formatting and relevant job keywords.', AtsPage()),
      _ToolEntry(Icons.school_outlined, 'Exam preparation', 'Organize official syllabi, plans and practice resources.', PrepPage()),
      _ToolEntry(Icons.badge_outlined, 'Professional portfolio', 'Present projects, achievements and professional links.', PortfolioPage()),
      _ToolEntry(Icons.public_rounded, 'Official portals', 'Open trusted recruitment and examination websites.', PortalsPage()),
    ];
    return Scaffold(
      appBar: AppBar(title: const Text('Career Tools')),
      body: ListView(
        key: const PageStorageKey('career-tools-scroll'),
        padding: const EdgeInsets.fromLTRB(20, 8, 20, 32),
        children: [
          Text('Prepare with purpose.', style: Theme.of(context).textTheme.headlineLarge),
          const SizedBox(height: 8),
          Text('Practical tools for applications, resumes and government examinations.', style: Theme.of(context).textTheme.bodyLarge),
          const SizedBox(height: 24),
          for (final tool in tools)
            Padding(
              padding: const EdgeInsets.only(bottom: 12),
              child: Card(
                child: ListTile(
                  contentPadding: const EdgeInsets.all(18),
                  leading: CircleAvatar(child: Icon(tool.icon)),
                  title: Text(tool.title, style: const TextStyle(fontWeight: FontWeight.w800)),
                  subtitle: Padding(padding: const EdgeInsets.only(top: 5), child: Text(tool.description)),
                  trailing: const Icon(Icons.arrow_forward_rounded),
                  onTap: () => go(context, tool.page),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

class _ToolEntry {
  const _ToolEntry(this.icon, this.title, this.description, this.page);

  final IconData icon;
  final String title;
  final String description;
  final Widget page;
}

class _ProfileDestination extends StatefulWidget {
  const _ProfileDestination({super.key});

  @override
  State<_ProfileDestination> createState() => _ProfileDestinationState();
}

class _ProfileDestinationState extends State<_ProfileDestination>
    with AutomaticKeepAliveClientMixin {
  @override
  bool get wantKeepAlive => true;

  @override
  Widget build(BuildContext context) {
    super.build(context);
    return AnimatedBuilder(
      animation: store,
      builder: (context, _) {
        const fields = <String>['Full name', 'Professional title', 'Qualification', 'Skills', 'Experience', 'Preferred roles', 'Preferred locations', 'Summary'];
        final completed = fields.where((field) => (store.profile[field] ?? '').toString().trim().isNotEmpty).length;
        final progress = completed / fields.length;
        final name = (store.profile['Full name'] ?? 'Your professional profile').toString();
        final headline = (store.profile['Professional title'] ?? 'Add a professional headline').toString();
        return Scaffold(
          appBar: AppBar(
            title: const Text('Profile'),
            actions: [
              IconButton(
                tooltip: 'Appearance',
                onPressed: () => go(context, const AppearancePage()),
                icon: const Icon(Icons.settings_brightness_outlined),
              ),
              const SizedBox(width: 8),
            ],
          ),
          body: ListView(
            key: const PageStorageKey('profile-scroll'),
            padding: const EdgeInsets.fromLTRB(20, 8, 20, 32),
            children: [
              Card(
                color: Theme.of(context).colorScheme.primaryContainer,
                child: Padding(
                  padding: const EdgeInsets.all(24),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      CircleAvatar(
                        radius: 34,
                        backgroundColor: Theme.of(context).colorScheme.onPrimaryContainer,
                        foregroundColor: Theme.of(context).colorScheme.primaryContainer,
                        child: Text(name.trim().isEmpty ? '?' : name.trim()[0].toUpperCase(), style: Theme.of(context).textTheme.headlineMedium),
                      ),
                      const SizedBox(height: 18),
                      Text(name, style: Theme.of(context).textTheme.headlineMedium?.copyWith(color: Theme.of(context).colorScheme.onPrimaryContainer)),
                      const SizedBox(height: 4),
                      Text(headline, style: Theme.of(context).textTheme.bodyLarge?.copyWith(color: Theme.of(context).colorScheme.onPrimaryContainer.withValues(alpha: .78))),
                      const SizedBox(height: 20),
                      LinearProgressIndicator(value: progress),
                      const SizedBox(height: 8),
                      Text('${(progress * 100).round()}% profile complete', style: TextStyle(color: Theme.of(context).colorScheme.onPrimaryContainer)),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 18),
              Card(
                child: Column(
                  children: [
                    ListTile(
                      leading: const Icon(Icons.edit_outlined),
                      title: const Text('Edit profile and preferences'),
                      subtitle: const Text('Education, experience, skills, goals and job preferences'),
                      trailing: const Icon(Icons.chevron_right_rounded),
                      onTap: () async {
                        await Navigator.push(context, MaterialPageRoute(builder: (_) => const CareerSetup(editing: true)));
                        if (mounted) setState(() {});
                      },
                    ),
                    const Divider(height: 1),
                    ListTile(
                      leading: const Icon(Icons.visibility_outlined),
                      title: const Text('Professional profile preview'),
                      subtitle: const Text('Preview your private career identity before exporting'),
                      trailing: const Icon(Icons.chevron_right_rounded),
                      onTap: () => go(context, const PortfolioPage()),
                    ),
                    const Divider(height: 1),
                    ListTile(
                      leading: const Icon(Icons.folder_copy_outlined),
                      title: const Text('Resumes and documents'),
                      subtitle: Text('${store.documents.length} saved on this device'),
                      trailing: const Icon(Icons.chevron_right_rounded),
                      onTap: () => go(context, const ResumePage()),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 18),
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(20),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Icon(Icons.lock_outline_rounded),
                      const SizedBox(width: 14),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text('Private by default', style: Theme.of(context).textTheme.titleMedium),
                            const SizedBox(height: 5),
                            const Text('Your profile and resume stay on this device unless you explicitly export or share them.'),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}
