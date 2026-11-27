import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:printing/printing.dart';
import 'package:provider/provider.dart';
import 'package:share_plus/share_plus.dart';

import '../models/app_state.dart';
import '../models/even_split.dart';
import '../models/pdf_service.dart';
import '../models/split_result.dart';
import '../theme/app_theme.dart';
import '../widgets/delta_widgets.dart';
import 'home_screen.dart' show PlaceName;
import 'paywall_sheet.dart';

void openShareScreen(BuildContext context) {
  final state = context.read<AppState>();
  Navigator.of(context).push(MaterialPageRoute(
    builder: (_) => ChangeNotifierProvider.value(value: state, child: const ShareScreen()),
  ));
}

const _months = ['Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun', 'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec'];

/// Direction C screen 4: one image that settles it.
class ShareScreen extends StatefulWidget {
  /// Fixed date for the card's eyebrow (goldens); defaults to now.
  final DateTime? date;
  const ShareScreen({super.key, this.date});

  @override
  State<ShareScreen> createState() => _ShareScreenState();
}

class _ShareScreenState extends State<ShareScreen> {
  final _cardKey = GlobalKey();

  @override
  Widget build(BuildContext context) {
    final state = context.watch<AppState>();
    final results = state.results;
    final split = EvenSplit.from(results, state.totalRent);

    return Scaffold(
      backgroundColor: AppColors.bg,
      body: SafeArea(
        child: Column(children: [
          DeltaTopBar(
            leading: DeltaIconButton(icon: Icons.arrow_back_rounded, tooltip: 'Back', onTap: () => Navigator.pop(context)),
            title: 'Share',
            actions: [
              DeltaIconButton(
                icon: Icons.edit_rounded,
                tooltip: 'Edit the rooms',
                onTap: () => Navigator.of(context).popUntil((r) => r.isFirst),
              ),
            ],
          ),
          Expanded(
            child: ListView(padding: EdgeInsets.zero, children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(22, 14, 22, 0),
                child: RepaintBoundary(
                  key: _cardKey,
                  child: ShareCard(split: split, address: state.address, date: widget.date ?? DateTime.now()),
                ),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(24, 18, 24, 0),
                child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                  DeltaCta(label: 'Send to group chat', height: 56, radius: 19, onTap: () => _shareImage(context, split, withText: true)),
                  const SizedBox(height: 10),
                  DeltaCta(label: 'Save image', height: 56, radius: 19, secondary: true, onTap: () => _shareImage(context, split, withText: false)),
                  const SizedBox(height: 10),
                  DeltaCta(label: 'Export PDF', height: 56, radius: 19, secondary: true, onTap: () => _exportPdf(context, state, results)),
                  const SizedBox(height: 14),
                  Center(child: DeltaLink(label: 'Copy as text', onTap: () => _copyText(context, split, results))),
                ]),
              ),
            ]),
          ),
          const Padding(
            padding: EdgeInsets.only(top: 8, bottom: 14),
            child: Text('One image. No follow-up questions.', style: DeltaText.caption),
          ),
        ]),
      ),
    );
  }

  Rect _origin(BuildContext context) {
    final box = context.findRenderObject() as RenderBox?;
    return box != null ? box.localToGlobal(Offset.zero) & box.size : const Rect.fromLTWH(0, 0, 200, 50);
  }

  Future<Uint8List?> _capture() async {
    try {
      final boundary = _cardKey.currentContext?.findRenderObject() as RenderRepaintBoundary?;
      if (boundary == null) return null;
      final image = await boundary.toImage(pixelRatio: 3);
      final data = await image.toByteData(format: ui.ImageByteFormat.png);
      return data?.buffer.asUint8List();
    } catch (_) {
      return null;
    }
  }

  Future<void> _shareImage(BuildContext context, EvenSplit split, {required bool withText}) async {
    HapticFeedback.selectionClick();
    final origin = _origin(context);
    final bytes = await _capture();
    final text = '${split.shareHeadline.replaceAll('\n', ' ')}\nCalculated with Split Fair';
    if (bytes == null) {
      await Share.share(text, subject: 'Fair rent split', sharePositionOrigin: origin);
      return;
    }
    await Share.shareXFiles(
      [XFile.fromData(bytes, mimeType: 'image/png', name: 'split_fair.png')],
      text: withText ? text : null,
      subject: 'Fair rent split',
      sharePositionOrigin: origin,
    );
  }

  void _copyText(BuildContext context, EvenSplit split, List<SplitResult> results) {
    Clipboard.setData(ClipboardData(text: buildShareText(split, results)));
    ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Copied to clipboard'), duration: Duration(seconds: 2)));
  }

  Future<void> _doGeneratePdf(BuildContext context, AppState state, List<SplitResult> results) async {
    final messenger = ScaffoldMessenger.of(context);
    messenger.showSnackBar(const SnackBar(content: Text('Generating PDF...')));
    try {
      final bytes = await PdfService.generateSplitPdf(
        results: results,
        totalRent: state.totalRent,
        address: state.address.isNotEmpty ? state.address : null,
      );
      if (!context.mounted) return;
      await Printing.sharePdf(
        bytes: bytes,
        filename: 'split_fair_${DateTime.now().millisecondsSinceEpoch}.pdf',
        bounds: _origin(context),
      );
    } catch (e) {
      messenger.showSnackBar(SnackBar(content: Text('PDF error: $e')));
    }
  }

  Future<void> _exportPdf(BuildContext context, AppState state, List<SplitResult> results) async {
    if (state.iapUnlocked) {
      await _doGeneratePdf(context, state, results);
      return;
    }
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => ChangeNotifierProvider.value(
        value: state,
        child: PaywallSheet(onRewardedUnlock: () => _doGeneratePdf(context, state, results)),
      ),
    );
  }
}

