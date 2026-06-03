import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../services/providers.dart';

class AppliedJobsScreen extends ConsumerWidget {
  const AppliedJobsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final svc = ref.read(jobServiceProvider);
    final screenWidth = MediaQuery.of(context).size.width;
    final horizontalPadding = screenWidth < 640 ? 18.0 : 24.0;

    return Scaffold(
      backgroundColor: const Color(0xFFF8FAFC),
      body: Stack(
        children: [
          // 1. Dynamic Gradient Header (Indigo to Emerald for Success)
          Positioned(
            top: 0,
            left: 0,
            right: 0,
            height: 220,
            child: Container(
              decoration: const BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                  colors: [Color(0xFF6366F1), Color(0xFF10B981)],
                ),
              ),
              child: SafeArea(
                bottom: false,
                child: Padding(
                  padding: EdgeInsets.symmetric(horizontal: horizontalPadding, vertical: 20),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          IconButton(
                            onPressed: () {
                              if (context.canPop()) {
                                context.pop();
                              } else {
                                context.go('/jobs');
                              }
                            },
                            icon: const Icon(Icons.arrow_back_ios_new_rounded, color: Colors.white, size: 20),
                            padding: EdgeInsets.zero,
                            constraints: const BoxConstraints(),
                          ),
                          const SizedBox(height: 20),
                          const Text(
                            'Applied Jobs',
                            style: TextStyle(
                              color: Colors.white,
                              fontSize: 26,
                              fontWeight: FontWeight.w900,
                              letterSpacing: -0.5,
                            ),
                          ),
                          const Text(
                            'Track your career progress',
                            style: TextStyle(
                              color: Colors.white70,
                              fontSize: 14,
                              fontWeight: FontWeight.w500,
                            ),
                          ),
                        ],
                      ),
                      Container(
                        padding: const EdgeInsets.all(12),
                        decoration: BoxDecoration(
                          color: Colors.white.withOpacity(0.2),
                          shape: BoxShape.circle,
                        ),
                        child: const Icon(Icons.check_circle_rounded, color: Colors.white, size: 24),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),

          // 2. Main content area
          SafeArea(
            child: Column(
              children: [
                const SizedBox(height: 110), // Gap below header title
                Expanded(
                  child: StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
                    stream: svc.watchAppliedJobs(),
                    builder: (context, snap) {
                      if (snap.hasError) return Center(child: Text('Error: ${snap.error}'));
                      if (!snap.hasData) return const Center(child: CircularProgressIndicator());

                      final appliedDocs = snap.data!.docs;
                      if (appliedDocs.isEmpty) {
                        return _buildEmptyState(context);
                      }

                      return ListView.separated(
                        padding: EdgeInsets.fromLTRB(
                          horizontalPadding,
                          16,
                          horizontalPadding,
                          40,
                        ),
                        itemCount: appliedDocs.length,
                        separatorBuilder: (_, __) => const SizedBox(height: 14),
                        itemBuilder: (context, i) {
                          final doc = appliedDocs[i];
                          final data = doc.data();

                          final jobId = (data['jobId'] ?? doc.id).toString();
                          final status = (data['status'] ?? 'submitted').toString();
                          final currentSalary = (data['currentSalary'] ?? '').toString();
                          final expectedSalary = (data['expectedSalary'] ?? '').toString();
                          final coverLetter = (data['coverLetter'] ?? '').toString();
                          final coverLetterGeneratedByAi =
                              data['coverLetterGeneratedByAi'] == true;
                          final jobSnapshot = Map<String, dynamic>.from(
                            (data['jobSnapshot'] as Map?) ?? const <String, dynamic>{},
                          );

                          String appliedOn = '';
                          final ts = data['appliedAt'];
                          if (ts is Timestamp) {
                            final dt = ts.toDate();
                            appliedOn = '${dt.day.toString().padLeft(2, '0')}/${dt.month.toString().padLeft(2, '0')}/${dt.year}';
                          }

                          if (jobSnapshot.isNotEmpty) {
                            return _AppliedJobCard(
                              title: (jobSnapshot['title'] ?? '').toString(),
                              dept: (jobSnapshot['department'] ?? '').toString(),
                              province: (jobSnapshot['province'] ?? '').toString(),
                              status: status,
                              appliedOn: appliedOn,
                              currentSalary: currentSalary,
                              expectedSalary: expectedSalary,
                              coverLetter: coverLetter,
                              coverLetterGeneratedByAi: coverLetterGeneratedByAi,
                              onOpen: () => context.push('/applied/${doc.id}'),
                            );
                          }

                          return StreamBuilder<DocumentSnapshot<Map<String, dynamic>>>(
                            stream: svc.watchJobById(jobId),
                            builder: (context, jobSnap) {
                              if (!jobSnap.hasData) return const _LoadingCard();

                              if (!(jobSnap.data?.exists ?? false)) {
                                return _AppliedJobCard(
                                  title: 'Applied Job',
                                  dept: 'Saved application record',
                                  province: '',
                                  status: status,
                                  appliedOn: appliedOn,
                                  currentSalary: currentSalary,
                                  expectedSalary: expectedSalary,
                                  coverLetter: coverLetter,
                                  coverLetterGeneratedByAi: coverLetterGeneratedByAi,
                                  onOpen: () => context.push('/applied/${doc.id}'),
                                );
                              }

                              final job = jobSnap.data!.data() ?? {};
                              return _AppliedJobCard(
                                title: (job['title'] ?? '').toString(),
                                dept: (job['department'] ?? '').toString(),
                                province: (job['province'] ?? '').toString(),
                                status: status,
                                appliedOn: appliedOn,
                                currentSalary: currentSalary,
                                expectedSalary: expectedSalary,
                                coverLetter: coverLetter,
                                coverLetterGeneratedByAi: coverLetterGeneratedByAi,
                                onOpen: () => context.push('/applied/${doc.id}'),
                              );
                            },
                          );
                        },
                      );
                    },
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildEmptyState(BuildContext context) {
    return Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Container(
            padding: const EdgeInsets.all(32),
            decoration: BoxDecoration(
              color: const Color(0xFF10B981).withOpacity(0.1),
              shape: BoxShape.circle,
            ),
            child: const Icon(Icons.rocket_launch_rounded, color: Color(0xFF10B981), size: 64),
          ),
          const SizedBox(height: 24),
          const Text(
            'Ready for your next move?',
            style: TextStyle(fontSize: 20, fontWeight: FontWeight.w900, color: Color(0xFF1E293B)),
          ),
          const SizedBox(height: 8),
          const Padding(
            padding: EdgeInsets.symmetric(horizontal: 40),
            child: Text(
              'Explore thousands of opportunities and start your application journey today.',
              textAlign: TextAlign.center,
              style: TextStyle(color: Color(0xFF64748B), height: 1.5),
            ),
          ),
          const SizedBox(height: 32),
          ElevatedButton(
            onPressed: () => context.go('/jobs'),
            style: ElevatedButton.styleFrom(
              backgroundColor: const Color(0xFF6366F1),
              foregroundColor: Colors.white,
              padding: const EdgeInsets.symmetric(horizontal: 32, vertical: 16),
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
              elevation: 0,
            ),
            child: const Text('Discover Jobs', style: TextStyle(fontWeight: FontWeight.w800)),
          ),
        ],
      ),
    );
  }
}

class _AppliedJobCard extends StatelessWidget {
  final String title;
  final String dept;
  final String province;
  final String status;
  final String appliedOn;
  final String currentSalary;
  final String expectedSalary;
  final String coverLetter;
  final bool coverLetterGeneratedByAi;
  final VoidCallback onOpen;

  const _AppliedJobCard({
    required this.title,
    required this.dept,
    required this.province,
    required this.status,
    required this.appliedOn,
    required this.currentSalary,
    required this.expectedSalary,
    required this.coverLetter,
    required this.coverLetterGeneratedByAi,
    required this.onOpen,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(22),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.04),
            blurRadius: 15,
            offset: const Offset(0, 8),
          ),
        ],
      ),
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: onOpen,
          borderRadius: BorderRadius.circular(22),
          child: Padding(
            padding: const EdgeInsets.all(18),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Container(
                      height: 44,
                      width: 44,
                      decoration: BoxDecoration(
                        color: const Color(0xFFF0FDF4),
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: const Icon(Icons.business_center_rounded, color: Color(0xFF10B981), size: 22),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            title.isEmpty ? '(Untitled Job)' : title,
                            style: const TextStyle(
                              fontSize: 16,
                              fontWeight: FontWeight.w900,
                              color: Color(0xFF1E293B),
                              height: 1.2,
                            ),
                          ),
                          const SizedBox(height: 4),
                          Text(
                            dept.isEmpty ? 'General Dept.' : dept,
                            style: TextStyle(fontSize: 12.5, color: Colors.grey.shade500, fontWeight: FontWeight.w500),
                          ),
                        ],
                      ),
                    ),
                    _StatusBadge(status: status),
                  ],
                ),
                const SizedBox(height: 14),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    _MetaPill(
                      icon: Icons.calendar_today_rounded,
                      label: appliedOn.isEmpty ? 'Date unavailable' : appliedOn,
                    ),
                    _MetaPill(
                      icon: Icons.location_on_outlined,
                      label: province.isEmpty ? 'Location not specified' : province,
                    ),
                    if (currentSalary.isNotEmpty || expectedSalary.isNotEmpty)
                      _MetaPill(
                        icon: Icons.payments_outlined,
                        label:
                            '${currentSalary.isEmpty ? '-' : currentSalary} -> ${expectedSalary.isEmpty ? '-' : expectedSalary}',
                      ),
                  ],
                ),
                if (coverLetter.trim().isNotEmpty) ...[
                  const SizedBox(height: 16),
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.all(14),
                    decoration: BoxDecoration(
                      color: const Color(0xFFF8FAFC),
                      borderRadius: BorderRadius.circular(16),
                      border: Border.all(color: const Color(0xFFE2E8F0)),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            const Expanded(
                              child: Text(
                                'Submitted cover letter',
                                style: TextStyle(
                                  fontSize: 13,
                                  fontWeight: FontWeight.w800,
                                  color: Color(0xFF1E293B),
                                ),
                              ),
                            ),
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 10,
                                vertical: 7,
                              ),
                              decoration: BoxDecoration(
                                color: coverLetterGeneratedByAi
                                    ? const Color(0xFFEEF2FF)
                                    : const Color(0xFFF1F5F9),
                                borderRadius: BorderRadius.circular(999),
                              ),
                              child: Text(
                                coverLetterGeneratedByAi ? 'AI-assisted' : 'Manual edit',
                                style: TextStyle(
                                  fontSize: 11.5,
                                  fontWeight: FontWeight.w800,
                                  color: coverLetterGeneratedByAi
                                      ? const Color(0xFF4338CA)
                                      : const Color(0xFF475569),
                                ),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 10),
                        Text(
                          coverLetter,
                          maxLines: 6,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            fontSize: 13.5,
                            color: Color(0xFF475569),
                            height: 1.55,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _StatusBadge extends StatelessWidget {
  final String status;
  const _StatusBadge({required this.status});

  @override
  Widget build(BuildContext context) {
    Color color;
    IconData icon;
    String label;

    switch (status.toLowerCase()) {
      case 'submitted':
        color = const Color(0xFF6366F1);
        icon = Icons.send_rounded;
        label = 'Submitted';
        break;
      case 'reviewing':
        color = const Color(0xFFF59E0B);
        icon = Icons.hourglass_empty_rounded;
        label = 'Reviewing';
        break;
      case 'shortlisted':
        color = const Color(0xFF10B981);
        icon = Icons.star_rounded;
        label = 'Shortlisted';
        break;
      case 'rejected':
        color = const Color(0xFFEF4444);
        icon = Icons.cancel_rounded;
        label = 'Rejected';
        break;
      case 'hired':
        color = const Color(0xFF8B5CF6);
        icon = Icons.verified_rounded;
        label = 'Hired';
        break;
      default:
        color = Colors.grey;
        icon = Icons.info_rounded;
        label = status;
    }

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(
        color: color.withOpacity(0.1),
        borderRadius: BorderRadius.circular(10),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 14, color: color),
          const SizedBox(width: 6),
          Text(
            label,
            style: TextStyle(
              fontSize: 11,
              fontWeight: FontWeight.w800,
              color: color,
            ),
          ),
        ],
      ),
    );
  }
}

