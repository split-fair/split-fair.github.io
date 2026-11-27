import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import '../models/app_state.dart';
import '../models/even_split.dart';
import '../models/room.dart';
import '../theme/app_theme.dart';
import '../widgets/delta_widgets.dart';
import '../widgets/score_breakdown.dart';

/// Opens the room editor for [roomId] as a full-screen page (direction C
/// screen 2). Shared by home and results.
Future<void> openRoomEditor(BuildContext context, String roomId) {
  final state = context.read<AppState>();
  final room = state.rooms.firstWhere((r) => r.id == roomId);
  return Navigator.of(context).push(PageRouteBuilder(
    transitionDuration: const Duration(milliseconds: 320),
    reverseTransitionDuration: const Duration(milliseconds: 260),
    pageBuilder: (_, __, ___) => ChangeNotifierProvider.value(
      value: state,
      child: RoomEditScreen(
        room: room,
        onSave: (updated) => state.updateRoom(roomId, updated),
        onSaveAllCommunal: state.updateAllCommunalShares,
        communalEnabled: true,
        communalSqft: state.communalSqft,
        allRooms: List.of(state.rooms),
        totalAptSqft: state.totalAptSqft,
        onSetTotalAptSqft: state.setTotalAptSqft,
        previewAmount: state.previewAmountFor,
      ),
    ),
    transitionsBuilder: (_, anim, __, child) {
      final c = CurvedAnimation(parent: anim, curve: Curves.easeOutCubic);
      return FadeTransition(
        opacity: c,
        child: SlideTransition(
          position: Tween(begin: const Offset(0, 0.06), end: Offset.zero).animate(c),
          child: child,
        ),
      );
    },
  ));
}

class RoomEditScreen extends StatefulWidget {
  final Room room;
  final ValueChanged<Room> onSave;

  /// Called on save with the full {roomId -> sharePct} map for ALL rooms,
  /// so the app can redistribute communal shares atomically.
  final ValueChanged<Map<String, double>>? onSaveAllCommunal;
  final bool communalEnabled;
  final double communalSqft;
  final List<Room> allRooms;
  final double totalAptSqft;
  final ValueChanged<double>? onSetTotalAptSqft;

  /// What this room would pay with the given edits (same math as results).
  final double? Function(Room edited)? previewAmount;

  const RoomEditScreen({
    super.key,
    required this.room,
    required this.onSave,
    this.onSaveAllCommunal,
    this.communalEnabled = false,
    this.communalSqft = 0,
    this.allRooms = const [],
    this.totalAptSqft = 0,
    this.onSetTotalAptSqft,
    this.previewAmount,
  });

  @override
  State<RoomEditScreen> createState() => _RoomEditScreenState();
}

class _RoomEditScreenState extends State<RoomEditScreen> {
  late Room _room;
  late TextEditingController _nameCtrl;
  late TextEditingController _tenantCtrl;
  late TextEditingController _floorCtrl;
  late TextEditingController _aptSqftCtrl;
  late double _communalSharePct;
  late bool _communalEquallyTreated;
  double? _openedAmount;

  static const _minSqft = 50.0;
  static const _sqftStep = 5.0;

  @override
  void initState() {
    super.initState();
    // Work on a copy so Cancel really cancels (custom features are mutable).
    _room = widget.room.copyWith();
    _nameCtrl = TextEditingController(text: _room.name);
    _tenantCtrl = TextEditingController(text: _room.tenant);
    _floorCtrl = TextEditingController(text: _room.floorLevel > 0 ? _room.floorLevel.toString() : '');
    _communalSharePct = widget.room.communalSharePct ?? _equalShare;
    _communalEquallyTreated = widget.room.communalSharePct == null;
    _aptSqftCtrl = TextEditingController(
      text: widget.totalAptSqft > 0 ? widget.totalAptSqft.toInt().toString() : '',
    );
    _openedAmount = widget.previewAmount?.call(widget.room);
  }

  @override
  void dispose() {
    _nameCtrl.dispose();
    _tenantCtrl.dispose();
    _floorCtrl.dispose();
    _aptSqftCtrl.dispose();
    super.dispose();
  }

  // ─── Derived ───────────────────────────────────────────────────────────────

  double get _equalShare => widget.allRooms.isEmpty ? 50.0 : 100.0 / widget.allRooms.length;

