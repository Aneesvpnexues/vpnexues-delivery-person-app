import 'package:flutter/material.dart' hide Text;
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../core/api_client.dart';
import '../core/format.dart';
import '../state/app_state.dart';
import '../ui/design.dart';
import 'zone_screen.dart';
import '../i18n/tr_text.dart';

class SettingsScreen extends StatefulWidget {
  const SettingsScreen({super.key, required this.state});

  final AppState state;

  @override
  State<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends State<SettingsScreen> {
  Map<String, dynamic>? _s;
  bool _loading = true;
  final Set<String> _savingKeys = {};

  @override
  void initState() {
    super.initState();
    _load();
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
      showToast(
        context,
        e is ApiException ? e.message : 'Could not load settings',
      );
    }
  }

  bool _b(String key) => asBool(_s?[key]);

  Future<void> _update(String key, dynamic value) async {
    if (!_savingKeys.add(key)) return;
    final previous = _s?[key];
    final session = widget.state.sessionRevision;
    setState(() => _s = {...?_s, key: value});
    try {
      await widget.state.saveSettings({key: value});
    } catch (e) {
      if (!mounted || session != widget.state.sessionRevision) return;
      setState(() => _s = {...?_s, key: previous});
      showToast(
        context,
        e is ApiException ? e.message : 'Could not save that setting',
      );
    } finally {
      _savingKeys.remove(key);
    }
  }

