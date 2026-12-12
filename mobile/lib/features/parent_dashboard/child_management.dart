import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../app/theme.dart';
import '../../core/constants/app_strings.dart';
import '../../models/child_model.dart';
import '../../providers/providers.dart';
import '../../shared/widgets/bolo_widgets.dart';
import '../onboarding/onboarding_screen.dart';

/// Bottom sheet to switch, add, edit or delete child profiles (parent mode only).
Future<void> showChildManager(BuildContext context) => showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: BoloColors.mint,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(28))),
      builder: (_) => const _ChildManager(),
    );

class _ChildManager extends ConsumerWidget {
  const _ChildManager();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final kids = ref.watch(childrenProvider).valueOrNull ?? const [];
    final active = ref.watch(activeChildProvider);
    final user = ref.watch(authServiceProvider).currentUser;
    return Padding(
      padding: EdgeInsets.fromLTRB(16, 16, 16, 16 + MediaQuery.of(context).viewInsets.bottom),
      child: Column(mainAxisSize: MainAxisSize.min, children: [
        Text('Child profiles', style: BoloText.display(24, color: BoloColors.brownText)),
        const SizedBox(height: 10),
        for (final k in kids)
          Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: BoloCard(
              padding: const EdgeInsets.all(10),
              onTap: () async {
                if (user != null) await ref.read(firebaseServiceProvider).setActiveChild(user.uid, k.childId);
                if (context.mounted) Navigator.pop(context);
              },
              child: Row(children: [
                Mascot(k.avatar, size: 48),
                const SizedBox(width: 10),
                Expanded(child: Text('${k.name} · age ${k.age}', style: BoloText.display(17))),
                if (k.childId == active?.childId) const Icon(Icons.check_circle_rounded, color: BoloColors.darkGreen),
                IconButton(tooltip: 'Edit', icon: const Icon(Icons.edit_rounded), onPressed: () => showChildForm(context, ref, existing: k)),
              ]),
            ),
          ),
        const SizedBox(height: 6),
        BoloButton.blue('Add another child', () => showChildForm(context, ref), icon: Icons.add_rounded),
      ]),
    );
  }
}

Future<void> showChildForm(BuildContext context, WidgetRef ref, {ChildProfile? existing}) => showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: BoloColors.mint,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(28))),
      builder: (_) => _ChildForm(existing: existing),
    );

class _ChildForm extends ConsumerStatefulWidget {
  const _ChildForm({this.existing});
  final ChildProfile? existing;
  @override
  ConsumerState<_ChildForm> createState() => _ChildFormState();
}

class _ChildFormState extends ConsumerState<_ChildForm> {
  late final _name = TextEditingController(text: widget.existing?.name ?? '');
  late int _age = widget.existing?.age ?? 6;
  late String _buddy = widget.existing?.avatar ?? 'monkey';
  late int _goal = widget.existing?.dailyGoal ?? 3;
  bool _guardian = false;
  bool _dataset = false;
  bool _busy = false;

  @override
  void dispose() {
    _name.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    final user = ref.read(authServiceProvider).currentUser;
    if (user == null || _name.text.trim().isEmpty) {
      showMessage(context, "Please enter the child's name.");
      return;
    }
    setState(() => _busy = true);
    final fb = ref.read(firebaseServiceProvider);
    try {
      final e = widget.existing;
      if (e == null) {
        final id = await fb.createChild(user.uid, ChildProfile(childId: '', name: _name.text.trim(), age: _age, avatar: _buddy, dailyGoal: _goal, datasetConsent: _dataset));
        await fb.recordConsent(user.uid, id, 'app_usage', true);
        if (_dataset) await fb.recordConsent(user.uid, id, 'dataset_recording_retention', true);
        await fb.setActiveChild(user.uid, id);
      } else {
        await fb.updateChild(user.uid, e.copyWith(name: _name.text.trim(), age: _age, avatar: _buddy, dailyGoal: _goal));
      }
      if (mounted) Navigator.pop(context);
    } catch (_) {
      if (mounted) {
        setState(() => _busy = false);
        showMessage(context, 'Could not save. Please check your connection.');
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final isNew = widget.existing == null;
    return Padding(
      padding: EdgeInsets.fromLTRB(16, 16, 16, 16 + MediaQuery.of(context).viewInsets.bottom),
      child: SingleChildScrollView(
        child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(isNew ? 'Add a child' : 'Edit profile', style: BoloText.display(24, color: BoloColors.brownText)),
          const SizedBox(height: 10),
          TextField(controller: _name, textCapitalization: TextCapitalization.words, decoration: const InputDecoration(hintText: 'First name or nickname')),
          const SizedBox(height: 10),
          Row(children: [
            Text('Age', style: BoloText.body(15, weight: FontWeight.w700)),
            const SizedBox(width: 12),
            SegmentedButton<int>(segments: [for (final a in [5, 6, 7, 8]) ButtonSegment(value: a, label: Text('$a'))], selected: {_age}, onSelectionChanged: (s) => setState(() => _age = s.first)),
          ]),
          const SizedBox(height: 10),
          Row(children: [
            Text('Daily goal', style: BoloText.body(15, weight: FontWeight.w700)),
            Expanded(child: Slider(value: _goal.toDouble(), min: 1, max: 10, divisions: 9, label: '$_goal', onChanged: (v) => setState(() => _goal = v.round()))),
            Text('$_goal activities', style: BoloText.body(13)),
          ]),
          BuddyPicker(selected: _buddy, onChanged: (b) => setState(() => _buddy = b)),
          if (isNew) ...[
            CheckboxListTile(contentPadding: EdgeInsets.zero, controlAffinity: ListTileControlAffinity.leading, value: _guardian, onChanged: (v) => setState(() => _guardian = v ?? false), title: Text('${AppStrings.appConsentText} (required)', style: BoloText.body(13))),
            CheckboxListTile(contentPadding: EdgeInsets.zero, controlAffinity: ListTileControlAffinity.leading, value: _dataset, onChanged: (v) => setState(() => _dataset = v ?? false), title: Text(AppStrings.datasetConsentText, style: BoloText.body(13))),
          ],
          const SizedBox(height: 10),
          BoloButton.blue('Save', isNew && !_guardian ? null : _save, loading: _busy),
        ]),
      ),
    );
  }
}
