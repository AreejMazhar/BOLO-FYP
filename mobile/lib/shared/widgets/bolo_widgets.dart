import 'package:flutter/material.dart';

import '../../app/theme.dart';
import '../../models/vocabulary_model.dart';

/// Chunky 3D-style button used across the Figma (coloured face + darker lip).
class BoloButton extends StatefulWidget {
  const BoloButton({
    super.key,
    required this.label,
    required this.onPressed,
    this.color = BoloColors.green,
    this.shadow = BoloColors.darkGreen,
    this.textColor = Colors.white,
    this.icon,
    this.loading = false,
    this.height = 56,
    this.fontSize = 17,
  });

  final String label;
  final VoidCallback? onPressed;
  final Color color, shadow, textColor;
  final IconData? icon;
  final bool loading;
  final double height, fontSize;

  factory BoloButton.blue(String label, VoidCallback? onPressed, {IconData? icon, bool loading = false}) => BoloButton(
      label: label, onPressed: onPressed, color: BoloColors.blue, shadow: BoloColors.darkBlue, icon: icon, loading: loading);

  factory BoloButton.white(String label, VoidCallback? onPressed, {IconData? icon}) => BoloButton(
      label: label, onPressed: onPressed, color: Colors.white, shadow: BoloColors.shadowTeal, textColor: BoloColors.blue, icon: icon);

  @override
  State<BoloButton> createState() => _BoloButtonState();
}

class _BoloButtonState extends State<BoloButton> {
  bool _down = false;

  @override
  Widget build(BuildContext context) {
    final enabled = widget.onPressed != null && !widget.loading;
    const lip = 6.0;
    return Semantics(
      button: true,
      enabled: enabled,
      label: widget.label,
      child: GestureDetector(
        onTapDown: enabled ? (_) => setState(() => _down = true) : null,
        onTapCancel: () => setState(() => _down = false),
        onTapUp: enabled ? (_) => setState(() => _down = false) : null,
        onTap: enabled ? widget.onPressed : null,
        child: Opacity(
          opacity: enabled || widget.loading ? 1 : 0.5,
          child: Container(
            constraints: BoxConstraints(minHeight: widget.height + lip),
            padding: EdgeInsets.only(top: _down ? lip : 0),
            decoration: BoxDecoration(color: widget.shadow, borderRadius: BorderRadius.circular(18)),
            child: Container(
              height: widget.height,
              margin: EdgeInsets.only(bottom: _down ? 0 : lip),
              padding: const EdgeInsets.symmetric(horizontal: 16),
              decoration: BoxDecoration(color: widget.color, borderRadius: BorderRadius.circular(18)),
              alignment: Alignment.center,
              child: widget.loading
                  ? SizedBox(width: 24, height: 24, child: CircularProgressIndicator(strokeWidth: 3, color: widget.textColor))
                  : Row(mainAxisSize: MainAxisSize.min, children: [
                      if (widget.icon != null) ...[Icon(widget.icon, color: widget.textColor, size: widget.fontSize + 5), const SizedBox(width: 8)],
                      Flexible(child: Text(widget.label, overflow: TextOverflow.ellipsis, style: BoloText.body(widget.fontSize, color: widget.textColor, weight: FontWeight.w700))),
                    ]),
            ),
          ),
        ),
      ),
    );
  }
}

/// Rounded white card with the teal bottom lip from the Figma.
class BoloCard extends StatelessWidget {
  const BoloCard({super.key, required this.child, this.padding = const EdgeInsets.all(16), this.color = Colors.white, this.onTap, this.lip = true, this.radius = 22});
  final Widget child;
  final EdgeInsetsGeometry padding;
  final Color color;
  final VoidCallback? onTap;
  final bool lip;
  final double radius;