  @override
  Widget build(BuildContext context) {
    final me = widget.state.partner ?? {};
    final city = asString(nestedMap(me['city'])['name']);
    final hub = asString(nestedMap(me['hub'])['name'], 'No hub');
    final km = asInt(me['deliveryRadiusKm'], 5);
    final navApp = asString(_s?['navigationApp'], 'google_maps');
    final lang = widget.state.locale.languageCode;

    Widget toggle(String key, String label) => ToggleSwitch(
      on: _b(key),
      onColor: C.green,
      semanticLabel: label,
      onChanged: (v) => _update(key, v),
    );

    return DesignCanvas(
      child: Stack(
        children: [
          const Backdrop(),
          const BackBar(title: 'Settings'),

          const DTxt(
            'DELIVERIES',
            x: 20,
            y: 100,
            s: 11,
            wt: FontWeight.w700,
            lh: 15.4,
            c: C.accent,
            ls: 1.2,
          ),
          DBox(
            x: 20,
            y: 125,
            w: 372,
            h: 180,
            r: 24,
            bg: Theme.of(context).brightness == Brightness.dark
                ? Theme.of(context).colorScheme.surface
                : Colors.white,
            border: Border.all(
              color: Theme.of(context).brightness == Brightness.dark
                  ? Theme.of(context).colorScheme.outline
                  : C.line,
            ),
            shadow: Theme.of(context).brightness == Brightness.dark
                ? const []
                : sh(8, 20, .04),
          ),
          _row(
            0,
            icon: LucideIcons.zap,
            title: 'Auto-accept nearby orders',
            sub: 'Within 2 km of your location',
            right: toggle('autoAcceptNearby', 'Auto-accept nearby orders'),
          ),
          _row(
            1,
            icon: LucideIcons.mapPin,
            title: 'City, hub & delivery radius',
            sub: '$city · $hub · $km km',
            right: const Icon(
              LucideIcons.chevronRight,
              size: 16,
              color: Color(0xFF8A988F),
            ),
            onTap: () async {
              await Navigator.of(context).push(
                MaterialPageRoute(
                  builder: (_) => ZoneScreen(state: widget.state),
                ),
              );
              if (mounted) setState(() {});
            },
          ),
          _row(
            2,
            icon: LucideIcons.navigation,
            title: 'Navigation',
            sub: navApp == 'in_app'
                ? 'In-app maps'
                : 'Google Maps · turn-by-turn',
            right: ToggleSwitch(
              on: navApp != 'in_app',
              onColor: C.green,
              semanticLabel: 'Use Google Maps navigation',
              onChanged: (v) =>
                  _update('navigationApp', v ? 'google_maps' : 'in_app'),
            ),
          ),

          const DTxt(
            'ALERTS',
            x: 20,
            y: 317,
            s: 11,
            wt: FontWeight.w700,
            lh: 15.4,
            c: C.accent,
            ls: 1.2,
          ),
          DBox(
            x: 20,
            y: 342,
            w: 372,
            h: 169,
            r: 24,
            bg: Theme.of(context).brightness == Brightness.dark
                ? Theme.of(context).colorScheme.surface
                : Colors.white,
            border: Border.all(
              color: Theme.of(context).brightness == Brightness.dark
                  ? Theme.of(context).colorScheme.outline
                  : C.line,
            ),
            shadow: Theme.of(context).brightness == Brightness.dark
                ? const []
                : sh(8, 20, .04),
          ),
          _row(
            0,
            base: 342,
            h: 56.3,
            icon: LucideIcons.volume1,
            title: 'New order sound',
            sub: 'Plays even on silent',
            right: toggle('newOrderSound', 'New order sound'),
          ),
          _row(
            1,
            base: 342,
            h: 56.3,
            icon: LucideIcons.wallet,
            title: 'Payout & bonus alerts',
            right: toggle('payoutAlerts', 'Payout and bonus alerts'),
          ),
          _row(
            2,
            base: 342,
            h: 56.3,
            icon: LucideIcons.star,
            title: 'Offers & campaigns',
            right: toggle('offersCampaigns', 'Offers and campaigns'),
          ),

          const DTxt(
            'APP',
            x: 20,
            y: 523,
            s: 11,
            wt: FontWeight.w700,
            lh: 15.4,
            c: C.accent,
            ls: 1.2,
          ),
          DBox(
            x: 20,
            y: 549,
            w: 372,
            h: 168,
            r: 24,
            bg: Theme.of(context).brightness == Brightness.dark
                ? Theme.of(context).colorScheme.surface
                : Colors.white,
            border: Border.all(
              color: Theme.of(context).brightness == Brightness.dark
                  ? Theme.of(context).colorScheme.outline
                  : C.line,
            ),
            shadow: Theme.of(context).brightness == Brightness.dark
                ? const []
                : sh(8, 20, .04),
          ),
          _row(
            0,
            base: 549,
            h: 56,
            icon: LucideIcons.globe,
            title: 'Language',
            right: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  langLabel(lang),
                  style: const TextStyle(
                    fontFamily: 'Inter',
                    fontSize: 13,
                    fontWeight: FontWeight.w700,
                    color: C.muted,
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
            onTap: () => Navigator.of(context).push(
              MaterialPageRoute(
                builder: (_) => LanguageScreen(state: widget.state),
              ),
            ),
          ),
          _row(
            1,
            base: 549,
            h: 56,
            icon: LucideIcons.moon,
            title: 'Dark mode for night shifts',
            right: toggle('darkModeAtNight', 'Dark mode for night shifts'),
          ),
          _row(
            2,
            base: 549,
            h: 56,
            icon: LucideIcons.activity,
            title: 'Data saver',
            sub: 'Lighter maps on 3G / weak signal',
            right: toggle('dataSaver', 'Data saver'),
          ),

          const DTxt(
            'SECURITY',
            x: 20,
            y: 728,
            s: 11,
            wt: FontWeight.w700,
            lh: 15.4,
            c: C.accent,
            ls: 1.2,
          ),
          DBox(
            x: 20,
            y: 754,
            w: 372,
            h: 126,
            r: 24,
            bg: Theme.of(context).brightness == Brightness.dark
                ? Theme.of(context).colorScheme.surface
                : Colors.white,
            border: Border.all(
              color: Theme.of(context).brightness == Brightness.dark
                  ? Theme.of(context).colorScheme.outline
                  : C.line,
            ),
            shadow: Theme.of(context).brightness == Brightness.dark
                ? const []
                : sh(8, 20, .04),
          ),
          _row(
            0,
            base: 754,
            h: 63,
            icon: LucideIcons.shield,
            title: 'Fingerprint unlock',
            right: toggle('fingerprintUnlock', 'Fingerprint unlock'),
          ),
          _row(
            1,
            base: 754,
            h: 63,
            icon: LucideIcons.shieldCheck,
            title: 'Phone verification',
            sub: 'Your partner account uses a verified mobile number',
            right: const Icon(LucideIcons.check, size: 18, color: C.green),
          ),

          if (_loading)
            const DTxt(
              'Loading settings…',
              x: 80,
              y: 78,
              s: 11,
              lh: 15,
              c: C.muted,
            ),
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
                  Text(
                    title,
                    style: const TextStyle(
                      fontFamily: 'Inter',
                      fontSize: 14.5,
                      fontWeight: FontWeight.w700,
                      color: C.ink,
                    ),
                  ),
                  if (sub != null)
                    Padding(
                      padding: const EdgeInsets.only(top: 2),
                      child: Text(
                        sub,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontFamily: 'Inter',
                          fontSize: 12,
                          color: C.muted,
                        ),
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
    ('Aa', 'English', 'English', 'en', false),
    ('த', 'தமிழ்', 'Tamil', 'ta', false),
    ('हि', 'हिन्दी', 'Hindi', 'hi', false),
    ('മ', 'മലയാളം', 'Malayalam', 'ml', false),
    ('తె', 'తెలుగు', 'Telugu · coming soon', 'te', true),
    ('ಕ', 'ಕನ್ನಡ', 'Kannada · coming soon', 'kn', true),
  ];

  String _sel = 'en';
  bool _voice = true;
  bool _voiceTouched = false;
  bool _voiceReady = false;
  bool _voiceLoadFailed = false;
  int _voiceLoadGeneration = 0;
  late int _session;
  bool _waitingForSession = false;
  late String _initialLanguage;
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    _session = widget.state.sessionRevision;
    widget.state.addListener(_onSessionChanged);
    _sel = widget.state.locale.languageCode;
    _initialLanguage = _sel;
    final savedVoice =
        widget.state.settings['voiceNavigation'] ??
        widget.state.settings['voice_navigation'];
    if (savedVoice is bool) {
      _voice = savedVoice;
    }
    _load();
  }

  void _onSessionChanged() {
    if (!mounted) return;
    if (_session == widget.state.sessionRevision) {
      if (_waitingForSession && widget.state.loggedIn) {
        _waitingForSession = false;
        _load();
      }
      return;
    }
    _session = widget.state.sessionRevision;
    _voiceLoadGeneration++;
    _waitingForSession = !widget.state.loggedIn;
    setState(() {
      _voiceReady = false;
      _voiceLoadFailed = true;
      _voiceTouched = false;
      _busy = false;
      _sel = widget.state.locale.languageCode;
      _initialLanguage = _sel;
    });
    if (widget.state.loggedIn) _load();
  }

  @override
  void dispose() {
    widget.state.removeListener(_onSessionChanged);
    super.dispose();
  }

  Future<void> _load() async {
    if (_waitingForSession) return;
    final generation = ++_voiceLoadGeneration;
    final session = widget.state.sessionRevision;
    final revision = widget.state.settingsRevision;
    if (mounted) setState(() { _voiceReady = false; _voiceLoadFailed = false; });
    try {
      final res = await widget.state.api.get('/v1/me/settings');
      if (!mounted || generation != _voiceLoadGeneration ||
          session != widget.state.sessionRevision) {
        return;
      }
      // Another settings write completed while this read was in flight.
      // Fetch again instead of leaving the switch at its cached default.
      if (revision != widget.state.settingsRevision) {
        _load();
        return;
      }
      final m = res is Map
          ? Map<String, dynamic>.from(res)
          : <String, dynamic>{};
      final key = m.containsKey('voiceNavigation')
          ? 'voiceNavigation'
          : m.containsKey('voice_navigation')
          ? 'voice_navigation'
          : null;
      if (key == null || m[key] is! bool) {
        throw const FormatException('Voice setting missing from response');
      }
      if (!_voiceTouched && !_busy) {
        setState(() {
          _voice = asBool(m[key]);
          _voiceReady = true;
        });
        if (widget.state.settings['voiceNavigation'] != _voice) {
          await widget.state.updateLocalSettings({'voiceNavigation': _voice});
        }
      }
    } catch (_) {
      if (mounted && generation == _voiceLoadGeneration &&
          session == widget.state.sessionRevision) {
        setState(() { _voiceReady = false; _voiceLoadFailed = true; });
      }
    }
  }

  Future<void> _apply() async {
    if (_busy || !_voiceReady || _session != widget.state.sessionRevision) return;
    final state = widget.state;
    final session = state.sessionRevision;
    final language = _sel;
    final voice = _voice;
    setState(() => _busy = true);
    try {
      final failures = <String>[];
      Future<void> saveLanguage() async {
        try {
          await state.saveLanguage(language);
          if (session != state.sessionRevision) return;
          _initialLanguage = language;
        } catch (_) {
          failures.add('Language');
        }
      }
      Future<void> saveVoice() async {
        try {
          await state.saveSettings({'voiceNavigation': voice});
          if (session != state.sessionRevision) return;
          _voiceTouched = false;
        } on ApiException catch (e) {
          failures.add(e.code == 'SETTINGS_NOT_CONFIRMED'
              ? 'Voice navigation could not be confirmed'
              : 'Voice navigation could not be saved');
        } catch (_) {
          failures.add('Voice navigation could not be saved');
        }
      }
      await Future.wait([
        if (language != _initialLanguage) saveLanguage(),
        if (_voiceTouched) saveVoice(),
      ]);
      if (session != state.sessionRevision) return;
      if (!mounted) return;
      if (failures.isNotEmpty) {
        final messages = failures.map((f) =>
            f == 'Language' ? 'Language could not be saved' : f);
        showToast(context, '${messages.join('. ')}. Please retry.');
        return;
      }
      showToast(context, 'Language set to ${langLabel(_sel)}');
      Navigator.of(context).maybePop();
    } catch (e) {
      if (mounted) {
        showToast(
          context,
          e is ApiException ? e.message : 'Could not change the language',
        );
      }
    } finally {
      if (mounted && session == state.sessionRevision) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return DesignCanvas(
      child: Stack(
        children: [
          const Backdrop(),
          const BackBar(title: 'App language'),
          const DTxt(
            'Choose the language for menus, alerts and voice navigation.',
            x: 20,
            y: 104,
            w: 350,
            s: 13.5,
            lh: 19,
            c: C.muted,
          ),
          for (var i = 0; i < _langs.length; i++)
            Positioned(
              left: 20,
              top: 154 + i * 85,
              width: 372,
              height: 73,
              child: GestureDetector(
                behavior: HitTestBehavior.opaque,
                onTap: (_busy || _langs[i].$5)
                    ? null
                    : () => setState(() => _sel = _langs[i].$4),
                child: Opacity(
                  opacity: _langs[i].$5 ? .5 : 1,
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 15),
                    decoration: BoxDecoration(
                      color: _sel == _langs[i].$4
                          ? (Theme.of(context).brightness == Brightness.dark
                              ? Theme.of(context).colorScheme.surfaceContainerHighest
                              : const Color(0xFFE6F2D6))
                          : (Theme.of(context).brightness == Brightness.dark
                              ? Theme.of(context).colorScheme.surface
                              : Colors.white),
                      borderRadius: BorderRadius.circular(22),
                      border: Border.all(
                        color: _sel == _langs[i].$4
                            ? (Theme.of(context).brightness == Brightness.dark
                                ? Theme.of(context).colorScheme.primary
                                : const Color(0xFFD3E6BD))
                            : (Theme.of(context).brightness == Brightness.dark
                                ? Theme.of(context).colorScheme.outline
                                : C.line),
                      ),
                    ),
                    child: Row(
                      children: [
                        Container(
                          width: 48,
                          height: 48,
                          alignment: Alignment.center,
                          decoration: BoxDecoration(
                            color: _sel == _langs[i].$4
                                ? C.green
                                : const Color(0xFFEEF5DB),
                            borderRadius: BorderRadius.circular(14),
                          ),
                          child: Text(
                            _langs[i].$1,
                            style: TextStyle(
                              fontFamily: 'Inter',
                              fontSize: 20,
                              fontWeight: FontWeight.w700,
                              color: _sel == _langs[i].$4
                                  ? Colors.white
                                  : C.green,
                            ),
                          ),
                        ),
                        const SizedBox(width: 14),
                        Expanded(
                          child: Column(
                            mainAxisAlignment: MainAxisAlignment.center,
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                _langs[i].$2,
                                style: TextStyle(
                                  fontFamily: 'Inter',
                                  fontSize: 17,
                                  fontWeight: FontWeight.w700,
                                  color: Theme.of(context).brightness == Brightness.dark
                                      ? Theme.of(context).colorScheme.onSurface
                                      : C.ink,
                                ),
                              ),
                              Text(
                                _langs[i].$3,
                                style: TextStyle(
                                  fontFamily: 'Inter',
                                  fontSize: 12,
                                  color: Theme.of(context).brightness == Brightness.dark
                                      ? Theme.of(context).colorScheme.onSurfaceVariant
                                      : C.muted,
                                ),
                              ),
                            ],
                          ),
                        ),
                        if (_sel == _langs[i].$4)
                          const Icon(
                            LucideIcons.check,
                            size: 16,
                            color: C.green,
                          ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          DBox(
            x: 20,
            y: 663,
            w: 372,
            h: 65,
            r: 22,
            bg: const Color(0xFFEEF5DB),
            border: Border.all(color: const Color(0xFFDDEBC3)),
          ),
          const DTxt(
            'Voice navigation in same language',
            x: 36,
            y: 677,
            s: 14,
            wt: FontWeight.w700,
            lh: 20,
          ),
          DTxt(_voiceLoadFailed ? 'Could not load saved setting' : 'Turn-by-turn directions',
              x: 36, y: 698, w: 245, s: 12, lh: 16.8),
          if (_voiceReady)
            ToggleSwitch(
              x: 325,
              y: 681,
              on: _voice,
              onColor: C.green,
              semanticLabel: 'Voice navigation in same language',
              onChanged: (_) {
                if (_busy) return;
                setState(() { _voice = !_voice; _voiceTouched = true; });
              },
            )
          else if (_voiceLoadFailed)
            Positioned(
              left: 285, top: 675, width: 96, height: 40,
              child: TextButton(onPressed: _load, child: const Text('Retry')),
            )
          else
            const DTxt('Loading…', x: 300, y: 687, s: 12, c: C.muted),
          Btn(
            y: 839,
            label: _busy ? 'SAVING…' : 'APPLY',
            onTap: _busy || !_voiceReady ? null : _apply,
          ),
        ],
      ),
    );
  }
}