class _MetaPill extends StatelessWidget {
  final IconData icon;
  final String label;

  const _MetaPill({required this.icon, required this.label});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      decoration: BoxDecoration(
        color: const Color(0xFFF8FAFC),
        borderRadius: BorderRadius.circular(999),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 13, color: const Color(0xFF64748B)),
          const SizedBox(width: 6),
          Text(
            label,
            style: const TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w700,
              color: Color(0xFF475569),
            ),
          ),
        ],
      ),
    );
  }
}

class _UnavailableCard extends StatelessWidget {
  final String jobId;
  const _UnavailableCard({required this.jobId});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: Colors.grey.shade100),
      ),
      child: Row(
        children: [
          const Icon(Icons.error_outline_rounded, color: Colors.orange, size: 20),
          const SizedBox(width: 12),
          Expanded(
            child: Text(
              'Job detail no longer available',
              style: TextStyle(color: Colors.grey.shade500, fontSize: 13, fontWeight: FontWeight.w500),
            ),
          ),
        ],
      ),
    );
  }
}

class _LoadingCard extends StatelessWidget {
  const _LoadingCard();

  @override
  Widget build(BuildContext context) {
    return Container(
      height: 140,
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(24),
      ),
      child: const Center(child: CircularProgressIndicator(strokeWidth: 2)),
    );
  }
}
