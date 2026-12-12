import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../app/routes.dart';
import '../../app/theme.dart';
import '../../core/constants/app_strings.dart';
import '../../models/child_model.dart';
import '../../models/parent_model.dart';
import '../../providers/providers.dart';
import '../../shared/widgets/bolo_widgets.dart';

/// 3-step parent setup (Figma "PARENT SETUP 1 of 3"): parent + language, child profile + buddy,
/// purpose/limitations + guardian consent.
class OnboardingScreen extends ConsumerStatefulWidget {
  const OnboardingScreen({super.key, this.addChildOnly = false});
  final bool addChildOnly;

  @override
  ConsumerState<OnboardingScreen> createState() => _OnboardingScreenState();
}

class _OnboardingScreenState extends ConsumerState<OnboardingScreen> {
  int _step = 0;
  final _parentName = TextEditingController();
  final _childName = TextEditingController();
  final _dob = TextEditingController();
  String _language = 'en';
  int _age = 6;
  String _buddy = 'monkey';
  bool _guardian = false;
  bool _dataset = false;
  bool _busy = false;
  String? _error;

  @override
  void dispose() {
    _parentName.dispose();
    _childName.dispose();
    _dob.dispose();
    super.dispose();
  }

  bool get _step0Valid => _parentName.text.trim().length >= 2;
  bool get _step1Valid => _childName.text.trim().isNotEmpty && _age >= 5 && _age <= 8;