  @override
  Widget build(BuildContext context) {
    final card = Container(
      decoration: BoxDecoration(
        color: color,
        borderRadius: BorderRadius.circular(radius),
        boxShadow: [
          if (lip) const BoxShadow(color: BoloColors.shadowTeal, offset: Offset(0, 5)),
          BoxShadow(color: Colors.black.withValues(alpha: 0.06), blurRadius: 12, offset: const Offset(0, 6)),
        ],
      ),
      padding: padding,
      child: child,
    );
    return onTap == null ? card : GestureDetector(onTap: onTap, behavior: HitTestBehavior.opaque, child: card);
  }
}

/// Round white icon button (back / close).
class RoundIconButton extends StatelessWidget {
  const RoundIconButton({super.key, required this.icon, required this.onTap, this.color = BoloColors.blue, this.tooltip});
  final IconData icon;
  final VoidCallback onTap;
  final Color color;
  final String? tooltip;

  @override
  Widget build(BuildContext context) => Semantics(
        button: true,
        label: tooltip ?? 'button',
        child: GestureDetector(
          onTap: onTap,
          child: Container(
            width: 52,
            height: 52,
            decoration: const BoxDecoration(
              color: Colors.white,
              shape: BoxShape.circle,
              boxShadow: [BoxShadow(color: BoloColors.shadowTeal, offset: Offset(0, 4))],
            ),
            child: Icon(icon, color: color, size: 26),
          ),
        ),
      );
}

/// Mascot image from the bundled character sheet.
class Mascot extends StatelessWidget {
  const Mascot(this.name, {super.key, this.size = 120, this.flip = false});
  final String name;
  final double size;
  final bool flip;

  static const keys = ['lion', 'elephant', 'giraffe', 'monkey', 'zebra', 'panda', 'deer', 'turtle'];
  static const buddies = ['panda', 'monkey', 'lion', 'zebra'];

  @override
  Widget build(BuildContext context) {
    final img = Image.asset('assets/mascots/$name.png', height: size, fit: BoxFit.contain, semanticLabel: '$name mascot',
        errorBuilder: (_, __, ___) => Icon(Icons.pets_rounded, size: size * .6, color: BoloColors.turquoise));
    return flip ? Transform.flip(flipX: true, child: img) : img;
  }
}

/// Urdu text, always right-to-left.
class UrduText extends StatelessWidget {
  const UrduText(this.text, {super.key, this.size = 40, this.color = BoloColors.brownText, this.align = TextAlign.center});
  final String text;
  final double size;
  final Color color;
  final TextAlign align;

  @override
  Widget build(BuildContext context) => Directionality(
        textDirection: TextDirection.rtl,
        child: Text(text, textAlign: align, style: BoloText.urdu(size, color: color)),
      );
}

/// Picture for a vocabulary target. Missing image -> a designed placeholder (never a broken link).
class TargetPicture extends StatelessWidget {
  const TargetPicture(this.target, {super.key, this.size = 100, this.showLabel = true});
  final VocabularyTarget target;
  final double size;
  final bool showLabel;

  static const _tints = [BoloColors.blue, BoloColors.orange, BoloColors.purple, BoloColors.darkGreen, BoloColors.turquoise];

  @override
  Widget build(BuildContext context) {
    final tint = _tints[target.targetId.hashCode.abs() % _tints.length];
    Widget inner;
    if (target.hasImage) {
      inner = Image.asset(target.displayImage!, fit: BoxFit.contain, errorBuilder: (_, __, ___) => _placeholder(tint));
    } else {
      inner = _placeholder(tint);
    }
    return Semantics(
      label: '${target.englishWord} picture',
      child: Container(
        width: size,
        height: size,
        padding: const EdgeInsets.all(8),
        decoration: BoxDecoration(color: tint.withValues(alpha: .12), borderRadius: BorderRadius.circular(size * .22)),
        child: inner,
      ),
    );
  }

  Widget _placeholder(Color tint) => Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(Icons.image_outlined, color: tint.withValues(alpha: .7), size: size * .3),
          const SizedBox(height: 2),
          Flexible(child: FittedBox(fit: BoxFit.scaleDown, child: UrduText(target.urduWord, size: size * .26, color: tint))),
          if (showLabel) Text(target.englishWord, maxLines: 1, overflow: TextOverflow.ellipsis, style: BoloText.body(size * .12, color: BoloColors.mutedText)),
        ],
      );
}