/// Plain-text breakdown (Copy as text, and the fallback when image capture fails).
String buildShareText(EvenSplit split, List<SplitResult> results) {
  final buf = StringBuffer()
    ..writeln(split.shareHeadline.replaceAll('\n', ' '))
    ..writeln()
    ..writeln('Fair rent split — ${money(split.total)} total (even split would be ${money(split.evenShare)} each)')
    ..writeln();
  for (final p in split.people) {
    buf.writeln('${p.name} (${p.room.name}): ${money(p.amount)} · ${signedMoney(p.delta)} vs even '
        '(${(p.result.percentage * 100).toStringAsFixed(1)}%)');
  }
  buf
    ..writeln()
    ..writeln('── Why these amounts? ──');
  for (final r in results) {
    buf
      ..writeln()
      ..writeln('${r.room.tenant} — ${r.room.name} (${r.score.toStringAsFixed(0)} pts → \$${r.amount.toStringAsFixed(2)})');
    for (final it in PdfService.scoreItems(r.room)) {
      final pts = it.$2;
      buf.writeln('  • ${it.$1}: +${pts % 1 == 0 ? pts.toInt() : pts.toStringAsFixed(1)} pts');
    }
  }
  buf
    ..writeln()
    ..writeln('Calculated with Split Fair');
  return buf.toString();
}

/// The green share card: headline, one bar per person with a tick where an
/// even split would land. Bars grow in once (600ms `easeOutCubic`, staggered).
class ShareCard extends StatelessWidget {
  final EvenSplit split;
  final String address;
  final DateTime date;
  const ShareCard({super.key, required this.split, required this.address, required this.date});