  String get _displayName {
    final t = _tenantCtrl.text.trim();
    return t.isNotEmpty ? t : (_nameCtrl.text.trim().isNotEmpty ? _nameCtrl.text.trim() : 'This');
  }

  int get _roomIndex {
    final i = widget.allRooms.indexWhere((r) => r.id == widget.room.id);
    return i < 0 ? 0 : i;
  }

  /// The room as it would be saved right now.
  Room _current([Room? base]) => (base ?? _room).copyWith(
        name: _nameCtrl.text.trim().isNotEmpty ? _nameCtrl.text.trim() : _room.name,
        tenant: _tenantCtrl.text.trim().isNotEmpty ? _tenantCtrl.text.trim() : _room.tenant,
        floorLevel: int.tryParse(_floorCtrl.text) ?? 0,
        communalSharePct: _communalEquallyTreated ? null : _communalSharePct,
      );

  double? _preview(Room r) => widget.previewAmount?.call(_current(r));

  /// Dollar effect of having [withIt] vs [withoutIt] on this person's rent.
  int? _marginal(Room withIt, Room withoutIt) {
    final a = _preview(withIt);
    final b = _preview(withoutIt);
    if (a == null || b == null) return null;
    return (a - b).round();
  }

  double _computedShareForOther(Room other) {
    final otherRooms = widget.allRooms.where((r) => r.id != widget.room.id).toList();
    if (otherRooms.isEmpty) return 0;
    final sumSaved = otherRooms.fold(0.0, (s, r) => s + (r.communalSharePct ?? _equalShare));
    final remaining = (100.0 - _communalSharePct).clamp(0.0, 100.0);
    if (sumSaved <= 0) return remaining / otherRooms.length;
    final savedOther = other.communalSharePct ?? _equalShare;
    return (savedOther / sumSaved) * remaining;
  }

  Map<String, double> get _fullShareMap => {
        for (final r in widget.allRooms) r.id: r.id == widget.room.id ? _communalSharePct : _computedShareForOther(r),
      };

  // ─── Actions ───────────────────────────────────────────────────────────────

  void _setSqft(double v) {
    final next = v < _minSqft ? _minSqft : v;
    if (next == _room.sqft) return;
    HapticFeedback.selectionClick();
    setState(() => _room = _room.copyWith(sqft: next));
  }

  void _toggle(Room next) {
    HapticFeedback.selectionClick();
    setState(() => _room = next);
  }

  void _save() {
    widget.onSave(_current());
    if (widget.communalEnabled && widget.onSaveAllCommunal != null && !_communalEquallyTreated) {
      widget.onSaveAllCommunal!(_fullShareMap);
    }
    Navigator.pop(context);
  }

