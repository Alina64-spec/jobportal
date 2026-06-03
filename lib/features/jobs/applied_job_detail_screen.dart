import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../services/providers.dart';

class AppliedJobDetailScreen extends ConsumerWidget {
  final String applicationId;

  const AppliedJobDetailScreen({
    super.key,
    required this.applicationId,
  });

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final jobService = ref.read(jobServiceProvider);
    final screenWidth = MediaQuery.of(context).size.width;
    final horizontalPadding = screenWidth < 640 ? 18.0 : 24.0;

    return StreamBuilder<DocumentSnapshot<Map<String, dynamic>>>(
      stream: jobService.watchAppliedDoc(applicationId),
      builder: (context, applicationSnap) {
        if (applicationSnap.hasError) {
          return Scaffold(
            appBar: AppBar(title: const Text('Application Details')),
            body: Center(child: Text('Error: ${applicationSnap.error}')),
          );
        }

        if (!applicationSnap.hasData) {
          return const Scaffold(
            backgroundColor: Color(0xFFF8FAFC),
            body: Center(child: CircularProgressIndicator()),
          );
        }

        final doc = applicationSnap.data!;
        if (!doc.exists) {
          return Scaffold(
            appBar: AppBar(title: const Text('Application Details')),
            body: const Center(child: Text('Application not found')),
          );
        }

        final data = doc.data() ?? <String, dynamic>{};
        final jobId = (data['jobId'] ?? applicationId).toString();
        final storedSnapshot = Map<String, dynamic>.from(
          (data['jobSnapshot'] as Map?) ?? const <String, dynamic>{},
        );

        if (storedSnapshot.isNotEmpty) {
          return _ApplicationDetailScaffold(
            applicationData: data,
            jobSnapshot: storedSnapshot,
            usingLiveFallback: false,
            horizontalPadding: horizontalPadding,
          );
        }

        return StreamBuilder<DocumentSnapshot<Map<String, dynamic>>>(
          stream: jobService.watchJobById(jobId),
          builder: (context, jobSnap) {
            if (!jobSnap.hasData) {
              return const Scaffold(
                backgroundColor: Color(0xFFF8FAFC),
                body: Center(child: CircularProgressIndicator()),
              );
            }

            final liveJob = jobSnap.data?.data() ?? <String, dynamic>{};

            return _ApplicationDetailScaffold(
              applicationData: data,
              jobSnapshot: liveJob,
              usingLiveFallback: true,
              horizontalPadding: horizontalPadding,
            );
          },
        );
      },
    );
  }
}

class _ApplicationDetailScaffold extends StatelessWidget {
  final Map<String, dynamic> applicationData;
  final Map<String, dynamic> jobSnapshot;
  final bool usingLiveFallback;
  final double horizontalPadding;

  const _ApplicationDetailScaffold({
    required this.applicationData,
    required this.jobSnapshot,
    required this.usingLiveFallback,
    required this.horizontalPadding,
  });

