import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../models/even_split.dart';
import '../theme/app_theme.dart';

// ─── Layout primitives ──────────────────────────────────────────────────────

/// 40×40 white rounded-square icon button from the mock (`.ic`).
class DeltaIconButton extends StatelessWidget {
  final IconData icon;
  final VoidCallback? onTap;
  final String tooltip;
  final bool filled;
  final Color? background;
  final Widget? badge;

  const DeltaIconButton({
    super.key,
    required this.icon,
    required this.onTap,
    required this.tooltip,
    this.filled = false,
    this.background,
    this.badge,
  });

  @override
  Widget build(BuildContext context) {
    final bg = filled ? AppColors.green : (background ?? AppColors.card);
    final fg = filled ? Colors.white : AppColors.mut;
    return Tooltip(
      message: tooltip,
      child: Semantics(
        button: true,
        label: tooltip,
        child: GestureDetector(
          onTap: onTap,
          behavior: HitTestBehavior.opaque,
          child: Stack(clipBehavior: Clip.none, children: [
            Container(
              width: 40,
              height: 40,
              decoration: BoxDecoration(
                color: bg,
                borderRadius: BorderRadius.circular(14),
                boxShadow: (filled || background != null) ? null : DeltaShadows.icon,
              ),
              alignment: Alignment.center,
              child: Icon(icon, size: 19, color: fg),
            ),
            if (badge != null) Positioned(top: -4, right: -4, child: badge!),
          ]),
        ),
      ),
    );
  }
}

/// Top bar: either a left-aligned title with actions (home) or a centred
/// title between two buttons (every other screen).
class DeltaTopBar extends StatelessWidget {
  final Widget? leading;
  final String title;
  final List<Widget> actions;
  final bool centerTitle;
  final VoidCallback? onTitleTap;

  const DeltaTopBar({
    super.key,
    this.leading,
    required this.title,
    this.actions = const [],
    this.centerTitle = true,
    this.onTitleTap,
  });

  @override
  Widget build(BuildContext context) {
    final titleText = GestureDetector(
      onTap: onTitleTap,
      child: Text(title, style: DeltaText.title, maxLines: 1, overflow: TextOverflow.ellipsis),
    );
    return Padding(
      padding: const EdgeInsets.fromLTRB(24, 12, 24, 0),
      child: SizedBox(
        height: 40,
        child: centerTitle
            ? Row(children: [
                SizedBox(width: 40, child: leading),
                Expanded(child: Center(child: titleText)),
                SizedBox(width: 40, child: actions.isEmpty ? null : actions.first),
              ])
            : Row(children: [
                Expanded(child: titleText),
                for (var i = 0; i < actions.length; i++) ...[
                  if (i > 0) const SizedBox(width: 9),
                  actions[i],
                ],
              ]),
      ),
    );
  }
}

/// White card: 22px radius for rows, 28px for tiles.
class DeltaCard extends StatelessWidget {
  final Widget child;
  final EdgeInsetsGeometry padding;
  final EdgeInsetsGeometry margin;
  final double radius;
  final bool tile;
  final VoidCallback? onTap;
  final Color color;

  const DeltaCard({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.symmetric(horizontal: 16, vertical: 15),
    this.margin = EdgeInsets.zero,
    this.radius = 22,
    this.tile = false,
    this.onTap,
    this.color = AppColors.card,
  });

  @override
  Widget build(BuildContext context) {
    final box = Container(
      margin: margin,
      decoration: BoxDecoration(
        color: color,
        borderRadius: BorderRadius.circular(radius),
        boxShadow: color == AppColors.card ? (tile ? DeltaShadows.tile : DeltaShadows.row) : null,
      ),
      child: Material(
        type: MaterialType.transparency,
        borderRadius: BorderRadius.circular(radius),
        clipBehavior: onTap == null ? Clip.none : Clip.antiAlias,
        child: onTap == null
            ? Padding(padding: padding, child: child)
            : InkWell(onTap: onTap, child: Padding(padding: padding, child: child)),
      ),
    );
    return box;
  }
}

/// `3 ROOMS ············· How it's scored`
class DeltaRowHead extends StatelessWidget {
  final String label;
  final Widget? trailing;
  final EdgeInsetsGeometry padding;

  const DeltaRowHead({
    super.key,
    required this.label,
    this.trailing,
    this.padding = const EdgeInsets.fromLTRB(24, 26, 24, 10),
  });

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: padding,
      child: Row(crossAxisAlignment: CrossAxisAlignment.end, children: [
        Expanded(child: Text(label.toUpperCase(), style: DeltaText.eyebrow)),
        if (trailing != null) trailing!,
      ]),
    );
  }
}

/// Green text link used as a row-head trailing action.
class DeltaLink extends StatelessWidget {
  final String label;
  final VoidCallback? onTap;
  final TextStyle? style;
  const DeltaLink({super.key, required this.label, this.onTap, this.style});

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      behavior: HitTestBehavior.opaque,
      child: Text(label, style: style ?? DeltaText.link),
    );
  }
}