  Future<void> _editSqft() async {
    final ctrl = TextEditingController(text: _room.sqft.round().toString());
    final v = await showDialog<double>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Room size'),
        content: TextField(
          controller: ctrl,
          autofocus: true,
          keyboardType: TextInputType.number,
          inputFormatters: [FilteringTextInputFormatter.digitsOnly],
          decoration: const InputDecoration(suffixText: 'sqft', hintText: 'min 50'),
          onSubmitted: (s) => Navigator.pop(ctx, double.tryParse(s)),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Cancel')),
          TextButton(onPressed: () => Navigator.pop(ctx, double.tryParse(ctrl.text)), child: const Text('Set')),
        ],
      ),
    );
    ctrl.dispose();
    if (v == null) return;
    if (v < _minSqft && mounted) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Room must be at least 50 sqft.')));
    }
    _setSqft(v);
  }

  void _showCommunalInfo() {
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('About communal space'),
        content: const Text(
          'Communal spaces are areas in the home other than the bedrooms — living room, kitchen, bathrooms, etc. Uncheck this if a roommate has more or less access to the home than others, then adjust the slider.',
        ),
        actions: [TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Got it'))],
      ),
    );
  }

  void _showCustomFeatureSheet({CustomFeature? existing}) {
    final nameCtrl = TextEditingController(text: existing?.name ?? '');
    int points = existing?.points ?? 20;
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(28))),
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setSheet) => Padding(
          padding: EdgeInsets.fromLTRB(24, 14, 24, 24 + MediaQuery.of(ctx).viewInsets.bottom),
          child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
            Center(
                child: Container(
                    width: 40,
                    height: 4,
                    decoration: BoxDecoration(color: AppColors.line, borderRadius: BorderRadius.circular(2)))),
            const SizedBox(height: 18),
            Text(existing == null ? 'Add your own' : 'Edit “${existing.name}”', style: DeltaText.title.copyWith(fontSize: 19)),
            const SizedBox(height: 16),
            if (existing == null)
              TextField(
                controller: nameCtrl,
                autofocus: true,
                textCapitalization: TextCapitalization.sentences,
                decoration: const InputDecoration(labelText: 'Feature name', hintText: 'e.g. Bay window'),
              ),
            const SizedBox(height: 18),
            Row(children: [
              const Text('How much it matters', style: DeltaText.meta),
              const Spacer(),
              Text('+$points pts', style: DeltaText.link.copyWith(fontSize: 13)),
            ]),
            _DeltaSlider(
              value: points.toDouble(),
              min: 10,
              max: 40,
              divisions: 6,
              onChanged: (v) => setSheet(() => points = v.toInt()),
            ),
            const SizedBox(height: 18),
            Row(children: [
              if (existing != null) ...[
                Expanded(
                  child: DeltaCta(
                    label: 'Delete',
                    secondary: true,
                    height: 52,
                    onTap: () {
                      setState(() => _room.customFeatures.removeWhere((f) => f.id == existing.id));
                      Navigator.pop(ctx);
                    },
                  ),
                ),
                const SizedBox(width: 10),
              ],
              Expanded(
                child: DeltaCta(
                  label: existing == null ? 'Add' : 'Save',
                  height: 52,
                  onTap: () {
                    if (existing != null) {
                      setState(() => existing.points = points);
                    } else {
                      final name = nameCtrl.text.trim();
                      if (name.isEmpty) return;
                      setState(() => _room.customFeatures.add(CustomFeature(
                            id: DateTime.now().millisecondsSinceEpoch.toString(),
                            name: name,
                            points: points,
                          )));
                    }
                    Navigator.pop(ctx);
                  },
                ),
              ),
            ]),
          ]),
        ),
      ),
    ).whenComplete(nameCtrl.dispose);
  }

  // ─── Build ─────────────────────────────────────────────────────────────────

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: () => FocusScope.of(context).unfocus(),
      child: Scaffold(
        backgroundColor: AppColors.bg,
        resizeToAvoidBottomInset: true,
        body: SafeArea(
          bottom: false,
          child: Column(children: [
            DeltaTopBar(
              leading: DeltaIconButton(icon: Icons.close_rounded, tooltip: 'Cancel', onTap: () => Navigator.pop(context)),
              title: '$_displayName\'s room',
              actions: [DeltaIconButton(icon: Icons.check_rounded, tooltip: 'Save', filled: true, onTap: _save)],
            ),
            Expanded(
              child: ListView(
                padding: EdgeInsets.zero,
                children: [
                  _sizeTile(),
                  DeltaRowHead(
                    label: 'What it has',
                    padding: const EdgeInsets.fromLTRB(24, 26, 24, 9),
                    trailing: DeltaLink(label: 'Add your own', onTap: () => _showCustomFeatureSheet()),
                  ),
                  _featureChips(),
                  const DeltaRowHead(label: 'How it feels', padding: EdgeInsets.fromLTRB(24, 26, 24, 9)),
                  _feelCard(),
                  const DeltaRowHead(label: 'Details', padding: EdgeInsets.fromLTRB(24, 26, 24, 9)),
                  _detailsCard(),
                  if (widget.allRooms.length > 1) ...[
                    DeltaRowHead(
                      label: 'Communal space',
                      padding: const EdgeInsets.fromLTRB(24, 26, 24, 9),
                      trailing: DeltaLink(label: 'What\'s this?', onTap: _showCommunalInfo),
                    ),
                    _communalCard(),
                  ],
                  const DeltaRowHead(label: 'Points behind it', padding: EdgeInsets.fromLTRB(24, 26, 24, 9)),
                  Padding(padding: const EdgeInsets.symmetric(horizontal: 24), child: ScoreBreakdown(room: _current())),
                  const SizedBox(height: 24),
                ],
              ),
            ),
            _wouldPayCard(),
          ]),
        ),
      ),
    );
  }

  Widget _sizeTile() {
    return DeltaCard(
      tile: true,
      radius: 28,
      margin: const EdgeInsets.fromLTRB(24, 16, 24, 0),
      padding: const EdgeInsets.all(24),
      child: Row(children: [
        DeltaAvatar(name: _displayName, index: _roomIndex, size: 52, radius: 18, fontSize: 20),
        const SizedBox(width: 16),
        Expanded(
          child: GestureDetector(
            onTap: _editSqft,
            behavior: HitTestBehavior.opaque,
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              const Text('Room size', style: TextStyle(fontFamily: AppFonts.family, fontSize: 12, fontWeight: FontWeight.w600, color: AppColors.mut)),
              const SizedBox(height: 2),
              Row(crossAxisAlignment: CrossAxisAlignment.baseline, textBaseline: TextBaseline.alphabetic, children: [
                Text('${_room.sqft.round()}', style: DeltaText.num(34)),
                const SizedBox(width: 5),
                const Text('sqft',
                    style: TextStyle(fontFamily: AppFonts.family, fontSize: 14, fontWeight: FontWeight.w700, color: AppColors.faint)),
              ]),
            ]),
          ),
        ),
        DeltaIconButton(
          icon: Icons.remove_rounded,
          tooltip: 'Smaller',
          background: AppColors.bg,
          onTap: _room.sqft > _minSqft ? () => _setSqft(_room.sqft - _sqftStep) : null,
        ),
        const SizedBox(width: 9),
        DeltaIconButton(
          icon: Icons.add_rounded,
          tooltip: 'Bigger',
          background: AppColors.bg,
          onTap: () => _setSqft(_room.sqft + _sqftStep),
        ),
      ]),
    );
  }

  Widget _featureChips() {
    final r = _room;
    final builtins = <(String, bool, Room Function(bool))>[
      ('Private bath', r.hasPrivateBath, (v) => r.copyWith(hasPrivateBath: v)),
      ('Balcony', r.hasBalcony, (v) => r.copyWith(hasBalcony: v)),
      ('Parking', r.hasParking, (v) => r.copyWith(hasParking: v)),
      ('Walk-in closet', r.hasWalkInCloset, (v) => r.copyWith(hasWalkInCloset: v)),
      ('A/C', r.hasAC, (v) => r.copyWith(hasAC: v)),
    ];
    Room withCustom(CustomFeature f, bool on) {
      final copy = r.copyWith();
      copy.customFeatures.firstWhere((c) => c.id == f.id).enabled = on;
      return copy;
    }

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 24),
      child: Wrap(spacing: 9, runSpacing: 9, children: [
        for (final b in builtins)
          _FeatureChip(
            label: b.$1,
            selected: b.$2,
            price: _marginal(b.$3(true), b.$3(false)),
            onTap: () => _toggle(b.$3(!b.$2)),
          ),
        for (final f in r.customFeatures)
          _FeatureChip(
            label: f.name,
            selected: f.enabled,
            price: _marginal(withCustom(f, true), withCustom(f, false)),
            onTap: () => _toggle(withCustom(f, !f.enabled)),
            onLongPress: () => _showCustomFeatureSheet(existing: f),
          ),
      ]),
    );
  }

  Widget _feelCard() {
    final r = _room;
    return DeltaCard(
      tile: true,
      radius: 28,
      margin: const EdgeInsets.symmetric(horizontal: 24),
      padding: const EdgeInsets.fromLTRB(20, 18, 20, 18),
      child: Column(children: [
        _feel('Daylight', r.naturalLightScore, (v) => v < 4 ? 'Dim' : v < 7 ? 'Good' : 'Bright',
            (v) => setState(() => _room = _room.copyWith(naturalLightScore: v))),
        const SizedBox(height: 16),
        _feel('Quiet', r.noiseScore, (v) => v < 4 ? 'Street noise' : v < 7 ? 'Some noise' : 'Quiet',
            (v) => setState(() => _room = _room.copyWith(noiseScore: v))),
        const SizedBox(height: 16),
        _feel('Storage', r.storageScore, (v) => v < 4 ? 'Minimal' : v < 7 ? 'Average' : 'Plenty',
            (v) => setState(() => _room = _room.copyWith(storageScore: v))),
      ]),
    );
  }

  Widget _feel(String label, double value, String Function(double) tag, ValueChanged<double> onChanged) {
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      Row(crossAxisAlignment: CrossAxisAlignment.baseline, textBaseline: TextBaseline.alphabetic, children: [
        Expanded(
          child: Text(label,
              style: const TextStyle(fontFamily: AppFonts.family, fontSize: 12.5, fontWeight: FontWeight.w700, color: AppColors.mut)),
        ),
        Text(tag(value).toUpperCase(), style: DeltaText.eyebrow.copyWith(fontSize: 10.5, letterSpacing: 0.84)),
      ]),
      const SizedBox(height: 10),
      _DeltaSlider(
        value: value,
        min: 0,
        max: 10,
        divisions: 10,
        onChanged: (v) {
          if (v != value) HapticFeedback.selectionClick();
          onChanged(v);
        },
      ),
    ]);
  }

  Widget _detailsCard() {
    InputDecoration deco(String label, {String? hint, String? suffix}) =>
        InputDecoration(labelText: label, hintText: hint, suffixText: suffix);
    return DeltaCard(
      tile: true,
      radius: 28,
      margin: const EdgeInsets.symmetric(horizontal: 24),
      padding: const EdgeInsets.all(16),
      child: Column(children: [
        Row(children: [
          Expanded(
            child: TextField(
              controller: _tenantCtrl,
              textCapitalization: TextCapitalization.words,
              decoration: deco('Who lives here'),
              onChanged: (_) => setState(() {}),
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: TextField(
              controller: _nameCtrl,
              textCapitalization: TextCapitalization.words,
              decoration: deco('Room label'),
              onChanged: (_) => setState(() {}),
            ),
          ),
        ]),
        const SizedBox(height: 10),
        TextField(
          controller: _floorCtrl,
          keyboardType: TextInputType.number,
          inputFormatters: [FilteringTextInputFormatter.digitsOnly],
          decoration: deco('Floor', hint: 'e.g. 3', suffix: 'floor'),
          onChanged: (_) => setState(() {}),
        ),
      ]),
    );
  }

  Widget _communalCard() {
    return DeltaCard(
      tile: true,
      radius: 28,
      margin: const EdgeInsets.symmetric(horizontal: 24),
      padding: const EdgeInsets.fromLTRB(12, 8, 20, 16),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        InkWell(
          onTap: () => setState(() => _communalEquallyTreated = !_communalEquallyTreated),
          borderRadius: BorderRadius.circular(12),
          child: Row(children: [
            Checkbox(
              value: _communalEquallyTreated,
              onChanged: (v) => setState(() => _communalEquallyTreated = v ?? true),
              visualDensity: VisualDensity.compact,
            ),
            const Expanded(child: Text('Shared space is split equally', style: DeltaText.name)),
          ]),
        ),
        if (!_communalEquallyTreated) ...[
          Padding(
            padding: const EdgeInsets.only(left: 8),
            child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              if (widget.totalAptSqft <= 0) ...[
                const SizedBox(height: 8),
                TextField(
                  controller: _aptSqftCtrl,
                  keyboardType: TextInputType.number,
                  inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                  decoration: const InputDecoration(
                    labelText: 'Whole apartment',
                    hintText: 'e.g. 1200 — needed for shared space',
                    suffixText: 'sqft',
                  ),
                  onChanged: (v) {
                    final parsed = double.tryParse(v);
                    if (parsed != null && parsed > 0) widget.onSetTotalAptSqft?.call(parsed);
                  },
                ),
              ],
              const SizedBox(height: 14),
              Row(children: [
                Text('$_displayName\'s share', style: DeltaText.meta.copyWith(fontWeight: FontWeight.w700)),
                const Spacer(),
                DeltaLink(label: 'Reset to equal', onTap: () => setState(() => _communalSharePct = _equalShare)),
              ]),
              const SizedBox(height: 10),
              _DeltaSlider(
                value: _communalSharePct.clamp(0.0, 100.0),
                min: 0,
                max: 100,
                divisions: 100,
                onChanged: (v) => setState(() => _communalSharePct = v),
              ),
              const SizedBox(height: 6),
              for (final r in widget.allRooms) _communalRow(r),
              const SizedBox(height: 8),
              Text(
                widget.communalSqft > 0
                    ? 'Equal would be ${_equalShare.toStringAsFixed(1)}% · ${(widget.communalSqft / widget.allRooms.length).toStringAsFixed(0)} sqft each'
                    : 'Equal would be ${_equalShare.toStringAsFixed(1)}% each',
                style: DeltaText.caption,
              ),
            ]),
          ),
        ],
      ]),
    );
  }

  Widget _communalRow(Room r) {
    final isThis = r.id == widget.room.id;
    final pct = isThis ? _communalSharePct : _computedShareForOther(r);
    final sqft = widget.communalSqft > 0 ? (pct / 100.0) * widget.communalSqft : 0.0;
    final label = r.tenant.trim().isNotEmpty ? r.tenant : r.name;
    return Padding(
      padding: const EdgeInsets.only(top: 8),
      child: Row(children: [
        Expanded(
          child: Text(label,
              style: DeltaText.meta.copyWith(
                  color: isThis ? AppColors.ink : AppColors.mut, fontWeight: isThis ? FontWeight.w700 : FontWeight.w500)),
        ),
        SizedBox(
          width: 80,
          child: ClipRRect(
            borderRadius: BorderRadius.circular(4),
            child: LinearProgressIndicator(
              value: pct / 100.0,
              minHeight: 6,
              backgroundColor: AppColors.ghostTrack,
              color: isThis ? AppColors.green : AppColors.ghostSeg,
            ),
          ),
        ),
        SizedBox(
          width: 96,
          child: Text(
            widget.communalSqft > 0
                ? '${pct.toStringAsFixed(1)}% · ${sqft.toStringAsFixed(0)} sqft'
                : '${pct.toStringAsFixed(1)}%',
            textAlign: TextAlign.right,
            style: DeltaText.meta.copyWith(fontSize: 11.5),
          ),
        ),
      ]),
    );
  }

  Widget _wouldPayCard() {
    final now = _preview(_room);
    final opened = _openedAmount;
    final change = (now != null && opened != null) ? (now.round() - opened.round()) : 0;
    final dir = change < 0 ? DeltaDirection.less : (change > 0 ? DeltaDirection.more : DeltaDirection.even);
    final bottom = MediaQuery.of(context).padding.bottom;
    return Padding(
      padding: EdgeInsets.fromLTRB(24, 8, 24, bottom > 22 ? bottom : 22),
      child: DeltaCard(
        padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 17),
        child: Row(children: [
          Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text('$_displayName would pay', style: DeltaText.meta),
            const SizedBox(height: 3),
            if (now != null) AnimatedMoney(value: now, style: DeltaText.num(28, weight: FontWeight.w700)),
          ]),
          const Spacer(),
          Column(crossAxisAlignment: CrossAxisAlignment.end, children: [
            if (change != 0)
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                decoration: BoxDecoration(color: deltaChipBg(dir), borderRadius: BorderRadius.circular(10)),
                child: Text('${change < 0 ? '↓' : '↑'} ${money(change.abs())}',
                    style: DeltaText.num(12, weight: FontWeight.w700, color: deltaChipFg(dir)).copyWith(letterSpacing: 0)),
              ),
            const SizedBox(height: 5),
            Text(change == 0 ? 'no change yet' : 'since you opened this', style: DeltaText.meta),
          ]),
        ]),
      ),
    );
  }
}

