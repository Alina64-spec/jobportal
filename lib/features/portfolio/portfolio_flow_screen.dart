import 'dart:typed_data';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../services/portfolio_providers.dart';
import 'package:printing/printing.dart';
import 'portfolio_pdf.dart';
import 'package:file_picker/file_picker.dart';
import '../../services/cv_parser_service.dart';
import '../../services/portfolio_service.dart';

import '../../services/providers.dart';

class PortfolioFlowScreen extends ConsumerStatefulWidget {
  const PortfolioFlowScreen({super.key});

  @override
  ConsumerState<PortfolioFlowScreen> createState() =>
      _PortfolioFlowScreenState();
}

class _PortfolioFlowScreenState extends ConsumerState<PortfolioFlowScreen>
    with SingleTickerProviderStateMixin {
  late final TabController _tab;

  // ✅ user can go back always, but forward only up to this index
  int _maxUnlockedIndex = 0;

  // Personal controllers
  final _name = TextEditingController();
  final _email = TextEditingController();
  final _phone = TextEditingController();
  final _whatsapp = TextEditingController();
  final _linkedin = TextEditingController();
  final _dob = TextEditingController();
  final _gender = TextEditingController();
  final _address = TextEditingController();
  final _about = TextEditingController();

  bool _loadedOnce = false;
  bool _savingPersonal = false;
  bool _isParsingCV = false;

  static const tabs = [
    'Personal',
    'Education',
    'Experience',
    'Projects',
    'Skills',
    'Languages',
    'Preview',
  ];

  @override
  void initState() {
    super.initState();
    _tab = TabController(length: tabs.length, vsync: this);
    Future.microtask(_loadSavedPortfolioState);
  }

  @override
  void dispose() {
    _tab.dispose();
    _name.dispose();
    _email.dispose();
    _phone.dispose();
    _whatsapp.dispose();
    _linkedin.dispose();
    _dob.dispose();
    _gender.dispose();
    _address.dispose();
    _about.dispose();
    super.dispose();
  }

  void _unlockNext() {
    setState(() {
      _maxUnlockedIndex = (_maxUnlockedIndex + 1).clamp(0, tabs.length - 1);
    });
    _tab.animateTo(_maxUnlockedIndex);
  }

  void _guardedTabTap(int index) {
    // ✅ allow backward always
    if (index <= _maxUnlockedIndex) {
      _tab.animateTo(index);
      return;
    }

    // ❌ block forward jumps
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('Please save current step to continue ✅')),
    );
    _tab.animateTo(_maxUnlockedIndex);
  }

  void _goBack(BuildContext context) {
    if (context.canPop()) {
      context.pop();
    } else {
      context.go('/home');
    }
  }

  Future<void> _loadSavedPortfolioState() async {
    if (_loadedOnce) return;

    try {
      final svc = ref.read(portfolioServiceProvider);
      final step = await svc.getPortfolioStep();
      final mainSnap = await svc.watchMain().first;
      final mainData = mainSnap.data() ?? {};

      if (!mounted) return;

      setState(() {
        _loadedOnce = true;
        _maxUnlockedIndex = step.clamp(0, tabs.length - 1);

        _name.text = (mainData['name'] ?? '').toString();
        _email.text = (mainData['email'] ?? '').toString();
        _phone.text = (mainData['phone'] ?? '').toString();
        _whatsapp.text = (mainData['whatsapp'] ?? '').toString();
        _linkedin.text = (mainData['linkedin'] ?? '').toString();
        _dob.text = (mainData['dob'] ?? '').toString();
        _gender.text = (mainData['gender'] ?? '').toString();
        _address.text = (mainData['address'] ?? '').toString();
        _about.text = (mainData['aboutMe'] ?? '').toString();
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _loadedOnce = true;
      });
    }
  }

  Future<void> _pickDateOfBirth() async {
    FocusScope.of(context).unfocus();

    final now = DateTime.now();
    final initialDate =
        _tryParseDate(_dob.text.trim()) ??
        DateTime(now.year - 22, now.month, now.day);

    final picked = await showDatePicker(
      context: context,
      initialDate: initialDate.isAfter(now) ? now : initialDate,
      firstDate: DateTime(1950),
      lastDate: now,
      helpText: 'Select date of birth',
    );

    if (picked == null || !mounted) return;

    setState(() {
      _dob.text =
          '${picked.day.toString().padLeft(2, '0')}/${picked.month.toString().padLeft(2, '0')}/${picked.year}';
    });
  }

  DateTime? _tryParseDate(String value) {
    if (value.isEmpty) return null;

    final slashMatch = RegExp(r'^(\d{1,2})/(\d{1,2})/(\d{4})$').firstMatch(value);
    if (slashMatch != null) {
      final day = int.tryParse(slashMatch.group(1)!);
      final month = int.tryParse(slashMatch.group(2)!);
      final year = int.tryParse(slashMatch.group(3)!);
      if (day != null && month != null && year != null) {
        return DateTime(year, month, day);
      }
    }

    return DateTime.tryParse(value);
  }

  bool _isValidEmail(String value) {
    return RegExp(
      r'^[A-Za-z0-9._%+-]+@[A-Za-z0-9.-]+\.[A-Za-z]{2,}$',
    ).hasMatch(value.trim());
  }

  Future<bool> _confirmReplaceExistingCv() async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) {
        return AlertDialog(
          title: const Text('Replace previous CV data?'),
          content: const Text(
            'A portfolio already exists. Do you want to remove the current CV data and replace it with the newly uploaded CV?',
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(context).pop(false),
              child: const Text('No'),
            ),
            FilledButton(
              onPressed: () => Navigator.of(context).pop(true),
              child: const Text('Yes, replace'),
            ),
          ],
        );
      },
    );

    return confirmed ?? false;
  }

  Future<void> _savePersonalAndContinue() async {
    // Check if any of the fields are empty
    if (_name.text.trim().isEmpty ||
        _email.text.trim().isEmpty ||
        _phone.text.trim().isEmpty ||
        _whatsapp.text.trim().isEmpty ||
        _linkedin.text.trim().isEmpty ||
        _dob.text.trim().isEmpty ||
        _gender.text.trim().isEmpty ||
        _address.text.trim().isEmpty ||
        _about.text.trim().isEmpty) {
      // Show a message if any field is empty
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Please fill in all fields')),
      );
      return;
    }

    if (!_isValidEmail(_email.text.trim())) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'Enter a proper email address, for example name@example.com',
          ),
        ),
      );
      return;
    }

    setState(() => _savingPersonal = true);
    try {
      await ref.read(portfolioServiceProvider).saveMain({
        'name': _name.text.trim(),
        'email': _email.text.trim(),
        'phone': _phone.text.trim(),
        'whatsapp': _whatsapp.text.trim(),
        'linkedin': _linkedin.text.trim(),
        'dob': _dob.text.trim(),
        'gender': _gender.text.trim(),
        'address': _address.text.trim(),
        'aboutMe': _about.text.trim(),
      });

      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Personal info saved ✅')));

      // ✅ unlock Education
      if (_maxUnlockedIndex < 1) {
        setState(() => _maxUnlockedIndex = 1);
      }
      _tab.animateTo(1);
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Save failed: $e')));
    } finally {
      if (mounted) setState(() => _savingPersonal = false);
    }
  }

  Future<void> _pickAndParseCV() async {
    setState(() => _isParsingCV = true);
    try {
      final service = CvParserService();
      final file = await service.pickCV();

      if (file != null) {
        final data = await service.extractData(file);

        if (data.isNotEmpty) {
          final svc = ref.read(portfolioServiceProvider);
          final hasLocalPersonalContent = [
            _name,
            _email,
            _phone,
            _whatsapp,
            _linkedin,
            _dob,
            _gender,
            _address,
            _about,
          ].any((controller) => controller.text.trim().isNotEmpty);

          final hasExistingContent =
              hasLocalPersonalContent || await svc.hasPortfolioContent();

          if (hasExistingContent) {
            if (!mounted) return;
            final shouldReplace = await _confirmReplaceExistingCv();
            if (!shouldReplace) return;
            await svc.clearPortfolioContent();
            setState(() {
              _name.clear();
              _email.clear();
              _phone.clear();
              _whatsapp.clear();
              _linkedin.clear();
              _dob.clear();
              _gender.clear();
              _address.clear();
              _about.clear();
            });
          }

          final personal = data['personal'] as Map<String, dynamic>? ?? {};
          setState(() {
            final name = (personal['name'] ?? '').toString().trim();
            final email = (personal['email'] ?? '').toString().trim();
            final phone = (personal['phone'] ?? '').toString().trim();
            final whatsapp = (personal['whatsapp'] ?? '').toString().trim();
            final linkedin = (personal['linkedin'] ?? '').toString().trim();
            final aboutMe = (personal['aboutMe'] ?? '').toString().trim();
            final address = (personal['address'] ?? '').toString().trim();
            final dob = (personal['dob'] ?? '').toString().trim();
            final gender = (personal['gender'] ?? '').toString().trim();

            if (name.isNotEmpty) _name.text = name;
            if (email.isNotEmpty) _email.text = email;
            if (phone.isNotEmpty) _phone.text = phone;
            if (whatsapp.isNotEmpty) {
              _whatsapp.text = whatsapp;
            } else if (phone.isNotEmpty) {
              _whatsapp.text = phone;
            }
            if (linkedin.isNotEmpty) _linkedin.text = linkedin;
            if (aboutMe.isNotEmpty) _about.text = aboutMe;
            if (address.isNotEmpty) _address.text = address;
            if (dob.isNotEmpty) _dob.text = dob;
            if (gender.isNotEmpty) _gender.text = gender;
          });

          final List<Future> futures = [];

          final personalPayload = {
            'name': _name.text.trim(),
            'email': _email.text.trim(),
            'phone': _phone.text.trim(),
            'whatsapp': _whatsapp.text.trim(),
            'linkedin': _linkedin.text.trim(),
            'dob': _dob.text.trim(),
            'gender': _gender.text.trim(),
            'address': _address.text.trim(),
            'aboutMe': _about.text.trim(),
          };
          final hasPersonalData = personalPayload.values.any(
            (value) => value.isNotEmpty,
          );
          if (hasPersonalData) {
            futures.add(svc.saveMain(personalPayload));
          }

          final eduList = data['education'] as List? ?? [];
          for (final edu in eduList) {
            futures.add(svc.addEducation(Map<String, dynamic>.from(edu)));
          }

          final expList = data['experience'] as List? ?? [];
          for (final exp in expList) {
            futures.add(svc.addExperience(Map<String, dynamic>.from(exp)));
          }

          final projList = data['projects'] as List? ?? [];
          for (final proj in projList) {
            futures.add(svc.addProject(Map<String, dynamic>.from(proj)));
          }

          final skillsList = data['skills'] as List? ?? [];
          for (final skill in skillsList) {
            if (skill is String) {
              if (skill.trim().isEmpty) continue;
              futures.add(svc.addSkill({'name': skill.trim(), 'description': ''}));
              continue;
            }

            final skillMap = Map<String, dynamic>.from(skill as Map);
            final name = (skillMap['name'] ?? '').toString().trim();
            if (name.isEmpty) continue;

            futures.add(svc.addSkill({
              'name': name,
              'description': (skillMap['description'] ?? '').toString().trim(),
            }));
          }

          final languagesData = data['languages'];
          if (languagesData is Map<String, dynamic>) {
            final motherTongue =
                (languagesData['motherTongue'] ?? '').toString().trim();
            if (motherTongue.isNotEmpty) {
              futures.add(svc.saveMotherTongue(motherTongue));
            }

            final others = languagesData['others'] as List? ?? [];
            for (final language in others) {
              if (language is String) {
                if (language.trim().isEmpty) continue;
                futures.add(svc.addOtherLanguage({
                  'name': language.trim(),
                  'level': 'Intermediate',
                }));
                continue;
              }

              final languageMap = Map<String, dynamic>.from(language as Map);
              final name = (languageMap['name'] ?? languageMap['language'] ?? '')
                  .toString()
                  .trim();
              if (name.isEmpty) continue;

              futures.add(svc.addOtherLanguage({
                'name': name,
                'level': (languageMap['level'] ?? languageMap['proficiency'] ?? 'Intermediate')
                    .toString()
                    .trim(),
              }));
            }
          } else if (languagesData is List) {
            for (final language in languagesData) {
              final name = language.toString().trim();
              if (name.isEmpty) continue;
              futures.add(svc.addOtherLanguage({
                'name': name,
                'level': 'Intermediate',
              }));
            }
          }

          await Future.wait(futures);

          if (!mounted) return;
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text(
                'CV parsed. Added ${eduList.length} education, ${expList.length} experience, ${projList.length} projects, and ${skillsList.length} skills.',
              ),
              backgroundColor: Colors.green,
            ),
          );
        } else {
          if (!mounted) return;
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text('Could not extract enough data from this CV file.'),
            ),
          );
        }
      }
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('CV Parse Error: $e'), backgroundColor: Colors.red),
      );
    } finally {
      if (mounted) setState(() => _isParsingCV = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final portfolioSvc = ref.read(portfolioServiceProvider);
    final cs = Theme.of(context).colorScheme;

    return Scaffold(
      backgroundColor: const Color(0xFFF8FAFC),
      appBar: AppBar(
        leading: IconButton(
          onPressed: () => _goBack(context),
          icon: const Icon(Icons.arrow_back_ios_new_rounded),
        ),
        title: const Text('Build Your Portfolio', style: TextStyle(fontWeight: FontWeight.w800)),
        elevation: 0,
        backgroundColor: Colors.white,
        foregroundColor: const Color(0xFF1E293B),
        bottom: PreferredSize(
          preferredSize: const Size.fromHeight(80),
          child: Column(
            children: [
              _PortfolioProgressBar(currentIndex: _tab.index, totalSteps: tabs.length),
              _CustomStepper(
                tabs: tabs,
                currentIndex: _tab.index,
                maxUnlockedIndex: _maxUnlockedIndex,
                onStepTap: _guardedTabTap,
              ),
            ],
          ),
        ),
      ),
      body: TabBarView(
        controller: _tab,
        physics: const NeverScrollableScrollPhysics(),
        children: [
          // 0) Personal
          Stack(
                  children: [
                      _SectionShell(
                        title: 'Personal Details',
                        subtitle: 'Fill in your basic information to get started',
                        child: Column(
                          children: [
                            Container(
                              padding: const EdgeInsets.all(16),
                              decoration: BoxDecoration(
                                color: const Color(0xFFF8FAFC),
                                borderRadius: BorderRadius.circular(20),
                                border: Border.all(color: const Color(0xFFE2E8F0)),
                              ),
                              child: Row(
                                children: [
                                  const Icon(Icons.auto_awesome, color: Color(0xFF6366F1), size: 18),
                                  const SizedBox(width: 12),
                                  const Expanded(child: Text('Already have a CV? Use our AI parser to auto-fill your profile.', style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: Color(0xFF475569)))),
                                  TextButton(
                                    onPressed: _isParsingCV ? null : _pickAndParseCV,
                                    child: _isParsingCV 
                                      ? const SizedBox(width: 16, height: 16, child: CircularProgressIndicator(strokeWidth: 2)) 
                                      : const Text('Auto-Fill'),
                                  ),
                                ],
                              ),
                            ),
                            const SizedBox(height: 32),
                            _f(_name, 'Full Name', icon: Icons.person_outline),
                            _f(_email, 'Email Address', icon: Icons.mail_outline),
                            Row(
                              children: [
                                Expanded(child: _f(_phone, 'Phone Number', icon: Icons.phone_android_outlined)),
                                const SizedBox(width: 16),
                                Expanded(child: _f(_whatsapp, 'WhatsApp', icon: Icons.chat_bubble_outline)),
                              ],
                            ),
                            _f(_linkedin, 'LinkedIn Profile URL', icon: Icons.link),
                            Row(
                              children: [
                                Expanded(
                                  child: _dateField(
                                    controller: _dob,
                                    label: 'Date of Birth',
                                    onTap: _pickDateOfBirth,
                                  ),
                                ),
                                const SizedBox(width: 16),
                                Expanded(child: _genderField(_gender)),
                              ],
                            ),
                            _f(_address, 'Current Address', icon: Icons.location_on_outlined),
                            
                            const SizedBox(height: 24),
                            _f(_about, 'About Me', multiline: true),

                            const SizedBox(height: 8),
                            // AI Improve Button
                            InkWell(
                              onTap: () {
                                ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('AI Improvement coming soon!')));
                              },
                              child: Container(
                                padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                                decoration: BoxDecoration(
                                  gradient: const LinearGradient(colors: [Color(0xFF6366F1), Color(0xFFA855F7)]),
                                  borderRadius: BorderRadius.circular(16),
                                  boxShadow: [
                                    BoxShadow(color: const Color(0xFF6366F1).withOpacity(0.3), blurRadius: 8, offset: const Offset(0, 4))
                                  ],
                                ),
                                child: const Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    Icon(Icons.auto_awesome_rounded, color: Colors.white, size: 18),
                                    const SizedBox(width: 8),
                                    Text('Improve with AI', style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 13)),
                                  ],
                                ),
                              ),
                            ),
                            const SizedBox(height: 20),
                          ],
                        ),
                      ),
                      Positioned(
                        bottom: 0,
                        left: 0,
                        right: 0,
                        child: _FloatingActionArea(
                          onContinue: _savingPersonal ? null : _savePersonalAndContinue,
                          isLoading: _savingPersonal,
                        ),
                      ),
                    ],
                  ),

          // 1) Education
          _EducationTab(
            onContinue: () async {
              if (_maxUnlockedIndex < 2) {
                setState(() => _maxUnlockedIndex = 2); // unlock Experience
              }
              await ref
                  .read(portfolioServiceProvider)
                  .setPortfolioStep(_maxUnlockedIndex);
              _tab.animateTo(2);
            },
          ),

          // 2) Experience (placeholder for now)
          _ExperienceTab(
            onContinue: () async {
              if (_maxUnlockedIndex < 3) {
                setState(() => _maxUnlockedIndex = 3);
              }
              await ref
                  .read(portfolioServiceProvider)
                  .setPortfolioStep(_maxUnlockedIndex);
              _tab.animateTo(3);
            },
          ),

           // 4) Project
          _ProjectsTab(
            onContinue: () async {
              // unlock Skills (index 4)
              if (_maxUnlockedIndex < 4) {
                setState(() => _maxUnlockedIndex = 4);
              }
              await ref
                  .read(portfolioServiceProvider)
                  .setPortfolioStep(_maxUnlockedIndex);
              _tab.animateTo(4);
            },
          ),

          // 4) Skills
          _SkillsTab(
            onContinue: () async {
              // unlock Languages (index 5)
              if (_maxUnlockedIndex < 5) {
                setState(() => _maxUnlockedIndex = 5);
              }
              await ref.read(portfolioServiceProvider).setPortfolioStep(_maxUnlockedIndex);
              _tab.animateTo(5);
            },
          ),


          // 5) Languages
          _LanguagesTab(
            onContinue: () async {
              // unlock Preview (index 6)
              if (_maxUnlockedIndex < 6) {
                setState(() => _maxUnlockedIndex = 6);
              }
              await ref.read(portfolioServiceProvider).setPortfolioStep(_maxUnlockedIndex);
              _tab.animateTo(6);
            },
          ),


          // 6) Preview
          const _PreviewTab(),

        ],
      ),
    );
  }

}