class StarsChip extends StatelessWidget {
  const StarsChip({super.key, required this.icon, required this.iconColor, required this.value});
  final IconData icon;
  final Color iconColor;
  final String value;

  @override
  Widget build(BuildContext context) => BoloCard(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
        radius: 16,
        child: Row(mainAxisSize: MainAxisSize.min, mainAxisAlignment: MainAxisAlignment.center, children: [
          Icon(icon, color: iconColor, size: 28),
          const SizedBox(width: 8),
          Text(value, style: BoloText.display(22, color: BoloColors.blue)),
        ]),
      );
}

/// Striped orange progress bar from the activity header.
class StripedProgressBar extends StatelessWidget {
  const StripedProgressBar({super.key, required this.value, this.height = 20});
  final double value;
  final double height;

  @override
  Widget build(BuildContext context) => ClipRRect(
        borderRadius: BorderRadius.circular(height),
        child: Container(
          height: height,
          color: Colors.white,
          alignment: Alignment.centerLeft,
          child: LayoutBuilder(
            builder: (_, c) => AnimatedContainer(
              duration: const Duration(milliseconds: 350),
              width: c.maxWidth * value.clamp(0.0, 1.0),
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(height),
                gradient: const LinearGradient(
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                  stops: [0, .25, .25, .5, .5, .75, .75, 1],
                  tileMode: TileMode.repeated,
                  colors: [BoloColors.deepOrange, BoloColors.deepOrange, BoloColors.yellow, BoloColors.yellow, BoloColors.deepOrange, BoloColors.deepOrange, BoloColors.yellow, BoloColors.yellow],
                ),
              ),
            ),
          ),
        ),
      );
}

class ActivityHeader extends StatelessWidget {
  const ActivityHeader({super.key, required this.progress, required this.onBack, this.close = false, this.stars = 0});
  final double progress;
  final VoidCallback onBack;
  final bool close;
  final int stars; // child's real star balance (replaces the Figma's decorative hearts)

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.fromLTRB(16, 10, 16, 0),
        child: Row(children: [
          RoundIconButton(icon: close ? Icons.close_rounded : Icons.arrow_back_ios_new_rounded, onTap: onBack, tooltip: close ? 'Close' : 'Back'),
          const SizedBox(width: 12),
          Expanded(child: StripedProgressBar(value: progress)),
          const SizedBox(width: 12),
          BoloCard(
            radius: 14,
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
            child: Row(mainAxisSize: MainAxisSize.min, children: [
              const Icon(Icons.star_rounded, color: BoloColors.yellow, size: 24),
              const SizedBox(width: 6),
              Text('$stars', style: BoloText.display(18, color: BoloColors.blue)),
            ]),
          ),
        ]),
      );
}

/// Mint scaffold with safe area and optional scroll, matching the Figma background.
class BoloScaffold extends StatelessWidget {
  const BoloScaffold({super.key, required this.child, this.background = BoloColors.mint, this.bottom});
  final Widget child;
  final Color background;
  final Widget? bottom;

  @override
  Widget build(BuildContext context) => Scaffold(
        backgroundColor: background,
        body: SafeArea(child: child),
        bottomNavigationBar: bottom,
      );
}

void showMessage(BuildContext context, String text) {
  ScaffoldMessenger.of(context)
    ..hideCurrentSnackBar()
    ..showSnackBar(SnackBar(content: Text(text)));
}

class LabelledDisclaimer extends StatelessWidget {
  const LabelledDisclaimer(this.text, {super.key});
  final String text;
  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(color: BoloColors.lightMint, borderRadius: BorderRadius.circular(14), border: Border.all(color: BoloColors.cardBorder, width: 2)),
        child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          const Icon(Icons.info_outline_rounded, size: 20, color: BoloColors.darkTurquoise),
          const SizedBox(width: 8),
          Expanded(child: Text(text, style: BoloText.body(12.5, color: BoloColors.mutedText))),
        ]),
      );
}