/// Feature chip with its live dollar effect (`Balcony +$38`).
class _FeatureChip extends StatelessWidget {
  final String label;
  final bool selected;
  final int? price;
  final VoidCallback onTap;
  final VoidCallback? onLongPress;

  const _FeatureChip({required this.label, required this.selected, required this.price, required this.onTap, this.onLongPress});

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      selected: selected,
      child: GestureDetector(
        onTap: onTap,
        onLongPress: onLongPress,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 180),
          curve: Curves.easeOutCubic,
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
          decoration: BoxDecoration(
            color: selected ? AppColors.green : AppColors.card,
            borderRadius: BorderRadius.circular(22),
            boxShadow: selected ? null : DeltaShadows.row,
          ),
          child: Row(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.baseline, textBaseline: TextBaseline.alphabetic, children: [
            Text(label,
                style: TextStyle(
                  fontFamily: AppFonts.family,
                  fontSize: 14,
                  fontWeight: selected ? FontWeight.w700 : FontWeight.w600,
                  color: selected ? Colors.white : AppColors.mut,
                )),
            if (price != null) ...[
              const SizedBox(width: 9),
              Text(signedMoney(price!),
                  style: DeltaText.num(12.5, weight: FontWeight.w700, color: selected ? Colors.white.withValues(alpha: 0.75) : AppColors.faint)
                      .copyWith(letterSpacing: 0)),
            ],
          ]),
        ),
      ),
    );
  }
}

