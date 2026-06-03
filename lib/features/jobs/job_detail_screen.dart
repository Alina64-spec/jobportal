import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter/services.dart';
import 'package:go_router/go_router.dart';

import '../../services/providers.dart';

class JobDetailScreen extends ConsumerWidget {
  final String jobId;

  const JobDetailScreen({
    super.key,
    required this.jobId,
  });

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final jobSvc = ref.read(jobServiceProvider);
    final screenWidth = MediaQuery.of(context).size.width;
    final horizontalPadding = screenWidth < 640 ? 18.0 : 24.0;

    return StreamBuilder(
      stream: jobSvc.watchJobById(jobId),
      builder: (context, snap) {
        if (snap.hasError) {
          return Scaffold(
            appBar: AppBar(title: const Text('Job Details')),
            body: Center(child: Text('Error: ${snap.error}', style: const TextStyle(color: Colors.red))),
          );
        }

        if (!snap.hasData) {
          return const Scaffold(body: Center(child: CircularProgressIndicator()));
        }

        if (!(snap.data!.exists)) {
          return Scaffold(
            appBar: AppBar(title: const Text('Job Details')),
            body: const Center(child: Text('Job not found')),
          );
        }

        final job = snap.data!.data() ?? <String, dynamic>{};
        final title = (job['title'] ?? '').toString().trim();
        final department = (job['department'] ?? '').toString();
        final project = (job['project'] ?? '').toString();
        final province = (job['province'] ?? '').toString();
        final degreeLevel = (job['degreeLevel'] ?? '').toString();
        final degreeArea = (job['degreeArea'] ?? '').toString();
        final description = (job['description'] ?? '').toString();
        final responsibilities = (job['responsibilities'] ?? '').toString();
        final lastDate = job['lastApplyDate'];

        return Scaffold(
          backgroundColor: const Color(0xFFF8FAFC),
          body: Stack(
            children: [
              NestedScrollView(
                headerSliverBuilder: (context, innerBoxIsScrolled) {
                  return [
                    SliverAppBar(
                      expandedHeight: 224.0,
                      floating: false,
                      pinned: true,
                      elevation: 0,
                      backgroundColor: const Color(0xFF6366F1),
                      leading: IconButton(
                        icon: const Icon(Icons.arrow_back_ios_new_rounded, color: Colors.white, size: 20),
                        onPressed: () {
                          if (context.canPop()) {
                            context.pop();
                          } else {
                            context.go('/jobs');
                          }
                        },
                      ),
                      actions: [
                        StreamBuilder(
                          stream: jobSvc.watchSavedDoc(jobId),
                          builder: (context, s) {
                            final saved = (s.data?.exists ?? false);
                            return IconButton(
                              icon: Icon(
                                saved ? Icons.favorite_rounded : Icons.favorite_border_rounded,
                                color: saved ? const Color(0xFFF43F5E) : Colors.white,
                              ),
                              onPressed: () => jobSvc.toggleSaveJob(jobId, saved),
                            );
                          },
                        ),
                        const SizedBox(width: 8),
                      ],
                      flexibleSpace: FlexibleSpaceBar(
                        background: Container(
                          decoration: const BoxDecoration(
                            gradient: LinearGradient(
                              begin: Alignment.topLeft,
                              end: Alignment.bottomRight,
                              colors: [Color(0xFF6366F1), Color(0xFF8B5CF6)],
                            ),
                          ),
                          child: Column(
                            mainAxisAlignment: MainAxisAlignment.end,
                            children: [
                              Padding(
                                padding: EdgeInsets.fromLTRB(horizontalPadding, 0, horizontalPadding, 36),
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Container(
                                      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                                      decoration: BoxDecoration(
                                        color: Colors.white.withOpacity(0.2),
                                        borderRadius: BorderRadius.circular(999),
                                      ),
                                      child: Text(
                                        department.isEmpty ? 'General' : department,
                                        style: const TextStyle(color: Colors.white, fontSize: 12, fontWeight: FontWeight.bold),
                                      ),
                                    ),
                                    const SizedBox(height: 12),
                                    Text(
                                      title,
                                      style: const TextStyle(
                                        color: Colors.white,
                                        fontSize: 24,
                                        fontWeight: FontWeight.w900,
                                        height: 1.1,
                                      ),
                                    ),
                                    const SizedBox(height: 12),
                                    Row(
                                      children: [
                                        const Icon(Icons.location_on_rounded, color: Colors.white70, size: 16),
                                        const SizedBox(width: 4),
                                        Text(
                                          province.isEmpty ? 'Not specified' : province,
                                          style: const TextStyle(color: Colors.white70, fontSize: 14, fontWeight: FontWeight.w500),
                                        ),
                                        const SizedBox(width: 16),
                                        const Icon(Icons.calendar_today_rounded, color: Colors.white70, size: 16),
                                        const SizedBox(width: 4),
                                        Text(
                                          _formatTimestamp(lastDate),
                                          style: const TextStyle(color: Colors.white70, fontSize: 14, fontWeight: FontWeight.w500),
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
                    ),
                  ];
                },
                body: Container(
                  decoration: const BoxDecoration(
                    color: Color(0xFFF8FAFC),
                    borderRadius: BorderRadius.only(
                      topLeft: Radius.circular(32),
                      topRight: Radius.circular(32),
                    ),
                  ),
                  child: SingleChildScrollView(
                    padding: EdgeInsets.fromLTRB(horizontalPadding, 26, horizontalPadding, 120),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        // Quick Stats
                        Wrap(
                          spacing: 12,
                          runSpacing: 12,
                          children: [
                            _InfoCard(label: 'Experience', value: '3-5 Years', icon: Icons.work_history_rounded, color: Color(0xFFEEF2FF), iconColor: Color(0xFF6366F1)),
                            _InfoCard(label: 'Type', value: 'Full-time', icon: Icons.timer_rounded, color: Color(0xFFF0FDF4), iconColor: Color(0xFF22C55E)),
                          ],
                        ),
                        const SizedBox(height: 26),
                        _AiJobMatchCard(job: job),
                        const SizedBox(height: 22),

                        // Degree Requirements
                        if (degreeLevel.isNotEmpty || degreeArea.isNotEmpty) ...[
                          _DetailSection(
                            title: 'Requirements',
                            child: Wrap(
                              spacing: 10,
                              runSpacing: 10,
                              children: [
                                if (degreeLevel.isNotEmpty) _Tag(label: degreeLevel, icon: Icons.school_rounded),
                                if (degreeArea.isNotEmpty) _Tag(label: degreeArea, icon: Icons.category_rounded),
                              ],
                            ),
                          ),
                          const SizedBox(height: 22),
                        ],

                        // Project
                        if (project.isNotEmpty) ...[
                          _DetailSection(
                            title: 'Project Context',
                            child: Text(project, style: TextStyle(fontSize: 14.5, color: Colors.grey.shade600, height: 1.5)),
                          ),
                          const SizedBox(height: 22),
                        ],

                        // Description
                        if (description.isNotEmpty) ...[
                          _DetailSection(
                            title: 'Description',
                            child: Text(description, style: TextStyle(fontSize: 14.5, color: Colors.grey.shade600, height: 1.6)),
                          ),
                          const SizedBox(height: 22),
                        ],

                        // Responsibilities
                        if (responsibilities.isNotEmpty) ...[
                          _DetailSection(
                            title: 'Responsibilities',
                            child: Column(
                              children: responsibilities.split('\n').where((s) => s.trim().isNotEmpty).map((line) => Padding(
                                padding: const EdgeInsets.only(bottom: 8),
                                child: Row(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Container(
                                      margin: const EdgeInsets.only(top: 8),
                                      width: 6,
                                      height: 6,
                                      decoration: const BoxDecoration(color: Color(0xFF6366F1), shape: BoxShape.circle),
                                    ),
                                    const SizedBox(width: 12),
                                    Expanded(child: Text(line.trim(), style: TextStyle(fontSize: 14.5, color: Colors.grey.shade600, height: 1.5))),
                                  ],
                                ),
                              )).toList(),
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),
                ),
              ),

              // Sticky Bottom Action Bar
              Positioned(
                bottom: 0,
                left: 0,
                right: 0,
                child: Container(
                  padding: EdgeInsets.fromLTRB(horizontalPadding, 18, horizontalPadding, 28),
                  decoration: BoxDecoration(
                    color: Colors.white,
                    boxShadow: [
                      BoxShadow(color: Colors.black.withOpacity(0.05), blurRadius: 20, offset: const Offset(0, -10)),
                    ],
                  ),
                  child: StreamBuilder(
                    stream: jobSvc.watchAppliedDoc(jobId),
                    builder: (context, appliedSnap) {
                      final applied = (appliedSnap.data?.exists ?? false);

                      return SizedBox(
                        height: 56,
                        width: double.infinity,
                        child: ElevatedButton(
                          onPressed: applied ? null : () => _showApplyDialog(context, ref, jobId, job),
                          style: ElevatedButton.styleFrom(
                            backgroundColor: const Color(0xFF6366F1),
                            foregroundColor: Colors.white,
                            disabledBackgroundColor: Colors.grey.shade200,
                            disabledForegroundColor: Colors.grey.shade500,
                            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
                            elevation: 0,
                          ),
                          child: Text(
                            applied ? 'Already Applied' : 'Apply for this Job',
                            style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w800),
                          ),
                        ),
                      );
                    },
                  ),
                ),
              ),
            ],
          ),
        );
      },
    );
  }

  String _formatTimestamp(dynamic ts) {
    if (ts is dynamic && ts.runtimeType.toString() == 'Timestamp') {
      final dt = ts.toDate();
      return '${dt.day}/${dt.month}/${dt.year}';
    }
    return 'No deadline';
  }

  Future<void> _showApplyDialog(
      BuildContext context,
      WidgetRef ref,
      String jobId,
      Map<String, dynamic> job,
      ) async {
    final jobTitle = (job['title'] ?? '').toString().trim();
    final current = TextEditingController();
    final expected = TextEditingController();
    final coverLetter = TextEditingController();
    bool submitting = false;
    bool generatingLetter = false;
    bool coverLetterGeneratedByAi = false;

    await showGeneralDialog(
      context: context,
      barrierDismissible: true,
      barrierLabel: 'Apply',
      transitionDuration: const Duration(milliseconds: 300),
      pageBuilder: (dialogCtx, anim1, anim2) {
        return StatefulBuilder(
          builder: (dialogCtx, setState) {
            return Center(
              child: Material(
                color: Colors.transparent,
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 720),
                  child: Container(
                    width: MediaQuery.of(context).size.width * 0.9,
                    constraints: BoxConstraints(
                      maxHeight: MediaQuery.of(context).size.height * 0.88,
                    ),
                    padding: const EdgeInsets.all(24),
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(28),
                    ),
                    child: SingleChildScrollView(
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Center(
                            child: Text(
                              'Apply for Position',
                              style: TextStyle(fontSize: 22, fontWeight: FontWeight.w900, color: Color(0xFF1E293B)),
                            ),
                          ),
                          const SizedBox(height: 8),
                          Center(
                            child: Text(
                              jobTitle,
                              textAlign: TextAlign.center,
                              style: TextStyle(fontSize: 14, color: Colors.grey.shade500, fontWeight: FontWeight.w500),
                            ),
                          ),
                          const SizedBox(height: 24),
                          _f('Current Salary', current, Icons.payments_outlined),
                          const SizedBox(height: 16),
                          _f('Expected Salary', expected, Icons.trending_up_rounded),
                          const SizedBox(height: 22),
                          Row(
                            children: [
                              const Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      'Cover Letter',
                                      style: TextStyle(
                                        fontSize: 15,
                                        fontWeight: FontWeight.w800,
                                        color: Color(0xFF1E293B),
                                      ),
                                    ),
                                    SizedBox(height: 4),
                                    Text(
                                      'Generate it with AI, then edit before submitting.',
                                      style: TextStyle(
                                        fontSize: 12.5,
                                        color: Color(0xFF64748B),
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                              const SizedBox(width: 12),
                              OutlinedButton.icon(
                                onPressed: generatingLetter || submitting
                                    ? null
                                    : () async {
                                  FocusScope.of(dialogCtx).unfocus();
                                  setState(() => generatingLetter = true);
                                  try {
                                    final result = await ref
                                        .read(jobAiServiceProvider)
                                        .generateCoverLetter(job);
                                    coverLetter.text = result.text;
                                    coverLetterGeneratedByAi = result.usedAi;
                                    if (context.mounted) {
                                      ScaffoldMessenger.of(context).showSnackBar(
                                        SnackBar(
                                          content: Text(
                                            result.usedAi
                                                ? 'AI cover letter generated'
                                                : 'Fallback cover letter generated',
                                          ),
                                        ),
                                      );
                                    }
                                  } catch (e) {
                                    if (context.mounted) {
                                      ScaffoldMessenger.of(context).showSnackBar(
                                        SnackBar(content: Text('Failed: $e')),
                                      );
                                    }
                                  } finally {
                                    if (dialogCtx.mounted) {
                                      setState(() => generatingLetter = false);
                                    }
                                  }
                                },
                                style: OutlinedButton.styleFrom(
                                  foregroundColor: const Color(0xFF6366F1),
                                  side: const BorderSide(color: Color(0xFFC7D2FE)),
                                  padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                                  shape: RoundedRectangleBorder(
                                    borderRadius: BorderRadius.circular(14),
                                  ),
                                ),
                                icon: generatingLetter
                                    ? const SizedBox(
                                        width: 16,
                                        height: 16,
                                        child: CircularProgressIndicator(strokeWidth: 2),
                                      )
                                    : const Icon(Icons.auto_awesome_rounded, size: 18),
                                label: Text(generatingLetter ? 'Generating...' : 'Generate with AI'),
                              ),
                            ],
                          ),
                          const SizedBox(height: 14),
                          TextField(
                            controller: coverLetter,
                            minLines: 8,
                            maxLines: 12,
                            onChanged: (_) => setState(() {}),
                            decoration: InputDecoration(
                              hintText: 'Write or generate a cover letter for this application...',
                              filled: true,
                              fillColor: const Color(0xFFF8FAFC),
                              border: OutlineInputBorder(
                                borderRadius: BorderRadius.circular(18),
                                borderSide: BorderSide.none,
                              ),
                              contentPadding: const EdgeInsets.all(16),
                            ),
                          ),
                          const SizedBox(height: 10),
                          Container(
                            width: double.infinity,
                            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                            decoration: BoxDecoration(
                              color: const Color(0xFFF8FAFC),
                              borderRadius: BorderRadius.circular(14),
                            ),
                            child: Text(
                              coverLetter.text.trim().isEmpty
                                  ? 'Add a cover letter before submitting this application.'
                                  : (coverLetterGeneratedByAi
                                      ? 'This draft was generated with AI. You can still edit it before applying.'
                                      : 'This cover letter will be submitted exactly as written here.'),
                              style: const TextStyle(
                                fontSize: 12.5,
                                color: Color(0xFF64748B),
                                height: 1.45,
                              ),
                            ),
                          ),
                          const SizedBox(height: 28),
                          Row(
                            children: [
                              Expanded(
                                child: TextButton(
                                  onPressed: submitting ? null : () => Navigator.pop(dialogCtx),
                                  child: Text('Cancel', style: TextStyle(color: Colors.grey.shade600, fontWeight: FontWeight.w600)),
                                ),
                              ),
                              const SizedBox(width: 12),
                              Expanded(
                                flex: 2,
                                child: ElevatedButton(
                                  onPressed: submitting || generatingLetter
                                      ? null
                                      : () async {
                                    final finalCoverLetter = coverLetter.text.trim();
                                    if (finalCoverLetter.isEmpty) {
                                      ScaffoldMessenger.of(context).showSnackBar(
                                        const SnackBar(
                                          content: Text('Please add a cover letter before submitting'),
                                        ),
                                      );
                                      return;
                                    }

                                    setState(() => submitting = true);
                                    try {
                                      await ref.read(jobServiceProvider).applyJob(
                                        jobId: jobId,
                                        jobSnapshot: Map<String, dynamic>.from(job),
                                        currentSalary: current.text.trim(),
                                        expectedSalary: expected.text.trim(),
                                        coverLetter: finalCoverLetter,
                                        coverLetterGeneratedByAi: coverLetterGeneratedByAi,
                                      );
                                      if (dialogCtx.mounted) context.pop();
                                      if (context.mounted) {
                                        ScaffoldMessenger.of(context).showSnackBar(
                                          const SnackBar(content: Text('Applied Successfully ✅')),
                                        );
                                      }
                                    } catch (e) {
                                      if (context.mounted) {
                                        ScaffoldMessenger.of(context).showSnackBar(
                                          SnackBar(content: Text('Failed: $e')),
                                        );
                                      }
                                    } finally {
                                      if (dialogCtx.mounted) setState(() => submitting = false);
                                    }
                                  },
                                  style: ElevatedButton.styleFrom(
                                    backgroundColor: const Color(0xFF6366F1),
                                    foregroundColor: Colors.white,
                                    padding: const EdgeInsets.symmetric(vertical: 16),
                                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                                    elevation: 0,
                                  ),
                                  child: submitting
                                      ? const SizedBox(width: 20, height: 20, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white))
                                      : const Text('Submit Application', style: TextStyle(fontWeight: FontWeight.w800)),
                                ),
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            );
          },
        );
      },
      transitionBuilder: (context, anim1, anim2, child) {
        return ScaleTransition(scale: anim1, child: child);
      },
    );
  }

  Widget _f(String label, TextEditingController controller, IconData icon) {
    return TextField(
      controller: controller,
      keyboardType: TextInputType.number,
      decoration: InputDecoration(
        labelText: label,
        prefixIcon: Icon(icon, size: 20, color: const Color(0xFF6366F1)),
        filled: true,
        fillColor: const Color(0xFFF8FAFC),
        border: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: BorderSide.none),
        contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
      ),
    );
  }
}

class _InfoCard extends StatelessWidget {
  final String label;
  final String value;
  final IconData icon;
  final Color color;
  final Color iconColor;

  const _InfoCard({required this.label, required this.value, required this.icon, required this.color, required this.iconColor});

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: 170,
      child: Container(
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(color: color, borderRadius: BorderRadius.circular(18)),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Icon(icon, color: iconColor, size: 22),
            const SizedBox(height: 10),
            Text(label, style: TextStyle(fontSize: 11.5, color: iconColor.withOpacity(0.8), fontWeight: FontWeight.w600)),
            const SizedBox(height: 4),
            Text(value, style: const TextStyle(fontSize: 14.5, fontWeight: FontWeight.w900, color: Color(0xFF1E293B))),
          ],
        ),
      ),
    );
  }
}

class _AiJobMatchCard extends ConsumerWidget {
  final Map<String, dynamic> job;

  const _AiJobMatchCard({
    required this.job,
  });

  void _openCoverLetterSheet(BuildContext context, WidgetRef ref) {
    final messenger = ScaffoldMessenger.of(context);

    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (sheetContext) {
        return DraggableScrollableSheet(
          initialChildSize: 0.76,
          minChildSize: 0.48,
          maxChildSize: 0.92,
          expand: false,
          builder: (context, scrollController) {
            return Container(
              decoration: const BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
              ),
              child: FutureBuilder(
                future: ref.read(jobAiServiceProvider).generateCoverLetter(job),
                builder: (context, snapshot) {
                  if (snapshot.connectionState == ConnectionState.waiting) {
                    return Padding(
                      padding: const EdgeInsets.fromLTRB(24, 24, 24, 32),
                      child: Column(
                        children: [
                          Container(
                            width: 46,
                            height: 5,
                            decoration: BoxDecoration(
                              color: const Color(0xFFE2E8F0),
                              borderRadius: BorderRadius.circular(999),
                            ),
                          ),
                          const Spacer(),
                          const SizedBox(
                            width: 32,
                            height: 32,
                            child: CircularProgressIndicator(strokeWidth: 2.5),
                          ),
                          const SizedBox(height: 18),
                          const Text(
                            'Generating your cover letter...',
                            style: TextStyle(
                              fontSize: 16,
                              fontWeight: FontWeight.w800,
                              color: Color(0xFF1E293B),
                            ),
                          ),
                          const SizedBox(height: 8),
                          const Text(
                            'We are using your saved portfolio and this job detail to draft a professional version.',
                            textAlign: TextAlign.center,
                            style: TextStyle(
                              color: Color(0xFF64748B),
                              height: 1.5,
                            ),
                          ),
                          const Spacer(),
                        ],
                      ),
                    );
                  }

                  if (snapshot.hasError || !snapshot.hasData) {
                    return Padding(
                      padding: const EdgeInsets.fromLTRB(24, 24, 24, 32),
                      child: Column(
                        children: [
                          Container(
                            width: 46,
                            height: 5,
                            decoration: BoxDecoration(
                              color: const Color(0xFFE2E8F0),
                              borderRadius: BorderRadius.circular(999),
                            ),
                          ),
                          const SizedBox(height: 24),
                          const Icon(
                            Icons.error_outline_rounded,
                            size: 36,
                            color: Color(0xFFDC2626),
                          ),
                          const SizedBox(height: 14),
                          const Text(
                            'Cover letter generation is not available right now.',
                            textAlign: TextAlign.center,
                            style: TextStyle(
                              fontSize: 16,
                              fontWeight: FontWeight.w800,
                              color: Color(0xFF1E293B),
                            ),
                          ),
                          const SizedBox(height: 10),
                          const Text(
                            'Try again in a moment. Your portfolio data is still safe.',
                            textAlign: TextAlign.center,
                            style: TextStyle(
                              color: Color(0xFF64748B),
                              height: 1.5,
                            ),
                          ),
                          const Spacer(),
                          SizedBox(
                            width: double.infinity,
                            child: OutlinedButton(
                              onPressed: () => Navigator.of(sheetContext).pop(),
                              style: OutlinedButton.styleFrom(
                                foregroundColor: const Color(0xFF475569),
                                padding: const EdgeInsets.symmetric(vertical: 14),
                                shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(16),
                                ),
                              ),
                              child: const Text('Close'),
                            ),
                          ),
                        ],
                      ),
                    );
                  }

                  final result = snapshot.data!;

                  return Padding(
                    padding: const EdgeInsets.fromLTRB(24, 18, 24, 24),
                    child: Column(
                      children: [
                        Container(
                          width: 46,
                          height: 5,
                          decoration: BoxDecoration(
                            color: const Color(0xFFE2E8F0),
                            borderRadius: BorderRadius.circular(999),
                          ),
                        ),
                        const SizedBox(height: 18),
                        Expanded(
                          child: ListView(
                            controller: scrollController,
                            children: [
                              Row(
                                children: [
                                  Container(
                                    padding: const EdgeInsets.all(12),
                                    decoration: BoxDecoration(
                                      color: const Color(0xFFEEF2FF),
                                      borderRadius: BorderRadius.circular(16),
                                    ),
                                    child: const Icon(
                                      Icons.description_rounded,
                                      color: Color(0xFF6366F1),
                                    ),
                                  ),
                                  const SizedBox(width: 14),
                                  Expanded(
                                    child: Column(
                                      crossAxisAlignment: CrossAxisAlignment.start,
                                      children: [
                                        const Text(
                                          'AI Cover Letter',
                                          style: TextStyle(
                                            fontSize: 18,
                                            fontWeight: FontWeight.w900,
                                            color: Color(0xFF1E293B),
                                          ),
                                        ),
                                        const SizedBox(height: 4),
                                        Text(
                                          result.usedAi
                                              ? 'Generated with Gemini using your saved portfolio.'
                                              : 'Generated from your portfolio using the built-in smart fallback.',
                                          style: const TextStyle(
                                            color: Color(0xFF64748B),
                                            height: 1.45,
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                ],
                              ),
                              const SizedBox(height: 18),
                              Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 12,
                                  vertical: 9,
                                ),
                                decoration: BoxDecoration(
                                  color: result.usedAi
                                      ? const Color(0xFFEEF2FF)
                                      : const Color(0xFFF8FAFC),
                                  borderRadius: BorderRadius.circular(999),
                                ),
                                child: Text(
                                  result.usedAi ? 'AI mode' : 'Smart fallback mode',
                                  style: TextStyle(
                                    color: result.usedAi
                                        ? const Color(0xFF4338CA)
                                        : const Color(0xFF475569),
                                    fontSize: 12,
                                    fontWeight: FontWeight.w800,
                                  ),
                                ),
                              ),
                              const SizedBox(height: 18),
                              Container(
                                width: double.infinity,
                                padding: const EdgeInsets.all(18),
                                decoration: BoxDecoration(
                                  color: const Color(0xFFF8FAFC),
                                  borderRadius: BorderRadius.circular(20),
                                  border: Border.all(color: const Color(0xFFE2E8F0)),
                                ),
                                child: SelectableText(
                                  result.text,
                                  style: const TextStyle(
                                    fontSize: 14.5,
                                    color: Color(0xFF334155),
                                    height: 1.65,
                                  ),
                                ),
                              ),
                              const SizedBox(height: 14),
                              const Text(
                                'Review it before sending so it matches your voice and the role exactly.',
                                style: TextStyle(
                                  fontSize: 12.5,
                                  color: Color(0xFF64748B),
                                  height: 1.45,
                                ),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(height: 16),
                        Row(
                          children: [
                            Expanded(
                              child: OutlinedButton.icon(
                                onPressed: () => Navigator.of(sheetContext).pop(),
                                style: OutlinedButton.styleFrom(
                                  foregroundColor: const Color(0xFF475569),
                                  padding: const EdgeInsets.symmetric(vertical: 14),
                                  side: const BorderSide(color: Color(0xFFD7DEEA)),
                                  shape: RoundedRectangleBorder(
                                    borderRadius: BorderRadius.circular(16),
                                  ),
                                ),
                                icon: const Icon(Icons.close_rounded, size: 18),
                                label: const Text('Close'),
                              ),
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              child: ElevatedButton.icon(
                                onPressed: () async {
                                  await Clipboard.setData(
                                    ClipboardData(text: result.text),
                                  );
                                  if (!context.mounted) return;
                                  messenger.showSnackBar(
                                    const SnackBar(
                                      content: Text('Cover letter copied'),
                                    ),
                                  );
                                },
                                style: ElevatedButton.styleFrom(
                                  elevation: 0,
                                  backgroundColor: const Color(0xFF6366F1),
                                  foregroundColor: Colors.white,
                                  padding: const EdgeInsets.symmetric(vertical: 14),
                                  shape: RoundedRectangleBorder(
                                    borderRadius: BorderRadius.circular(16),
                                  ),
                                ),
                                icon: const Icon(Icons.copy_rounded, size: 18),
                                label: const Text('Copy'),
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                  );
                },
              ),
            );
          },
        );
      },
    );
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return FutureBuilder(
      future: ref.read(jobAiServiceProvider).analyzeJobMatch(job),
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting) {
          return const _DetailSection(
            title: 'AI Job Match',
            child: Padding(
              padding: EdgeInsets.symmetric(vertical: 10),
              child: Row(
                children: [
                  SizedBox(
                    width: 18,
                    height: 18,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  ),
                  SizedBox(width: 12),
                  Text(
                    'Analyzing your portfolio against this job...',
                    style: TextStyle(
                      color: Color(0xFF64748B),
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ],
              ),
            ),
          );
        }

        if (snapshot.hasError || !snapshot.hasData) {
          return const _DetailSection(
            title: 'AI Job Match',
            child: Text(
              'The job match analysis is not available right now.',
              style: TextStyle(
                color: Color(0xFF64748B),
                height: 1.5,
              ),
            ),
          );
        }

        final analysis = snapshot.data!;
        final scoreColor = analysis.score >= 75
            ? const Color(0xFF059669)
            : analysis.score >= 50
                ? const Color(0xFFD97706)
                : const Color(0xFFDC2626);

        return _DetailSection(
          title: 'AI Job Match',
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Wrap(
                spacing: 12,
                runSpacing: 12,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 14,
                      vertical: 10,
                    ),
                    decoration: BoxDecoration(
                      color: scoreColor.withOpacity(0.10),
                      borderRadius: BorderRadius.circular(16),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(
                          Icons.auto_awesome_rounded,
                          size: 16,
                          color: scoreColor,
                        ),
                        const SizedBox(width: 8),
                        Text(
                          '${analysis.score}% ${analysis.level}',
                          style: TextStyle(
                            color: scoreColor,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                      ],
                    ),
                  ),
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 9,
                    ),
                    decoration: BoxDecoration(
                      color: const Color(0xFFF8FAFC),
                      borderRadius: BorderRadius.circular(999),
                    ),
                    child: Text(
                      analysis.usedAi ? 'AI mode' : 'Smart fallback mode',
                      style: const TextStyle(
                        color: Color(0xFF475569),
                        fontSize: 12,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 16),
              ...analysis.reasons.map(
                (reason) => Padding(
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
                        child: Text(
                          reason,
                          style: const TextStyle(
                            color: Color(0xFF475569),
                            height: 1.45,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              if (analysis.matchedSkills.isNotEmpty) ...[
                const SizedBox(height: 8),
                const Text(
                  'Matched skills',
                  style: TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w800,
                    color: Color(0xFF1E293B),
                  ),
                ),
                const SizedBox(height: 10),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: analysis.matchedSkills
                      .map(
                        (skill) => _AiSkillPill(
                          label: skill,
                          background: const Color(0xFFECFDF5),
                          foreground: const Color(0xFF047857),
                          icon: Icons.check_circle_rounded,
                        ),
                      )
                      .toList(),
                ),
              ],
              if (analysis.missingSkills.isNotEmpty) ...[
                const SizedBox(height: 16),
                const Text(
                  'Missing or weaker areas',
                  style: TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w800,
                    color: Color(0xFF1E293B),
                  ),
                ),
                const SizedBox(height: 10),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: analysis.missingSkills
                      .map(
                        (skill) => _AiSkillPill(
                          label: skill,
                          background: const Color(0xFFFFF7ED),
                          foreground: const Color(0xFFC2410C),
                          icon: Icons.priority_high_rounded,
                        ),
                      )
                      .toList(),
                ),
              ],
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
                    const Text(
                      'Tailored summary suggestion',
                      style: TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w800,
                        color: Color(0xFF1E293B),
                      ),
                    ),
                    const SizedBox(height: 8),
                    Text(
                      analysis.summarySuggestion,
                      style: const TextStyle(
                        color: Color(0xFF475569),
                        height: 1.5,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 16),
              SizedBox(
                width: double.infinity,
                child: OutlinedButton.icon(
                  onPressed: () => _openCoverLetterSheet(context, ref),
                  style: OutlinedButton.styleFrom(
                    foregroundColor: const Color(0xFF6366F1),
                    backgroundColor: const Color(0xFFEEF2FF),
                    side: BorderSide.none,
                    padding: const EdgeInsets.symmetric(vertical: 15),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(16),
                    ),
                  ),
                  icon: const Icon(Icons.auto_awesome_rounded, size: 18),
                  label: const Text(
                    'Generate AI Cover Letter',
                    style: TextStyle(fontWeight: FontWeight.w800),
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

class _AiSkillPill extends StatelessWidget {
  final String label;
  final Color background;
  final Color foreground;
  final IconData icon;

  const _AiSkillPill({
    required this.label,
    required this.background,
    required this.foreground,
    required this.icon,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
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
              fontSize: 12,
              fontWeight: FontWeight.w700,
            ),
          ),
        ],
      ),
    );
  }
}

class _DetailSection extends StatelessWidget {
  final String title;
  final Widget child;

  const _DetailSection({
    required this.title,
    required this.child,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(22),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.03),
            blurRadius: 14,
            offset: const Offset(0, 8),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            title,
            style: const TextStyle(
              fontSize: 17,
              fontWeight: FontWeight.w900,
              color: Color(0xFF1E293B),
            ),
          ),
          const SizedBox(height: 12),
          child,
        ],
      ),
    );
  }
}

class _Tag extends StatelessWidget {
  final String label;
  final IconData icon;
  const _Tag({required this.label, required this.icon});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: Colors.grey.shade200),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 16, color: const Color(0xFF64748B)),
          const SizedBox(width: 8),
          Text(label, style: const TextStyle(fontSize: 13, fontWeight: FontWeight.bold, color: Color(0xFF475569))),
        ],
      ),
    );
  }
}
