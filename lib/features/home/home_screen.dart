import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../services/portfolio_providers.dart';
import '../../services/providers.dart';
import 'widgets/instruction_dialog.dart';

class HomeScreen extends ConsumerStatefulWidget {
  const HomeScreen({super.key});

  @override
  ConsumerState<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends ConsumerState<HomeScreen> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final shown = ref.read(homeDialogShownProvider);
      if (!shown) {
        showDialog(
          context: context,
          builder: (context) => const InstructionDialog(),
        );
        ref.read(homeDialogShownProvider.notifier).state = true;
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final auth = ref.watch(authServiceProvider);
    final user = auth.currentUser;
    final screenWidth = MediaQuery.of(context).size.width;
    final horizontalPadding = screenWidth < 640 ? 18.0 : 24.0;
    final userName = user?.displayName?.trim().isNotEmpty == true
        ? user!.displayName!.trim()
        : 'User';
    final location = GoRouterState.of(context).uri.toString();

    final items = const [
      _NavItem(
        title: 'Portfolio',
        route: '/portfolio',
        subtitle: 'Refine profile',
        icon: Icons.badge_outlined,
        accent: Color(0xFF0F766E),
      ),
      _NavItem(
        title: 'Jobs',
        route: '/jobs',
        subtitle: 'Browse roles',
        icon: Icons.work_outline_rounded,
        accent: Color(0xFF2563EB),
      ),
      _NavItem(
        title: 'Saved',
        route: '/saved',
        subtitle: 'Your shortlist',
        icon: Icons.bookmark_border_rounded,
        accent: Color(0xFFF59E0B),
      ),
      _NavItem(
        title: 'Applied',
        route: '/applied',
        subtitle: 'Track progress',
        icon: Icons.task_alt_rounded,
        accent: Color(0xFF059669),
      ),
      _NavItem(
        title: 'Profile',
        route: '/profile',
        subtitle: 'Account settings',
        icon: Icons.person_outline_rounded,
        accent: Color(0xFF7C3AED),
      ),
    ];

    void go(String route) {
      if (Scaffold.maybeOf(context)?.isDrawerOpen ?? false) {
        Navigator.pop(context);
      }
      if (location != route) {
        context.go(route);
      }
    }

    return Scaffold(
      drawer: _DashboardDrawer(
        items: items,
        currentLocation: location,
        onGo: go,
      ),
      body: Stack(
        children: [
          Container(
            height: 316,
            decoration: const BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: [Color(0xFF12315F), Color(0xFF0E7490)],
              ),
            ),
          ),
          SafeArea(
            child: CustomScrollView(
              physics: const BouncingScrollPhysics(),
              slivers: [
                SliverToBoxAdapter(
                  child: Padding(
                    padding: EdgeInsets.fromLTRB(
                      horizontalPadding,
                      18,
                      horizontalPadding,
                      0,
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Builder(
                              builder: (context) {
                                return IconButton(
                                  onPressed: () => Scaffold.of(context).openDrawer(),
                                  icon: const Icon(Icons.menu_rounded),
                                  style: IconButton.styleFrom(
                                    backgroundColor:
                                        Colors.white.withOpacity(0.14),
                                    foregroundColor: Colors.white,
                                  ),
                                );
                              },
                            ),
                            const Spacer(),
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 14,
                                vertical: 10,
                              ),
                              decoration: BoxDecoration(
                                color: Colors.white.withOpacity(0.14),
                                borderRadius: BorderRadius.circular(18),
                                border: Border.all(
                                  color: Colors.white.withOpacity(0.15),
                                ),
                              ),
                              child: Row(
                                children: [
                                  CircleAvatar(
                                    radius: 16,
                                    backgroundColor: Colors.white,
                                    child: Text(
                                      userName.substring(0, 1).toUpperCase(),
                                      style: const TextStyle(
                                        color: Color(0xFF12315F),
                                        fontWeight: FontWeight.w800,
                                      ),
                                    ),
                                  ),
                                  const SizedBox(width: 10),
                                  Text(
                                    userName,
                                    style: const TextStyle(
                                      color: Colors.white,
                                      fontWeight: FontWeight.w700,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 24),
                        const Text(
                          'Career dashboard',
                          style: TextStyle(
                            color: Colors.white70,
                            fontWeight: FontWeight.w600,
                            letterSpacing: 0.3,
                          ),
                        ),
                        const SizedBox(height: 8),
                        Text(
                          'Good to see you, $userName.',
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 28,
                            fontWeight: FontWeight.w800,
                            height: 1.08,
                          ),
                        ),
                        const SizedBox(height: 10),
                        const Text(
                          'Manage your profile, keep your CV polished, and stay on top of active opportunities from one place.',
                          style: TextStyle(
                            color: Colors.white70,
                            fontSize: 14,
                            height: 1.45,
                          ),
                        ),
                        const SizedBox(height: 22),
                        GestureDetector(
                          onTap: () => go('/jobs'),
                          child: Container(
                            padding: const EdgeInsets.all(16),
                            decoration: BoxDecoration(
                              color: Colors.white,
                              borderRadius: BorderRadius.circular(22),
                              boxShadow: [
                                BoxShadow(
                                  color: const Color(0xFF0F172A)
                                      .withOpacity(0.10),
                                  blurRadius: 26,
                                  offset: const Offset(0, 16),
                                ),
                              ],
                            ),
                            child: Row(
                              children: [
                                Container(
                                  padding: const EdgeInsets.all(12),
                                  decoration: BoxDecoration(
                                    color: const Color(0xFFDBEAFE),
                                    borderRadius: BorderRadius.circular(16),
                                  ),
                                  child: const Icon(
                                    Icons.travel_explore_rounded,
                                    color: Color(0xFF2563EB),
                                  ),
                                ),
                                const SizedBox(width: 14),
                                const Expanded(
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        'Start with active openings',
                                        style: TextStyle(
                                          fontWeight: FontWeight.w800,
                                          fontSize: 15,
                                          color: Color(0xFF0F172A),
                                        ),
                                      ),
                                      SizedBox(height: 4),
                                      Text(
                                        'Open the jobs module to browse, save, and apply faster.',
                                        style: TextStyle(
                                          color: Color(0xFF475569),
                                          fontSize: 13,
                                          height: 1.35,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                                const Icon(
                                  Icons.arrow_forward_rounded,
                                  color: Color(0xFF2563EB),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
                SliverToBoxAdapter(
                  child: Padding(
                    padding: EdgeInsets.fromLTRB(
                      horizontalPadding,
                      20,
                      horizontalPadding,
                      0,
                    ),
                    child: LayoutBuilder(
                      builder: (context, constraints) {
                        final isCompact = constraints.maxWidth < 680;
                        const spacing = 12.0;
                        final cardWidth = isCompact
                            ? (constraints.maxWidth - spacing) / 2
                            : (constraints.maxWidth - (spacing * 2)) / 3;

                        final metricCards = [
                          _CountMetricCard(
                            title: 'Open jobs',
                            accent: const Color(0xFF2563EB),
                            icon: Icons.cases_outlined,
                            stream: ref.read(jobServiceProvider).watchJobs(),
                          ),
                          _CountMetricCard(
                            title: 'Saved',
                            accent: const Color(0xFFF59E0B),
                            icon: Icons.bookmark_outline_rounded,
                            stream: ref.read(jobServiceProvider).watchSavedJobs(),
                          ),
                          _CountMetricCard(
                            title: 'Applied',
                            accent: const Color(0xFF059669),
                            icon: Icons.task_alt_rounded,
                            stream: ref.read(jobServiceProvider).watchAppliedJobs(),
                          ),
                        ];

                        return Wrap(
                          spacing: spacing,
                          runSpacing: spacing,
                          children: metricCards
                              .map(
                                (card) => SizedBox(
                                  width: cardWidth,
                                  child: card,
                                ),
                              )
                              .toList(),
                        );
                      },
                    ),
                  ),
                ),
                SliverToBoxAdapter(
                  child: Padding(
                    padding: EdgeInsets.fromLTRB(
                      horizontalPadding,
                      24,
                      horizontalPadding,
                      0,
                    ),
                    child: _PortfolioStatusCard(
                      onOpenPortfolio: () => go('/portfolio'),
                    ),
                  ),
                ),
                SliverToBoxAdapter(
                  child: Padding(
                    padding: EdgeInsets.fromLTRB(
                      horizontalPadding,
                      24,
                      horizontalPadding,
                      12,
                    ),
                    child: const Text(
                      'Workspace',
                      style: TextStyle(
                        fontSize: 20,
                        fontWeight: FontWeight.w800,
                        color: Color(0xFF0F172A),
                      ),
                    ),
                  ),
                ),
                SliverPadding(
                  padding: EdgeInsets.fromLTRB(
                    horizontalPadding,
                    0,
                    horizontalPadding,
                    24,
                  ),
                  sliver: SliverGrid(
                    gridDelegate:
                        const SliverGridDelegateWithMaxCrossAxisExtent(
                      maxCrossAxisExtent: 230,
                      mainAxisSpacing: 14,
                      crossAxisSpacing: 14,
                      childAspectRatio: 1.22,
                    ),
                    delegate: SliverChildBuilderDelegate(
                      (context, index) {
                        final item = items[index];
                        return _DashboardTile(
                          item: item,
                          isSelected: location == item.route,
                          onTap: () => go(item.route),
                        );
                      },
                      childCount: items.length,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _NavItem {
  final String title;
  final String route;
  final String subtitle;
  final IconData icon;
  final Color accent;

  const _NavItem({
    required this.title,
    required this.route,
    required this.subtitle,
    required this.icon,
    required this.accent,
  });
}

class _CountMetricCard extends StatelessWidget {
  final String title;
  final IconData icon;
  final Color accent;
  final Stream<dynamic> stream;

  const _CountMetricCard({
    required this.title,
    required this.icon,
    required this.accent,
    required this.stream,
  });

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<dynamic>(
      stream: stream,
      builder: (context, snapshot) {
        final count = snapshot.hasData ? snapshot.data.docs.length : null;

        return Container(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(20),
            boxShadow: [
              BoxShadow(
                color: const Color(0xFF0F172A).withOpacity(0.05),
                blurRadius: 18,
                offset: const Offset(0, 12),
              ),
            ],
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                padding: const EdgeInsets.all(8),
                decoration: BoxDecoration(
                  color: accent.withOpacity(0.10),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Icon(icon, color: accent, size: 16),
              ),
              const SizedBox(height: 12),
              Text(
                count == null ? '...' : count.toString().padLeft(2, '0'),
                style: const TextStyle(
                  fontSize: 22,
                  fontWeight: FontWeight.w800,
                  color: Color(0xFF0F172A),
                ),
              ),
              const SizedBox(height: 4),
              Text(
                title,
                style: const TextStyle(
                  color: Color(0xFF475569),
                  fontWeight: FontWeight.w600,
                  fontSize: 13,
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}

class _PortfolioStatusCard extends ConsumerWidget {
  final VoidCallback onOpenPortfolio;

  const _PortfolioStatusCard({
    required this.onOpenPortfolio,
  });

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final portfolioService = ref.read(portfolioServiceProvider);
    const steps = [
      'Personal details',
      'Education',
      'Experience',
      'Projects',
      'Skills',
      'Languages',
      'Preview',
    ];

    return FutureBuilder<int>(
      future: portfolioService.getPortfolioStep(),
      builder: (context, snapshot) {
        final currentStep = snapshot.data ?? 0;
        final progress = ((currentStep + 1) / steps.length).clamp(0.0, 1.0);
        final nextLabel = currentStep + 1 < steps.length
            ? steps[currentStep + 1]
            : 'Preview and export';

        return Container(
          padding: const EdgeInsets.all(20),
          decoration: BoxDecoration(
            gradient: const LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: [Color(0xFF0F172A), Color(0xFF12315F)],
            ),
            borderRadius: BorderRadius.circular(24),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Container(
                    padding: const EdgeInsets.all(10),
                    decoration: BoxDecoration(
                      color: Colors.white.withOpacity(0.12),
                      borderRadius: BorderRadius.circular(14),
                    ),
                    child: const Icon(
                      Icons.auto_awesome_rounded,
                      color: Colors.white,
                    ),
                  ),
                  const SizedBox(width: 12),
                  const Expanded(
                    child: Text(
                      'Portfolio progress',
                      style: TextStyle(
                        color: Colors.white,
                        fontSize: 17,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 14),
              Text(
                'Next focus: $nextLabel',
                style: const TextStyle(
                  color: Colors.white,
                  fontSize: 15,
                  fontWeight: FontWeight.w700,
                ),
              ),
              const SizedBox(height: 8),
              const Text(
                'Keep your CV data, skills, and project history updated so the application flow stays accurate.',
                style: TextStyle(
                  color: Colors.white70,
                  fontSize: 13,
                  height: 1.5,
                ),
              ),
              const SizedBox(height: 14),
              ClipRRect(
                borderRadius: BorderRadius.circular(999),
                child: LinearProgressIndicator(
                  value: progress,
                  minHeight: 10,
                  backgroundColor: Colors.white.withOpacity(0.12),
                  valueColor: const AlwaysStoppedAnimation(Color(0xFF67E8F9)),
                ),
              ),
              const SizedBox(height: 10),
              Text(
                '${(progress * 100).round()}% complete',
                style: const TextStyle(
                  color: Colors.white70,
                  fontWeight: FontWeight.w600,
                  fontSize: 13,
                ),
              ),
              const SizedBox(height: 14),
              FilledButton.tonal(
                onPressed: onOpenPortfolio,
                style: FilledButton.styleFrom(
                  backgroundColor: Colors.white,
                  foregroundColor: const Color(0xFF12315F),
                ),
                child: const Text('Open portfolio builder'),
              ),
            ],
          ),
        );
      },
    );
  }
}

class _DashboardTile extends StatelessWidget {
  final _NavItem item;
  final bool isSelected;
  final VoidCallback onTap;

  const _DashboardTile({
    required this.item,
    required this.isSelected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.white,
      borderRadius: BorderRadius.circular(24),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(24),
        child: Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(24),
            border: Border.all(
              color: isSelected
                  ? item.accent.withOpacity(0.35)
                  : const Color(0xFFE2E8F0),
            ),
            boxShadow: [
              BoxShadow(
                color: const Color(0xFF0F172A).withOpacity(0.04),
                blurRadius: 18,
                offset: const Offset(0, 12),
              ),
            ],
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Container(
                    padding: const EdgeInsets.all(10),
                    decoration: BoxDecoration(
                      color: item.accent.withOpacity(0.10),
                      borderRadius: BorderRadius.circular(14),
                    ),
                    child: Icon(item.icon, color: item.accent, size: 20),
                  ),
                  const Spacer(),
                  if (isSelected)
                    Container(
                      width: 10,
                      height: 10,
                      decoration: BoxDecoration(
                        color: item.accent,
                        shape: BoxShape.circle,
                      ),
                    ),
                ],
              ),
              const Spacer(),
              Text(
                item.title,
                style: const TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.w800,
                  color: Color(0xFF0F172A),
                ),
              ),
              const SizedBox(height: 4),
              Text(
                item.subtitle,
                style: const TextStyle(
                  color: Color(0xFF64748B),
                  fontWeight: FontWeight.w600,
                  fontSize: 13,
                ),
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
              ),
              const SizedBox(height: 10),
              Row(
                children: [
                  Text(
                    'Open',
                    style: TextStyle(
                      color: item.accent,
                      fontWeight: FontWeight.w700,
                      fontSize: 13,
                    ),
                  ),
                  const SizedBox(width: 6),
                  Icon(
                    Icons.arrow_forward_rounded,
                    size: 18,
                    color: item.accent,
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _DashboardDrawer extends ConsumerWidget {
  final List<_NavItem> items;
  final String currentLocation;
  final void Function(String route) onGo;

  const _DashboardDrawer({
    required this.items,
    required this.currentLocation,
    required this.onGo,
  });

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final auth = ref.watch(authServiceProvider);
    final user = auth.currentUser;
    final userName = user?.displayName?.trim().isNotEmpty == true
        ? user!.displayName!.trim()
        : 'User';
    final email = user?.email ?? '';

    return Drawer(
      backgroundColor: const Color(0xFFF8FAFC),
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.only(
          topRight: Radius.circular(32),
          bottomRight: Radius.circular(32),
        ),
      ),
      child: Column(
        children: [
          Container(
            width: double.infinity,
            padding: const EdgeInsets.fromLTRB(24, 60, 24, 28),
            decoration: const BoxDecoration(
              gradient: LinearGradient(
                colors: [Color(0xFF12315F), Color(0xFF0E7490)],
              ),
            ),
            child: Row(
              children: [
                CircleAvatar(
                  radius: 28,
                  backgroundColor: Colors.white,
                  child: Text(
                    userName.substring(0, 1).toUpperCase(),
                    style: const TextStyle(
                      color: Color(0xFF12315F),
                      fontSize: 22,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        userName,
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 18,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        email,
                        style: const TextStyle(color: Colors.white70),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 12),
          Expanded(
            child: ListView(
              padding: const EdgeInsets.symmetric(horizontal: 14),
              children: [
                for (final item in items)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 8),
                    child: ListTile(
                      onTap: () => onGo(item.route),
                      leading: Icon(
                        item.icon,
                        color: currentLocation == item.route
                            ? item.accent
                            : const Color(0xFF64748B),
                      ),
                      title: Text(
                        item.title,
                        style: TextStyle(
                          color: currentLocation == item.route
                              ? item.accent
                              : const Color(0xFF0F172A),
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      subtitle: Text(item.subtitle),
                      tileColor: currentLocation == item.route
                          ? item.accent.withOpacity(0.08)
                          : Colors.transparent,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(18),
                      ),
                    ),
                  ),
              ],
            ),
          ),
          Padding(
            padding: const EdgeInsets.all(24),
            child: SizedBox(
              width: double.infinity,
              child: FilledButton.tonalIcon(
                onPressed: () async {
                  await ref.read(authServiceProvider).logout();
                  if (context.mounted) context.go('/login');
                },
                icon: const Icon(Icons.logout_rounded),
                label: const Text('Logout'),
                style: FilledButton.styleFrom(
                  backgroundColor: const Color(0xFFFEE2E2),
                  foregroundColor: const Color(0xFFB91C1C),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
