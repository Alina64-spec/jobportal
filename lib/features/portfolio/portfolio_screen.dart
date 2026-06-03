import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../services/portfolio_providers.dart';
import '../../services/providers.dart';

class PortfolioScreen extends ConsumerStatefulWidget {
  const PortfolioScreen({super.key});

  @override
  ConsumerState<PortfolioScreen> createState() => _PortfolioScreenState();
}

class _PortfolioScreenState extends ConsumerState<PortfolioScreen> {
  int _step = 0;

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
  bool _savingMain = false;

  @override
  void dispose() {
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

  Future<void> _saveMain() async {
    setState(() => _savingMain = true);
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
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Personal info saved ✅')),
      );
      setState(() => _step = 1); // go next
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Save failed: $e')),
      );
    } finally {
      if (mounted) setState(() => _savingMain = false);
    }
  }

  Future<void> _showAddEducationDialog() async {
    final degree = TextEditingController();
    final institute = TextEditingController();
    final from = TextEditingController();
    final to = TextEditingController();
    final city = TextEditingController();
    final country = TextEditingController();

    await showDialog(
      context: context,
      builder: (_) {
        return AlertDialog(
          title: const Text('Add Education'),
          content: SingleChildScrollView(
            child: Column(
              children: [
                TextField(controller: degree, decoration: const InputDecoration(labelText: 'Degree')),
                const SizedBox(height: 10),
                TextField(controller: institute, decoration: const InputDecoration(labelText: 'Institute name')),
                const SizedBox(height: 10),
                TextField(controller: from, decoration: const InputDecoration(labelText: 'From (e.g. 2020)')),
                const SizedBox(height: 10),
                TextField(controller: to, decoration: const InputDecoration(labelText: 'To (e.g. 2024)')),
                const SizedBox(height: 10),
                TextField(controller: city, decoration: const InputDecoration(labelText: 'City')),
                const SizedBox(height: 10),
                TextField(controller: country, decoration: const InputDecoration(labelText: 'Country')),
              ],
            ),
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(context), child: const Text('Cancel')),
            FilledButton(
              onPressed: () async {
                try {
                  await ref.read(portfolioServiceProvider).addEducation({
                    'degree': degree.text.trim(),
                    'institute': institute.text.trim(),
                    'from': from.text.trim(),
                    'to': to.text.trim(),
                    'city': city.text.trim(),
                    'country': country.text.trim(),
                  });
                  if (context.mounted) Navigator.pop(context);
                } catch (e) {
                  ScaffoldMessenger.of(context).showSnackBar(
                    SnackBar(content: Text('Failed: $e')),
                  );
                }
              },
              child: const Text('Add'),
            ),
          ],
        );
      },
    );

    degree.dispose();
    institute.dispose();
    from.dispose();
    to.dispose();
    city.dispose();
    country.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final portfolioSvc = ref.read(portfolioServiceProvider);

    return Scaffold(
      appBar: AppBar(title: const Text('Portfolio Builder')),
      body: Stepper(
        currentStep: _step,
        onStepTapped: (i) => setState(() => _step = i),
        controlsBuilder: (context, details) => const SizedBox.shrink(),
        steps: [
          Step(
            title: const Text('Personal Info'),
            isActive: _step == 0,
            content: StreamBuilder(
              stream: portfolioSvc.watchMain(),
              builder: (context, snapshot) {
                final data = snapshot.data?.data();

                // load once from db -> controllers
                if (!_loadedOnce && data != null) {
                  _loadedOnce = true;
                  _name.text = (data['name'] ?? '').toString();
                  _email.text = (data['email'] ?? '').toString();
                  _phone.text = (data['phone'] ?? '').toString();
                  _whatsapp.text = (data['whatsapp'] ?? '').toString();
                  _linkedin.text = (data['linkedin'] ?? '').toString();
                  _dob.text = (data['dob'] ?? '').toString();
                  _gender.text = (data['gender'] ?? '').toString();
                  _address.text = (data['address'] ?? '').toString();
                  _about.text = (data['aboutMe'] ?? '').toString();
                }

                return Column(
                  children: [
                    TextField(controller: _name, decoration: const InputDecoration(labelText: 'Name')),
                    const SizedBox(height: 10),
                    TextField(controller: _email, decoration: const InputDecoration(labelText: 'Email')),
                    const SizedBox(height: 10),
                    TextField(controller: _phone, decoration: const InputDecoration(labelText: 'Phone')),
                    const SizedBox(height: 10),
                    TextField(controller: _whatsapp, decoration: const InputDecoration(labelText: 'WhatsApp')),
                    const SizedBox(height: 10),
                    TextField(controller: _linkedin, decoration: const InputDecoration(labelText: 'LinkedIn')),
                    const SizedBox(height: 10),
                    TextField(controller: _dob, decoration: const InputDecoration(labelText: 'Date of birth')),
                    const SizedBox(height: 10),
                    TextField(controller: _gender, decoration: const InputDecoration(labelText: 'Gender')),
                    const SizedBox(height: 10),
                    TextField(controller: _address, decoration: const InputDecoration(labelText: 'Address')),
                    const SizedBox(height: 10),
                    TextField(
                      controller: _about,
                      maxLines: 4,
                      decoration: const InputDecoration(labelText: 'About Me'),
                    ),
                    const SizedBox(height: 16),

                    // AI button placeholder (we’ll wire later)
                    Align(
                      alignment: Alignment.centerLeft,
                      child: OutlinedButton.icon(
                        onPressed: () {
                          ScaffoldMessenger.of(context).showSnackBar(
                            const SnackBar(content: Text('AI improve will be added via Cloud Functions ✅')),
                          );
                        },
                        icon: const Icon(Icons.auto_awesome_outlined),
                        label: const Text('Improve About Me with AI'),
                      ),
                    ),

                    const SizedBox(height: 12),
                    SizedBox(
                      width: double.infinity,
                      child: FilledButton(
                        onPressed: _savingMain ? null : _saveMain,
                        child: _savingMain
                            ? const SizedBox(
                          width: 18,
                          height: 18,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        )
                            : const Text('Save & Continue'),
                      ),
                    ),
                  ],
                );
              },
            ),
          ),

          Step(
            title: const Text('Education'),
            isActive: _step == 1,
            content: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Align(
                  alignment: Alignment.centerLeft,
                  child: FilledButton.icon(
                    onPressed: _showAddEducationDialog,
                    icon: const Icon(Icons.add),
                    label: const Text('Add Education'),
                  ),
                ),
                const SizedBox(height: 12),
                StreamBuilder(
                  stream: portfolioSvc.watchEducation(),
                  builder: (context, snapshot) {
                    if (!snapshot.hasData) {
                      return const Padding(
                        padding: EdgeInsets.all(12),
                        child: CircularProgressIndicator(),
                      );
                    }

                    final docs = snapshot.data!.docs;
                    if (docs.isEmpty) {
                      return const Text('No education added yet.');
                    }

                    return Column(
                      children: docs.map((d) {
                        final m = d.data();
                        return Card(
                          child: ListTile(
                            title: Text((m['degree'] ?? '').toString()),
                            subtitle: Text(
                              '${m['institute'] ?? ''}\n${m['from'] ?? ''} - ${m['to'] ?? ''} • ${m['city'] ?? ''}, ${m['country'] ?? ''}',
                            ),
                            isThreeLine: true,
                            trailing: IconButton(
                              icon: const Icon(Icons.delete_outline),
                              onPressed: () async {
                                await portfolioSvc.deleteEducation(d.id);
                              },
                            ),
                          ),
                        );
                      }).toList(),
                    );
                  },
                ),
                const SizedBox(height: 12),
                SizedBox(
                  width: double.infinity,
                  child: FilledButton(
                    onPressed: () => setState(() => _step = 2),
                    child: const Text('Save & Continue'),
                  ),
                )
              ],
            ),
          ),

          // ✅ Next steps placeholders — we’ll implement next
          const Step(title: Text('Work Experience'), content: Text('Next...')),
          const Step(title: Text('Projects'), content: Text('Next...')),
          const Step(title: Text('Skills'), content: Text('Next...')),
          const Step(title: Text('Languages'), content: Text('Next...')),
          const Step(title: Text('Preview & PDF'), content: Text('Next...')),
        ],
      ),
    );
  }
}
