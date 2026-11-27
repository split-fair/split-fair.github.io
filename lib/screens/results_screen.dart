import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import '../models/app_state.dart';
import '../models/even_split.dart';
import '../models/review_service.dart';
import '../theme/app_theme.dart';
import '../widgets/ad_banner.dart';
import '../widgets/delta_widgets.dart';
import '../widgets/score_breakdown.dart';
import 'room_edit_screen.dart';
import 'share_screen.dart';

/// Direction C screen 3: "Jo pays $210 less than an even split."
///
/// Motion follows spec C, "even stretches into fair": the ghost (even) bar
/// appears, the fair bar is born under it at equal widths and stretches to
/// the real split while the amounts count up; then the headline writes on
/// and the person cards cascade in with their delta badges popping.
class ResultsScreen extends StatefulWidget {
  const ResultsScreen({super.key});

  /// Length of the intro timeline, in seconds.
  static const introSeconds = 6.2;

  @override
  State<ResultsScreen> createState() => _ResultsScreenState();
}

class _ResultsScreenState extends State<ResultsScreen> with SingleTickerProviderStateMixin {
  late final AnimationController _intro = AnimationController(
    vsync: this,
    duration: Duration(milliseconds: (ResultsScreen.introSeconds * 1000).round()),
  );
  bool _stretchHapticDone = false;
  final Set<int> _badgeHaptics = {};

  // Fair-bar widths for animating later edits against the fixed ghost bar.
  List<double>? _shownFractions;
  List<double>? _fromFractions;
  int _editGeneration = 0;