/// Person avatar: initial on a tinted rounded square.
class DeltaAvatar extends StatelessWidget {
  final String name;
  final int index;
  final double size;
  final double radius;
  final double fontSize;

  const DeltaAvatar({
    super.key,
    required this.name,
    required this.index,
    this.size = 42,
    this.radius = 15,
    this.fontSize = 16,
  });

  @override
  Widget build(BuildContext context) {
    final initial = name.trim().isEmpty ? '?' : name.trim().characters.first.toUpperCase();
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(color: AppColors.roomTint(index), borderRadius: BorderRadius.circular(radius)),
      alignment: Alignment.center,
      child: Text(
        initial,
        style: TextStyle(
          fontFamily: AppFonts.family,
          fontSize: fontSize,
          fontWeight: FontWeight.w700,
          color: AppColors.roomColor(index),
        ),
      ),
    );
  }
}

/// The big green call to action (`.cta`).
class DeltaCta extends StatelessWidget {
  final String label;
  final VoidCallback? onTap;
  final double height;
  final double radius;
  final bool secondary;

  const DeltaCta({
    super.key,
    required this.label,
    required this.onTap,
    this.height = 60,
    this.radius = 20,
    this.secondary = false,
  });

  @override
  Widget build(BuildContext context) {
    final enabled = onTap != null;
    final bg = secondary ? AppColors.card : (enabled ? AppColors.green : AppColors.faint);
    final fg = secondary ? AppColors.ink : Colors.white;
    return Semantics(
      button: true,
      enabled: enabled,
      child: Container(
        height: height,
        decoration: BoxDecoration(
          color: bg,
          borderRadius: BorderRadius.circular(radius),
          boxShadow: secondary ? DeltaShadows.icon : null,
        ),
        child: Material(
          type: MaterialType.transparency,
          borderRadius: BorderRadius.circular(radius),
          clipBehavior: Clip.antiAlias,
          child: InkWell(
            onTap: onTap,
            child: Center(child: Text(label, style: DeltaText.button.copyWith(color: fg, fontSize: secondary ? 15 : 16))),
          ),
        ),
      ),
    );
  }
}

// ─── Delta chips ────────────────────────────────────────────────────────────

Color deltaColor(DeltaDirection d) => switch (d) {
      DeltaDirection.more => AppColors.coral,
      DeltaDirection.less => AppColors.green,
      DeltaDirection.even => AppColors.faint,
    };

Color deltaChipBg(DeltaDirection d) => switch (d) {
      DeltaDirection.more => AppColors.coralL,
      DeltaDirection.less => AppColors.greenL,
      DeltaDirection.even => AppColors.ghostTrack,
    };

Color deltaChipFg(DeltaDirection d) => switch (d) {
      DeltaDirection.more => AppColors.coral,
      DeltaDirection.less => AppColors.green,
      DeltaDirection.even => AppColors.mut,
    };

/// `+$217` tinted badge (`.badge`).
class DeltaBadge extends StatelessWidget {
  final int delta;
  final DeltaDirection direction;
  const DeltaBadge({super.key, required this.delta, required this.direction});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
      decoration: BoxDecoration(color: deltaChipBg(direction), borderRadius: BorderRadius.circular(10)),
      child: Text(
        signedMoney(delta),
        style: DeltaText.num(12, weight: FontWeight.w700, color: deltaChipFg(direction)).copyWith(letterSpacing: 0),
      ),
    );
  }
}

// ─── Animated money ─────────────────────────────────────────────────────────

/// A dollar figure that rolls to its new value whenever it changes
/// (300ms `easeOutExpo`, the motion spec's micro-interaction curve).
class AnimatedMoney extends StatefulWidget {
  final double value;
  final TextStyle style;
  final Duration duration;
  final String Function(num)? format;
  final TextAlign? textAlign;

  const AnimatedMoney({
    super.key,
    required this.value,
    required this.style,
    this.duration = const Duration(milliseconds: 300),
    this.format,
    this.textAlign,
  });

  @override
  State<AnimatedMoney> createState() => _AnimatedMoneyState();
}

class _AnimatedMoneyState extends State<AnimatedMoney> {
  late double _from = widget.value;

  @override
  void didUpdateWidget(AnimatedMoney old) {
    super.didUpdateWidget(old);
    if (old.value != widget.value) _from = old.value;
  }

  @override
  Widget build(BuildContext context) {
    final fmt = widget.format ?? money;
    return TweenAnimationBuilder<double>(
      tween: Tween(begin: _from, end: widget.value),
      duration: widget.duration,
      curve: Curves.easeOutExpo,
      builder: (_, v, __) => Text(fmt(v), style: widget.style, textAlign: widget.textAlign),
    );
  }
}

// ─── The comparison card — signature element ────────────────────────────────

/// Progress values for the "even stretches into fair" motion. All in 0..1.
/// [ComparisonCard] is a pure function of these so the same widget serves the
/// intro timeline, the settled state and goldens.
class ComparisonProgress {
  final double card; // card fade-in
  final List<double> ghost; // per-segment appear
  final double fairBirth; // fair bar scales up from 40% height
  final double stretch; // even thirds → fair widths
  final double count; // amounts count up