  @override
  Widget build(BuildContext context) {
    final title = (jobSnapshot['title'] ?? '').toString().trim();
    final department = (jobSnapshot['department'] ?? '').toString().trim();
    final province = (jobSnapshot['province'] ?? '').toString().trim();
    final description = (jobSnapshot['description'] ?? '').toString().trim();
    final responsibilities =
        (jobSnapshot['responsibilities'] ?? '').toString().trim();
    final degreeLevel = (jobSnapshot['degreeLevel'] ?? '').toString().trim();
    final degreeArea = (jobSnapshot['degreeArea'] ?? '').toString().trim();
    final project = (jobSnapshot['project'] ?? '').toString().trim();

    final status = (applicationData['status'] ?? 'submitted').toString().trim();
    final currentSalary =
        (applicationData['currentSalary'] ?? '').toString().trim();
    final expectedSalary =
        (applicationData['expectedSalary'] ?? '').toString().trim();
    final coverLetter =
        (applicationData['coverLetter'] ?? '').toString().trim();
    final coverLetterGeneratedByAi =
        applicationData['coverLetterGeneratedByAi'] == true;

    final appliedAt = applicationData['appliedAt'];
    final appliedDate = _formatTimestamp(appliedAt);

    return Scaffold(
      backgroundColor: const Color(0xFFF8FAFC),
      body: Stack(
        children: [
          Positioned(
            top: 0,
            left: 0,
            right: 0,
            height: 250,
            child: Container(
              decoration: const BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                  colors: [Color(0xFF0F172A), Color(0xFF4338CA)],
                ),
              ),
              child: SafeArea(
                bottom: false,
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
                      IconButton(
                        onPressed: () {
                          if (context.canPop()) {
                            context.pop();
                          } else {
                            context.go('/applied');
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
                      const SizedBox(height: 20),
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 10,
                          vertical: 6,
                        ),
                        decoration: BoxDecoration(
                          color: Colors.white.withOpacity(0.16),
                          borderRadius: BorderRadius.circular(999),
                        ),
                        child: const Text(
                          'Application Details',
                          style: TextStyle(
                            color: Colors.white,
                            fontSize: 12,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                      ),
                      const SizedBox(height: 14),
                      Text(
                        title.isEmpty ? 'Applied Job' : title,
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 26,
                          fontWeight: FontWeight.w900,
                          height: 1.1,
                        ),
                      ),
                      const SizedBox(height: 8),
                      Text(
                        department.isEmpty ? 'Saved application record' : department,
                        style: const TextStyle(
                          color: Colors.white70,
                          fontSize: 14,
                          fontWeight: FontWeight.w500,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
          SafeArea(
            child: SingleChildScrollView(
              padding: EdgeInsets.fromLTRB(
                horizontalPadding,
                156,
                horizontalPadding,
                30,
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.all(20),
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(26),
                      boxShadow: [
                        BoxShadow(
                          color: Colors.black.withOpacity(0.04),
                          blurRadius: 18,
                          offset: const Offset(0, 10),
                        ),
                      ],
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Expanded(child: _StatusBadge(status: status)),
                            if (usingLiveFallback)
                              Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 10,
                                  vertical: 7,
                                ),
                                decoration: BoxDecoration(
                                  color: const Color(0xFFFFF7ED),
                                  borderRadius: BorderRadius.circular(999),
                                ),
                                child: const Text(
                                  'Live job fallback',
                                  style: TextStyle(
                                    color: Color(0xFFC2410C),
                                    fontSize: 11.5,
                                    fontWeight: FontWeight.w800,
                                  ),
                                ),
                              ),
                          ],
                        ),
                        const SizedBox(height: 16),
                        Wrap(
                          spacing: 10,
                          runSpacing: 10,
                          children: [
                            _InfoChip(
                              icon: Icons.calendar_today_rounded,
                              label: appliedDate.isEmpty
                                  ? 'Applied date unavailable'
                                  : appliedDate,
                            ),
                            if (province.isNotEmpty)
                              _InfoChip(
                                icon: Icons.location_on_outlined,
                                label: province,
                              ),
                            if (currentSalary.isNotEmpty || expectedSalary.isNotEmpty)
                              _InfoChip(
                                icon: Icons.payments_outlined,
                                label:
                                    '${currentSalary.isEmpty ? '-' : currentSalary} -> ${expectedSalary.isEmpty ? '-' : expectedSalary}',
                              ),
                          ],
                        ),
                        if (usingLiveFallback) ...[
                          const SizedBox(height: 14),
                          const Text(
                            'This application was created before job snapshots were saved, so the current live job data is shown here.',
                            style: TextStyle(
                              fontSize: 12.5,
                              color: Color(0xFF64748B),
                              height: 1.45,
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),
                  const SizedBox(height: 18),
                  _DetailCard(
                    title: 'Submitted Cover Letter',
                    trailing: Container(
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
                          color: coverLetterGeneratedByAi
                              ? const Color(0xFF4338CA)
                              : const Color(0xFF475569),
                          fontSize: 11.5,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        SelectableText(
                          coverLetter.isEmpty
                              ? 'No cover letter was saved with this application.'
                              : coverLetter,
                          style: const TextStyle(
                            fontSize: 14.5,
                            color: Color(0xFF475569),
                            height: 1.7,
                          ),
                        ),
                        if (coverLetter.isNotEmpty) ...[
                          const SizedBox(height: 16),
                          Align(
                            alignment: Alignment.centerRight,
                            child: OutlinedButton.icon(
                              onPressed: () async {
                                await Clipboard.setData(
                                  ClipboardData(text: coverLetter),
                                );
                                if (!context.mounted) return;
                                ScaffoldMessenger.of(context).showSnackBar(
                                  const SnackBar(
                                    content: Text('Cover letter copied'),
                                  ),
                                );
                              },
                              style: OutlinedButton.styleFrom(
                                foregroundColor: const Color(0xFF6366F1),
                                side: const BorderSide(color: Color(0xFFC7D2FE)),
                                shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(14),
                                ),
                              ),
                              icon: const Icon(Icons.copy_rounded, size: 18),
                              label: const Text(
                                'Copy',
                                style: TextStyle(fontWeight: FontWeight.w800),
                              ),
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),
                  const SizedBox(height: 18),
                  _DetailCard(
                    title: 'Saved Job Snapshot',
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        if (degreeLevel.isNotEmpty || degreeArea.isNotEmpty) ...[
                          Wrap(
                            spacing: 8,
                            runSpacing: 8,
                            children: [
                              if (degreeLevel.isNotEmpty)
                                _InfoChip(
                                  icon: Icons.school_rounded,
                                  label: degreeLevel,
                                ),
                              if (degreeArea.isNotEmpty)
                                _InfoChip(
                                  icon: Icons.category_rounded,
                                  label: degreeArea,
                                ),
                            ],
                          ),
                          const SizedBox(height: 16),
                        ],
                        if (project.isNotEmpty) ...[
                          _SectionLabel('Project Context'),
                          const SizedBox(height: 8),
                          _BodyText(project),
                          const SizedBox(height: 16),
                        ],
                        if (description.isNotEmpty) ...[
                          _SectionLabel('Description'),
                          const SizedBox(height: 8),
                          _BodyText(description),
                          const SizedBox(height: 16),
                        ],
                        if (responsibilities.isNotEmpty) ...[
                          _SectionLabel('Responsibilities'),
                          const SizedBox(height: 8),
                          ...responsibilities
                              .split('\n')
                              .where((line) => line.trim().isNotEmpty)
                              .map(
                                (line) => Padding(
                                  padding: const EdgeInsets.only(bottom: 8),
                                  child: Row(
                                    crossAxisAlignment: CrossAxisAlignment.start,
                                    children: [
                                      Container(
                                        margin: const EdgeInsets.only(top: 7),
                                        width: 6,
                                        height: 6,
                                        decoration: const BoxDecoration(
                                          color: Color(0xFF6366F1),
                                          shape: BoxShape.circle,
                                        ),
                                      ),
                                      const SizedBox(width: 10),
                                      Expanded(
                                        child: _BodyText(line.trim()),
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                        ] else if (description.isEmpty && project.isEmpty) ...[
                          const _BodyText(
                            'This application has limited saved job snapshot details.',
                          ),
                        ],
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
  }

  String _formatTimestamp(dynamic ts) {
    if (ts is Timestamp) {
      final dt = ts.toDate();
      return '${dt.day.toString().padLeft(2, '0')}/${dt.month.toString().padLeft(2, '0')}/${dt.year}';
    }
    return '';
  }
}

class _DetailCard extends StatelessWidget {
  final String title;
  final Widget child;
  final Widget? trailing;

  const _DetailCard({
    required this.title,
    required this.child,
    this.trailing,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(24),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.04),
            blurRadius: 18,
            offset: const Offset(0, 10),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: Text(
                  title,
                  style: const TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.w900,
                    color: Color(0xFF1E293B),
                  ),
                ),
              ),
              if (trailing != null) trailing!,
            ],
          ),
          const SizedBox(height: 16),
          child,
        ],
      ),
    );
  }
}

class _InfoChip extends StatelessWidget {
  final IconData icon;
  final String label;

  const _InfoChip({
    required this.icon,
    required this.label,
  });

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
          Icon(icon, size: 14, color: const Color(0xFF64748B)),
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

class _SectionLabel extends StatelessWidget {
  final String text;

  const _SectionLabel(this.text);

  @override
  Widget build(BuildContext context) {
    return Text(
      text,
      style: const TextStyle(
        fontSize: 13,
        fontWeight: FontWeight.w800,
        color: Color(0xFF1E293B),
      ),
    );
  }
}

class _BodyText extends StatelessWidget {
  final String text;

  const _BodyText(this.text);

  @override
  Widget build(BuildContext context) {
    return Text(
      text,
      style: const TextStyle(
        fontSize: 14.5,
        color: Color(0xFF475569),
        height: 1.6,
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
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
      decoration: BoxDecoration(
        color: color.withOpacity(0.1),
        borderRadius: BorderRadius.circular(12),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 14, color: color),
          const SizedBox(width: 6),
          Text(
            label,
            style: TextStyle(
              fontSize: 11.5,
              fontWeight: FontWeight.w800,
              color: color,
            ),
          ),
        ],
      ),
    );
  }
}