/// 12px green track, flush with the card edges, 20px white thumb.
class _DeltaSlider extends StatelessWidget {
  final double value;
  final double min;
  final double max;
  final int? divisions;
  final ValueChanged<double> onChanged;

  const _DeltaSlider({required this.value, required this.min, required this.max, this.divisions, required this.onChanged});

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: 22,
      child: SliderTheme(
        data: SliderTheme.of(context).copyWith(
          trackHeight: 12,
          trackShape: const _FlushTrackShape(),
          activeTrackColor: AppColors.green,
          inactiveTrackColor: AppColors.ghostTrack,
          thumbColor: Colors.white,
          thumbShape: const _DeltaThumbShape(),
          overlayShape: const RoundSliderOverlayShape(overlayRadius: 18),
          overlayColor: const Color(0x1A0B6E4F),
          activeTickMarkColor: Colors.transparent,
          inactiveTickMarkColor: Colors.transparent,
          showValueIndicator: ShowValueIndicator.never,
        ),
        child: Slider(value: value.clamp(min, max), min: min, max: max, divisions: divisions, onChanged: onChanged),
      ),
    );
  }
}

/// 20px white thumb with the mock's `box-shadow:0 2px 7px rgba(14,26,21,.22)`.
class _DeltaThumbShape extends SliderComponentShape {
  const _DeltaThumbShape();

