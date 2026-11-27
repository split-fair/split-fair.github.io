import 'package:flutter/material.dart';
import 'package:flutter/physics.dart';
import 'package:flutter/services.dart';
import 'package:package_info_plus/package_info_plus.dart';
import 'package:provider/provider.dart';

import '../models/app_state.dart';
import '../models/even_split.dart';
import '../models/review_service.dart';
import '../models/room.dart';
import '../models/update_service.dart';
import '../theme/app_theme.dart';
import '../widgets/delta_widgets.dart';
import 'results_screen.dart';
import 'room_edit_screen.dart';
import 'saved_configs_sheet.dart';
import 'saved_screen.dart';

/// Direction C screen 1: the rent, the rooms, and each person's share stated
/// against an even split — live, before they ever tap "See the fair split".
class HomeScreen extends StatefulWidget {
  /// Injected in tests; production uses the live iTunes lookup (iOS only).
  final UpdateService? updateService;
  const HomeScreen({super.key, this.updateService});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  @override
  void initState() {
    super.initState();
    // Fire-and-forget: never blocks the first frame, silent when offline.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) UpdateService.checkAndPrompt(context, service: widget.updateService);
    });
  }

  @override
  Widget build(BuildContext context) => const _HomeView();
}

class _HomeView extends StatelessWidget {
  const _HomeView();