class _PortfolioProgressBar extends StatelessWidget {
  final int currentIndex;
  final int totalSteps;

  const _PortfolioProgressBar({required this.currentIndex, required this.totalSteps});

  @override
  Widget build(BuildContext context) {
    final progress = (currentIndex + 1) / totalSteps;
    return Container(
      height: 4,
      width: double.infinity,
      color: Colors.grey.shade100,
      child: FractionallySizedBox(
        alignment: Alignment.centerLeft,
        widthFactor: progress,
        child: Container(
          decoration: const BoxDecoration(
            gradient: LinearGradient(
              colors: [Color(0xFF6366F1), Color(0xFFA855F7)],
            ),
          ),
        ),
      ),
    );
  }
}

class _CustomStepper extends StatelessWidget {
  final List<String> tabs;
  final int currentIndex;
  final int maxUnlockedIndex;
  final Function(int) onStepTap;

  const _CustomStepper({
    required this.tabs,
    required this.currentIndex,
    required this.maxUnlockedIndex,
    required this.onStepTap,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      height: 88,
      padding: const EdgeInsets.symmetric(vertical: 8),
      color: Colors.white,
      child: ListView.separated(
        padding: const EdgeInsets.symmetric(horizontal: 24),
        scrollDirection: Axis.horizontal,
        itemCount: tabs.length,
        separatorBuilder: (_, __) => Container(width: 40, height: 1.5, color: Colors.grey.shade200, margin: const EdgeInsets.only(bottom: 24, left: 4, right: 4)),
        itemBuilder: (context, i) {
          final isSelected = i == currentIndex;
          final isUnlocked = i <= maxUnlockedIndex;
          final icon = _getIconForStep(i);

          return InkWell(
            onTap: () => onStepTap(i),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                AnimatedContainer(
                  duration: const Duration(milliseconds: 300),
                  padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: isSelected ? const Color(0xFF6366F1) : (isUnlocked ? const Color(0xFFEEF2FF) : Colors.white),
                    border: Border.all(
                      color: isSelected ? const Color(0xFF6366F1) : (isUnlocked ? const Color(0xFF6366F1).withOpacity(0.3) : Colors.grey.shade300),
                      width: 2,
                    ),
                  ),
                  child: Icon(
                    isUnlocked && !isSelected ? Icons.check_rounded : icon,
                    size: 18,
                    color: isSelected ? Colors.white : (isUnlocked ? const Color(0xFF6366F1) : Colors.grey.shade400),
                  ),
                ),
                const SizedBox(height: 6),
                Text(
                  tabs[i],
                  style: TextStyle(
                    fontSize: 10,
                    fontWeight: isSelected ? FontWeight.w800 : FontWeight.w600,
                    color: isSelected ? const Color(0xFF1E293B) : Colors.grey.shade500,
                  ),
                ),
              ],
            ),
          );
        },
      ),
    );
  }

  IconData _getIconForStep(int i) {
    switch (i) {
      case 0: return Icons.person_rounded;
      case 1: return Icons.school_rounded;
      case 2: return Icons.work_rounded;
      case 3: return Icons.rocket_launch_rounded;
      case 4: return Icons.psychology_rounded;
      case 5: return Icons.translate_rounded;
      case 6: return Icons.visibility_rounded;
      default: return Icons.circle;
    }
  }
}

