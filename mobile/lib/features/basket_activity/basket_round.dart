import 'dart:math';

import 'package:flutter/material.dart';

import '../../app/theme.dart';
import '../../core/utils/activity_engine.dart';
import '../../models/vocabulary_model.dart';
import '../../shared/components/activity_common.dart';
import '../../shared/components/word_prompt.dart';
import '../../shared/widgets/bolo_widgets.dart';

enum _Stage { select, recall, done }

/// Activity B: Put It in the Basket - selection, animated placement, then a recall challenge.
class BasketRoundView extends StatefulWidget {
  const BasketRoundView({super.key, required this.round, required this.engine, required this.onDone, required this.mascot});
  final BasketRound round;
  final ActivityEngine engine;
  final RoundDone onDone;
  final String mascot;

  @override
  State<BasketRoundView> createState() => _BasketRoundViewState();
}

class _BasketRoundViewState extends State<BasketRoundView> with TickerProviderStateMixin {
  final _basket = <VocabularyTarget>[];
  final _recalled = <VocabularyTarget>[];
  final _tileKeys = <String, GlobalKey>{};
  final _basketKey = GlobalKey();
  final _stopwatch = Stopwatch()..start();
  late List<VocabularyTarget> _recallOptions;
  _Stage _stage = _Stage.select;
  BasketScore? _selection;
  BasketScore? _recall;
  int _basketBounce = 0;
  int _changes = 0;
  final _flying = <AnimationController>[];

  @override
  void dispose() {
    for (final c in _flying) {
      c.dispose();
    }
    super.dispose();
  }

  GlobalKey _keyFor(String id) => _tileKeys.putIfAbsent(id, GlobalKey.new);

  bool _inBasket(VocabularyTarget t) => _basket.any((b) => b.targetId == t.targetId);

  void _addToBasket(VocabularyTarget t) {
    if (_inBasket(t)) return;
    final from = _keyFor(t.targetId).currentContext?.findRenderObject() as RenderBox?;
    final to = _basketKey.currentContext?.findRenderObject() as RenderBox?;
    final overlay = Overlay.of(context);
    if (from == null || to == null || !from.attached || !to.attached) {
      setState(() {
        _basket.add(t);
        _changes++;
      });
      return;
    }
    final start = from.localToGlobal(from.size.center(Offset.zero));
    final end = to.localToGlobal(to.size.center(Offset.zero));
    final c = AnimationController(vsync: this, duration: const Duration(milliseconds: 600));
    _flying.add(c);
    // Reserve the slot immediately so double taps cannot add the same item twice.
    setState(() => _basket.add(t));
    _changes++;
    late OverlayEntry entry;
    final curve = CurvedAnimation(parent: c, curve: Curves.easeInOutCubic);
    entry = OverlayEntry(
      builder: (_) => AnimatedBuilder(
        animation: curve,
        builder: (_, __) {
          final v = curve.value;
          final pos = Offset.lerp(start, end, v)! - Offset(0, sin(v * pi) * 90);
          return Positioned(
            left: pos.dx - 36, top: pos.dy - 36,
            child: IgnorePointer(child: Transform.scale(scale: 1 - .35 * v, child: SizedBox(width: 72, height: 72, child: TargetPicture(t, size: 72, showLabel: false)))),
          );
        },
      ),
    );
    overlay.insert(entry);
    c.forward().whenComplete(() {
      entry.remove();
      _flying.remove(c);
      c.dispose();
      if (mounted) setState(() => _basketBounce++);
    });
  }

  void _removeFromBasket(VocabularyTarget t) {
    setState(() {
      _basket.removeWhere((b) => b.targetId == t.targetId);
      _changes++;
    });
  }

  void _submitSelection() {
    _selection = widget.round.scoreSelection(_basket);
    // Recall options: what was placed plus the round's other pictures (deduplicated).
    final seen = <String>{};
    _recallOptions = [..._basket, ...widget.round.options].where((t) => seen.add(t.targetId)).toList()..shuffle(Random());
    setState(() => _stage = _Stage.recall);
  }

  void _toggleRecall(VocabularyTarget t) {
    if (_stage != _Stage.recall) return;
    setState(() {
      final i = _recalled.indexWhere((r) => r.targetId == t.targetId);
      i >= 0 ? _recalled.removeAt(i) : _recalled.add(t);
    });
  }

  void _submitRecall() {
    _stopwatch.stop();
    setState(() {
      _recall = widget.round.scoreRecall(_basket, _recalled);
      _stage = _Stage.done;
    });
  }

  void _finish() => widget.onDone(RoundResult(perTarget: _selection!.perTarget, details: {
        'selectionAccuracy': double.parse(_selection!.accuracy.toStringAsFixed(3)),
        'recallAccuracy': double.parse(_recall!.accuracy.toStringAsFixed(3)),
        'attempts': 1,
        'basketChanges': _changes,
        'timeMs': _stopwatch.elapsedMilliseconds,
        'placed': _basket.map((t) => t.targetId).toList(),
        'recalled': _recalled.map((t) => t.targetId).toList(),
      }));

