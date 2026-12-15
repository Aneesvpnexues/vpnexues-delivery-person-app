import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../core/api_client.dart';
import '../core/format.dart';
import '../state/app_state.dart';
import '../ui/design.dart';
import 'zone_screen.dart';

class SettingsScreen extends StatefulWidget {
  const SettingsScreen({super.key, required this.state});

  final AppState state;

  @override
  State<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends State<SettingsScreen> with SingleTickerProviderStateMixin {
  Map<String, dynamic>? _s;
  bool _loading = true;
  late final AnimationController _enterCtrl;

  @override
  void initState() {
    super.initState();
    _enterCtrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 420),
    )..forward();
    _load();
  }

  @override
  void dispose() {
    _enterCtrl.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    try {
      final res = await widget.state.api.get('/v1/me/settings');
      if (!mounted) return;
      setState(() {
        _s = res is Map ? Map<String, dynamic>.from(res) : {};
        _loading = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() => _loading = false);
      showToast(context, e is ApiException ? e.message : 'Could not load settings');
    }
  }

  bool _b(String key) => asBool(_s?[key]);

  Future<void> _update(String key, dynamic value) async {
    final prev = _s;
    setState(() => _s = {...?_s, key: value});
    try {
      await widget.state.api.patch('/v1/me/settings', body: {key: value});
    } catch (e) {
      if (!mounted) return;
      setState(() => _s = prev);
      showToast(context, e is ApiException ? e.message : 'Could not save that setting');
    }
  }

  @override
  Widget build(BuildContext context) {
    final me = widget.state.partner ?? {};
    final city = me['city'] is Map ? asString((me['city'] as Map)['name']) : '';
    final hub = me['hub'] is Map ? asString((me['hub'] as Map)['name'], 'No hub') : 'No hub';
    final km = asInt(me['deliveryRadiusKm'], 5);
    final navApp = asString(_s?['navigationApp'], 'google_maps');
    final lang = asString(me['language'], 'en');

    Widget toggle(String key) => ToggleSwitch(
          on: _b(key),
          onColor: C.green,
          onChanged: (v) => _update(key, v),
        );

    return DesignCanvas(
      child: Stack(
        children: [
          const Backdrop(),
          const BackBar(title: 'Settings'),

          const DTxt('DELIVERIES', x: 20, y: 100, s: 11, wt: FontWeight.w700, lh: 15.4, c: C.accent, ls: 1.2),
          DBox(x: 20, y: 125, w: 372, h: 180, r: 24, bg: Colors.white, border: Border.all(color: C.line), shadow: sh(8, 20, .04)),
          _row(0, icon: LucideIcons.zap, title: 'Auto-accept nearby orders', sub: 'Within 2 km of your location', right: toggle('autoAcceptNearby')),
          _row(1, icon: LucideIcons.mapPin, title: 'City, hub & delivery radius', sub: '$city ┬╖ $hub ┬╖ $km km',
              right: const Icon(LucideIcons.chevronRight, size: 16, color: Color(0xFF8A988F)),
              onTap: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => ZoneScreen(state: widget.state)))),
          _row(2, icon: LucideIcons.navigation, title: 'Navigation',
              sub: navApp == 'in_app' ? 'In-app maps' : 'Google Maps ┬╖ turn-by-turn',
              right: ToggleSwitch(on: navApp != 'in_app', onColor: C.green, onChanged: (v) => _update('navigationApp', v ? 'google_maps' : 'in_app'))),

          const DTxt('ALERTS', x: 20, y: 317, s: 11, wt: FontWeight.w700, lh: 15.4, c: C.accent, ls: 1.2),
          DBox(x: 20, y: 342, w: 372, h: 169, r: 24, bg: Colors.white, border: Border.all(color: C.line), shadow: sh(8, 20, .04)),
          _row(0, base: 342, h: 56.3, icon: LucideIcons.volume1, title: 'New order sound', sub: 'Plays even on silent', right: toggle('newOrderSound')),
          _row(1, base: 342, h: 56.3, icon: LucideIcons.wallet, title: 'Payout & bonus alerts', right: toggle('payoutAlerts')),
          _row(2, base: 342, h: 56.3, icon: LucideIcons.star, title: 'Offers & campaigns', right: toggle('offersCampaigns')),

          const DTxt('APP', x: 20, y: 523, s: 11, wt: FontWeight.w700, lh: 15.4, c: C.accent, ls: 1.2),
          DBox(x: 20, y: 549, w: 372, h: 168, r: 24, bg: Colors.white, border: Border.all(color: C.line), shadow: sh(8, 20, .04)),
          _row(0, base: 549, h: 56, icon: LucideIcons.globe, title: 'Language',
              right: Row(mainAxisSize: MainAxisSize.min, children: [
                Text(langLabel(lang), style: const TextStyle(fontFamily: 'Inter', fontSize: 13, fontWeight: FontWeight.w700, color: C.muted)),
                const SizedBox(width: 4),
                const Icon(LucideIcons.chevronRight, size: 16, color: Color(0xFF8A988F)),
              ]),
              onTap: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => LanguageScreen(state: widget.state)))),
          _row(1, base: 549, h: 56, icon: LucideIcons.moon, title: 'Dark mode for night shifts', right: toggle('darkModeAtNight')),
          _row(2, base: 549, h: 56, icon: LucideIcons.activity, title: 'Data saver', sub: 'Lighter maps on 3G / weak signal', right: toggle('dataSaver')),

          const DTxt('SECURITY', x: 20, y: 728, s: 11, wt: FontWeight.w700, lh: 15.4, c: C.accent, ls: 1.2),
          DBox(x: 20, y: 754, w: 372, h: 63, r: 24, bg: Colors.white, border: Border.all(color: C.line), shadow: sh(8, 20, .04)),
          _row(0, base: 754, h: 63, icon: LucideIcons.shield, title: 'Fingerprint unlock', right: toggle('fingerprintUnlock')),

          if (_loading) const DTxt('Loading settingsΓÇª', x: 80, y: 78, s: 11, lh: 15, c: C.muted),
        ],
      ),
    );
  }

  Widget _row(
    int i, {
    double base = 125,
    required IconData icon,
    required String title,
    String? sub,
    required Widget right,
    double h = 60,
    VoidCallback? onTap,
  }) {
    return Positioned(
      left: 36,
      top: base + i * h,
      width: 340,
      height: h,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: onTap,
        child: Row(
          children: [
            SizedBox(
              width: 32,
              height: 32,
              child: Center(child: Icon(icon, size: 16, color: C.green)),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // Deliveries
                  StaggerFadeSlide(
                    animation: _enterCtrl,
                    tier: 0,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        _SectionLabel(l.secDeliveries),
                        const SizedBox(height: 10),
                        _SettingsCard(
                          rows: [
                            _SettingRow(
                              icon: LucideIcons.zap,
                              title: l.autoAcceptTitle,
                              sub: l.autoAcceptSub,
                              right: toggle('autoAcceptNearby'),
                            ),
                            _SettingRow(
                              icon: LucideIcons.mapPin,
                              title: l.zoneTitle,
                              sub: city.isEmpty
                                  ? '$hub · $km km'
                                  : '$city · $hub · $km km',
                              right: const Icon(
                                LucideIcons.chevronRight,
                                size: 16,
                                color: Color(0xFF8A988F),
                              ),
                              onTap: () =>
                                  _pushAndRefresh(ZoneScreen(state: widget.state)),
                            ),
                            _SettingRow(
                              icon: LucideIcons.navigation,
                              title: l.navTitle,
                              sub: navApp == 'in_app'
                                  ? l.navInApp
                                  : l.navGoogleMaps,
                              right: ToggleSwitch(
                                on: navApp != 'in_app',
                                onColor: C.green,
                                onChanged: (v) => _update(
                                  'navigationApp',
                                  v ? 'google_maps' : 'in_app',
                                ),
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 22),

                  // Alerts
                  StaggerFadeSlide(
                    animation: _enterCtrl,
                    tier: 1,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        _SectionLabel(l.secAlerts),
                        const SizedBox(height: 10),
                        _SettingsCard(
                          rows: [
                            _SettingRow(
                              icon: LucideIcons.volume1,
                              title: l.newOrderSoundTitle,
                              sub: l.newOrderSoundSub,
                              right: toggle('newOrderSound'),
                            ),
                            _SettingRow(
                              icon: LucideIcons.wallet,
                              title: l.payoutAlertsTitle,
                              right: toggle('payoutAlerts'),
                            ),
                            _SettingRow(
                              icon: LucideIcons.star,
                              title: l.offersTitle,
                              right: toggle('offersCampaigns'),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 22),

                  // App
                  StaggerFadeSlide(
                    animation: _enterCtrl,
                    tier: 2,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        _SectionLabel(l.secApp),
                        const SizedBox(height: 10),
                        _SettingsCard(
                          rows: [
                            _SettingRow(
                              icon: LucideIcons.globe,
                              title: l.languageTitle,
                              right: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Text(
                                    langLabel(lang),
                                    style: TextStyle(
                                      fontFamily: 'Inter',
                                      fontSize: 13,
                                      fontWeight: FontWeight.w700,
                                      color: Theme.of(context)
                                          .colorScheme
                                          .onSurfaceVariant,
                                    ),
                                  ),
                                  const SizedBox(width: 4),
                                  const Icon(
                                    LucideIcons.chevronRight,
                                    size: 16,
                                    color: Color(0xFF8A988F),
                                  ),
                                ],
                              ),
                              onTap: () => _pushAndRefresh(
                                LanguageScreen(state: widget.state),
                              ),
                            ),
                            _SettingRow(
                              icon: LucideIcons.moon,
                              title: l.darkModeTitle,
                              right: ToggleSwitch(
                                on: false,
                                onColor: C.green,
                                onChanged: (_) => showToast(
                                  context,
                                  'Dark theme mode will be available soon.',
                                ),
                              ),
                            ),
                            _SettingRow(
                              icon: LucideIcons.activity,
                              title: l.dataSaverTitle,
                              sub: l.dataSaverSub,
                              right: toggle('dataSaver'),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 22),

                  // Security
                  StaggerFadeSlide(
                    animation: _enterCtrl,
                    tier: 3,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        _SectionLabel(l.secSecurity),
                        const SizedBox(height: 10),
                        _SettingsCard(
                          rows: [
                            _SettingRow(
                              icon: LucideIcons.lock,
                              title: l.changePasswordTitle,
                              right: const Icon(
                                LucideIcons.chevronRight,
                                size: 16,
                                color: Color(0xFF8A988F),
                              ),
                              onTap: () => Navigator.of(context).push(
                                MaterialPageRoute(
                                  builder: (_) =>
                                      ResetPasswordScreen(state: widget.state),
                                ),
                              ),
                            ),
                            _SettingRow(
                              icon: LucideIcons.shield,
                              title: l.fingerprintTitle,
                              right: toggle('fingerprintUnlock'),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 20),

                  // About pill card
                  BouncyTap(
                    onTap: () => Navigator.of(context).push(
                      MaterialPageRoute(
                        builder: (_) => AboutScreen(state: widget.state),
                      ),
                    ),
                    child: Container(
                      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
                      decoration: BoxDecoration(
                        color: Colors.white,
                        borderRadius: BorderRadius.circular(22),
                        border: Border.all(color: C.line),
                        boxShadow: sh(6, 16, .04),
                      ),
                      child: Row(
                        children: [
                          Container(
                            width: 36,
                            height: 36,
                            decoration: BoxDecoration(
                              color: const Color(0xFFEEF5DB),
                              borderRadius: BorderRadius.circular(11),
                              border: Border.all(color: const Color(0xFFD9E8BE)),
                            ),
                            child: const Icon(LucideIcons.info, size: 17, color: C.green),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Text(
                              l.aboutApp,
                              style: const TextStyle(
                                fontFamily: 'Inter',
                                fontSize: 14,
                                fontWeight: FontWeight.w700,
                                color: C.ink,
                              ),
                            ),
                          ),
                          const Icon(LucideIcons.chevronRight, size: 16, color: Color(0xFF8A988F)),
                        ],
                      ),
                    ),
                ],
              ),
            ),
            const SizedBox(width: 8),
            right,
          ],
        ),
      ),
    );
  }
}

class LanguageScreen extends StatefulWidget {
  const LanguageScreen({super.key, required this.state});

  final AppState state;

  @override
  State<LanguageScreen> createState() => _LanguageScreenState();
}

class _LanguageScreenState extends State<LanguageScreen> {
  static const _langs = [
    ('Aa', 'English', 'Default', 'en', false),
    ('α«ñ', 'α«ñα««α«┐α«┤α»ì', 'Tamil', 'ta', false),
    ('αñ╣αñ┐', 'αñ╣αñ┐αñ¿αÑìαñªαÑÇ', 'Hindi', 'hi', false),
    ('α┤«', 'α┤«α┤▓α┤»α┤╛α┤│α┤é', 'Malayalam', 'ml', false),
    ('α░ñα▒å', 'α░ñα▒åα░▓α▒üα░ùα▒ü', 'Telugu ┬╖ coming soon', 'te', true),
    ('α▓ò', 'α▓òα▓¿α│ìα▓¿α▓í', 'Kannada ┬╖ coming soon', 'kn', true),
  ];

  String _sel = 'en';
  bool _voice = true;
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    _sel = asString(widget.state.partner?['language'], 'en');
    _load();
  }

  Future<void> _load() async {
    try {
      final res = await widget.state.api.get('/v1/me/settings');
      if (!mounted) return;
      final m = res is Map ? Map<String, dynamic>.from(res) : <String, dynamic>{};
      if (m.containsKey('voiceNavigation')) {
        setState(() => _voice = asBool(m['voiceNavigation']));
      }
    } catch (_) {}
  }

  Future<void> _apply() async {
    setState(() => _busy = true);
    try {
      await widget.state.api.patch('/v1/me/settings', body: {'language': _sel, 'voiceNavigation': _voice});
      await widget.state.loadMe();
      if (!mounted) return;
      showToast(context, 'Language set to ${langLabel(_sel)}');
      Navigator.of(context).maybePop();
    } catch (e) {
      if (mounted) showToast(context, e is ApiException ? e.message : 'Could not change the language');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return DesignCanvas(
      child: Stack(
        children: [
          Expanded(
            child: SingleChildScrollView(
              physics: const ClampingScrollPhysics(),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  _SettingsHeader(title: l.appLanguageTitle),
                  Padding(
                    padding: const EdgeInsets.fromLTRB(20, 20, 20, 24),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Text(
                          l.appLanguageDesc,
                          style: const TextStyle(
                            fontFamily: 'Inter',
                            fontSize: 13.5,
                            height: 19 / 13.5,
                            color: C.muted,
                          ),
                        ),
                        const SizedBox(height: 16),

                        for (var i = 0; i < _langs.length; i++) ...[
                          if (i > 0) const SizedBox(height: 10),
                          _buildLangTile(_langs[i], cs),
                        ],
                        const SizedBox(height: 18),

                        // Voice navigation card
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 16,
                            vertical: 14,
                          ),
                          decoration: BoxDecoration(
                            color: cs.surfaceContainerHighest,
                            borderRadius: BorderRadius.circular(22),
                            border: Border.all(color: cs.outlineVariant),
                          ),
                          child: Row(
                            children: [
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      l.voiceNavTitle,
                                      style: const TextStyle(
                                        fontFamily: 'Inter',
                                        fontSize: 14,
                                        fontWeight: FontWeight.w700,
                                        color: C.ink,
                                      ),
                                    ),
                                    const SizedBox(height: 2),
                                    Text(
                                      l.voiceNavSub,
                                      style: const TextStyle(
                                        fontFamily: 'Inter',
                                        fontSize: 12,
                                        color: C.muted,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                              const SizedBox(width: 12),
                              ToggleSwitch(
                                on: _voice,
                                onColor: C.green,
                                onChanged: (v) => setState(() => _voice = v),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),

          // Pinned Apply button
          Container(
            decoration: BoxDecoration(
              color: C.bg,
              border: Border(top: BorderSide(color: C.line.withOpacity(0.7))),
            ),
            padding: EdgeInsets.fromLTRB(
              20,
              12,
              20,
              14 + MediaQuery.of(context).padding.bottom,
            ),
            child: SizedBox(
              width: double.infinity,
              height: 54,
              child: ElevatedButton(
                onPressed: _busy ? null : _apply,
                style: ElevatedButton.styleFrom(
                  backgroundColor: C.green,
                  disabledBackgroundColor: C.green.withOpacity(0.6),
                  foregroundColor: Colors.white,
                  elevation: 0,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(18),
                  ),
                ),
                child: _busy
                    ? const SizedBox(
                        width: 20,
                        height: 20,
                        child: CircularProgressIndicator(
                          strokeWidth: 2.2,
                          color: Colors.white,
                        ),
                      )
                    : Text(
                        l.apply,
                        style: const TextStyle(
                          fontFamily: 'Inter',
                          fontSize: 14.5,
                          fontWeight: FontWeight.w700,
                          letterSpacing: 0.6,
                        ),
                      ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildLangTile((String, String, String, String) lang, ColorScheme cs) {
    final selected = _sel == lang.$4;

    return BouncyTap(
      onTap: _busy ? null : () => setState(() => _sel = lang.$4),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 220),
        curve: Curves.easeOutCubic,
        padding: const EdgeInsets.symmetric(horizontal: 15, vertical: 12),
        decoration: BoxDecoration(
          color: selected ? const Color(0xFFEEF5DB) : cs.surface,
          borderRadius: BorderRadius.circular(22),
          border: Border.all(
            color: selected ? C.accent.withValues(alpha: 0.45) : Theme.of(context).dividerColor,
            width: selected ? 1.4 : 1,
          ),
          boxShadow: selected ? sh(6, 16, .08) : sh(4, 12, .03),
        ),
        child: Row(
          children: [
            AnimatedContainer(
              duration: const Duration(milliseconds: 220),
              width: 48,
              height: 48,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                color: selected ? C.green : const Color(0xFFF2F5EE),
                borderRadius: BorderRadius.circular(14),
              ),
              child: Text(
                lang.$1,
                style: TextStyle(
                  fontFamily: 'Inter',
                  fontSize: 20,
                  fontWeight: FontWeight.w700,
                  color: selected ? Colors.white : C.green,
                ),
              ),
            ),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    lang.$2,
                    style: TextStyle(
                      fontFamily: 'Inter',
                      fontSize: 16.5,
                      fontWeight: FontWeight.w700,
                      color: cs.onSurface,
                    ),
                  ),
                  Text(
                    lang.$3,
                    style: TextStyle(
                      fontFamily: 'Inter',
                      fontSize: 12,
                      color: cs.onSurfaceVariant,
                    ),
                  ),
                ],
              ),
            ),
            AnimatedScale(
              scale: selected ? 1.0 : 0.0,
              duration: const Duration(milliseconds: 200),
              curve: Curves.easeOutBack,
              child: Container(
                width: 26,
                height: 26,
                decoration: const BoxDecoration(color: C.green, shape: BoxShape.circle),
                child: const Icon(LucideIcons.check, size: 15, color: Colors.white),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _SettingsHeader extends StatelessWidget {
  const _SettingsHeader({required this.title, this.subtitle});

  final String title;
  final String? subtitle;

  @override
  Widget build(BuildContext context) {
    final topPad = MediaQuery.of(context).padding.top;

    return ClipRRect(
      borderRadius: const BorderRadius.vertical(bottom: Radius.circular(32)),
      child: Container(
        width: double.infinity,
        decoration: const BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [Color(0xFF063A2A), Color(0xFF135837), Color(0xFF1F7945)],
            stops: [0.0, 0.52, 1.0],
          ),
        ),
        child: Stack(
          children: [
            Positioned(
              right: -30,
              top: -30,
              child: Container(
                width: 140,
                height: 140,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  gradient: RadialGradient(
                    colors: [C.lime.withValues(alpha: 0.18), C.lime.withValues(alpha: 0.0)],
                  ),
                ),
              ),
            ),
            Positioned(
              right: 15,
              top: 18,
              width: 90,
              height: 120,
              child: Transform.rotate(
                angle: 25 * math.pi / 180,
                child: Container(
                  decoration: BoxDecoration(
                    color: const Color(0x2878B43C),
                    borderRadius: BorderRadius.circular(65),
                  ),
                ),
              ),
            ),
            Padding(
              padding: EdgeInsets.fromLTRB(20, topPad + 14, 20, 22),
              child: Row(
                children: [
                  BouncyTap(
                    onTap: () => Navigator.of(context).maybePop(),
                    child: Container(
                      width: 42,
                      height: 42,
                      decoration: BoxDecoration(
                        color: Colors.white.withValues(alpha: 0.14),
                        shape: BoxShape.circle,
                        border: Border.all(color: Colors.white.withValues(alpha: 0.2)),
                      ),
                      child: const Icon(
                        LucideIcons.arrowLeft,
                        size: 19,
                        color: Colors.white,
                      ),
                    ),
                  ),
                  const SizedBox(width: 14),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          title,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            fontFamily: 'Inter',
                            fontSize: 20,
                            fontWeight: FontWeight.w700,
                            color: Colors.white,
                          ),
                        ),
                        if (subtitle != null) ...[
                          const SizedBox(height: 2),
                          Text(
                            subtitle!,
                            style: const TextStyle(
                              fontFamily: 'Inter',
                              fontSize: 12,
                              color: Color(0xFFDFEEE0),
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _SectionLabel extends StatelessWidget {
  const _SectionLabel(this.text);

  final String text;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(left: 4),
      child: Text(
        text,
        style: const TextStyle(
          fontFamily: 'Inter',
          fontSize: 11,
          fontWeight: FontWeight.w700,
          color: C.accent,
          letterSpacing: 1.2,
          height: 15.4 / 11,
        ),
      ),
    );
  }
}

class _SettingRow {
  const _SettingRow({
    required this.icon,
    required this.title,
    this.sub,
    required this.right,
    this.onTap,
  });

  final IconData icon;
  final String title;
  final String? sub;
  final Widget right;
  final VoidCallback? onTap;
}

class _SettingsCard extends StatelessWidget {
  const _SettingsCard({required this.rows});

  final List<_SettingRow> rows;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;

    return Container(
      decoration: BoxDecoration(
        color: cs.surface,
        borderRadius: BorderRadius.circular(24),
        border: Border.all(color: Theme.of(context).dividerColor),
        boxShadow: sh(8, 20, .04),
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(24),
        child: Material(
          color: Colors.transparent,
          child: Column(
            children: [
              for (var i = 0; i < rows.length; i++) ...[
                if (i > 0)
                  const Divider(
                    height: 1,
                    thickness: 1,
                    indent: 16,
                    endIndent: 16,
                    color: C.tint5,
                  ),
                InkWell(
                  onTap: rows[i].onTap,
                  child: Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 16,
                      vertical: 13,
                    ),
                    child: Row(
                      children: [
                        Container(
                          width: 38,
                          height: 38,
                          decoration: BoxDecoration(
                            color: const Color(0xFFEEF5DB),
                            borderRadius: BorderRadius.circular(12),
                            border: Border.all(color: const Color(0xFFD9E8BE)),
                          ),
                          child: Text(
                            _langs[i].$1,
                            style: TextStyle(
                              fontFamily: 'Inter',
                              fontSize: 20,
                              fontWeight: FontWeight.w700,
                              color: _sel == _langs[i].$4 ? Colors.white : C.green,
                            ),
                          ),
                        ),
                        const SizedBox(width: 14),
                        Expanded(
                          child: Column(
                            mainAxisAlignment: MainAxisAlignment.center,
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(_langs[i].$2,
                                  style: const TextStyle(fontFamily: 'Inter', fontSize: 17, fontWeight: FontWeight.w700, color: C.ink)),
                              Text(_langs[i].$3,
                                  style: const TextStyle(fontFamily: 'Inter', fontSize: 12, color: C.muted)),
                            ],
                          ),
                        ),
                        if (_sel == _langs[i].$4) const Icon(LucideIcons.check, size: 16, color: C.green),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          DBox(x: 20, y: 663, w: 372, h: 65, r: 22, bg: const Color(0xFFEEF5DB), border: Border.all(color: const Color(0xFFDDEBC3))),
          const DTxt('Voice navigation in same language', x: 36, y: 677, s: 14, wt: FontWeight.w700, lh: 20),
          const DTxt('Turn-by-turn directions', x: 36, y: 698, s: 12, lh: 16.8),
          ToggleSwitch(x: 325, y: 681, on: _voice, onColor: C.green, onChanged: (v) => setState(() => _voice = v)),
          Btn(y: 839, label: _busy ? 'SAVINGΓÇª' : 'APPLY', onTap: _busy ? null : _apply),
        ],
      ),
    );
  }
}