/// A nice consistent section layout
class _ListItem extends StatelessWidget {
  final String title;
  final String subtitle;
  final VoidCallback onDelete;

  const _ListItem({required this.title, required this.subtitle, required this.onDelete});

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        color: const Color(0xFFF8FAFC),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: const Color(0xFFE2E8F0)),
      ),
      child: ListTile(
        contentPadding: const EdgeInsets.symmetric(horizontal: 20, vertical: 8),
        title: Text(title, style: const TextStyle(fontWeight: FontWeight.w800, color: Color(0xFF1E293B), fontSize: 15)),
        subtitle: Padding(
          padding: const EdgeInsets.only(top: 4),
          child: Text(subtitle, style: TextStyle(color: Color(0xFF64748B), fontSize: 13, height: 1.4, fontWeight: FontWeight.w500)),
        ),
        trailing: Container(
          decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(12), border: Border.all(color: const Color(0xFFF1F5F9))),
          child: IconButton(
            icon: const Icon(Icons.delete_outline_rounded, color: Color(0xFFEF4444), size: 20),
            onPressed: onDelete,
          ),
        ),
      ),
    );
  }
}

class _EmptyState extends StatelessWidget {
  final IconData icon;
  final String message;

  const _EmptyState({required this.icon, required this.message});

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(32),
      decoration: BoxDecoration(
        color: const Color(0xFFF8FAFC),
        borderRadius: BorderRadius.circular(24),
        border: Border.all(color: const Color(0xFFF1F5F9), style: BorderStyle.solid),
      ),
      child: Column(
        children: [
          Icon(icon, size: 48, color: const Color(0xFFCBD5E1)),
          const SizedBox(height: 16),
          Text(message, style: const TextStyle(color: Color(0xFF94A3B8), fontWeight: FontWeight.w600)),
        ],
      ),
    );
  }
}

class _FloatingActionArea extends StatelessWidget {
  final VoidCallback? onContinue;
  final bool isLoading;
  final String label;

  const _FloatingActionArea({this.onContinue, this.isLoading = false, this.label = 'Save & Continue'});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.fromLTRB(24, 16, 24, 32),
      decoration: BoxDecoration(
        color: Colors.white.withOpacity(0.9),
      ),
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 772),
          child: Container(
            width: double.infinity,
            height: 64,
            decoration: BoxDecoration(
              boxShadow: [
                BoxShadow(
                  color: const Color(0xFF6366F1).withOpacity(0.2),
                  blurRadius: 20,
                  offset: const Offset(0, 10),
                ),
              ],
            ),
            child: ElevatedButton(
              onPressed: onContinue,
              style: ElevatedButton.styleFrom(
                backgroundColor: const Color(0xFF6366F1),
                foregroundColor: Colors.white,
                elevation: 0,
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
              ),
              child: isLoading
                  ? const SizedBox(width: 20, height: 20, child: CircularProgressIndicator(color: Colors.white, strokeWidth: 2))
                  : Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Text(label, style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w800)),
                        const SizedBox(width: 12),
                        const Icon(Icons.arrow_forward_rounded, size: 20),
                      ],
                    ),
            ),
          ),
        ),
      ),
    );
  }
}

class _SectionShell extends StatelessWidget {
  final String title;
  final String? subtitle;
  final Widget child;

  const _SectionShell({required this.title, this.subtitle, required this.child});

  @override
  Widget build(BuildContext context) {
    return Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 820),
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(24),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(28),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(32),
                  boxShadow: [
                    BoxShadow(
                      color: Colors.black.withOpacity(0.03),
                      blurRadius: 20,
                      offset: const Offset(0, 10),
                    ),
                    BoxShadow(
                      color: const Color(0xFF6366F1).withOpacity(0.02),
                      blurRadius: 40,
                      offset: const Offset(0, 20),
                    ),
                  ],
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Container(
                          width: 4,
                          height: 24,
                          decoration: BoxDecoration(
                            color: const Color(0xFF6366F1),
                            borderRadius: BorderRadius.circular(2),
                          ),
                        ),
                        const SizedBox(width: 12),
                        Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              title,
                              style: const TextStyle(
                                fontSize: 22,
                                fontWeight: FontWeight.w900,
                                color: Color(0xFF1E293B),
                                letterSpacing: -0.5,
                              ),
                            ),
                            if (subtitle != null) ...[
                              const SizedBox(height: 4),
                              Text(
                                subtitle!,
                                style: TextStyle(
                                  fontSize: 13,
                                  color: Colors.grey.shade500,
                                  fontWeight: FontWeight.w500,
                                ),
                              ),
                            ],
                          ],
                        ),
                      ],
                    ),
                    const SizedBox(height: 32),
                    child,
                  ],
                ),
              ),
              const SizedBox(height: 100), // Space for floating buttons
            ],
          ),
        ),
      ),
    );
  }
}

/// Education tab using your PortfolioService streams
class _EducationTab extends ConsumerStatefulWidget {
  final Future<void> Function() onContinue;
  const _EducationTab({required this.onContinue});

  @override
  ConsumerState<_EducationTab> createState() => _EducationTabState();
}

class _EducationTabState extends ConsumerState<_EducationTab> {
  final _degree = TextEditingController();
  final _institute = TextEditingController();
  final _from = TextEditingController();
  final _to = TextEditingController();
  final _city = TextEditingController();
  final _country = TextEditingController();

  bool _adding = false;

  @override
  void dispose() {
    _degree.dispose();
    _institute.dispose();
    _from.dispose();
    _to.dispose();
    _city.dispose();
    _country.dispose();
    super.dispose();
  }

  Future<void> _add() async {
    FocusScope.of(context).unfocus();

    if (_degree.text.trim().isEmpty || _institute.text.trim().isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Degree and Institute are required')),
      );
      return;
    }

    setState(() => _adding = true);
    try {
      await ref.read(portfolioServiceProvider).addEducation({
        'degree': _degree.text.trim(),
        'institute': _institute.text.trim(),
        'from': _from.text.trim(),
        'to': _to.text.trim(),
        'city': _city.text.trim(),
        'country': _country.text.trim(),
      });

      _degree.clear();
      _institute.clear();
      _from.clear();
      _to.clear();
      _city.clear();
      _country.clear();

      if (!mounted) return;
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(const SnackBar(content: Text('Education added ✅')));
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text('Failed: $e')));
    } finally {
      if (mounted) setState(() => _adding = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final svc = ref.read(portfolioServiceProvider);

    return Stack(
      children: [
        _SectionShell(
          title: 'Education',
          subtitle: 'Add your academic qualifications',
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              _f(_degree, 'Degree / Certification', icon: Icons.school_outlined),
              _f(_institute, 'Institute Name', icon: Icons.account_balance_outlined),
              
              Row(
                children: [
                  Expanded(child: _f(_from, 'From (Year)', icon: Icons.calendar_today_outlined)),
                  const SizedBox(width: 16),
                  Expanded(child: _f(_to, 'To (Year)', icon: Icons.calendar_month_outlined)),
                ],
              ),
              
              Row(
                children: [
                  Expanded(child: _f(_city, 'City', icon: Icons.location_city_outlined)),
                  const SizedBox(width: 16),
                  Expanded(child: _f(_country, 'Country', icon: Icons.public_outlined)),
                ],
              ),

              const SizedBox(height: 12),

              SizedBox(
                width: double.infinity,
                child: OutlinedButton.icon(
                  onPressed: _adding ? null : _add,
                  style: OutlinedButton.styleFrom(
                    padding: const EdgeInsets.symmetric(vertical: 16),
                    side: const BorderSide(color: Color(0xFF6366F1)),
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
                  ),
                  icon: _adding
                      ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2))
                      : const Icon(Icons.add_rounded, color: Color(0xFF6366F1)),
                  label: Text(_adding ? 'Adding...' : 'Add Education', style: const TextStyle(color: Color(0xFF6366F1), fontWeight: FontWeight.w700)),
                ),
              ),

              const SizedBox(height: 32),
              const Text('Your Education', style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800, color: Color(0xFF1E293B))),
              const SizedBox(height: 16),

              StreamBuilder(
                stream: svc.watchEducation(),
                builder: (context, snap) {
                  if (!snap.hasData) return const Center(child: CircularProgressIndicator());
                  final docs = snap.data!.docs;
                  if (docs.isEmpty) return _EmptyState(icon: Icons.school_rounded, message: 'No education entries yet');

                  return ListView.separated(
                    shrinkWrap: true,
                    physics: const NeverScrollableScrollPhysics(),
                    itemCount: docs.length,
                    separatorBuilder: (_, __) => const SizedBox(height: 12),
                    itemBuilder: (context, i) {
                      final m = docs[i].data();
                      return _ListItem(
                        title: (m['degree'] ?? '').toString(),
                        subtitle: '${m['institute'] ?? ''}\n${m['from'] ?? ''} - ${m['to'] ?? ''} • ${m['city'] ?? ''}, ${m['country'] ?? ''}',
                        onDelete: () => svc.deleteEducation(docs[i].id),
                      );
                    },
                  );
                },
              ),
              const SizedBox(height: 20),
            ],
          ),
        ),
        Positioned(
          bottom: 0,
          left: 0,
          right: 0,
          child: _FloatingActionArea(
            onContinue: () async {
              final snap = await svc.watchEducation().first;
              if (snap.docs.isEmpty) {
                ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Add at least one education to continue')));
                return;
              }
              await widget.onContinue();
            },
          ),
        ),
      ],
    );
  }
}

/// Experience Tab
class _ExperienceTab extends ConsumerStatefulWidget {
  final Future<void> Function() onContinue;
  const _ExperienceTab({required this.onContinue});

  @override
  ConsumerState<_ExperienceTab> createState() => _ExperienceTabState();
}

class _ExperienceTabState extends ConsumerState<_ExperienceTab> {
  final _designation = TextEditingController();
  final _employer = TextEditingController();
  final _from = TextEditingController();
  final _to = TextEditingController();
  final _responsibilities = TextEditingController();

  bool _adding = false;

  @override
  void dispose() {
    _designation.dispose();
    _employer.dispose();
    _from.dispose();
    _to.dispose();
    _responsibilities.dispose();
    super.dispose();
  }