  @override
  void initState() {
    super.initState();
    _intro.addListener(_haptics);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      if (MediaQuery.of(context).disableAnimations) {
        _intro.value = 1;
      } else {
        _intro.forward();
      }
      context.read<AppState>().autoSaveResult();
      // Wait until the intro has played before any review prompt.
      Future.delayed(const Duration(seconds: 7), () {
        if (!mounted) return;
        ReviewService.requestReviewIfAppropriate();
      });
    });
  }

  @override
  void dispose() {
    _intro.dispose();
    super.dispose();
  }

  double get _t => _intro.value * ResultsScreen.introSeconds;

  static double _cardStagger(int n) => n <= 1 ? 0 : (0.9 / (n - 1)).clamp(0.0, 0.30);
  static double _cardStart(int i, int n) => 4.25 + i * _cardStagger(n);

  void _haptics() {
    final t = _t;
    if (!_stretchHapticDone && t >= 1.0) {
      _stretchHapticDone = true;
      HapticFeedback.lightImpact();
    }
    final n = context.read<AppState>().rooms.length;
    for (var i = 0; i < n && i < 3; i++) {
      if (!_badgeHaptics.contains(i) && t >= _cardStart(i, n) + 0.45) {
        _badgeHaptics.add(i);
        HapticFeedback.lightImpact();
      }
    }
  }

  void _trackEdits(List<double> fractions) {
    final shown = _shownFractions;
    if (shown == null) {
      _shownFractions = fractions;
      return;
    }
    var changed = shown.length != fractions.length;
    for (var i = 0; !changed && i < fractions.length; i++) {
      if ((shown[i] - fractions[i]).abs() > 1e-9) changed = true;
    }
    if (changed) {
      _fromFractions = shown.length == fractions.length ? shown : null;
      _shownFractions = fractions;
      _editGeneration++;
    }
  }

  @override
  Widget build(BuildContext context) {
    final state = context.watch<AppState>();
    final results = state.results;
    if (results.isEmpty) {
      return const Scaffold(backgroundColor: AppColors.bg, body: Center(child: Text('Add rooms and the rent first.')));
    }
    final split = EvenSplit.from(results, state.totalRent);
    _trackEdits(results.map((r) => r.percentage).toList());

    return Scaffold(
      backgroundColor: AppColors.bg,
      bottomNavigationBar: const AdBannerWidget(),
      body: SafeArea(
        bottom: false,
        child: AnimatedBuilder(
          animation: _intro,
          builder: (context, _) {
            final t = _t;
            final n = split.count;
            final introDone = _intro.isCompleted;
            return Column(children: [
              DeltaTopBar(
                leading: DeltaIconButton(icon: Icons.arrow_back_rounded, tooltip: 'Back', onTap: () => Navigator.pop(context)),
                title: 'The fair split',
                actions: [DeltaIconButton(icon: Icons.ios_share_rounded, tooltip: 'Share', onTap: () => openShareScreen(context))],
              ),
              Expanded(
                child: ListView(
                  padding: EdgeInsets.zero,
                  children: [
                    _Hero(split: split, progress: Curves.easeOutCubic.transform(interval(t, 2.75, 0.9))),
                    DeltaRowHead(
                      label: 'Even split vs fair split',
                      padding: const EdgeInsets.fromLTRB(24, 18, 24, 10),
                      trailing: Text(money(state.totalRent),
                          style: DeltaText.num(12.5, weight: FontWeight.w700, color: AppColors.green).copyWith(letterSpacing: 0)),
                    ),
                    if (introDone)
                      TweenAnimationBuilder<double>(
                        key: ValueKey(_editGeneration),
                        tween: Tween(begin: _editGeneration == 0 ? 1 : 0, end: 1),
                        duration: const Duration(milliseconds: 280),
                        curve: Curves.easeOutCubic,
                        builder: (_, v, __) => ComparisonCard(
                          split: split,
                          fromFractions: _editGeneration == 0 ? null : _fromFractions,
                          progress: ComparisonProgress(
                              card: 1, ghost: List.filled(n, 1.0), fairBirth: 1, stretch: v, count: 1),
                        ),
                      )
                    else
                      ComparisonCard(
                        split: split,
                        progress: ComparisonProgress(
                          card: interval(t, 0.10, 0.40),
                          ghost: [for (var i = 0; i < n; i++) interval(t, 0.20 + i * 0.07, 0.55)],
                          fairBirth: interval(t, 0.90, 0.40),
                          stretch: Curves.easeOutCubic.transform(interval(t, 1.00, 1.60)),
                          count: interval(t, 1.20, 1.60),
                        ),
                      ),
                    const DeltaRowHead(label: 'Each person', padding: EdgeInsets.fromLTRB(24, 18, 24, 10)),
                    for (final p in split.people)
                      _PersonCard(
                        key: ValueKey(p.room.id),
                        person: p,
                        appear: Curves.easeOutCubic.transform(interval(t, _cardStart(p.index, n), 0.6)),
                        badge: Curves.easeOutBack.transform(interval(t, _cardStart(p.index, n) + 0.45, 0.5)),
                        onTap: () => openRoomEditor(context, p.room.id),
                      ),
                    Opacity(
                      opacity: interval(t, 0.10, 0.40),
                      child: DeltaCard(
                        margin: const EdgeInsets.fromLTRB(24, 4, 24, 16),
                        padding: const EdgeInsets.all(16),
                        onTap: () => _showReasoning(context, split),
                        child: const Row(children: [
                          Expanded(
                            child: Text('Show the full reasoning',
                                style: TextStyle(
                                    fontFamily: AppFonts.family, fontSize: 14.5, fontWeight: FontWeight.w600, color: AppColors.ink)),
                          ),
                          Icon(Icons.chevron_right_rounded, color: AppColors.faint, size: 20),
                        ]),
                      ),
                    ),
                  ],
                ),
              ),
              Opacity(
                opacity: interval(t, 0.10, 0.40),
                child: Column(children: [
                  Padding(
                    padding: const EdgeInsets.fromLTRB(24, 6, 24, 0),
                    child: DeltaCta(label: 'Share the split', onTap: () => openShareScreen(context)),
                  ),
                  const Padding(
                    padding: EdgeInsets.only(top: 11, bottom: 14),
                    child: Text('Settles it before anyone argues', style: DeltaText.caption),
                  ),
                ]),
              ),
            ]);
          },
        ),
      ),
    );
  }

  void _showReasoning(BuildContext context, EvenSplit split) {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: AppColors.bg,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(28))),
      builder: (_) => DraggableScrollableSheet(
        expand: false,
        initialChildSize: 0.86,
        maxChildSize: 0.95,
        builder: (_, scroll) => ListView(
          controller: scroll,
          padding: const EdgeInsets.fromLTRB(24, 14, 24, 32),
          children: [
            Center(
                child: Container(
                    width: 40, height: 4, decoration: BoxDecoration(color: AppColors.line, borderRadius: BorderRadius.circular(2)))),
            const SizedBox(height: 18),
            Text('The full reasoning', style: DeltaText.title.copyWith(fontSize: 22, fontWeight: FontWeight.w800)),
            const SizedBox(height: 6),
            Text(
              'Each room earns points. Its share of ${money(split.total)} is its points ÷ everyone\'s points. '
              'An even split would be ${money(split.evenShare)} each.',
              style: DeltaText.meta,
            ),
            for (final p in split.people) ...[
              const SizedBox(height: 18),
              Row(children: [
                DeltaAvatar(name: p.name, index: p.index, size: 32, radius: 11, fontSize: 13),
                const SizedBox(width: 10),
                Expanded(child: Text(p.name, style: DeltaText.name)),
                Text('${p.result.score.toStringAsFixed(0)} pts → ${money(p.amount)}',
                    style: DeltaText.num(13, weight: FontWeight.w700, color: AppColors.mut).copyWith(letterSpacing: 0)),
              ]),
              const SizedBox(height: 10),
              ScoreBreakdown(room: p.room),
            ],
          ],
        ),
      ),
    );
  }
}

class _Hero extends StatelessWidget {
  final EvenSplit split;
  final double progress;
  const _Hero({required this.split, required this.progress});