  @override
  Widget build(BuildContext context) {
    final state = context.watch<AppState>();
    final split = EvenSplit.from(state.results, state.totalRent);
    final place = PlaceName.from(state.address);
    final n = state.rooms.length;
    final ready = n >= 2 && state.totalRent > 0;

    return Scaffold(
      backgroundColor: AppColors.bg,
      body: SafeArea(
        bottom: false,
        child: Column(children: [
          DeltaTopBar(
            title: place.title,
            centerTitle: false,
            onTitleTap: () => _editAddress(context, state),
            actions: [
              DeltaIconButton(
                icon: Icons.bookmark_border_rounded,
                tooltip: 'Saved splits',
                onTap: () => Navigator.of(context).push(MaterialPageRoute(
                  builder: (_) => ChangeNotifierProvider.value(value: state, child: const SavedScreen()),
                )),
              ),
              DeltaIconButton(icon: Icons.more_horiz_rounded, tooltip: 'More', onTap: () => _showMenu(context, state)),
            ],
          ),
          Expanded(
            child: ListView(
              padding: EdgeInsets.zero,
              children: [
                _RentTile(state: state, place: place, onEditAddress: () => _editAddress(context, state)),
                DeltaRowHead(
                  label: '$n rooms',
                  trailing: DeltaLink(label: 'How it\'s scored', onTap: () => showScoringExplainer(context)),
                ),
                ReorderableListView.builder(
                  shrinkWrap: true,
                  physics: const NeverScrollableScrollPhysics(),
                  padding: EdgeInsets.zero,
                  buildDefaultDragHandles: false,
                  itemCount: n,
                  onReorder: state.reorderRooms,
                  proxyDecorator: (child, _, __) => Material(type: MaterialType.transparency, child: child),
                  itemBuilder: (context, i) {
                    final room = state.rooms[i];
                    final person = i < split.people.length ? split.people[i] : null;
                    return ReorderableDelayedDragStartListener(
                      key: ValueKey(room.id),
                      index: i,
                      child: _SwipeDeleteWrapper(
                        enabled: n > 2,
                        onDelete: () => state.removeRoom(room.id),
                        child: _RoomRow(
                          room: room,
                          index: i,
                          person: person,
                          onTap: () => openRoomEditor(context, room.id),
                        ),
                      ),
                    );
                  },
                ),
                _AddRoomButton(onTap: () {
                  HapticFeedback.selectionClick();
                  state.addRoom();
                }),
                const SizedBox(height: 24),
              ],
            ),
          ),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 24),
            child: DeltaCta(
              label: 'See the fair split',
              onTap: ready ? () => _openResults(context) : null,
            ),
          ),
          Padding(
            padding: EdgeInsets.only(top: 11, bottom: 26 + MediaQuery.of(context).padding.bottom * 0.35),
            child: Text(
              ready ? 'Compared against a straight $n-way split' : 'Add at least two rooms and the rent',
              style: DeltaText.caption,
            ),
          ),
        ]),
      ),
    );
  }

  void _openResults(BuildContext context) {
    FocusScope.of(context).unfocus();
    HapticFeedback.lightImpact();
    Navigator.push(
      context,
      PageRouteBuilder(
        pageBuilder: (_, __, ___) => const ResultsScreen(),
        transitionDuration: const Duration(milliseconds: 420),
        reverseTransitionDuration: const Duration(milliseconds: 320),
        transitionsBuilder: (_, animation, __, child) {
          final curved = CurvedAnimation(parent: animation, curve: Curves.easeOutCubic);
          return FadeTransition(
            opacity: curved,
            child: SlideTransition(
              position: Tween(begin: const Offset(0, 0.04), end: Offset.zero).animate(curved),
              child: child,
            ),
          );
        },
      ),
    );
  }

  static void _editAddress(BuildContext context, AppState state) {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(28))),
      builder: (ctx) => Padding(
        padding: EdgeInsets.fromLTRB(24, 14, 24, 24 + MediaQuery.of(ctx).viewInsets.bottom),
        child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
          const _Grabber(),
          const SizedBox(height: 18),
          Text('Where is it?', style: DeltaText.title.copyWith(fontSize: 19)),
          const SizedBox(height: 6),
          const Text('Name the place, then the street — e.g. “Apartment 4B, 412 Harrow St”.', style: DeltaText.meta),
          const SizedBox(height: 16),
          _AddressField(initialValue: state.address, onChanged: state.setAddress, suggestions: state.recentAddresses),
          const SizedBox(height: 16),
          DeltaCta(label: 'Done', height: 52, onTap: () => Navigator.pop(ctx)),
        ]),
      ),
    );
  }

  static void _showMenu(BuildContext context, AppState state) {
    showModalBottomSheet(
      context: context,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(28))),
      builder: (ctx) {
        Widget item(IconData icon, String title, String sub, VoidCallback onTap, {bool destructive = false}) {
          final c = destructive ? AppColors.error : AppColors.green;
          return InkWell(
            onTap: () {
              Navigator.pop(ctx);
              onTap();
            },
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 12),
              child: Row(children: [
                Container(
                  width: 40,
                  height: 40,
                  decoration: BoxDecoration(
                    color: destructive ? AppColors.errorLight : AppColors.greenL,
                    borderRadius: BorderRadius.circular(14),
                  ),
                  child: Icon(icon, size: 19, color: c),
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Text(title, style: DeltaText.name.copyWith(fontSize: 15, color: destructive ? AppColors.error : AppColors.ink)),
                    const SizedBox(height: 1),
                    Text(sub, style: DeltaText.meta),
                  ]),
                ),
              ]),
            ),
          );
        }

        return SafeArea(
          child: Padding(
            padding: const EdgeInsets.only(top: 14, bottom: 8),
            child: Column(mainAxisSize: MainAxisSize.min, children: [
              const _Grabber(),
              const SizedBox(height: 10),
              item(Icons.layers_outlined, 'Saved setups', 'Keep this apartment and switch back later.', () {
                showModalBottomSheet(
                  context: context,
                  isScrollControlled: true,
                  backgroundColor: Colors.transparent,
                  builder: (_) => ChangeNotifierProvider.value(value: state, child: const SavedConfigsSheet()),
                );
              }),
              item(Icons.functions_rounded, 'How it\'s scored', 'Points for size, features and feel.', () => showScoringExplainer(context)),
              item(Icons.restore_rounded, 'Restore purchases', 'Already bought something? Restore it here.', () => _restorePurchases(context, state)),
              item(Icons.star_border_rounded, 'Rate Split Fair', 'If it settled the rent talk, a rating helps.', ReviewService.openStoreListing),
              item(Icons.info_outline_rounded, 'About', 'Version and credits.', () => _showAbout(context)),
              item(Icons.refresh_rounded, 'Reset everything', 'Clear all rooms and start fresh.', () => _confirmReset(context, state),
                  destructive: true),
            ]),
          ),
        );
      },
    );
  }

  static Future<void> _showAbout(BuildContext context) async {
    final info = await PackageInfo.fromPlatform();
    if (!context.mounted) return;
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Split Fair'),
        content: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text('Version ${info.version} (${info.buildNumber})', style: DeltaText.meta),
          const SizedBox(height: 12),
          const Text('Fair rent, room by room — every share stated against an even split.'),
          const SizedBox(height: 12),
          const Text('© 2025 Split Fair', style: DeltaText.caption),
        ]),
        actions: [TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Close'))],
      ),
    );
  }

  static Future<void> _restorePurchases(BuildContext context, AppState state) async {
    final iap = state.iapService;
    final messenger = ScaffoldMessenger.of(context);
    if (!iap.storeAvailable) {
      messenger.showSnackBar(const SnackBar(content: Text('Store not available. Check your connection.')));
      return;
    }
    final wasPdf = iap.pdfUnlocked;
    final wasRemoveAds = iap.removeAdsUnlocked;
    final wasConfigs = iap.configsUnlocked;
    messenger.showSnackBar(const SnackBar(content: Text('Restoring purchases...')));
    await iap.restorePurchases();
    final restored = (iap.pdfUnlocked && !wasPdf) || (iap.removeAdsUnlocked && !wasRemoveAds) || (iap.configsUnlocked && !wasConfigs);
    messenger.showSnackBar(SnackBar(
        content: Text(restored ? 'Purchases restored successfully.' : 'No previous purchases found for this account.')));
  }

  static void _confirmReset(BuildContext context, AppState state) {
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Reset everything?'),
        content: const Text('This will clear all rooms and start fresh.'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Cancel')),
          TextButton(
            onPressed: () {
              state.reset();
              Navigator.pop(ctx);
            },
            style: TextButton.styleFrom(foregroundColor: AppColors.error),
            child: const Text('Reset'),
          ),
        ],
      ),
    );
  }
}