  Future<void> _add() async {
    FocusScope.of(context).unfocus();

    // Basic validation
    if (_designation.text.trim().isEmpty || _employer.text.trim().isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Designation and Employer are required')),
      );
      return;
    }

    setState(() => _adding = true);
    try {
      await ref.read(portfolioServiceProvider).addExperience({
        'designation': _designation.text.trim(),
        'employer': _employer.text.trim(),
        'from': _from.text.trim(),
        'to': _to.text.trim(),
        'responsibilities': _responsibilities.text.trim(),
      });

      // Clear form after save
      _designation.clear();
      _employer.clear();
      _from.clear();
      _to.clear();
      _responsibilities.clear();

      if (!mounted) return;
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(const SnackBar(content: Text('Experience added ✅')));
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text('Failed: $e')));
    } finally {
      if (mounted) setState(() => _adding = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final svc = ref.read(portfolioServiceProvider);

    return Stack(
      children: [
        _SectionShell(
          title: 'Work Experience',
          subtitle: 'Share your professional journey',
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              _f(_designation, 'Job Title / Designation', icon: Icons.badge_outlined),
              _f(_employer, 'Company / Employer Name', icon: Icons.business_outlined),
              
              Row(
                children: [
                  Expanded(child: _f(_from, 'Start Date', icon: Icons.calendar_today_outlined)),
                  const SizedBox(width: 16),
                  Expanded(child: _f(_to, 'End Date', icon: Icons.calendar_month_outlined)),
                ],
              ),
              
              _f(_responsibilities, 'Key Responsibilities', multiline: true),

              // AI Improve Button
              InkWell(
                onTap: () {
                  ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('AI rewrite coming soon!')));
                },
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                  decoration: BoxDecoration(
                    gradient: const LinearGradient(colors: [Color(0xFF6366F1), Color(0xFFA855F7)]),
                    borderRadius: BorderRadius.circular(16),
                  ),
                  child: const Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(Icons.auto_awesome_rounded, color: Colors.white, size: 18),
                      const SizedBox(width: 8),
                      Text('Optimize with AI', style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 13)),
                    ],
                  ),
                ),
              ),

              const SizedBox(height: 24),

              SizedBox(
                width: double.infinity,
                child: OutlinedButton.icon(
                  onPressed: _adding ? null : _add,
                  style: OutlinedButton.styleFrom(
                    padding: const EdgeInsets.symmetric(vertical: 16),
                    side: const BorderSide(color: Color(0xFF6366F1)),
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
                  ),
                  icon: _adding
                      ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2))
                      : const Icon(Icons.add_rounded, color: Color(0xFF6366F1)),
                  label: Text(_adding ? 'Adding...' : 'Add Experience', style: const TextStyle(color: Color(0xFF6366F1), fontWeight: FontWeight.w700)),
                ),
              ),

              const SizedBox(height: 32),
              const Text('Experience History', style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800, color: Color(0xFF1E293B))),
              const SizedBox(height: 16),

              StreamBuilder(
                stream: svc.watchExperience(),
                builder: (context, snap) {
                  if (!snap.hasData) return const Center(child: CircularProgressIndicator());
                  final docs = snap.data!.docs;
                  if (docs.isEmpty) return _EmptyState(icon: Icons.work_rounded, message: 'No experience entries yet');

                  return ListView.separated(
                    shrinkWrap: true,
                    physics: const NeverScrollableScrollPhysics(),
                    itemCount: docs.length,
                    separatorBuilder: (_, __) => const SizedBox(height: 12),
                    itemBuilder: (context, i) {
                      final m = docs[i].data();
                      return _ListItem(
                        title: '${m['designation'] ?? ''} • ${m['employer'] ?? ''}',
                        subtitle: '${m['from'] ?? ''} - ${m['to'] ?? ''}\n${m['responsibilities'] ?? ''}',
                        onDelete: () => svc.deleteExperience(docs[i].id),
                      );
                    },
                  );
                },
              ),
              const SizedBox(height: 20),
            ],
          ),
        ),
        Positioned(
          bottom: 0,
          left: 0,
          right: 0,
          child: _FloatingActionArea(
            onContinue: () async {
              final snap = await svc.watchExperience().first;
              if (snap.docs.isEmpty) {
                ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Add at least one experience to continue')));
                return;
              }
              await widget.onContinue();
            },
          ),
        ),
      ],
    );
  }
}

class _ProjectsTab extends ConsumerStatefulWidget {
  final Future<void> Function() onContinue;
  const _ProjectsTab({required this.onContinue});

  @override
  ConsumerState<_ProjectsTab> createState() => _ProjectsTabState();
}

class _ProjectsTabState extends ConsumerState<_ProjectsTab> {
  final _name = TextEditingController();
  final _from = TextEditingController();
  final _to = TextEditingController();
  final _link = TextEditingController();
  final _desc = TextEditingController();

  bool _adding = false;

  @override
  void dispose() {
    _name.dispose();
    _from.dispose();
    _to.dispose();
    _link.dispose();
    _desc.dispose();
    super.dispose();
  }

  Future<void> _add() async {
    FocusScope.of(context).unfocus();

    if (_name.text.trim().isEmpty) {
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(const SnackBar(content: Text('Project name is required')));
      return;
    }

    setState(() => _adding = true);
    try {
      await ref.read(portfolioServiceProvider).addProject({
        'projectName': _name.text.trim(),
        'from': _from.text.trim(),
        'to': _to.text.trim(),
        'link': _link.text.trim(),
        'description': _desc.text.trim(),
      });

      _name.clear();
      _from.clear();
      _to.clear();
      _link.clear();
      _desc.clear();

      if (!mounted) return;
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(const SnackBar(content: Text('Project added ✅')));
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text('Failed: $e')));
    } finally {
      if (mounted) setState(() => _adding = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final svc = ref.read(portfolioServiceProvider);

    return Stack(
      children: [
        _SectionShell(
          title: 'Projects',
          subtitle: 'Showcase your best work',
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              _f(_name, 'Project Name', icon: Icons.rocket_launch_outlined),
              
              Row(
                children: [
                  Expanded(child: _f(_from, 'Start Date', icon: Icons.calendar_today_outlined)),
                  const SizedBox(width: 16),
                  Expanded(child: _f(_to, 'End Date', icon: Icons.calendar_month_outlined)),
                ],
              ),
              
              _f(_link, 'Project Link (optional)', icon: Icons.link_rounded),
              _f(_desc, 'Project Description', multiline: true),

              // AI Improve Button
              InkWell(
                onTap: () {
                  ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('AI rewrite coming soon!')));
                },
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                  decoration: BoxDecoration(
                    gradient: const LinearGradient(colors: [Color(0xFF6366F1), Color(0xFFA855F7)]),
                    borderRadius: BorderRadius.circular(16),
                  ),
                  child: const Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(Icons.auto_awesome_rounded, color: Colors.white, size: 18),
                      const SizedBox(width: 8),
                      Text('Optimize with AI', style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 13)),
                    ],
                  ),
                ),
              ),

              const SizedBox(height: 24),

              SizedBox(
                width: double.infinity,
                child: OutlinedButton.icon(
                  onPressed: _adding ? null : _add,
                  style: OutlinedButton.styleFrom(
                    padding: const EdgeInsets.symmetric(vertical: 16),
                    side: const BorderSide(color: Color(0xFF6366F1)),
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
                  ),
                  icon: _adding
                      ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2))
                      : const Icon(Icons.add_rounded, color: Color(0xFF6366F1)),
                  label: Text(_adding ? 'Adding...' : 'Add Project', style: const TextStyle(color: Color(0xFF6366F1), fontWeight: FontWeight.w700)),
                ),
              ),

              const SizedBox(height: 32),
              const Text('Your Projects', style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800, color: Color(0xFF1E293B))),
              const SizedBox(height: 16),

              StreamBuilder(
                stream: svc.watchProjects(),
                builder: (context, snap) {
                  if (!snap.hasData) return const Center(child: CircularProgressIndicator());
                  final docs = snap.data!.docs;
                  if (docs.isEmpty) return _EmptyState(icon: Icons.rocket_launch_rounded, message: 'No projects added yet');

                  return ListView.separated(
                    shrinkWrap: true,
                    physics: const NeverScrollableScrollPhysics(),
                    itemCount: docs.length,
                    separatorBuilder: (_, __) => const SizedBox(height: 12),
                    itemBuilder: (context, i) {
                      final m = docs[i].data();
                      return _ListItem(
                        title: (m['projectName'] ?? '').toString(),
                        subtitle: '${m['from'] ?? ''} - ${m['to'] ?? ''}\n${m['link'] ?? ''}\n${m['description'] ?? ''}',
                        onDelete: () => svc.deleteProject(docs[i].id),
                      );
                    },
                  );
                },
              ),
              const SizedBox(height: 20),
            ],
          ),
        ),
        Positioned(
          bottom: 0,
          left: 0,
          right: 0,
          child: _FloatingActionArea(
            onContinue: () async {
              final snap = await svc.watchProjects().first;
              if (snap.docs.isEmpty) {
                ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Add at least one project to continue')));
                return;
              }
              await widget.onContinue();
            },
          ),
        ),
      ],
    );
  }
}
class _SkillsTab extends ConsumerStatefulWidget {
  final Future<void> Function() onContinue;
  const _SkillsTab({required this.onContinue});

  @override
  ConsumerState<_SkillsTab> createState() => _SkillsTabState();
}

class _SkillsTabState extends ConsumerState<_SkillsTab> {
  final _skillName = TextEditingController();
  final _skillDesc = TextEditingController();
  bool _adding = false;

  @override
  void dispose() {
    _skillName.dispose();
    _skillDesc.dispose();
    super.dispose();
  }

  Future<void> _add() async {
    FocusScope.of(context).unfocus();

    if (_skillName.text.trim().isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Skill name is required')),
      );
      return;
    }