  @override
  Widget build(BuildContext context) {
    const big = TextStyle(
      fontFamily: AppFonts.family,
      fontSize: 31,
      fontWeight: FontWeight.w800,
      height: 1.13,
      letterSpacing: -0.93,
      color: AppColors.ink,
    );
    final saver = split.biggestSaver;
    final payer = split.biggestPayer;
    final InlineSpan headline;
    final String eyebrow;
    if (split.basicallyEven) {
      eyebrow = 'The rooms are close';
      headline = const TextSpan(children: [
        TextSpan(text: 'It\'s '),
        TextSpan(text: 'basically even', style: TextStyle(color: AppColors.green)),
        TextSpan(text: '.\nEveryone pays about the same.'),
      ]);
    } else if (saver != null) {
      eyebrow = 'Because of how the rooms differ';
      headline = TextSpan(children: [
        TextSpan(text: '${saver.name} pays '),
        TextSpan(text: '${money(saver.absDelta)} less', style: const TextStyle(color: AppColors.green)),
        const TextSpan(text: '\nthan an even split.'),
      ]);
    } else {
      eyebrow = 'Because of how the rooms differ';
      headline = TextSpan(children: [
        TextSpan(text: '${payer!.name} pays '),
        TextSpan(text: '${money(payer.absDelta)} more', style: const TextStyle(color: AppColors.coral)),
        const TextSpan(text: '\nthan an even split.'),
      ]);
    }

    return Opacity(
      opacity: progress,
      child: Transform.translate(
        offset: Offset(0, 16 * (1 - progress)),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(24, 14, 24, 0),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(eyebrow,
                style: const TextStyle(fontFamily: AppFonts.family, fontSize: 14, fontWeight: FontWeight.w600, color: AppColors.mut)),
            const SizedBox(height: 5),
            Text.rich(headline, style: big),
            const SizedBox(height: 8),
            Text(split.reason,
                style: const TextStyle(
                    fontFamily: AppFonts.family, fontSize: 13, fontWeight: FontWeight.w500, color: AppColors.mut, height: 1.5)),
          ]),
        ),
      ),
    );
  }
}

class _PersonCard extends StatelessWidget {
  final PersonDelta person;
  final double appear;
  final double badge;
  final VoidCallback onTap;

  const _PersonCard({super.key, required this.person, required this.appear, required this.badge, required this.onTap});

  @override
  Widget build(BuildContext context) {
    final p = person;
    return Opacity(
      opacity: appear.clamp(0.0, 1.0),
      child: Transform.translate(
        offset: Offset(0, 24 * (1 - appear)),
        child: DeltaCard(
          margin: const EdgeInsets.fromLTRB(24, 0, 24, 7),
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 15),
          onTap: onTap,
          child: Row(children: [
            DeltaAvatar(name: p.name, index: p.index),
            const SizedBox(width: 13),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(p.name, style: DeltaText.name, maxLines: 1, overflow: TextOverflow.ellipsis),
                const SizedBox(height: 2),
                Text(EvenSplit.describe(p.room), style: DeltaText.meta, maxLines: 2, overflow: TextOverflow.ellipsis),
              ]),
            ),
            const SizedBox(width: 8),
            Column(crossAxisAlignment: CrossAxisAlignment.end, children: [
              AnimatedMoney(value: p.result.amount, style: DeltaText.num(19, weight: FontWeight.w700)),
              const SizedBox(height: 4),
              Transform.scale(
                scale: 0.5 + 0.5 * badge,
                alignment: Alignment.centerRight,
                child: Opacity(
                  opacity: badge.clamp(0.0, 1.0),
                  child: _PopOnChange(
                    trigger: p.direction,
                    child: DeltaBadge(delta: p.delta, direction: p.direction),
                  ),
                ),
              ),
            ]),
          ]),
        ),
      ),
    );
  }
}

/// Re-pops its child (scale 0.5 → 1, `easeOutBack` 500ms) when [trigger]
/// changes — used to re-pop only the badges whose sign flipped after an edit.
class _PopOnChange extends StatefulWidget {
  final Object trigger;
  final Widget child;
  const _PopOnChange({required this.trigger, required this.child});

  @override
  State<_PopOnChange> createState() => _PopOnChangeState();
}

class _PopOnChangeState extends State<_PopOnChange> with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(vsync: this, duration: const Duration(milliseconds: 500), value: 1);

  @override
  void didUpdateWidget(_PopOnChange old) {
    super.didUpdateWidget(old);
    if (old.trigger != widget.trigger) {
      HapticFeedback.lightImpact();
      _c.forward(from: 0);
    }
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _c,
      builder: (_, child) => Transform.scale(
        scale: 0.5 + 0.5 * Curves.easeOutBack.transform(_c.value),
        alignment: Alignment.centerRight,
        child: child,
      ),
      child: widget.child,
    );
  }
}
