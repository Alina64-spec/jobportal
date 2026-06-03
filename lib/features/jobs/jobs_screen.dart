import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../services/providers.dart';

class JobsScreen extends ConsumerStatefulWidget {
  const JobsScreen({super.key});

  @override
  ConsumerState<JobsScreen> createState() => _JobsScreenState();
}

class _JobsScreenState extends ConsumerState<JobsScreen> {
  final _searchController = TextEditingController();
  String _query = '';
  String _selectedFilter = 'All';

  static const _filters = ['All', 'Remote', 'Engineering', 'Design', 'Full-time'];

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final jobService = ref.read(jobServiceProvider);
    final screenWidth = MediaQuery.of(context).size.width;
    final horizontalPadding = screenWidth < 640 ? 18.0 : 24.0;

    return Scaffold(
      body: Container(
        color: const Color(0xFFF4F7FB),
        child: SafeArea(
          bottom: false,
          child: Column(
            children: [
              _JobsHeader(
                controller: _searchController,
                query: _query,
                selectedFilter: _selectedFilter,
                filters: _filters,
                onQueryChanged: (value) {
                  setState(() => _query = value.trim().toLowerCase());
                },
                onFilterChanged: (filter) {
                  setState(() => _selectedFilter = filter);
                },
              ),
              Expanded(
                child: StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
                  stream: jobService.watchJobs(),
                  builder: (context, snapshot) {
                    if (snapshot.hasError) {
                      return Center(
                        child: Text('Error: ${snapshot.error}'),
                      );
                    }
                    if (!snapshot.hasData) {
                      return const Center(child: CircularProgressIndicator());
                    }

                    final docs = snapshot.data!.docs;
                    final filtered = docs.where((doc) {
                      final job = doc.data();
                      if (!_matchesQuery(job)) return false;
                      if (!_matchesFilter(job)) return false;
                      return true;
                    }).toList()
                      ..sort((a, b) {
                        final aDate = _timestampDate(a.data()['lastApplyDate']);
                        final bDate = _timestampDate(b.data()['lastApplyDate']);
                        if (aDate == null && bDate == null) return 0;
                        if (aDate == null) return 1;
                        if (bDate == null) return -1;
                        return aDate.compareTo(bDate);
                      });

                    if (filtered.isEmpty) {
                      return _EmptyJobsState(
                        onReset: () {
                          setState(() {
                            _query = '';
                            _selectedFilter = 'All';
                          });
                          _searchController.clear();
                        },
                      );
                    }

                    return RefreshIndicator(
                      onRefresh: () async {
                        await Future<void>.delayed(
                          const Duration(milliseconds: 300),
                        );
                      },
                      child: ListView.separated(
                        padding: EdgeInsets.fromLTRB(
                          horizontalPadding,
                          16,
                          horizontalPadding,
                          28,
                        ),
                        itemCount: filtered.length,
                        separatorBuilder: (_, __) => const SizedBox(height: 14),
                        itemBuilder: (context, index) {
                          final doc = filtered[index];
                          final job = doc.data();
                          final title = (job['title'] ?? '').toString();
                          final department = (job['department'] ?? '').toString();
                          final project = (job['project'] ?? '').toString();
                          final province = (job['province'] ?? '').toString();
                          final deadline = _timestampDate(job['lastApplyDate']);

                          return _JobCard(
                            title: title,
                            department: department,
                            project: project,
                            province: province,
                            deadline: deadline,
                            savedStream: jobService.watchSavedDoc(doc.id),
                            onToggleSave: (saved) =>
                                jobService.toggleSaveJob(doc.id, saved),
                            onOpen: () => context.push('/job/${doc.id}'),
                          );
                        },
                      ),
                    );
                  },
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  bool _matchesQuery(Map<String, dynamic> job) {
    if (_query.isEmpty) return true;
    final haystack = [
      job['title'],
      job['department'],
      job['province'],
      job['project'],
      job['description'],
    ].join(' ').toLowerCase();
    return haystack.contains(_query);
  }

  bool _matchesFilter(Map<String, dynamic> job) {
    if (_selectedFilter == 'All') return true;

    final haystack = [
      job['title'],
      job['department'],
      job['project'],
      job['type'],
      job['workMode'],
      job['employmentType'],
      job['description'],
    ].join(' ').toLowerCase();

    switch (_selectedFilter) {
      case 'Remote':
        return haystack.contains('remote');
      case 'Engineering':
        return haystack.contains('engineer') ||
            haystack.contains('developer') ||
            haystack.contains('software') ||
            haystack.contains('technical');
      case 'Design':
        return haystack.contains('design') ||
            haystack.contains('ui') ||
            haystack.contains('ux') ||
            haystack.contains('creative');
      case 'Full-time':
        return haystack.contains('full time') || haystack.contains('full-time');
      default:
        return true;
    }
  }

  DateTime? _timestampDate(dynamic timestamp) {
    if (timestamp is Timestamp) return timestamp.toDate();
    return null;
  }
}

class _JobsHeader extends StatelessWidget {
  final TextEditingController controller;
  final String query;
  final String selectedFilter;
  final List<String> filters;
  final ValueChanged<String> onQueryChanged;
  final ValueChanged<String> onFilterChanged;

  const _JobsHeader({
    required this.controller,
    required this.query,
    required this.selectedFilter,
    required this.filters,
    required this.onQueryChanged,
    required this.onFilterChanged,
  });

  @override
  Widget build(BuildContext context) {
    final screenWidth = MediaQuery.of(context).size.width;
    final horizontalPadding = screenWidth < 640 ? 18.0 : 24.0;
    return Container(
      decoration: const BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [Color(0xFF12315F), Color(0xFF0E7490)],
        ),
        borderRadius: BorderRadius.only(
          bottomLeft: Radius.circular(36),
          bottomRight: Radius.circular(36),
        ),
      ),
      child: Padding(
        padding: EdgeInsets.fromLTRB(horizontalPadding, 18, horizontalPadding, 22),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      IconButton(
                        onPressed: () {
                          if (context.canPop()) {
                            context.pop();
                          } else {
                            context.go('/home');
                          }
                        },
                        icon: const Icon(
                          Icons.arrow_back_ios_new_rounded,
                          color: Colors.white,
                          size: 20,
                        ),
                        padding: EdgeInsets.zero,
                        constraints: const BoxConstraints(),
                      ),
                      const SizedBox(height: 10),
                      const Text(
                        'Jobs',
                        style: TextStyle(
                          color: Colors.white,
                          fontSize: 28,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                      const SizedBox(height: 6),
                      const Text(
                        'Search faster, filter properly, and focus on live opportunities.',
                        style: TextStyle(
                          color: Colors.white70,
                          fontSize: 13.5,
                          height: 1.4,
                        ),
                      ),
                    ],
                  ),
                ),
                Container(
                  padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(
                    color: Colors.white.withOpacity(0.14),
                    borderRadius: BorderRadius.circular(16),
                  ),
                  child: const Icon(
                    Icons.travel_explore_rounded,
                    color: Colors.white,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 18),
            Container(
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(20),
                boxShadow: [
                  BoxShadow(
                    color: const Color(0xFF0F172A).withOpacity(0.10),
                    blurRadius: 22,
                    offset: const Offset(0, 14),
                  ),
                ],
              ),
              child: TextField(
                controller: controller,
                onChanged: onQueryChanged,
                decoration: InputDecoration(
                  hintText: 'Search by role, department, province, project...',
                  prefixIcon: const Icon(Icons.search_rounded),
                  suffixIcon: query.isEmpty
                      ? const Icon(Icons.tune_rounded)
                      : IconButton(
                          onPressed: () {
                            controller.clear();
                            onQueryChanged('');
                          },
                          icon: const Icon(Icons.close_rounded),
                        ),
                  border: InputBorder.none,
                ),
              ),
            ),
            const SizedBox(height: 14),
            SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: Row(
                children: filters.map((filter) {
                  final selected = filter == selectedFilter;
                  return Padding(
                    padding: const EdgeInsets.only(right: 10),
                    child: InkWell(
                      borderRadius: BorderRadius.circular(999),
                      onTap: () => onFilterChanged(filter),
                      child: AnimatedContainer(
                        duration: const Duration(milliseconds: 180),
                        padding: const EdgeInsets.symmetric(
                          horizontal: 14,
                          vertical: 9,
                        ),
                        decoration: BoxDecoration(
                          color: selected
                              ? Colors.white
                              : Colors.white.withOpacity(0.12),
                          borderRadius: BorderRadius.circular(999),
                          border: Border.all(
                            color: selected
                                ? Colors.white
                                : Colors.white.withOpacity(0.15),
                          ),
                        ),
                        child: Text(
                          filter,
                          style: TextStyle(
                            color: selected
                                ? const Color(0xFF12315F)
                                : Colors.white,
                            fontWeight: FontWeight.w700,
                            fontSize: 12.5,
                          ),
                        ),
                      ),
                    ),
                  );
                }).toList(),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _JobCard extends StatelessWidget {
  final String title;
  final String department;
  final String project;
  final String province;
  final DateTime? deadline;
  final Stream<DocumentSnapshot<Map<String, dynamic>>> savedStream;
  final Future<void> Function(bool currentlySaved) onToggleSave;
  final VoidCallback onOpen;

  const _JobCard({
    required this.title,
    required this.department,
    required this.project,
    required this.province,
    required this.deadline,
    required this.savedStream,
    required this.onToggleSave,
    required this.onOpen,
  });

  @override
  Widget build(BuildContext context) {
    final closingSoon = _isClosingSoon(deadline);

    return Material(
      color: Colors.white,
      borderRadius: BorderRadius.circular(24),
      child: InkWell(
        onTap: onOpen,
        borderRadius: BorderRadius.circular(24),
        child: Container(
          padding: const EdgeInsets.all(18),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(24),
            border: Border.all(
              color: closingSoon
                  ? const Color(0xFFFECACA)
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
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Container(
                    width: 48,
                    height: 48,
                    decoration: BoxDecoration(
                      gradient: LinearGradient(
                        colors: closingSoon
                            ? [const Color(0xFFFCA5A5), const Color(0xFFEF4444)]
                            : [const Color(0xFFDBEAFE), const Color(0xFF93C5FD)],
                      ),
                      borderRadius: BorderRadius.circular(16),
                    ),
                    child: Icon(
                      closingSoon
                          ? Icons.timer_off_outlined
                          : Icons.business_center_rounded,
                      size: 22,
                      color: closingSoon ? Colors.white : const Color(0xFF1D4ED8),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        if (closingSoon)
                          Container(
                            margin: const EdgeInsets.only(bottom: 8),
                            padding: const EdgeInsets.symmetric(
                              horizontal: 10,
                              vertical: 5,
                            ),
                            decoration: BoxDecoration(
                              color: const Color(0xFFFEF2F2),
                              borderRadius: BorderRadius.circular(999),
                            ),
                            child: const Text(
                              'Closing soon',
                              style: TextStyle(
                                color: Color(0xFFDC2626),
                                fontSize: 11,
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                          ),
                        Text(
                          title.isEmpty ? '(Untitled Job)' : title,
                          style: const TextStyle(
                            fontSize: 17,
                            fontWeight: FontWeight.w800,
                            color: Color(0xFF0F172A),
                            height: 1.2,
                          ),
                        ),
                        const SizedBox(height: 6),
                        Text(
                          department.isEmpty ? 'General department' : department,
                          style: const TextStyle(
                            color: Color(0xFF64748B),
                            fontWeight: FontWeight.w600,
                            fontSize: 13,
                          ),
                        ),
                      ],
                    ),
                  ),
                  StreamBuilder<DocumentSnapshot<Map<String, dynamic>>>(
                    stream: savedStream,
                    builder: (context, snapshot) {
                      final saved = snapshot.data?.exists ?? false;
                      return IconButton(
                        onPressed: () => onToggleSave(saved),
                        icon: Icon(
                          saved
                              ? Icons.bookmark_rounded
                              : Icons.bookmark_border_rounded,
                          color: saved
                              ? const Color(0xFFF59E0B)
                              : const Color(0xFF94A3B8),
                        ),
                      );
                    },
                  ),
                ],
              ),
              const SizedBox(height: 14),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  _InfoChip(
                    icon: Icons.location_on_outlined,
                    label: province.isEmpty ? 'Location not specified' : province,
                  ),
                  _InfoChip(
                    icon: Icons.calendar_today_outlined,
                    label: deadline == null
                        ? 'No deadline'
                        : _formatDate(deadline!),
                    tone: closingSoon ? _ChipTone.urgent : _ChipTone.neutral,
                  ),
                  if (project.isNotEmpty)
                    _InfoChip(
                      icon: Icons.layers_outlined,
                      label: project,
                    ),
                ],
              ),
              const SizedBox(height: 14),
              const Divider(height: 1),
              const SizedBox(height: 12),
              Row(
                children: [
                  Text(
                    closingSoon
                        ? 'Prioritize this application'
                        : 'Review details and apply when ready',
                    style: const TextStyle(
                      color: Color(0xFF475569),
                      fontWeight: FontWeight.w600,
                      fontSize: 12.5,
                    ),
                  ),
                  const Spacer(),
                  const Text(
                    'View details',
                    style: TextStyle(
                      color: Color(0xFF12315F),
                      fontWeight: FontWeight.w800,
                      fontSize: 13,
                    ),
                  ),
                  const SizedBox(width: 6),
                  const Icon(
                    Icons.arrow_forward_rounded,
                    size: 18,
                    color: Color(0xFF12315F),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  static bool _isClosingSoon(DateTime? date) {
    if (date == null) return false;
    final difference = date.difference(DateTime.now()).inDays;
    return difference >= 0 && difference <= 7;
  }

  static String _formatDate(DateTime date) {
    return '${date.day.toString().padLeft(2, '0')}/${date.month.toString().padLeft(2, '0')}/${date.year}';
  }
}

class _InfoChip extends StatelessWidget {
  final IconData icon;
  final String label;
  final _ChipTone tone;

  const _InfoChip({
    required this.icon,
    required this.label,
    this.tone = _ChipTone.neutral,
  });

  @override
  Widget build(BuildContext context) {
    final background = tone == _ChipTone.urgent
        ? const Color(0xFFFEF2F2)
        : const Color(0xFFF8FAFC);
    final foreground = tone == _ChipTone.urgent
        ? const Color(0xFFDC2626)
        : const Color(0xFF475569);

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      decoration: BoxDecoration(
        color: background,
        borderRadius: BorderRadius.circular(999),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 14, color: foreground),
          const SizedBox(width: 6),
          Text(
            label,
            style: TextStyle(
              color: foreground,
              fontWeight: FontWeight.w700,
              fontSize: 12,
            ),
          ),
        ],
      ),
    );
  }
}

class _EmptyJobsState extends StatelessWidget {
  final VoidCallback onReset;

  const _EmptyJobsState({
    required this.onReset,
  });

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 32),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Container(
              padding: const EdgeInsets.all(26),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(30),
              ),
              child: const Icon(
                Icons.search_off_rounded,
                size: 56,
                color: Color(0xFF64748B),
              ),
            ),
            const SizedBox(height: 18),
            const Text(
              'No jobs match the current search.',
              textAlign: TextAlign.center,
              style: TextStyle(
                fontSize: 20,
                fontWeight: FontWeight.w800,
                color: Color(0xFF0F172A),
              ),
            ),
            const SizedBox(height: 8),
            const Text(
              'Try a broader keyword or clear the filter chips to see all active openings.',
              textAlign: TextAlign.center,
              style: TextStyle(
                color: Color(0xFF64748B),
                height: 1.5,
              ),
            ),
            const SizedBox(height: 20),
            OutlinedButton(
              onPressed: onReset,
              child: const Text('Reset filters'),
            ),
          ],
        ),
      ),
    );
  }
}

enum _ChipTone { neutral, urgent }