  Future<void> _finish() async {
    final user = ref.read(authServiceProvider).currentUser;
    if (user == null) return;
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      final fb = ref.read(firebaseServiceProvider);
      final childId = await fb.createChild(
        user.uid,
        ChildProfile(childId: '', name: _childName.text.trim(), age: _age, avatar: _buddy, dateOfBirth: _dob.text.trim().isEmpty ? null : _dob.text.trim(), datasetConsent: _dataset),
      );
      await fb.recordConsent(user.uid, childId, 'app_usage', true);
      if (_dataset) await fb.recordConsent(user.uid, childId, 'dataset_recording_retention', true);
      await fb.saveParent(ParentProfile(
        uid: user.uid,
        parentName: _parentName.text.trim(),
        email: user.email ?? '',
        languagePreference: _language,
        activeChildId: childId,
        onboardingComplete: true,
      ));
      if (mounted) context.go(R.mode);
    } catch (e) {
      setState(() => _error = 'We could not save your setup. Please check your connection and try again.');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  void _next() {
    if (_step == 0 && !_step0Valid) return setState(() => _error = 'Please enter your name');
    if (_step == 1 && !_step1Valid) return setState(() => _error = "Please enter your child's name and an age from 5 to 8");
    setState(() => _error = null);
    if (_step < 2) {
      setState(() => _step++);
    } else {
      _finish();
    }
  }

  @override
  Widget build(BuildContext context) {
    final titles = ['PARENT PROFILE', 'CHILD PROFILE', 'BEFORE YOU START'];
    final heads = ['Welcome! Tell us about you', "Let's get to know your little learner!", 'About Bolo'];
    final subs = ['This helps Bolo feel personal.', 'This helps BOLO create activities that feel just right.', 'Please read this short note.'];
    return Scaffold(
      backgroundColor: BoloColors.lightMint,
      body: SafeArea(
        child: Column(children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 14, 16, 0),
            child: Column(children: [
              Row(children: [
                Text('BOLO', style: BoloText.display(28, color: BoloColors.deepOrange)),
                const SizedBox(width: 14),
                Text('PARENT SETUP', style: BoloText.body(15, color: BoloColors.darkTurquoise, weight: FontWeight.w700)),
                const Spacer(),
                Text('${_step + 1} of 3', style: BoloText.body(14, color: BoloColors.blue, weight: FontWeight.w700)),
              ]),
              const SizedBox(height: 8),
              Row(children: [
                for (var i = 0; i < 3; i++) ...[
                  Expanded(child: Container(height: 5, decoration: BoxDecoration(color: i <= _step ? BoloColors.blue : const Color(0xFFD5EEE8), borderRadius: BorderRadius.circular(4)))),
                  if (i < 2) const SizedBox(width: 6),
                ],
              ]),
            ]),
          ),
          Expanded(
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(20),
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Container(
                    width: 56, height: 56,
                    decoration: BoxDecoration(color: BoloColors.purple, borderRadius: BorderRadius.circular(16), boxShadow: const [BoxShadow(color: BoloColors.deepPurple, offset: Offset(0, 4))]),
                    child: Icon(_step == 2 ? Icons.verified_user_rounded : Icons.person_rounded, color: Colors.white, size: 30),
                  ),
                  const SizedBox(width: 12),
                  Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Text(titles[_step], style: BoloText.body(12, color: BoloColors.deepOrange, weight: FontWeight.w700)),
                    Text(heads[_step], style: BoloText.display(22, color: BoloColors.darkText)),
                    Text(subs[_step], style: BoloText.body(12, color: BoloColors.mutedText)),
                  ])),
                ]),
                const SizedBox(height: 16),
                BoloCard(padding: const EdgeInsets.all(18), child: [_stepParent(), _stepChild(), _stepConsent()][_step]),
                if (_error != null) Padding(padding: const EdgeInsets.only(top: 12), child: Text(_error!, style: BoloText.body(14, color: BoloColors.coral, weight: FontWeight.w600))),
              ]),
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
            child: Row(children: [
              Expanded(child: BoloButton.white('Back', _step == 0 || _busy ? null : () => setState(() { _step--; _error = null; }), icon: Icons.chevron_left_rounded)),
              const SizedBox(width: 14),
              Expanded(
                child: BoloButton.blue(
                  _step == 2 ? 'Finish' : 'Next',
                  _step == 2 && !_guardian ? null : _next,
                  icon: _step == 2 ? Icons.check_rounded : Icons.chevron_right_rounded,
                  loading: _busy,
                ),
              ),
            ]),
          ),
        ]),
      ),
    );
  }

  Widget _field(String label, Widget field) => Padding(
        padding: const EdgeInsets.only(bottom: 14),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(label, style: BoloText.body(15, color: BoloColors.darkText, weight: FontWeight.w700)),
          const SizedBox(height: 6),
          field,
        ]),
      );

  Widget _stepParent() => Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        _field('Your name', TextField(controller: _parentName, textCapitalization: TextCapitalization.words, decoration: const InputDecoration(hintText: 'Parent or guardian name'), onChanged: (_) => setState(() {}))),
        _field(
          'App language',
          SegmentedButton<String>(
            segments: const [ButtonSegment(value: 'en', label: Text('English')), ButtonSegment(value: 'ur', label: Text('اردو'))],
            selected: {_language},
            onSelectionChanged: (s) => setState(() => _language = s.first),
          ),
        ),
        Text('Activities always use Urdu words. This sets the language of on-screen help.', style: BoloText.body(12, color: BoloColors.mutedText)),
      ]);

  Widget _stepChild() => Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        _field("Child's first name or nickname", TextField(controller: _childName, textCapitalization: TextCapitalization.words, decoration: const InputDecoration(hintText: 'e.g. Ayan'), onChanged: (_) => setState(() {}))),
        Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Expanded(
            child: _field(
              'Age',
              DropdownButtonFormField<int>(
                value: _age,
                decoration: const InputDecoration(),
                items: [for (final a in [5, 6, 7, 8]) DropdownMenuItem(value: a, child: Text('$a'))],
                onChanged: (v) => setState(() => _age = v ?? _age),
              ),
            ),
          ),
          const SizedBox(width: 12),
          Expanded(child: _field('Date of Birth (optional)', TextField(controller: _dob, keyboardType: TextInputType.datetime, decoration: const InputDecoration(hintText: 'DD / MM / YYYY')))),
        ]),
        Text('Choose a learning buddy', style: BoloText.body(15, color: BoloColors.darkText, weight: FontWeight.w700)),
        const SizedBox(height: 10),
        BuddyPicker(selected: _buddy, onChanged: (b) => setState(() => _buddy = b)),
      ]);

  Widget _stepConsent() => Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text(AppStrings.purpose, style: BoloText.body(14)),
        const SizedBox(height: 10),
        Text(AppStrings.limitations, style: BoloText.body(14, color: BoloColors.mutedText)),
        const SizedBox(height: 10),
        const LabelledDisclaimer(AppStrings.disclaimer),
        const Divider(height: 28),
        CheckboxListTile(
          contentPadding: EdgeInsets.zero,
          controlAffinity: ListTileControlAffinity.leading,
          value: _guardian,
          onChanged: (v) => setState(() => _guardian = v ?? false),
          title: Text('${AppStrings.appConsentText} (required)', style: BoloText.body(13.5)),
        ),
        CheckboxListTile(
          contentPadding: EdgeInsets.zero,
          controlAffinity: ListTileControlAffinity.leading,
          value: _dataset,
          onChanged: (v) => setState(() => _dataset = v ?? false),
          title: Text(AppStrings.datasetConsentText, style: BoloText.body(13.5)),
        ),
      ]);
}

/// Buddy chooser used in onboarding and profile editing.
class BuddyPicker extends StatelessWidget {
  const BuddyPicker({super.key, required this.selected, required this.onChanged});
  final String selected;
  final ValueChanged<String> onChanged;

  @override
  Widget build(BuildContext context) => Column(children: [
        Container(
          height: 150, width: double.infinity,
          decoration: BoxDecoration(color: BoloColors.lightMint, borderRadius: BorderRadius.circular(20)),
          child: Center(child: Mascot(selected, size: 130)),
        ),
        const SizedBox(height: 10),
        Row(children: [
          for (final b in Mascot.buddies)
            Expanded(
              child: GestureDetector(
                onTap: () => onChanged(b),
                child: Semantics(
                  label: '$b buddy', selected: b == selected, button: true,
                  child: Container(
                    height: 74,
                    margin: const EdgeInsets.symmetric(horizontal: 4),
                    padding: const EdgeInsets.all(6),
                    decoration: BoxDecoration(
                      color: b == selected ? Colors.white : BoloColors.lightMint,
                      borderRadius: BorderRadius.circular(16),
                      border: Border.all(color: b == selected ? BoloColors.green : Colors.transparent, width: 4),
                    ),
                    child: Mascot(b, size: 56),
                  ),
                ),
              ),
            ),
        ]),
      ]);
}