  const ComparisonProgress({
    required this.card,
    required this.ghost,
    required this.fairBirth,
    required this.stretch,
    required this.count,
  });

  static ComparisonProgress settled(int n) =>
      ComparisonProgress(card: 1, ghost: List.filled(n, 1.0), fairBirth: 1, stretch: 1, count: 1);
}

class ComparisonCard extends StatelessWidget {
  final EvenSplit split;
  final ComparisonProgress progress;

  /// Fair-bar fractions to stretch *from* once the intro is done. Defaults to
  /// even; on later edits the bar animates from the previous fair widths.
  final List<double>? fromFractions;

  const ComparisonCard({super.key, required this.split, required this.progress, this.fromFractions});

  @override
  Widget build(BuildContext context) {
    final n = split.count;
    final fair = split.people.map((p) => p.result.percentage).toList();
    final from = fromFractions ?? List.filled(n, 1 / n);
    final t = progress.stretch;
    final widths = List.generate(n, (i) => from[i] + (fair[i] - from[i]) * t);

    return Opacity(
      opacity: progress.card.clamp(0.0, 1.0),
      child: DeltaCard(
        tile: true,
        radius: 28,
        margin: const EdgeInsets.symmetric(horizontal: 24),
        padding: const EdgeInsets.fromLTRB(20, 18, 20, 18),
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          _label('If you split it evenly', '${money(split.evenShare)} each', AppColors.mut),
          const SizedBox(height: 9),
          _ghostBar(n),
          const SizedBox(height: 18),
          _label('Split Fair\'s answer', 'by room', AppColors.ink),
          const SizedBox(height: 9),
          _fairBar(widths),
        ]),
      ),
    );
  }

  Widget _label(String left, String tag, Color leftColor) {
    return Row(crossAxisAlignment: CrossAxisAlignment.baseline, textBaseline: TextBaseline.alphabetic, children: [
      Expanded(
        child: Text(left,
            style: TextStyle(
                fontFamily: AppFonts.family, fontSize: 12.5, fontWeight: FontWeight.w700, color: leftColor)),
      ),
      Text(tag.toUpperCase(), style: DeltaText.eyebrow.copyWith(fontSize: 10.5, letterSpacing: 0.84)),
    ]);
  }

  Widget _ghostBar(int n) {
    return SizedBox(
      height: 14,
      child: LayoutBuilder(builder: (_, c) {
        const gap = 2.0;
        final w = (c.maxWidth - gap * (n - 1)) / n;
        return Row(children: [
          for (var i = 0; i < n; i++) ...[
            if (i > 0) const SizedBox(width: gap),
            Opacity(
              opacity: progress.ghost[i].clamp(0.0, 1.0),
              child: Container(
                width: w,
                decoration: BoxDecoration(color: AppColors.ghostSeg, borderRadius: BorderRadius.circular(6)),
              ),
            ),
          ],
        ]);
      }),
    );
  }

  Widget _fairBar(List<double> fractions) {
    final n = fractions.length;
    final birth = Curves.easeOutCubic.transform(progress.fairBirth.clamp(0.0, 1.0));
    final count = Curves.easeOutExpo.transform(progress.count.clamp(0.0, 1.0));
    return SizedBox(
      height: 30,
      child: Opacity(
        opacity: birth,
        child: Align(
          alignment: Alignment.center,
          child: SizedBox(
            height: 30 * (0.4 + 0.6 * birth),
            child: LayoutBuilder(builder: (_, c) {
              const gap = 3.0;
              final avail = c.maxWidth - gap * (n - 1);
              final total = fractions.fold(0.0, (a, b) => a + b);
              return Row(children: [
                for (var i = 0; i < n; i++) ...[
                  if (i > 0) const SizedBox(width: gap),
                  _segment(i, avail * fractions[i] / (total <= 0 ? 1 : total), count),
                ],
              ]);
            }),
          ),
        ),
      ),
    );
  }

  Widget _segment(int i, double width, double count) {
    final p = split.people[i];
    final label = money(p.amount * count);
    // Only print the amount when it fits (≥ 52px), so 5+ person splits stay clean.
    final showLabel = width >= 52;
    return Container(
      width: math.max(0, width),
      decoration: BoxDecoration(color: AppColors.roomColor(i), borderRadius: BorderRadius.circular(9)),
      alignment: Alignment.center,
      child: showLabel
          ? FittedBox(
              fit: BoxFit.scaleDown,
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 4),
                child: Text(label,
                    style: DeltaText.num(11.5, weight: FontWeight.w700, color: Colors.white).copyWith(letterSpacing: 0)),
              ),
            )
          : null,
    );
  }
}

/// Small helper: map a timeline [t] (seconds) onto a 0..1 interval.
double interval(double t, double start, double duration) =>
    duration <= 0 ? (t >= start ? 1 : 0) : ((t - start) / duration).clamp(0.0, 1.0);