  @override
  Size getPreferredSize(bool isEnabled, bool isDiscrete) => const Size.square(20);

  @override
  void paint(
    PaintingContext context,
    Offset center, {
    required Animation<double> activationAnimation,
    required Animation<double> enableAnimation,
    required bool isDiscrete,
    required TextPainter labelPainter,
    required RenderBox parentBox,
    required SliderThemeData sliderTheme,
    required TextDirection textDirection,
    required double value,
    required double textScaleFactor,
    required Size sizeWithOverflow,
  }) {
    final canvas = context.canvas;
    final r = 10 + activationAnimation.value; // grows 1px while dragging
    canvas.drawCircle(
      center.translate(0, 2),
      r,
      Paint()
        ..color = const Color(0x380E1A15)
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 3.5),
    );
    canvas.drawCircle(center, r, Paint()..color = sliderTheme.thumbColor ?? Colors.white);
  }
}

class _FlushTrackShape extends RoundedRectSliderTrackShape {
  const _FlushTrackShape();

  @override
  Rect getPreferredRect({
    required RenderBox parentBox,
    Offset offset = Offset.zero,
    required SliderThemeData sliderTheme,
    bool isEnabled = false,
    bool isDiscrete = false,
  }) {
    final h = sliderTheme.trackHeight ?? 12;
    final top = offset.dy + (parentBox.size.height - h) / 2;
    return Rect.fromLTWH(offset.dx, top, parentBox.size.width, h);
  }

  @override
  void paint(
    PaintingContext context,
    Offset offset, {
    required RenderBox parentBox,
    required SliderThemeData sliderTheme,
    required Animation<double> enableAnimation,
    required TextDirection textDirection,
    required Offset thumbCenter,
    Offset? secondaryOffset,
    bool isDiscrete = false,
    bool isEnabled = false,
    double additionalActiveTrackHeight = 0,
  }) {
    // Same-height active and inactive track (the default makes the active
    // side 2px taller), fully rounded like the mock's `border-radius:8px`.
    final rect = getPreferredRect(parentBox: parentBox, offset: offset, sliderTheme: sliderTheme);
    final r = Radius.circular(rect.height / 2);
    final canvas = context.canvas;
    canvas.drawRRect(RRect.fromRectAndRadius(rect, r), Paint()..color = sliderTheme.inactiveTrackColor!);
    final active = Rect.fromLTRB(rect.left, rect.top, thumbCenter.dx.clamp(rect.left, rect.right), rect.bottom);
    if (active.width > 0) {
      canvas.drawRRect(RRect.fromRectAndRadius(active, r), Paint()..color = sliderTheme.activeTrackColor!);
    }
  }
}