/// Splits the single saved address into the mock's place title and street
/// line: "Apartment 4B, 412 Harrow St" → title "Apartment 4B", line "412
/// Harrow St". No comma → the whole address is the title.
class PlaceName {
  final String title;
  final String? line;
  const PlaceName(this.title, this.line);

  factory PlaceName.from(String address) {
    final a = address.trim();
    if (a.isEmpty) return const PlaceName('Your place', null);
    final comma = a.indexOf(',');
    if (comma <= 0) return PlaceName(a, null);
    final rest = a.substring(comma + 1).trim();
    return PlaceName(a.substring(0, comma).trim(), rest.isEmpty ? null : rest);
  }
}

// ─── Rent tile ──────────────────────────────────────────────────────────────

class _RentTile extends StatefulWidget {
  final AppState state;
  final PlaceName place;
  final VoidCallback onEditAddress;
  const _RentTile({required this.state, required this.place, required this.onEditAddress});

  @override
  State<_RentTile> createState() => _RentTileState();
}

class _RentTileState extends State<_RentTile> {
  late final TextEditingController _ctrl = TextEditingController(text: _format(widget.state.totalRent));
  final _focus = FocusNode();

  static String _format(double v) {
    final whole = money(v.truncate()).substring(1);
    final cents = ((v - v.truncate()) * 100).round();
    return cents == 0 ? whole : '$whole.${cents.toString().padLeft(2, '0')}';
  }

  @override
  void didUpdateWidget(_RentTile old) {
    super.didUpdateWidget(old);
    final parsed = double.tryParse(_ctrl.text.replaceAll(',', ''));
    if (!_focus.hasFocus && parsed != widget.state.totalRent) _ctrl.text = _format(widget.state.totalRent);
  }

  @override
  void dispose() {
    _ctrl.dispose();
    _focus.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final address = widget.place.line ?? (widget.state.address.trim().isEmpty ? null : '');
    return DeltaCard(
      tile: true,
      radius: 28,
      margin: const EdgeInsets.fromLTRB(24, 18, 24, 0),
      padding: const EdgeInsets.all(24),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        const Text('Total monthly rent',
            style: TextStyle(fontFamily: AppFonts.family, fontSize: 13, fontWeight: FontWeight.w600, color: AppColors.mut)),
        const SizedBox(height: 4),
        GestureDetector(
          onTap: () => _focus.requestFocus(),
          child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Padding(
              padding: const EdgeInsets.only(top: 6, right: 1),
              child: Text('\$', style: DeltaText.num(28, weight: FontWeight.w700, color: AppColors.faint)),
            ),
            Expanded(
              child: TextField(
                controller: _ctrl,
                focusNode: _focus,
                keyboardType: const TextInputType.numberWithOptions(decimal: true),
                inputFormatters: [_RentInputFormatter()],
                style: DeltaText.num(52),
                cursorColor: AppColors.green,
                decoration: const InputDecoration(
                  isCollapsed: true,
                  filled: false,
                  border: InputBorder.none,
                  enabledBorder: InputBorder.none,
                  focusedBorder: InputBorder.none,
                  contentPadding: EdgeInsets.zero,
                ),
                onChanged: (v) {
                  final parsed = double.tryParse(v.replaceAll(',', ''));
                  if (parsed != null) widget.state.setTotalRent(parsed);
                },
                onSubmitted: (_) => _ctrl.text = _format(widget.state.totalRent),
              ),
            ),
          ]),
        ),
        const SizedBox(height: 12),
        GestureDetector(
          onTap: widget.onEditAddress,
          behavior: HitTestBehavior.opaque,
          child: Row(children: [
            Container(
              width: 20,
              height: 20,
              decoration: BoxDecoration(color: AppColors.greenL, borderRadius: BorderRadius.circular(7)),
              alignment: Alignment.center,
              child: const Icon(Icons.radio_button_checked_rounded, size: 12, color: AppColors.green),
            ),
            const SizedBox(width: 7),
            Expanded(
              child: Text(
                address == null ? 'Add the address' : (address.isEmpty ? 'Edit the address' : address),
                style: const TextStyle(fontFamily: AppFonts.family, fontSize: 13, fontWeight: FontWeight.w500, color: AppColors.mut),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
            ),
          ]),
        ),
      ]),
    );
  }
}