  @override
  Widget build(BuildContext context) {
    final place = PlaceName.from(address);
    final maxAmount = split.people.fold<int>(1, (m, p) => p.amount > m ? p.amount : m);
    // Longest bar fills 80% of the track, so every bar — and the even tick —
    // shares one scale.
    final scale = 0.8 / maxAmount;
    final evenAt = (split.evenShare * scale).clamp(0.0, 1.0);
    const white = Colors.white;

    return Container(
      padding: const EdgeInsets.fromLTRB(24, 26, 24, 26),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(30),
        gradient: const LinearGradient(
          begin: Alignment(-0.35, -1),
          end: Alignment(0.35, 1),
          colors: [AppColors.green, AppColors.greenDeep],
        ),
      ),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text('${place.title} · ${_months[date.month - 1]}'.toUpperCase(),
            style: DeltaText.eyebrow.copyWith(color: white.withValues(alpha: 0.6), letterSpacing: 1.76)),
        const SizedBox(height: 10),
        Text(split.shareHeadline,
            style: const TextStyle(
                fontFamily: AppFonts.family, fontSize: 30, fontWeight: FontWeight.w800, height: 1.14, letterSpacing: -0.9, color: white)),
        const SizedBox(height: 9),
        Text(
          'Not a headcount — a room-by-room split of ${money(split.total)}, measured on size, features and daylight.',
          style: TextStyle(
              fontFamily: AppFonts.family, fontSize: 13, fontWeight: FontWeight.w500, height: 1.5, letterSpacing: -0.1, color: white.withValues(alpha: 0.78)),
        ),
        const SizedBox(height: 22),
        for (final p in split.people) ...[
          if (p.index > 0) const SizedBox(height: 9),
          Row(children: [
            SizedBox(
              width: 46,
              child: Text(p.name,
                  maxLines: 1,
                  overflow: TextOverflow.fade,
                  softWrap: false,
                  style: const TextStyle(fontFamily: AppFonts.family, fontSize: 13.5, fontWeight: FontWeight.w700, color: white)),
            ),
            const SizedBox(width: 11),
            Expanded(
              child: TweenAnimationBuilder<double>(
                tween: Tween(begin: 0, end: 1),
                duration: Duration(milliseconds: 600 + p.index * 90),
                curve: Interval(p.index * 90 / (600 + p.index * 90), 1, curve: Curves.easeOutCubic),
                builder: (_, v, __) => _bar((p.amount * scale).clamp(0.0, 1.0) * v, evenAt),
              ),
            ),
            const SizedBox(width: 11),
            SizedBox(
              width: 58,
              child: FittedBox(
                alignment: Alignment.centerRight,
                fit: BoxFit.scaleDown,
                child: Text(money(p.amount),
                    style: DeltaText.num(15, weight: FontWeight.w700, color: white).copyWith(letterSpacing: -0.3)),
              ),
            ),
          ]),
        ],
        const SizedBox(height: 20),
        Container(height: 1, color: white.withValues(alpha: 0.18)),
        const SizedBox(height: 15),
        DefaultTextStyle(
          style: TextStyle(fontFamily: AppFonts.family, fontSize: 11, fontWeight: FontWeight.w600, color: white.withValues(alpha: 0.65)),
          child: Row(children: [
            Container(width: 1.5, height: 11, color: white.withValues(alpha: 0.65)),
            const SizedBox(width: 6),
            const Expanded(child: Text('marks an even split')),
            const Text('Split Fair'),
          ]),
        ),
      ]),
    );
  }

  Widget _bar(double fill, double evenAt) {
    return SizedBox(
      height: 34,
      child: LayoutBuilder(builder: (_, c) {
        final w = c.maxWidth;
        return Stack(children: [
          Container(
            decoration: BoxDecoration(color: Colors.white.withValues(alpha: 0.14), borderRadius: BorderRadius.circular(12)),
          ),
          Container(
            width: w * fill,
            decoration: BoxDecoration(color: Colors.white.withValues(alpha: 0.92), borderRadius: BorderRadius.circular(12)),
          ),
          Positioned(
            left: w * evenAt - 1,
            top: 0,
            bottom: 0,
            child: Container(width: 2, color: Colors.white.withValues(alpha: 0.55)),
          ),
        ]);
      }),
    );
  }
}
