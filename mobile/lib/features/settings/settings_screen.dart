import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:share_plus/share_plus.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../app/routes.dart';
import '../../app/theme.dart';
import '../../core/constants/app_strings.dart';
import '../../core/constants/env.dart';
import '../../core/errors/app_exception.dart';
import '../../providers/providers.dart';
import '../../shared/widgets/bolo_widgets.dart';

/// Settings. Child-friendly toggles (Figma) for everyone; account, privacy and data controls
/// only appear after the parent gate has been passed.
class SettingsScreen extends ConsumerWidget {
  const SettingsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final s = ref.watch(settingsProvider);
    final n = ref.read(settingsProvider.notifier);
    final parent = ref.watch(parentUnlockedProvider);
    return BoloScaffold(
      child: ListView(padding: const EdgeInsets.all(16), children: [
        Row(children: [
          RoundIconButton(icon: Icons.close_rounded, onTap: () => context.pop(), tooltip: 'Close'),
          const Spacer(),
          const Mascot('giraffe', size: 70),
        ]),
        Center(child: Text('Settings', style: BoloText.display(40, color: BoloColors.blue))),
        const SizedBox(height: 10),
        BoloCard(
          child: Column(children: [
            _Toggle(Icons.volume_up_rounded, 'Sound', s.sound, (v) => n.set(sound: v)),
            _Toggle(Icons.music_note_rounded, 'Music', s.music, (v) => n.set(music: v)),
            _Toggle(Icons.vibration_rounded, 'Vibrate', s.vibrate, (v) => n.set(vibrate: v)),
            _Toggle(Icons.lightbulb_rounded, 'Speaking hints', s.speakingHints, (v) => n.set(speakingHints: v)),
            _Toggle(Icons.notifications_rounded, 'Notifications', s.notifications, (v) => n.set(notifications: v)),
          ]),
        ),
        const SizedBox(height: 16),
        Center(child: Text('Share BOLO', style: BoloText.display(22, color: BoloColors.blue, weight: FontWeight.w500))),
        const SizedBox(height: 8),
        Row(children: [
          Expanded(child: _ShareButton(Icons.chat_rounded, 'WhatsApp', BoloColors.blue, () => _whatsapp(context))),
          const SizedBox(width: 12),
          Expanded(child: _ShareButton(Icons.link_rounded, 'Copy Link', BoloColors.orange, () async {
            await Clipboard.setData(const ClipboardData(text: '${Env.shareText} ${Env.shareLink}'));
            if (context.mounted) showMessage(context, 'Link copied');
          })),
          const SizedBox(width: 12),
          Expanded(child: _ShareButton(Icons.send_rounded, 'Other', BoloColors.purple, () => Share.share('${Env.shareText} ${Env.shareLink}'))),
        ]),
        const SizedBox(height: 18),
        const LabelledDisclaimer(AppStrings.disclaimer),
        const SizedBox(height: 18),
        if (!parent)
          BoloButton.white('Parent settings', () => context.push(R.parentGate, extra: R.settings), icon: Icons.lock_rounded)
        else
          const _ParentSection(),
      ]),
    );
  }

  Future<void> _whatsapp(BuildContext context) async {
    final uri = Uri.parse('https://wa.me/?text=${Uri.encodeComponent('${Env.shareText} ${Env.shareLink}')}');
    if (!await launchUrl(uri, mode: LaunchMode.externalApplication) && context.mounted) {
      showMessage(context, 'WhatsApp could not be opened.');
    }
  }
}

class _Toggle extends StatelessWidget {
  const _Toggle(this.icon, this.label, this.value, this.onChanged);
  final IconData icon;
  final String label;
  final bool value;
  final ValueChanged<bool> onChanged;
  @override
  Widget build(BuildContext context) => SwitchListTile(
        secondary: Icon(icon, color: BoloColors.blue, size: 30),
        title: Text(label, style: BoloText.display(18, color: BoloColors.blue)),
        value: value,
        onChanged: onChanged,
      );
}

class _ShareButton extends StatelessWidget {
  const _ShareButton(this.icon, this.label, this.color, this.onTap);
  final IconData icon;
  final String label;
  final Color color;
  final VoidCallback onTap;
  @override
  Widget build(BuildContext context) => GestureDetector(
        onTap: onTap,
        child: Container(
          padding: const EdgeInsets.symmetric(vertical: 14),
          decoration: BoxDecoration(color: color, borderRadius: BorderRadius.circular(16), boxShadow: [BoxShadow(color: Color.lerp(color, Colors.black, .25)!, offset: const Offset(0, 4))]),
          child: Column(children: [Icon(icon, color: Colors.white, size: 32), Text(label, style: BoloText.body(11.5, color: Colors.white, weight: FontWeight.w600))]),
        ),
      );
}

class _ParentSection extends ConsumerWidget {
  const _ParentSection();