/// Digits with live thousands separators and up to two decimals.
class _RentInputFormatter extends TextInputFormatter {
  @override
  TextEditingValue formatEditUpdate(TextEditingValue oldValue, TextEditingValue newValue) {
    var raw = newValue.text.replaceAll(RegExp(r'[^0-9.]'), '');
    final dot = raw.indexOf('.');
    if (dot != -1) {
      final dec = raw.substring(dot + 1).replaceAll('.', '');
      raw = '${raw.substring(0, dot)}.${dec.length > 2 ? dec.substring(0, 2) : dec}';
    }
    if (raw.length > 12) return oldValue;
    final parts = raw.split('.');
    final intPart = parts[0].isEmpty ? '' : money(int.parse(parts[0])).substring(1);
    final text = parts.length > 1 ? '$intPart.${parts[1]}' : intPart;
    return TextEditingValue(text: text, selection: TextSelection.collapsed(offset: text.length));
  }
}

// ─── Room row ───────────────────────────────────────────────────────────────

class _RoomRow extends StatelessWidget {
  final Room room;
  final int index;
  final PersonDelta? person;
  final VoidCallback onTap;

  const _RoomRow({required this.room, required this.index, required this.person, required this.onTap});

  @override
  Widget build(BuildContext context) {
    final name = room.tenant.trim().isEmpty ? room.name : room.tenant;
    final p = person;
    return DeltaCard(
      margin: const EdgeInsets.fromLTRB(24, 0, 24, 9),
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 15),
      onTap: onTap,
      child: Row(children: [
        DeltaAvatar(name: name, index: index),
        const SizedBox(width: 13),
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(name, style: DeltaText.name, maxLines: 1, overflow: TextOverflow.ellipsis),
            const SizedBox(height: 2),
            Text('${room.name} · ${room.sqft.round()} sqft', style: DeltaText.meta, maxLines: 1, overflow: TextOverflow.ellipsis),
          ]),
        ),
        if (p != null)
          Column(crossAxisAlignment: CrossAxisAlignment.end, children: [
            AnimatedMoney(value: p.result.amount, style: DeltaText.num(19, weight: FontWeight.w700)),
            const SizedBox(height: 2),
            AnimatedDefaultTextStyle(
              duration: const Duration(milliseconds: 280),
              style: TextStyle(
                fontFamily: AppFonts.family,
                fontSize: 11.5,
                fontWeight: FontWeight.w700,
                color: deltaColor(p.direction),
                fontFeatures: const [FontFeature.tabularFigures()],
              ),
              child: Text('${signedMoney(p.delta)} vs even'),
            ),
          ]),
      ]),
    );
  }
}