    setState(() => _adding = true);
    try {
      await ref.read(portfolioServiceProvider).addSkill({
        'name': _skillName.text.trim(),
        'description': _skillDesc.text.trim(),
      });

      _skillName.clear();
      _skillDesc.clear();

      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Skill added ✅')),
      );
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Failed: $e')),
      );
    } finally {
      if (mounted) setState(() => _adding = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final svc = ref.read(portfolioServiceProvider);

    return Stack(
      children: [
        _SectionShell(
          title: 'Skills',
          subtitle: 'What are you good at?',
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              _f(_skillName, 'Skill Name', icon: Icons.psychology_outlined),
              _f(_skillDesc, 'Brief Description', multiline: true),

              SizedBox(
                width: double.infinity,
                child: OutlinedButton.icon(
                  onPressed: _adding ? null : _add,
                  style: OutlinedButton.styleFrom(
                    padding: const EdgeInsets.symmetric(vertical: 16),
                    side: const BorderSide(color: Color(0xFF6366F1)),
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
                  ),
                  icon: _adding
                      ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2))
                      : const Icon(Icons.add_rounded, color: Color(0xFF6366F1)),
                  label: Text(_adding ? 'Adding...' : 'Add Skill', style: const TextStyle(color: Color(0xFF6366F1), fontWeight: FontWeight.w700)),
                ),
              ),

              const SizedBox(height: 32),
              const Text('Your Skills', style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800, color: Color(0xFF1E293B))),
              const SizedBox(height: 16),

              StreamBuilder(
                stream: svc.watchSkills(),
                builder: (context, snap) {
                  if (!snap.hasData) return const Center(child: CircularProgressIndicator());
                  final docs = snap.data!.docs;
                  if (docs.isEmpty) return _EmptyState(icon: Icons.psychology_rounded, message: 'No skills added yet');

                  return ListView.separated(
                    shrinkWrap: true,
                    physics: const NeverScrollableScrollPhysics(),
                    itemCount: docs.length,
                    separatorBuilder: (_, __) => const SizedBox(height: 12),
                    itemBuilder: (context, i) {
                      final m = docs[i].data();
                      return _ListItem(
                        title: (m['name'] ?? '').toString(),
                        subtitle: (m['description'] ?? '').toString(),
                        onDelete: () => svc.deleteSkill(docs[i].id),
                      );
                    },
                  );
                },
              ),
              const SizedBox(height: 20),
            ],
          ),
        ),
        Positioned(
          bottom: 0,
          left: 0,
          right: 0,
          child: _FloatingActionArea(
            onContinue: () async {
              final snap = await svc.watchSkills().first;
              if (snap.docs.isEmpty) {
                ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Add at least one skill to continue')));
                return;
              }
              await widget.onContinue();
            },
          ),
        ),
      ],
    );
  }
}
class _LanguagesTab extends ConsumerStatefulWidget {
  final Future<void> Function() onContinue;
  const _LanguagesTab({required this.onContinue});

  @override
  ConsumerState<_LanguagesTab> createState() => _LanguagesTabState();
}

class _LanguagesTabState extends ConsumerState<_LanguagesTab> {
  final _mother = TextEditingController();
  final _langName = TextEditingController();
  final _langLevel = TextEditingController(); // optional (Basic/Intermediate/Fluent)

  bool _savingMother = false;
  bool _adding = false;
  bool _loadedOnce = false;

  @override
  void dispose() {
    _mother.dispose();
    _langName.dispose();
    _langLevel.dispose();
    super.dispose();
  }

  Future<void> _saveMotherTongue() async {
    FocusScope.of(context).unfocus();

    if (_mother.text.trim().isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Mother tongue is required')),
      );
      return;
    }

    setState(() => _savingMother = true);
    try {
      await ref.read(portfolioServiceProvider).saveMotherTongue(_mother.text);

      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Mother tongue saved ✅')),
      );
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Failed: $e')),
      );
    } finally {
      if (mounted) setState(() => _savingMother = false);
    }
  }

  Future<void> _addOtherLanguage() async {
    FocusScope.of(context).unfocus();

    if (_langName.text.trim().isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Language name is required')),
      );
      return;
    }

    setState(() => _adding = true);
    try {
      await ref.read(portfolioServiceProvider).addOtherLanguage({
        'name': _langName.text.trim(),
        'level': _langLevel.text.trim(), // optional
      });

      _langName.clear();
      _langLevel.clear();

      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Language added ✅')),
      );
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Failed: $e')),
      );
    } finally {
      if (mounted) setState(() => _adding = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final svc = ref.read(portfolioServiceProvider);

    return Stack(
      children: [
        _SectionShell(
          title: 'Languages',
          subtitle: 'What languages do you speak?',
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              StreamBuilder(
                stream: svc.watchLanguagesMain(),
                builder: (context, snap) {
                  final data = snap.data?.data();
                  if (!_loadedOnce && data != null) {
                    _loadedOnce = true;
                    _mother.text = (data['motherTongue'] ?? '').toString();
                  }

                  return _f(_mother, 'Mother Tongue', icon: Icons.translate_rounded);
                },
              ),
              
              const SizedBox(height: 24),
              const Divider(),
              const SizedBox(height: 24),
              
              const Text('Additional Languages', style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800, color: Color(0xFF1E293B))),
              const SizedBox(height: 20),
              
              _f(_langName, 'Language Name', icon: Icons.language_rounded),
              _f(_langLevel, 'Proficiency Level', icon: Icons.signal_cellular_alt_rounded),

              SizedBox(
                width: double.infinity,
                child: OutlinedButton.icon(
                  onPressed: _adding ? null : _addOtherLanguage,
                  style: OutlinedButton.styleFrom(
                    padding: const EdgeInsets.symmetric(vertical: 16),
                    side: const BorderSide(color: Color(0xFF6366F1)),
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
                  ),
                  icon: _adding
                      ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2))
                      : const Icon(Icons.add_rounded, color: Color(0xFF6366F1)),
                  label: Text(_adding ? 'Adding...' : 'Add Language', style: const TextStyle(color: Color(0xFF6366F1), fontWeight: FontWeight.w700)),
                ),
              ),

              const SizedBox(height: 32),
              
              StreamBuilder(
                stream: svc.watchOtherLanguages(),
                builder: (context, snap) {
                  if (!snap.hasData) return const Center(child: CircularProgressIndicator());
                  final docs = snap.data!.docs;
                  if (docs.isEmpty) return _EmptyState(icon: Icons.translate_rounded, message: 'No additional languages yet');

                  return ListView.separated(
                    shrinkWrap: true,
                    physics: const NeverScrollableScrollPhysics(),
                    itemCount: docs.length,
                    separatorBuilder: (_, __) => const SizedBox(height: 12),
                    itemBuilder: (context, i) {
                      final m = docs[i].data();
                      return _ListItem(
                        title: (m['name'] ?? m['language'] ?? '').toString(),
                        subtitle: (m['level'] ?? m['proficiency'] ?? '').toString(),
                        onDelete: () => svc.deleteOtherLanguage(docs[i].id),
                      );
                    },
                  );
                },
              ),
              const SizedBox(height: 40),
            ],
          ),
        ),
        Positioned(
          bottom: 0,
          left: 0,
          right: 0,
          child: _FloatingActionArea(
            isLoading: _savingMother,
            onContinue: () async {
              if (_mother.text.trim().isEmpty) {
                ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Please enter mother tongue')));
                return;
              }
              setState(() => _savingMother = true);
              try {
                await ref.read(portfolioServiceProvider).saveMotherTongue(_mother.text.trim());
                await widget.onContinue();
              } finally {
                if (mounted) setState(() => _savingMother = false);
              }
            },
          ),
        ),
      ],
    );
  }
}
class _PreviewTab extends ConsumerWidget {
  const _PreviewTab();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final svc = ref.read(portfolioServiceProvider);