  Future<bool> _confirm(BuildContext context, String title, String body) async =>
      await showDialog<bool>(
        context: context,
        builder: (ctx) => AlertDialog(
          title: Text(title, style: BoloText.display(22)),
          content: Text(body, style: BoloText.body(15)),
          actions: [TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancel')), TextButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Confirm'))],
        ),
      ) ??
      false;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final child = ref.watch(activeChildProvider);
    final profile = ref.watch(parentProfileProvider).valueOrNull;
    final user = ref.watch(authServiceProvider).currentUser;
    final fb = ref.read(firebaseServiceProvider);
    if (user == null) return const SizedBox.shrink();
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      Text('Parent account', style: BoloText.display(22, color: BoloColors.brownText)),
      const SizedBox(height: 8),
      BoloCard(
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(profile?.parentName ?? '', style: BoloText.display(18)),
          Text(user.email ?? '', style: BoloText.body(13, color: BoloColors.mutedText)),
          const SizedBox(height: 10),
          Text('Language', style: BoloText.body(13, color: BoloColors.mutedText)),
          const SizedBox(height: 4),
          SegmentedButton<String>(
            segments: const [ButtonSegment(value: 'en', label: Text('English')), ButtonSegment(value: 'ur', label: Text('اردو'))],
            selected: {profile?.languagePreference ?? 'en'},
            onSelectionChanged: (v) async {
              if (profile != null) await fb.saveParent(profile.copyWith(languagePreference: v.first));
            },
          ),
        ]),
      ),
      const SizedBox(height: 16),
      Text('Privacy and data', style: BoloText.display(22, color: BoloColors.brownText)),
      const SizedBox(height: 8),
      BoloCard(
        child: Column(children: [
          if (child != null)
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              title: Text('Allow keeping recordings for research', style: BoloText.body(14, weight: FontWeight.w600)),
              subtitle: Text('Off by default. Recordings are otherwise discarded right after processing.', style: BoloText.body(12, color: BoloColors.mutedText)),
              value: child.datasetConsent,
              onChanged: (v) => fb.setDatasetConsent(user.uid, child.childId, v),
            ),
          ListTile(
            contentPadding: EdgeInsets.zero,
            leading: const Icon(Icons.delete_sweep_rounded, color: BoloColors.coral),
            title: Text('Delete retained recordings', style: BoloText.body(14, weight: FontWeight.w600)),
            subtitle: Text('Removes any recordings kept for this child.', style: BoloText.body(12, color: BoloColors.mutedText)),
            onTap: child == null ? null : () async {
              if (!await _confirm(context, 'Delete recordings?', 'All retained recordings for ${child.name} will be permanently deleted.')) return;
              try {
                final n = await ref.read(apiServiceProvider).deleteRetainedAudio(child.childId);
                if (context.mounted) showMessage(context, n == 0 ? 'No recordings were being kept.' : '$n recording(s) deleted.');
              } on AppException catch (e) {
                if (context.mounted) showMessage(context, e.message);
              }
            },
          ),
          ListTile(
            contentPadding: EdgeInsets.zero,
            leading: const Icon(Icons.restart_alt_rounded, color: BoloColors.orange),
            title: Text('Reset demo progress', style: BoloText.body(14, weight: FontWeight.w600)),
            subtitle: Text('Clears sessions, stars, badges and adaptive data for this child.', style: BoloText.body(12, color: BoloColors.mutedText)),
            onTap: child == null ? null : () async {
              if (!await _confirm(context, 'Reset progress?', 'This deletes all practice history for ${child.name}. It cannot be undone.')) return;
              await fb.resetChildProgress(user.uid, child.childId);
              if (context.mounted) showMessage(context, 'Progress reset.');
            },
          ),
          ListTile(
            contentPadding: EdgeInsets.zero,
            leading: const Icon(Icons.no_accounts_rounded, color: BoloColors.coral),
            title: Text('Delete account and all data', style: BoloText.body(14, weight: FontWeight.w600)),
            onTap: () async {
              if (!await _confirm(context, 'Delete everything?', 'Your account, child profiles and all practice data will be permanently deleted.')) return;
              try {
                for (final k in ref.read(childrenProvider).valueOrNull ?? const []) {
                  try { await ref.read(apiServiceProvider).deleteRetainedAudio(k.childId); } catch (_) {}
                }
                await fb.deleteAllParentData(user.uid);
                await ref.read(authServiceProvider).deleteAccount();
                ref.read(parentUnlockedProvider.notifier).state = false;
              } on AppException catch (e) {
                if (context.mounted) showMessage(context, e.message);
              }
            },
          ),
        ]),
      ),
      const SizedBox(height: 16),
      BoloButton.white('Log out', () async {
        ref.read(parentUnlockedProvider.notifier).state = false;
        await ref.read(authServiceProvider).signOut();
      }, icon: Icons.logout_rounded),
    ]);
  }
}