  @override
  Widget build(BuildContext context) {
    final r = widget.round;
    return Padding(
      padding: const EdgeInsets.all(16),
      child: Column(children: [
        MascotBubble(
          mascot: widget.mascot,
          english: _stage == _Stage.select ? ActivityEngine.basketInstructionEnglish(r) : 'Now remember! What was in the basket?',
          urdu: _stage == _Stage.select ? widget.engine.basketInstructionUrdu(r) : 'یاد کرو! ٹوکری میں کیا تھا؟',
        ),
        const SizedBox(height: 10),
        if (_stage == _Stage.select) WordPrompt(targets: r.required, autoPlay: true, showText: false),
        const SizedBox(height: 8),
        _basketView(),
        const SizedBox(height: 10),
        Expanded(child: SingleChildScrollView(child: Center(child: _stage == _Stage.select ? _selectGrid() : _recallGrid()))),
        const SizedBox(height: 8),
        _bottom(),
      ]),
    );
  }

  Widget _basketView() {
    final hidden = _stage != _Stage.select;
    return TweenAnimationBuilder<double>(
      key: ValueKey(_basketBounce),
      tween: Tween(begin: 1.12, end: 1),
      duration: const Duration(milliseconds: 380),
      curve: Curves.elasticOut,
      builder: (_, s, child) => Transform.scale(scale: s, child: child),
      child: Container(
        key: _basketKey,
        height: 118,
        width: double.infinity,
        padding: const EdgeInsets.all(8),
        decoration: BoxDecoration(
          color: const Color(0xFFD9A05B),
          borderRadius: const BorderRadius.vertical(top: Radius.circular(12), bottom: Radius.circular(40)),
          border: Border.all(color: const Color(0xFF9A6428), width: 5),
        ),
        child: hidden
            ? Center(child: Text(_stage == _Stage.done ? 'Basket: ${_basket.map((t) => t.englishWord).join(', ')}' : 'The basket is hidden', style: BoloText.body(15, color: Colors.white, weight: FontWeight.w700), textAlign: TextAlign.center))
            : _basket.isEmpty
                ? Center(child: Text('Tap pictures to put them here', style: BoloText.body(14, color: Colors.white, weight: FontWeight.w600)))
                : ListView(scrollDirection: Axis.horizontal, children: [
                    for (final t in _basket)
                      Padding(
                        padding: const EdgeInsets.only(right: 8),
                        child: Stack(children: [
                          TargetPicture(t, size: 92, showLabel: false),
                          Positioned(top: 0, right: 0, child: GestureDetector(onTap: () => _removeFromBasket(t), child: Semantics(button: true, label: 'Remove ${t.englishWord}', child: const CircleAvatar(radius: 13, backgroundColor: BoloColors.coral, child: Icon(Icons.close_rounded, size: 16, color: Colors.white))))),
                        ]),
                      ),
                  ]),
      ),
    );
  }

  Widget _selectGrid() => Wrap(spacing: 12, runSpacing: 12, alignment: WrapAlignment.center, children: [
        for (final t in widget.round.options)
          KeyedSubtree(
            key: _keyFor(t.targetId),
            child: PictureTile(target: t, size: 92, dimmed: _inBasket(t), onTap: _inBasket(t) ? null : () => _addToBasket(t)),
          ),
      ]);

  Widget _recallGrid() => Wrap(spacing: 12, runSpacing: 12, alignment: WrapAlignment.center, children: [
        for (final t in _recallOptions)
          PictureTile(
            target: t,
            size: 92,
            state: _stage == _Stage.done
                ? (_basket.any((b) => b.targetId == t.targetId) ? (_recalled.any((x) => x.targetId == t.targetId) ? TileState.correct : TileState.wrong) : (_recalled.any((x) => x.targetId == t.targetId) ? TileState.wrong : TileState.normal))
                : (_recalled.any((x) => x.targetId == t.targetId) ? TileState.selected : TileState.normal),
            onTap: () => _toggleRecall(t),
          ),
      ]);

  Widget _bottom() {
    switch (_stage) {
      case _Stage.select:
        return Row(children: [
          Expanded(child: BoloButton.white('Clear', _basket.isEmpty ? null : () => setState(() { _basket.clear(); _changes++; }))),
          const SizedBox(width: 12),
          Expanded(flex: 2, child: BoloButton(label: 'Submit', onPressed: _basket.isEmpty ? null : _submitSelection, icon: Icons.check_rounded)),
        ]);
      case _Stage.recall:
        return BoloButton(label: 'Submit answer', onPressed: _recalled.isEmpty ? null : _submitRecall, icon: Icons.check_rounded);
      case _Stage.done:
        return Stack(alignment: Alignment.center, children: [
          RoundFeedbackBar(good: (_selection?.perfect ?? false) && (_recall?.perfect ?? false), onNext: _finish, nextLabel: 'Continue'),
          if ((_recall?.perfect ?? false)) const Positioned(top: -60, child: SparkleBurst()),
        ]);
    }
  }
}