    return SingleChildScrollView(
      padding: const EdgeInsets.only(bottom: 120),
      child: Column(
        children: [
          _SectionShell(
            title: 'Portfolio Preview',
            subtitle: 'Review your information before generating PDF',
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                _buildHeader(svc),
                const SizedBox(height: 32),
                
                _buildSectionHeader('Education', Icons.school_rounded),
                _buildEducation(svc),
                
                const SizedBox(height: 24),
                _buildSectionHeader('Work Experience', Icons.work_rounded),
                _buildExperience(svc),
                
                const SizedBox(height: 24),
                _buildSectionHeader('Projects', Icons.rocket_launch_rounded),
                _buildProjects(svc),
                
                const SizedBox(height: 24),
                _buildSectionHeader('Skills', Icons.psychology_rounded),
                _buildSkills(svc),
                
                const SizedBox(height: 24),
                _buildSectionHeader('Languages', Icons.translate_rounded),
                _buildLanguages(svc),
                
                const SizedBox(height: 40),
                
                Container(
                  padding: const EdgeInsets.all(24),
                  decoration: BoxDecoration(
                    color: const Color(0xFFF1F5F9),
                    borderRadius: BorderRadius.circular(24),
                    border: Border.all(color: const Color(0xFFE2E8F0)),
                  ),
                  child: Column(
                    children: [
                      const Icon(Icons.picture_as_pdf_rounded, size: 48, color: Color(0xFF6366F1)),
                      const SizedBox(height: 16),
                      const Text('Ready to generate?', style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold, color: Color(0xFF1E293B))),
                      const SizedBox(height: 8),
                      const Text(
                        'Your portfolio is ready. Complete it and start applying for jobs, or download your PDF resume first.',
                        textAlign: TextAlign.center,
                        style: TextStyle(color: Color(0xFF64748B)),
                      ),
                      const SizedBox(height: 24),
                      SizedBox(
                        width: double.infinity,
                        child: ElevatedButton.icon(
                          onPressed: () => _completePortfolio(context, ref),
                          style: ElevatedButton.styleFrom(
                            backgroundColor: const Color(0xFF0F172A),
                            foregroundColor: Colors.white,
                            padding: const EdgeInsets.symmetric(vertical: 20),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(16),
                            ),
                            elevation: 0,
                          ),
                          icon: const Icon(Icons.check_circle_outline_rounded),
                          label: const Text(
                            'Complete Portfolio & Go to Jobs',
                            style: TextStyle(
                              fontWeight: FontWeight.bold,
                              fontSize: 16,
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(height: 14),
                      SizedBox(
                        width: double.infinity,
                        child: ElevatedButton.icon(
                          onPressed: () => _showPdf(context, ref),
                          style: ElevatedButton.styleFrom(
                            backgroundColor: const Color(0xFF6366F1),
                            foregroundColor: Colors.white,
                            padding: const EdgeInsets.symmetric(vertical: 20),
                            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
                            elevation: 0,
                          ),
                          icon: const Icon(Icons.download_rounded),
                          label: const Text('Generate & Download PDF', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16)),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Future<void> _completePortfolio(BuildContext context, WidgetRef ref) async {
    try {
      await ref.read(portfolioServiceProvider).completePortfolio();
      if (!context.mounted) return;

      final goToJobs = await showDialog<bool>(
        context: context,
        barrierDismissible: false,
        builder: (context) {
          return AlertDialog(
            title: const Text('Portfolio completed'),
            content: const Text(
              'Your portfolio is ready. You can now move to the Jobs section and start applying.',
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.of(context).pop(false),
                child: const Text('Stay Here'),
              ),
              FilledButton(
                onPressed: () => Navigator.of(context).pop(true),
                child: const Text('Go to Jobs'),
              ),
            ],
          );
        },
      );

      if (!context.mounted) return;
      if (goToJobs == true) {
        context.go('/jobs');
      } else {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text(
              'Portfolio completed. You can now apply for jobs from the Jobs section.',
            ),
          ),
        );
      }
    } catch (e) {
      if (!context.mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Could not complete portfolio: $e')),
      );
    }
  }

  Widget _buildSectionHeader(String title, IconData icon) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Row(
        children: [
          Icon(icon, size: 20, color: const Color(0xFF6366F1)),
          const SizedBox(width: 8),
          Text(title, style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w800, color: Color(0xFF1E293B))),
          const SizedBox(width: 8),
          const Expanded(child: Divider()),
        ],
      ),
    );
  }

  Widget _buildHeader(PortfolioService svc) {
    return StreamBuilder<DocumentSnapshot<Map<String, dynamic>>>(
      stream: svc.watchMain(),
      builder: (context, snap) {
        if (!snap.hasData) return const SizedBox();
        final m = snap.data?.data() ?? {};
        return Container(
          width: double.infinity,
          padding: const EdgeInsets.all(24),
          decoration: BoxDecoration(
            gradient: const LinearGradient(colors: [Color(0xFF6366F1), Color(0xFF4F46E5)]),
            borderRadius: BorderRadius.circular(24),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(m['name'] ?? '', style: const TextStyle(fontSize: 24, fontWeight: FontWeight.bold, color: Colors.white)),
              const SizedBox(height: 4),
              Text(m['email'] ?? '', style: const TextStyle(color: Colors.white70)),
              const SizedBox(height: 16),
              Wrap(
                spacing: 16,
                runSpacing: 8,
                children: [
                  Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const Icon(Icons.phone_outlined, size: 14, color: Colors.white70),
                      const SizedBox(width: 4),
                      Text(m['phone'] ?? '', style: const TextStyle(color: Colors.white70, fontSize: 13)),
                    ],
                  ),
                  Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const Icon(Icons.location_on_outlined, size: 14, color: Colors.white70),
                      const SizedBox(width: 4),
                      Text(m['address'] ?? '', style: const TextStyle(color: Colors.white70, fontSize: 13)),
                    ],
                  ),
                ],
              ),
            ],
          ),
        );
      },
    );
  }

  Widget _buildEducation(PortfolioService svc) {
    return StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
      stream: svc.watchEducation(),
      builder: (context, snap) {
        final docs = snap.data?.docs ?? [];
        if (docs.isEmpty) return const Text('No education details', style: TextStyle(color: Colors.grey));
        return Column(
          children: docs.map((d) {
            final m = d.data();
            return _PreviewItem(
              title: m['degree'] ?? '',
              subtitle: '${m['institute'] ?? ''} (${m['from'] ?? ''} - ${m['to'] ?? ''})',
            );
          }).toList(),
        );
      },
    );
  }

  Widget _buildExperience(PortfolioService svc) {
    return StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
      stream: svc.watchExperience(),
      builder: (context, snap) {
        final docs = snap.data?.docs ?? [];
        if (docs.isEmpty) return const Text('No experience details', style: TextStyle(color: Colors.grey));
        return Column(
          children: docs.map((d) {
            final m = d.data();
            return _PreviewItem(
              title: m['designation'] ?? '',
              subtitle: '${m['employer'] ?? ''} (${m['from'] ?? ''} - ${m['to'] ?? ''})',
              body: m['responsibilities'],
            );
          }).toList(),
        );
      },
    );
  }

  Widget _buildProjects(PortfolioService svc) {
    return StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
      stream: svc.watchProjects(),
      builder: (context, snap) {
        final docs = snap.data?.docs ?? [];
        if (docs.isEmpty) return const Text('No projects', style: TextStyle(color: Colors.grey));
        return Column(
          children: docs.map((d) {
            final m = d.data();
            return _PreviewItem(
              title: m['projectName'] ?? '',
              subtitle: '${m['from'] ?? ''} - ${m['to'] ?? ''}',
              body: m['description'],
            );
          }).toList(),
        );
      },
    );
  }

  Widget _buildSkills(PortfolioService svc) {
    return StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
      stream: svc.watchSkills(),
      builder: (context, snap) {
        final docs = snap.data?.docs ?? [];
        if (docs.isEmpty) return const Text('No skills', style: TextStyle(color: Colors.grey));
        return Wrap(
          spacing: 8,
          runSpacing: 8,
          children: docs.map((d) {
            final m = d.data();
            return Container(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
              decoration: BoxDecoration(color: const Color(0xFFEEF2FF), borderRadius: BorderRadius.circular(12), border: Border.all(color: const Color(0xFFE0E7FF))),
              child: Text(m['name'] ?? '', style: const TextStyle(color: Color(0xFF4338CA), fontWeight: FontWeight.w600, fontSize: 12)),
            );
          }).toList(),
        );
      },
    );
  }

  Widget _buildLanguages(PortfolioService svc) {
    return StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
      stream: svc.watchOtherLanguages(),
      builder: (context, snap) {
        final docs = snap.data?.docs ?? [];
        return Wrap(
          spacing: 8,
          runSpacing: 8,
          children: docs.map((d) {
            final m = d.data();
            return Container(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
              decoration: BoxDecoration(color: const Color(0xFFF8FAFC), borderRadius: BorderRadius.circular(12), border: Border.all(color: const Color(0xFFE2E8F0))),
              child: Text('${m['name'] ?? m['language'] ?? ''} (${m['level'] ?? m['proficiency'] ?? ''})', style: const TextStyle(color: Color(0xFF475569), fontWeight: FontWeight.w600, fontSize: 12)),
            );
          }).toList(),
        );
      },
    );
  }

  void _showPdf(BuildContext context, WidgetRef ref) async {
    try {
      final pdfBytes = await generatePortfolioPdf(ref);
      if (!context.mounted) return;
      Navigator.of(context).push(MaterialPageRoute(
        builder: (context) => Scaffold(
          appBar: AppBar(title: const Text('Resume Preview')),
          body: PdfPreview(
            build: (format) => pdfBytes,
            canDebug: false,
          ),
        ),
      ));
    } catch (e) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Failed: $e')));
      }
    }
  }
}

class _PreviewItem extends StatelessWidget {
  final String title;
  final String subtitle;
  final String? body;

  const _PreviewItem({required this.title, required this.subtitle, this.body});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(title, style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 14, color: Color(0xFF1E293B))),
          const SizedBox(height: 2),
          Text(subtitle, style: const TextStyle(color: Color(0xFF6366F1), fontSize: 12, fontWeight: FontWeight.w600)),
          if (body != null && body!.isNotEmpty) ...[
            const SizedBox(height: 6),
            Text(body!, style: const TextStyle(color: Color(0xFF64748B), fontSize: 12, height: 1.5)),
          ],
        ],
      ),
    );
  }
}

// ---------- HELPERS ----------

Widget _f(TextEditingController controller, String label, {IconData? icon, bool multiline = false}) => Padding(
    padding: const EdgeInsets.only(bottom: 20),
    child: TextFormField(
      controller: controller,
      maxLines: multiline ? 4 : 1,
      decoration: InputDecoration(
        labelText: label,
        prefixIcon: icon != null ? Icon(icon, color: const Color(0xFF6366F1), size: 20) : null,
        filled: true,
        fillColor: const Color(0xFFF1F5F9),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(16),
          borderSide: BorderSide.none,
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(16),
          borderSide: BorderSide.none,
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(16),
          borderSide: const BorderSide(color: Color(0xFF6366F1), width: 2),
        ),
        labelStyle: const TextStyle(color: Color(0xFF64748B), fontWeight: FontWeight.w500),
      ),
    ),
  );

Widget _dateField({
  required TextEditingController controller,
  required String label,
  required VoidCallback onTap,
}) => Padding(
    padding: const EdgeInsets.only(bottom: 20),
    child: TextFormField(
      controller: controller,
      readOnly: true,
      onTap: onTap,
      decoration: InputDecoration(
        labelText: label,
        prefixIcon: const Icon(
          Icons.calendar_month_outlined,
          color: Color(0xFF6366F1),
          size: 20,
        ),
        suffixIcon: const Icon(
          Icons.expand_more_rounded,
          color: Color(0xFF94A3B8),
        ),
        filled: true,
        fillColor: const Color(0xFFF1F5F9),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(16),
          borderSide: BorderSide.none,
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(16),
          borderSide: BorderSide.none,
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(16),
          borderSide: const BorderSide(color: Color(0xFF6366F1), width: 2),
        ),
        labelStyle: const TextStyle(
          color: Color(0xFF64748B),
          fontWeight: FontWeight.w500,
        ),
      ),
    ),
  );

Widget _genderField(TextEditingController controller) => Padding(
    padding: const EdgeInsets.only(bottom: 20),
    child: DropdownButtonFormField<String>(
      value: const ['Male', 'Female', 'Other'].contains(controller.text.trim())
          ? controller.text.trim()
          : null,
      items: const [
        DropdownMenuItem(value: 'Male', child: Text('Male')),
        DropdownMenuItem(value: 'Female', child: Text('Female')),
        DropdownMenuItem(value: 'Other', child: Text('Other')),
      ],
      onChanged: (value) {
        controller.text = value ?? '';
      },
      decoration: InputDecoration(
        labelText: 'Gender',
        prefixIcon: const Icon(
          Icons.face_outlined,
          color: Color(0xFF6366F1),
          size: 20,
        ),
        filled: true,
        fillColor: const Color(0xFFF1F5F9),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(16),
          borderSide: BorderSide.none,
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(16),
          borderSide: BorderSide.none,
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(16),
          borderSide: const BorderSide(color: Color(0xFF6366F1), width: 2),
        ),
        labelStyle: const TextStyle(
          color: Color(0xFF64748B),
          fontWeight: FontWeight.w500,
        ),
      ),
      borderRadius: BorderRadius.circular(16),
      icon: const Icon(Icons.expand_more_rounded),
    ),
  );

Future<Uint8List> generatePortfolioPdf(WidgetRef ref) async {
  final svc = ref.read(portfolioServiceProvider);
  // Fetch all once for PDF
  final mainSnap = await svc.watchMain().first;
  final eduSnap = await svc.watchEducation().first;
  final expSnap = await svc.watchExperience().first;
  final projSnap = await svc.watchProjects().first;
  final skillSnap = await svc.watchSkills().first;

  final langMain = await svc.watchLanguagesMain().first;
  final otherLang = await svc.watchOtherLanguages().first;

  final main = mainSnap.data() ?? {};
  final education = eduSnap.docs.map((d) => d.data()).toList();
  final experience = expSnap.docs.map((d) => d.data()).toList();
  final projects = projSnap.docs.map((d) => d.data()).toList();
  final skills = skillSnap.docs.map((d) => d.data()).toList();

  final motherTongue = (langMain.data()?['motherTongue'] ?? '').toString();
  final languages = otherLang.docs.map((d) => d.data()).toList();

  return await PortfolioPdf.build(
    main: main,
    education: education,
    experience: experience,
    projects: projects,
    skills: skills,
    motherTongue: motherTongue,
    languages: languages,
  );
}

class _MainPreviewCard extends ConsumerStatefulWidget {
  @override
  ConsumerState<_MainPreviewCard> createState() => _MainPreviewCardState();
}

class _MainPreviewCardState extends ConsumerState<_MainPreviewCard> {
  bool _loaded = false;
  bool _saving = false;

  final _name = TextEditingController();
  final _email = TextEditingController();
  final _phone = TextEditingController();
  final _about = TextEditingController();

  @override
  void dispose() {
    _name.dispose();
    _email.dispose();
    _phone.dispose();
    _about.dispose();
    super.dispose();
  }

  bool _isValidEmail(String value) {
    return RegExp(
      r'^[A-Za-z0-9._%+-]+@[A-Za-z0-9.-]+\.[A-Za-z]{2,}$',
    ).hasMatch(value.trim());
  }