class _AddRoomButton extends StatelessWidget {
  final VoidCallback onTap;
  const _AddRoomButton({required this.onTap});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(24, 2, 24, 0),
      child: Semantics(
        button: true,
        label: 'Add a room',
        child: GestureDetector(
          onTap: onTap,
          behavior: HitTestBehavior.opaque,
          child: const CustomPaint(
            painter: _DashedRRectPainter(color: AppColors.line, radius: 22, strokeWidth: 1.5),
            child: SizedBox(
              height: 58,
              child: Center(
                child: Text('+  Add a room',
                    style: TextStyle(fontFamily: AppFonts.family, fontSize: 14.5, fontWeight: FontWeight.w600, color: AppColors.mut)),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _DashedRRectPainter extends CustomPainter {
  final Color color;
  final double radius;
  final double strokeWidth;
  const _DashedRRectPainter({required this.color, required this.radius, required this.strokeWidth});

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = color
      ..strokeWidth = strokeWidth
      ..style = PaintingStyle.stroke;
    final inset = strokeWidth / 2;
    final path = Path()
      ..addRRect(RRect.fromRectAndRadius(
          Rect.fromLTWH(inset, inset, size.width - strokeWidth, size.height - strokeWidth), Radius.circular(radius)));
    for (final metric in path.computeMetrics()) {
      double d = 0;
      while (d < metric.length) {
        canvas.drawPath(metric.extractPath(d, (d + 6).clamp(0.0, metric.length)), paint);
        d += 10;
      }
    }
  }

  @override
  bool shouldRepaint(_DashedRRectPainter old) => old.color != color;
}

class _Grabber extends StatelessWidget {
  const _Grabber();
  @override
  Widget build(BuildContext context) => Center(
        child: Container(width: 40, height: 4, decoration: BoxDecoration(color: AppColors.line, borderRadius: BorderRadius.circular(2))),
      );
}

// ─── Scoring explainer ──────────────────────────────────────────────────────

void showScoringExplainer(BuildContext context) {
  showModalBottomSheet(
    context: context,
    isScrollControlled: true,
    shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(28))),
    builder: (_) => const _ScoringExplainerSheet(),
  );
}

class _ScoringExplainerSheet extends StatelessWidget {
  const _ScoringExplainerSheet();

  static const _rows = [
    ('Square footage', '1 pt per sqft'),
    ('Private bathroom', '+40 pts'),
    ('Parking spot', '+30 pts'),
    ('Balcony / patio', '+20 pts'),
    ('Walk-in closet', '+15 pts'),
    ('A/C unit', '+10 pts'),
    ('Floor bonus', '+2 pts/floor (max +12)'),
    ('Daylight (0–10)', '×3 pts each'),
    ('Quiet (0–10)', '×2 pts each'),
    ('Storage (0–10)', '×1.5 pts each'),
  ];

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(24, 14, 24, 16),
        child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
          const _Grabber(),
          const SizedBox(height: 18),
          Text('How it\'s scored', style: DeltaText.title.copyWith(fontSize: 22, fontWeight: FontWeight.w800)),
          const SizedBox(height: 6),
          const Text(
            'Each room earns points for size, features and feel. Your share of the rent is your room\'s points ÷ everyone\'s points. Then we show it against an even split, so you can see who\'s covering what.',
            style: DeltaText.meta,
          ),
          const SizedBox(height: 16),
          Container(
            decoration: BoxDecoration(color: AppColors.bg, borderRadius: BorderRadius.circular(22)),
            child: Column(children: [
              for (var i = 0; i < _rows.length; i++) ...[
                if (i > 0) const Divider(indent: 16, endIndent: 16),
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 11),
                  child: Row(children: [
                    Expanded(child: Text(_rows[i].$1, style: DeltaText.name.copyWith(fontSize: 14, fontWeight: FontWeight.w600))),
                    Text(_rows[i].$2, style: DeltaText.link.copyWith(fontSize: 13)),
                  ]),
                ),
              ],
            ]),
          ),
          const SizedBox(height: 16),
          DeltaCta(label: 'Got it', height: 52, onTap: () => Navigator.pop(context)),
        ]),
      ),
    );
  }
}

// ─── Address field (recent-address autocomplete) ────────────────────────────

class _AddressField extends StatefulWidget {
  final String initialValue;
  final ValueChanged<String> onChanged;
  final List<String> suggestions;
  const _AddressField({required this.initialValue, required this.onChanged, required this.suggestions});
  @override
  State<_AddressField> createState() => _AddressFieldState();
}

class _AddressFieldState extends State<_AddressField> {
  late final TextEditingController _ctrl = TextEditingController(text: widget.initialValue);
  final FocusNode _focus = FocusNode();

