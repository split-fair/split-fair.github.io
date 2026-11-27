import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../models/app_state.dart';
import '../models/even_split.dart';
import '../theme/app_theme.dart';
import '../widgets/delta_widgets.dart';
import 'saved_configs_sheet.dart';

/// Auto-saved splits (every "See the fair split" saves one), plus the entry
/// point to saved setups. Replaces the old "Saved" bottom tab.
class SavedScreen extends StatelessWidget {
  const SavedScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final state = context.watch<AppState>();
    final results = state.savedResults;

    return Scaffold(
      backgroundColor: AppColors.bg,
      body: SafeArea(
        bottom: false,
        child: Column(children: [
          DeltaTopBar(
            leading: DeltaIconButton(icon: Icons.arrow_back_rounded, tooltip: 'Back', onTap: () => Navigator.pop(context)),
            title: 'Saved splits',
            actions: [
              DeltaIconButton(
                icon: Icons.layers_outlined,
                tooltip: 'Saved setups',
                onTap: () => showModalBottomSheet(
                  context: context,
                  isScrollControlled: true,
                  backgroundColor: Colors.transparent,
                  builder: (_) => ChangeNotifierProvider.value(value: state, child: const SavedConfigsSheet()),
                ),
              ),
            ],
          ),
          Expanded(
            child: results.isEmpty
                ? const Center(
                    child: Padding(
                      padding: EdgeInsets.symmetric(horizontal: 40),
                      child: Column(mainAxisSize: MainAxisSize.min, children: [
                        Text('Nothing saved yet', style: DeltaText.title),
                        SizedBox(height: 8),
                        Text(
                          'Every time you tap “See the fair split”, the result is saved here automatically.',
                          textAlign: TextAlign.center,
                          style: DeltaText.meta,
                        ),
                      ]),
                    ),
                  )
                : ListView.builder(
                    padding: const EdgeInsets.fromLTRB(0, 18, 0, 32),
                    itemCount: results.length,
                    itemBuilder: (context, i) => _SavedCard(result: results[i]),
                  ),
          ),
        ]),
      ),
    );
  }
}

class _SavedCard extends StatelessWidget {
  final SavedResult result;
  const _SavedCard({required this.result});

  @override
  Widget build(BuildContext context) {
    final state = context.read<AppState>();
    final r = result;
    final n = r.rooms.length;
    final even = n == 0 ? 0 : (r.totalRent / n).round();
    final date = '${r.savedAt.month}/${r.savedAt.day}/${r.savedAt.year}';

    return DeltaCard(
      tile: true,
      radius: 26,
      margin: const EdgeInsets.fromLTRB(24, 0, 24, 12),
      padding: const EdgeInsets.fromLTRB(18, 16, 10, 16),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(r.address, style: DeltaText.name, maxLines: 1, overflow: TextOverflow.ellipsis),
              const SizedBox(height: 2),
              Text('${money(r.totalRent)}/mo · $n rooms · $date', style: DeltaText.meta),
            ]),
          ),
          IconButton(
            tooltip: 'Load into calculator',
            icon: const Icon(Icons.file_open_outlined, size: 20, color: AppColors.green),
            onPressed: () {
              state.loadResult(r.id);
              Navigator.pop(context);
              ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Loaded "${r.address}"')));
            },
          ),
          IconButton(
            tooltip: 'Delete',
            icon: const Icon(Icons.delete_outline_rounded, size: 20, color: AppColors.faint),
            onPressed: () => showDialog(
              context: context,
              builder: (ctx) => AlertDialog(
                title: const Text('Delete saved split?'),
                content: Text('Remove "${r.address}"?'),
                actions: [
                  TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Cancel')),
                  TextButton(
                    style: TextButton.styleFrom(foregroundColor: AppColors.error),
                    onPressed: () {
                      state.deleteResult(r.id);
                      Navigator.pop(ctx);
                    },
                    child: const Text('Delete'),
                  ),
                ],
              ),
            ),
          ),
        ]),
        const SizedBox(height: 10),
        Wrap(spacing: 8, runSpacing: 8, children: [
          for (var j = 0; j < n; j++) _chip(j, r, even),
        ]),
      ]),
    );
  }

  Widget _chip(int j, SavedResult r, int even) {
    final amount = j < r.amounts.length ? r.amounts[j].round() : 0;
    final delta = amount - even;
    final threshold = EvenSplit.neutralThresholdFor(even);
    final dir = delta.abs() <= threshold ? DeltaDirection.even : (delta > 0 ? DeltaDirection.more : DeltaDirection.less);
    final name = r.rooms[j].tenant.trim().isEmpty ? r.rooms[j].name : r.rooms[j].tenant;
    return Container(
      padding: const EdgeInsets.fromLTRB(10, 6, 6, 6),
      decoration: BoxDecoration(color: AppColors.bg, borderRadius: BorderRadius.circular(12)),
      child: Row(mainAxisSize: MainAxisSize.min, children: [
        Text('$name  ${money(amount)}', style: DeltaText.meta.copyWith(color: AppColors.ink, fontWeight: FontWeight.w700)),
        const SizedBox(width: 6),
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
          decoration: BoxDecoration(color: deltaChipBg(dir), borderRadius: BorderRadius.circular(7)),
          child: Text(signedMoney(delta), style: DeltaText.num(11, weight: FontWeight.w700, color: deltaChipFg(dir)).copyWith(letterSpacing: 0)),
        ),
      ]),
    );
  }
}