  @override
  Widget build(BuildContext context) {
    final svc = ref.read(portfolioServiceProvider);

    return StreamBuilder(
      stream: svc.watchMain(),
      builder: (context, snap) {
        final data = snap.data?.data() ?? {};
        if (!_loaded && data.isNotEmpty) {
          _loaded = true;
          _name.text = (data['name'] ?? '').toString();
          _email.text = (data['email'] ?? '').toString();
          _phone.text = (data['phone'] ?? '').toString();
          _about.text = (data['aboutMe'] ?? '').toString();
        }

        return Card(
          child: ExpansionTile(
            title: Text((_name.text.trim().isEmpty ? 'Personal Info' : _name.text).trim()),
            subtitle: Text((_email.text).trim()),
            childrenPadding: const EdgeInsets.all(12),
            children: [
              TextField(controller: _name, decoration: const InputDecoration(labelText: 'Name')),
              const SizedBox(height: 10),
              TextField(controller: _email, decoration: const InputDecoration(labelText: 'Email')),
              const SizedBox(height: 10),
              TextField(controller: _phone, decoration: const InputDecoration(labelText: 'Phone')),
              const SizedBox(height: 10),
              TextField(controller: _about, maxLines: 4, decoration: const InputDecoration(labelText: 'About Me')),
              const SizedBox(height: 12),
              SizedBox(
                width: double.infinity,
                child: FilledButton(
                  onPressed: _saving
                      ? null
                      : () async {
                    if (!_isValidEmail(_email.text.trim())) {
                      ScaffoldMessenger.of(context).showSnackBar(
                        const SnackBar(
                          content: Text(
                            'Enter a proper email address, for example name@example.com',
                          ),
                        ),
                      );
                      return;
                    }
                    setState(() => _saving = true);
                    try {
                      await svc.saveMain({
                        'name': _name.text.trim(),
                        'email': _email.text.trim(),
                        'phone': _phone.text.trim(),
                        'aboutMe': _about.text.trim(),
                      });
                      if (context.mounted) {
                        ScaffoldMessenger.of(context).showSnackBar(
                          const SnackBar(content: Text('Personal updated ✅')),
                        );
                      }
                    } finally {
                      if (mounted) setState(() => _saving = false);
                    }
                  },
                  child: _saving
                      ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2))
                      : const Text('Save Changes'),
                ),
              )
            ],
          ),
        );
      },
    );
  }
}

class _EducationPreviewList extends ConsumerWidget {
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final svc = ref.read(portfolioServiceProvider);
    return StreamBuilder(
      stream: svc.watchEducation(),
      builder: (context, snap) {
        if (!snap.hasData) return const SizedBox();
        final docs = snap.data!.docs;
        return Card(
          child: ExpansionTile(
            title: const Text('Education'),
            subtitle: Text('${docs.length} item(s)'),
            childrenPadding: const EdgeInsets.all(12),
            children: docs.isEmpty
                ? [const Text('No education added yet.')]
                : docs.map((d) => _EditableEducationItem(docId: d.id, data: d.data())).toList(),
          ),
        );
      },
    );
  }
}

class _EditableEducationItem extends ConsumerStatefulWidget {
  final String docId;
  final Map<String, dynamic> data;
  const _EditableEducationItem({required this.docId, required this.data});

  @override
  ConsumerState<_EditableEducationItem> createState() => _EditableEducationItemState();
}

class _EditableEducationItemState extends ConsumerState<_EditableEducationItem> {
  late final TextEditingController degree = TextEditingController(text: (widget.data['degree'] ?? '').toString());
  late final TextEditingController institute = TextEditingController(text: (widget.data['institute'] ?? '').toString());
  late final TextEditingController from = TextEditingController(text: (widget.data['from'] ?? '').toString());
  late final TextEditingController to = TextEditingController(text: (widget.data['to'] ?? '').toString());
  bool saving = false;

  @override
  void dispose() {
    degree.dispose();
    institute.dispose();
    from.dispose();
    to.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final svc = ref.read(portfolioServiceProvider);
    return Card(
      child: ExpansionTile(
        title: Text(degree.text.isEmpty ? 'Education' : degree.text),
        subtitle: Text(institute.text),
        childrenPadding: const EdgeInsets.all(12),
        children: [
          TextField(controller: degree, decoration: const InputDecoration(labelText: 'Degree')),
          const SizedBox(height: 10),
          TextField(controller: institute, decoration: const InputDecoration(labelText: 'Institute')),
          const SizedBox(height: 10),
          Row(
            children: [
              Expanded(child: TextField(controller: from, decoration: const InputDecoration(labelText: 'From'))),
              const SizedBox(width: 12),
              Expanded(child: TextField(controller: to, decoration: const InputDecoration(labelText: 'To'))),
            ],
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              Expanded(
                child: FilledButton(
                  onPressed: saving
                      ? null
                      : () async {
                    setState(() => saving = true);
                    try {
                      await svc.updateEducation(widget.docId, {
                        'degree': degree.text.trim(),
                        'institute': institute.text.trim(),
                        'from': from.text.trim(),
                        'to': to.text.trim(),
                      });
                      if (context.mounted) {
                        ScaffoldMessenger.of(context).showSnackBar(
                          const SnackBar(content: Text('Education updated ✅')),
                        );
                      }
                    } finally {
                      if (mounted) setState(() => saving = false);
                    }
                  },
                  child: saving
                      ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2))
                      : const Text('Save'),
                ),
              ),
              const SizedBox(width: 12),
              IconButton(
                icon: const Icon(Icons.delete_outline),
                onPressed: () => svc.deleteEducation(widget.docId),
              ),
            ],
          )
        ],
      ),
    );
  }
}

class _ExperiencePreviewList extends ConsumerWidget {
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final svc = ref.read(portfolioServiceProvider);

    return StreamBuilder(
      stream: svc.watchExperience(),
      builder: (context, snap) {
        if (!snap.hasData) return const SizedBox();

        final docs = snap.data!.docs;

        return Card(
          child: ExpansionTile(
            title: const Text('Work Experience'),
            subtitle: Text('${docs.length} item(s)'),
            childrenPadding: const EdgeInsets.all(12),
            children: docs.isEmpty
                ? [const Text('No experience added yet.')]
                : docs
                .map((d) => _EditableExperienceItem(docId: d.id, data: d.data()))
                .toList(),
          ),
        );
      },
    );
  }
}

class _EditableExperienceItem extends ConsumerStatefulWidget {
  final String docId;
  final Map<String, dynamic> data;

  const _EditableExperienceItem({
    required this.docId,
    required this.data,
  });

  @override
  ConsumerState<_EditableExperienceItem> createState() => _EditableExperienceItemState();
}

class _EditableExperienceItemState extends ConsumerState<_EditableExperienceItem> {
  late final TextEditingController designation =
  TextEditingController(text: (widget.data['designation'] ?? '').toString());
  late final TextEditingController employer =
  TextEditingController(text: (widget.data['employer'] ?? '').toString());
  late final TextEditingController from =
  TextEditingController(text: (widget.data['from'] ?? '').toString());
  late final TextEditingController to =
  TextEditingController(text: (widget.data['to'] ?? '').toString());
  late final TextEditingController responsibilities =
  TextEditingController(text: (widget.data['responsibilities'] ?? '').toString());

  bool saving = false;