  @override
  void dispose() {
    _ctrl.dispose();
    _focus.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return RawAutocomplete<String>(
      textEditingController: _ctrl,
      focusNode: _focus,
      optionsBuilder: (value) {
        if (value.text.isEmpty || widget.suggestions.isEmpty) return const Iterable<String>.empty();
        final q = value.text.toLowerCase();
        return widget.suggestions.where((s) => s.toLowerCase().contains(q));
      },
      onSelected: (s) {
        _ctrl.text = s;
        widget.onChanged(s);
      },
      fieldViewBuilder: (_, ctrl, focusNode, __) => TextField(
        controller: ctrl,
        focusNode: focusNode,
        autofocus: true,
        keyboardType: TextInputType.streetAddress,
        textCapitalization: TextCapitalization.words,
        autocorrect: false,
        decoration: const InputDecoration(hintText: 'Apartment 4B, 412 Harrow St'),
        onChanged: widget.onChanged,
      ),
      optionsViewBuilder: (_, onSelected, options) => Align(
        alignment: Alignment.topLeft,
        child: Material(
          elevation: 4,
          color: AppColors.card,
          borderRadius: BorderRadius.circular(16),
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 440, maxHeight: 200),
            child: ListView.builder(
              padding: const EdgeInsets.symmetric(vertical: 4),
              shrinkWrap: true,
              itemCount: options.length,
              itemBuilder: (_, i) {
                final s = options.elementAt(i);
                return ListTile(
                  dense: true,
                  leading: const Icon(Icons.history_rounded, size: 16, color: AppColors.faint),
                  title: Text(s, style: DeltaText.name.copyWith(fontSize: 14, fontWeight: FontWeight.w600)),
                  onTap: () => onSelected(s),
                );
              },
            ),
          ),
        ),
      ),
    );
  }
}

// ─── Swipe-to-delete wrapper ────────────────────────────────────────────────

class _SwipeDeleteWrapper extends StatefulWidget {
  final Widget child;
  final VoidCallback onDelete;
  final bool enabled;
  const _SwipeDeleteWrapper({required this.child, required this.onDelete, this.enabled = true});

  @override
  State<_SwipeDeleteWrapper> createState() => _SwipeDeleteWrapperState();
}

class _SwipeDeleteWrapperState extends State<_SwipeDeleteWrapper> with SingleTickerProviderStateMixin {
  late final AnimationController _anim;
  double _offsetX = 0;

  @override
  void initState() {
    super.initState();
    _anim = AnimationController.unbounded(vsync: this)
      ..addListener(() {
        if (mounted) setState(() => _offsetX = _anim.value);
      });
  }

  @override
  void dispose() {
    _anim.dispose();
    super.dispose();
  }

  void _onDragEnd(DragEndDetails d) {
    final width = MediaQuery.of(context).size.width;
    final pastThreshold = -_offsetX > width * 0.35;
    final fastFling = d.velocity.pixelsPerSecond.dx < -700;
    if (pastThreshold || fastFling) {
      HapticFeedback.mediumImpact();
      _anim.value = _offsetX;
      _anim
          .animateTo(-(width + 60), duration: const Duration(milliseconds: 240), curve: Curves.easeIn)
          .then((_) => widget.onDelete());
    } else {
      final v = d.velocity.pixelsPerSecond.dx.clamp(-500.0, 500.0);
      _anim.animateWith(SpringSimulation(const SpringDescription(mass: 1, stiffness: 600, damping: 38), _offsetX, 0.0, v));
    }
  }

  @override
  Widget build(BuildContext context) {
    final width = MediaQuery.of(context).size.width;
    final progress = (-_offsetX / width).clamp(0.0, 1.0);
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onHorizontalDragStart: widget.enabled ? (_) => _anim.stop() : null,
      onHorizontalDragUpdate: widget.enabled ? (d) => setState(() => _offsetX = (_offsetX + d.delta.dx).clamp(-400.0, 12.0)) : null,
      onHorizontalDragEnd: widget.enabled ? _onDragEnd : null,
      child: Stack(children: [
        Positioned.fill(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(24, 0, 24, 9),
            child: Container(
              decoration: BoxDecoration(
                color: AppColors.coral.withValues(alpha: (progress * 2).clamp(0.0, 1.0)),
                borderRadius: BorderRadius.circular(22),
              ),
              alignment: Alignment.centerRight,
              padding: const EdgeInsets.only(right: 22),
              child: Opacity(
                opacity: (progress * 2.2).clamp(0.0, 1.0),
                child: const Text('Remove', style: TextStyle(fontFamily: AppFonts.family, color: Colors.white, fontSize: 13, fontWeight: FontWeight.w700)),
              ),
            ),
          ),
        ),
        Transform.translate(offset: Offset(_offsetX, 0), child: widget.child),
      ]),
    );
  }
}