  @override
  void dispose() {
    designation.dispose();
    employer.dispose();
    from.dispose();
    to.dispose();
    responsibilities.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final svc = ref.read(portfolioServiceProvider);

    return Card(
      child: ExpansionTile(
        title: Text(
          designation.text.trim().isEmpty
              ? 'Experience'
              : '${designation.text} • ${employer.text}',
        ),
        subtitle: Text('${from.text} - ${to.text}'.trim()),
        childrenPadding: const EdgeInsets.all(12),
        children: [
          TextField(
            controller: designation,
            decoration: const InputDecoration(labelText: 'Designation'),
          ),
          const SizedBox(height: 10),
          TextField(
            controller: employer,
            decoration: const InputDecoration(labelText: 'Employer name'),
          ),
          const SizedBox(height: 10),
          Row(
            children: [
              Expanded(
                child: TextField(
                  controller: from,
                  decoration: const InputDecoration(labelText: 'From'),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: TextField(
                  controller: to,
                  decoration: const InputDecoration(labelText: 'To'),
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          TextField(
            controller: responsibilities,
            maxLines: 4,
            decoration: const InputDecoration(labelText: 'Responsibilities'),
          ),
          const SizedBox(height: 12),

          Row(
            children: [
              Expanded(
                child: FilledButton(
                  onPressed: saving
                      ? null
                      : () async {
                    setState(() => saving = true);
                    try {
                      await svc.updateExperience(widget.docId, {
                        'designation': designation.text.trim(),
                        'employer': employer.text.trim(),
                        'from': from.text.trim(),
                        'to': to.text.trim(),
                        'responsibilities': responsibilities.text.trim(),
                      });

                      if (context.mounted) {
                        ScaffoldMessenger.of(context).showSnackBar(
                          const SnackBar(content: Text('Experience updated ✅')),
                        );
                      }
                    } finally {
                      if (mounted) setState(() => saving = false);
                    }
                  },
                  child: saving
                      ? const SizedBox(
                    width: 18,
                    height: 18,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  )
                      : const Text('Save'),
                ),
              ),
              const SizedBox(width: 12),
              IconButton(
                icon: const Icon(Icons.delete_outline),
                onPressed: () => svc.deleteExperience(widget.docId),
              ),
            ],
          ),
        ],
      ),
    );
  }
}


class _ProjectsPreviewList extends ConsumerWidget {
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final svc = ref.read(portfolioServiceProvider);

    return StreamBuilder(
      stream: svc.watchProjects(),
      builder: (context, snap) {
        if (!snap.hasData) return const SizedBox();

        final docs = snap.data!.docs;

        return Card(
          child: ExpansionTile(
            title: const Text('Projects'),
            subtitle: Text('${docs.length} item(s)'),
            childrenPadding: const EdgeInsets.all(12),
            children: docs.isEmpty
                ? [const Text('No projects added yet.')]
                : docs.map((d) => _EditableProjectItem(docId: d.id, data: d.data())).toList(),
          ),
        );
      },
    );
  }
}

class _EditableProjectItem extends ConsumerStatefulWidget {
  final String docId;
  final Map<String, dynamic> data;

  const _EditableProjectItem({
    required this.docId,
    required this.data,
  });

  @override
  ConsumerState<_EditableProjectItem> createState() => _EditableProjectItemState();
}

class _EditableProjectItemState extends ConsumerState<_EditableProjectItem> {
  late final TextEditingController name =
  TextEditingController(text: (widget.data['projectName'] ?? '').toString());
  late final TextEditingController from =
  TextEditingController(text: (widget.data['from'] ?? '').toString());
  late final TextEditingController to =
  TextEditingController(text: (widget.data['to'] ?? '').toString());
  late final TextEditingController link =
  TextEditingController(text: (widget.data['link'] ?? '').toString());
  late final TextEditingController description =
  TextEditingController(text: (widget.data['description'] ?? '').toString());

  bool saving = false;

  @override
  void dispose() {
    name.dispose();
    from.dispose();
    to.dispose();
    link.dispose();
    description.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final svc = ref.read(portfolioServiceProvider);

    return Card(
      child: ExpansionTile(
        title: Text(name.text.trim().isEmpty ? 'Project' : name.text.trim()),
        subtitle: Text('${from.text} - ${to.text}'.trim()),
        childrenPadding: const EdgeInsets.all(12),
        children: [
          TextField(
            controller: name,
            decoration: const InputDecoration(labelText: 'Project name'),
          ),
          const SizedBox(height: 10),

          Row(
            children: [
              Expanded(
                child: TextField(
                  controller: from,
                  decoration: const InputDecoration(labelText: 'From'),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: TextField(
                  controller: to,
                  decoration: const InputDecoration(labelText: 'To'),
                ),
              ),
            ],
          ),

          const SizedBox(height: 10),
          TextField(
            controller: link,
            decoration: const InputDecoration(labelText: 'Link (GitHub / Live URL)'),
          ),

          const SizedBox(height: 10),
          TextField(
            controller: description,
            maxLines: 4,
            decoration: const InputDecoration(labelText: 'Description'),
          ),

          const SizedBox(height: 12),

          Row(
            children: [
              Expanded(
                child: FilledButton(
                  onPressed: saving
                      ? null
                      : () async {
                    setState(() => saving = true);
                    try {
                      await svc.updateProject(widget.docId, {
                        'projectName': name.text.trim(),
                        'from': from.text.trim(),
                        'to': to.text.trim(),
                        'link': link.text.trim(),
                        'description': description.text.trim(),
                      });

                      if (context.mounted) {
                        ScaffoldMessenger.of(context).showSnackBar(
                          const SnackBar(content: Text('Project updated ✅')),
                        );
                      }
                    } finally {
                      if (mounted) setState(() => saving = false);
                    }
                  },
                  child: saving
                      ? const SizedBox(
                    width: 18,
                    height: 18,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  )
                      : const Text('Save'),
                ),
              ),
              const SizedBox(width: 12),
              IconButton(
                icon: const Icon(Icons.delete_outline),
                onPressed: () => svc.deleteProject(widget.docId),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
class _SkillsPreviewList extends ConsumerWidget {
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final svc = ref.read(portfolioServiceProvider);

    return StreamBuilder(
      stream: svc.watchSkills(),
      builder: (context, snap) {
        if (!snap.hasData) return const SizedBox();

        final docs = snap.data!.docs;

        return Card(
          child: ExpansionTile(
            title: const Text('Skills'),
            subtitle: Text('${docs.length} item(s)'),
            childrenPadding: const EdgeInsets.all(12),
            children: docs.isEmpty
                ? [const Text('No skills added yet.')]
                : docs.map((d) => _EditableSkillItem(docId: d.id, data: d.data())).toList(),
          ),
        );
      },
    );
  }
}

class _EditableSkillItem extends ConsumerStatefulWidget {
  final String docId;
  final Map<String, dynamic> data;

  const _EditableSkillItem({
    required this.docId,
    required this.data,
  });

  @override
  ConsumerState<_EditableSkillItem> createState() => _EditableSkillItemState();
}

class _EditableSkillItemState extends ConsumerState<_EditableSkillItem> {
  late final TextEditingController name =
  TextEditingController(text: (widget.data['name'] ?? '').toString());
  late final TextEditingController description =
  TextEditingController(text: (widget.data['description'] ?? '').toString());

  bool saving = false;

  @override
  void dispose() {
    name.dispose();
    description.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final svc = ref.read(portfolioServiceProvider);

    return Card(
      child: ExpansionTile(
        title: Text(name.text.trim().isEmpty ? 'Skill' : name.text.trim()),
        subtitle: Text(description.text.trim().isEmpty ? 'No description' : description.text.trim()),
        childrenPadding: const EdgeInsets.all(12),
        children: [
          TextField(
            controller: name,
            decoration: const InputDecoration(labelText: 'Skill name'),
          ),
          const SizedBox(height: 10),
          TextField(
            controller: description,
            maxLines: 3,
            decoration: const InputDecoration(labelText: 'Skill description'),
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              Expanded(
                child: FilledButton(
                  onPressed: saving
                      ? null
                      : () async {
                    setState(() => saving = true);
                    try {
                      await svc.updateSkill(widget.docId, {
                        'name': name.text.trim(),
                        'description': description.text.trim(),
                      });

                      if (context.mounted) {
                        ScaffoldMessenger.of(context).showSnackBar(
                          const SnackBar(content: Text('Skill updated ✅')),
                        );
                      }
                    } finally {
                      if (mounted) setState(() => saving = false);
                    }
                  },
                  child: saving
                      ? const SizedBox(
                    width: 18,
                    height: 18,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  )
                      : const Text('Save'),
                ),
              ),
              const SizedBox(width: 12),
              IconButton(
                icon: const Icon(Icons.delete_outline),
                onPressed: () => svc.deleteSkill(widget.docId),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
class _LanguagesPreviewCard extends ConsumerStatefulWidget {
  @override
  ConsumerState<_LanguagesPreviewCard> createState() => _LanguagesPreviewCardState();
}

class _LanguagesPreviewCardState extends ConsumerState<_LanguagesPreviewCard> {
  bool _loadedOnce = false;
  bool _savingMother = false;

  final _mother = TextEditingController();

  @override
  void dispose() {
    _mother.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final svc = ref.read(portfolioServiceProvider);

    return Card(
      child: ExpansionTile(
        title: const Text('Languages'),
        childrenPadding: const EdgeInsets.all(12),
        children: [
          // ✅ Mother Tongue (single doc)
          StreamBuilder(
            stream: svc.watchLanguagesMain(),
            builder: (context, snap) {
              final data = snap.data?.data() ?? {};
              if (!_loadedOnce && data.isNotEmpty) {
                _loadedOnce = true;
                _mother.text = (data['motherTongue'] ?? '').toString();
              }

              return Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text('Mother Tongue', style: TextStyle(fontWeight: FontWeight.w800)),
                  const SizedBox(height: 8),
                  TextField(
                    controller: _mother,
                    decoration: const InputDecoration(labelText: 'Mother tongue'),
                  ),
                  const SizedBox(height: 10),
                  SizedBox(
                    width: double.infinity,
                    child: FilledButton(
                      onPressed: _savingMother
                          ? null
                          : () async {
                        if (_mother.text.trim().isEmpty) {
                          ScaffoldMessenger.of(context).showSnackBar(
                            const SnackBar(content: Text('Mother tongue cannot be empty')),
                          );
                          return;
                        }
                        setState(() => _savingMother = true);
                        try {
                          await svc.saveMotherTongue(_mother.text.trim());
                          if (context.mounted) {
                            ScaffoldMessenger.of(context).showSnackBar(
                              const SnackBar(content: Text('Mother tongue updated ✅')),
                            );
                          }
                        } finally {
                          if (mounted) setState(() => _savingMother = false);
                        }
                      },
                      child: _savingMother
                          ? const SizedBox(
                        width: 18,
                        height: 18,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                          : const Text('Save Mother Tongue'),
                    ),
                  ),
                ],
              );
            },
          ),

          const SizedBox(height: 12),
          const Divider(),
          const SizedBox(height: 8),

          // ✅ Other Languages list
          StreamBuilder(
            stream: svc.watchOtherLanguages(),
            builder: (context, snap) {
              if (!snap.hasData) {
                return const Padding(
                  padding: EdgeInsets.all(12),
                  child: CircularProgressIndicator(),
                );
              }

              final docs = snap.data!.docs;
              if (docs.isEmpty) return const Text('No other languages added yet.');

              return Column(
                children: docs
                    .map((d) => _EditableLanguageItem(
                  docId: d.id,
                  data: d.data(),
                ))
                    .toList(),
              );
            },
          ),
        ],
      ),
    );
  }
}

class _EditableLanguageItem extends ConsumerStatefulWidget {
  final String docId;
  final Map<String, dynamic> data;

  const _EditableLanguageItem({
    required this.docId,
    required this.data,
  });

  @override
  ConsumerState<_EditableLanguageItem> createState() => _EditableLanguageItemState();
}

class _EditableLanguageItemState extends ConsumerState<_EditableLanguageItem> {
  late final TextEditingController name =
  TextEditingController(text: (widget.data['name'] ?? '').toString());
  late final TextEditingController level =
  TextEditingController(text: (widget.data['level'] ?? '').toString());

  bool saving = false;

  @override
  void dispose() {
    name.dispose();
    level.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final svc = ref.read(portfolioServiceProvider);

    return Card(
      child: ExpansionTile(
        title: Text(name.text.trim().isEmpty ? 'Language' : name.text.trim()),
        subtitle: Text(level.text.trim().isEmpty ? 'No level' : level.text.trim()),
        childrenPadding: const EdgeInsets.all(12),
        children: [
          TextField(
            controller: name,
            decoration: const InputDecoration(labelText: 'Language name'),
          ),
          const SizedBox(height: 10),
          TextField(
            controller: level,
            decoration: const InputDecoration(labelText: 'Level (Basic/Intermediate/Fluent)'),
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              Expanded(
                child: FilledButton(
                  onPressed: saving
                      ? null
                      : () async {
                    if (name.text.trim().isEmpty) {
                      ScaffoldMessenger.of(context).showSnackBar(
                        const SnackBar(content: Text('Language name is required')),
                      );
                      return;
                    }
                    setState(() => saving = true);
                    try {
                      await svc.updateOtherLanguage(widget.docId, {
                        'name': name.text.trim(),
                        'level': level.text.trim(),
                      });

                      if (context.mounted) {
                        ScaffoldMessenger.of(context).showSnackBar(
                          const SnackBar(content: Text('Language updated ✅')),
                        );
                      }
                    } finally {
                      if (mounted) setState(() => saving = false);
                    }
                  },
                  child: saving
                      ? const SizedBox(
                    width: 18,
                    height: 18,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  )
                      : const Text('Save'),
                ),
              ),
              const SizedBox(width: 12),
              IconButton(
                icon: const Icon(Icons.delete_outline),
                onPressed: () => svc.deleteOtherLanguage(widget.docId),
              ),
            ],
          ),
        ],
      ),
    );
  }
}





/// Placeholder tabs until we implement them
class _LockedPlaceholder extends StatelessWidget {
  final String title;
  final VoidCallback onContinue;
  const _LockedPlaceholder({required this.title, required this.onContinue});

  @override
  Widget build(BuildContext context) {
    return _SectionShell(
      title: title,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Next: we will implement $title (add multiple + edit/delete + Firestore).',
          ),
          const SizedBox(height: 12),
          SizedBox(
            width: double.infinity,
            child: FilledButton(
              onPressed: onContinue,
              child: const Text('Save & Continue'),
            ),
          ),
        ],
      ),
    );
  }
}
