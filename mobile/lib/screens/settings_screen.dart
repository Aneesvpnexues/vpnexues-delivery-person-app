import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../core/api_client.dart';
import '../core/format.dart';
import '../core/labels.dart';
import '../l10n/generated/app_localizations.dart';
import '../state/app_state.dart';
import '../ui/design.dart';
import 'reset_password_screen.dart';
import 'zone_screen.dart';
import 'about_screen.dart';

class SettingsScreen extends StatefulWidget {
  const SettingsScreen({super.key, required this.state});

  final AppState state;

  @override
  State<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends State<SettingsScreen> {
  Map<String, dynamic>? _s;
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    // Refresh the "city · hub · radius" row when the zone screen saves a new
    // radius and calls loadMe() while this screen is still on the stack.
    widget.state.addListener(_onStateChanged);
    _load();
  }

  void _onStateChanged() {
    if (mounted) setState(() {});
  }

  @override
  void dispose() {
    widget.state.removeListener(_onStateChanged);
    super.dispose();
  }

  Future<void> _load() async {
    // Show the cached values immediately so a slow or offline request never
    // makes every toggle look reset.
    final cached = Map<String, dynamic>.from(widget.state.settings);
    if (cached.isNotEmpty) {
      setState(() {
        _s = cached;
        _loading = false;
      });
    }

    // Test/local mode: read settings locally without calling the backend.
    if (widget.state.isLocalizationTestMode ||
        widget.state.api.isLocalSession) {
      setState(() {
        _s = cached;
        _loading = false;
      });
      return;
    }

    // Normal mode: load settings from the backend.
    try {
      final res = await widget.state.api.get('/v1/me/settings');

      if (!mounted) return;

      final remote = res is Map
          ? Map<String, dynamic>.from(res)
          : <String, dynamic>{};

      // Keep locally saved choices when the server has no value for a key.
      final merged = {...cached, ...remote};
      widget.state.updateLocalSettings(merged);

      setState(() {
        _s = merged;
        _loading = false;
      });
    } catch (e) {
      if (!mounted) return;

      setState(() => _loading = false);

      // The cached values stay on screen; only warn when there is nothing
      // to fall back to.
      if (cached.isEmpty) {
        showToast(
          context,
          e is ApiException
              ? e.message
              : AppLocalizations.of(context).errLoadSettings,
        );
      }
    }
  }

  bool _b(String key) => asBool(_s?[key]);

  Future<void> _update(String key, dynamic value) async {
    final next = {...?_s, key: value};

    // Apply and persist the choice immediately. This is what keeps the
    // toggle correct after navigating back, even before the API responds.
    setState(() => _s = next);
    widget.state.updateLocalSettings({key: value});

    // Test/local mode: update only local settings.
    if (widget.state.isLocalizationTestMode ||
        widget.state.api.isLocalSession) {
      return;
    }

    // Normal mode: save to backend.
    try {
      final saved = await widget.state.api.patch(
        '/v1/me/settings',
        body: {key: value},
      );

      if (saved is Map) {
        final remote = Map<String, dynamic>.from(saved);
        if (remote.isNotEmpty) {
          widget.state.updateLocalSettings(remote);
          if (mounted) {
            setState(() => _s = {...next, ...remote});
          }
        }
      }
    } catch (e) {
      if (!mounted) return;

      // Keep the local choice so the UI does not snap back while offline;
      // the next successful load/save reconciles it with the server.
      showToast(
        context,
        e is ApiException
            ? e.message
            : AppLocalizations.of(context).errSaveSetting,
      );
    }
  }

  Future<void> _editApiBaseUrl() async {
    final controller = TextEditingController(
      text: widget.state.api.effectiveBaseUrl,
    );
    await showDialog(
      context: context,
      builder: (_) => AlertDialog(
        title: Text(AppLocalizations.of(context).apiBaseUrlTitle),
        content: TextField(
          controller: controller,
          autofocus: true,
          decoration: InputDecoration(
            hintText: AppLocalizations.of(context).apiBaseHint,
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(),
            child: Text(AppLocalizations.of(context).cancel),
          ),
          TextButton(
            onPressed: () {
              final url = controller.text.trim();
              if (url.isNotEmpty) {
                widget.state.api.setBaseUrlOverride(url);
                if (mounted) setState(() {});
              }
              Navigator.of(context).pop();
            },
            child: Text(AppLocalizations.of(context).save),
          ),
        ],
      ),
    );
    if (mounted) setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final me = widget.state.partner ?? {};

    final city = me['city'] is Map ? asString((me['city'] as Map)['name']) : '';

    final hub = me['hub'] is Map
        ? asString((me['hub'] as Map)['name'], l.noHub)
        : l.noHub;

    final km = asInt(me['deliveryRadiusKm'], 5);

    final navApp = asString(_s?['navigationApp'], 'google_maps');

    // The backend stores the selected language in the partners table.
    // Therefore, use the partner profile as the source of truth.
    final lang = asString(
      me['language'],
      asString(widget.state.settings['language'], 'en'),
    );

    Widget toggle(String key) {
      return ToggleSwitch(
        on: _b(key),
        onColor: C.green,
        onChanged: (v) => _update(key, v),
      );
    }

    return DesignCanvas(
      child: SingleChildScrollView(
        physics: const BouncingScrollPhysics(),
        child: SizedBox(
          width: 412,
          height: 1480,
          child: Stack(
            children: [
              const Backdrop(),

              BackBar(title: l.settingsTitle),

              DTxt(
                l.secDeliveries,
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
                h: 288,
                r: 24,
                bg: Theme.of(context).colorScheme.surface,
                border: Border.all(color: Theme.of(context).dividerColor),
                shadow: sh(8, 20, .04),
              ),

              _row(
                0,
                icon: LucideIcons.zap,
                title: l.autoAcceptTitle,
                sub: l.autoAcceptSub,
                right: toggle('autoAcceptNearby'),
              ),

              _row(
                1,
                icon: LucideIcons.mapPin,
                title: l.zoneTitle,
                sub: l.zoneRowSub(city, hub, km),
                right: const Icon(
                  LucideIcons.chevronRight,
                  size: 16,
                  color: Color(0xFF8A988F),
                ),
                onTap: () {
                  Navigator.of(context).push(
                    MaterialPageRoute(
                      builder: (_) => ZoneScreen(state: widget.state),
                    ),
                  );
                },
              ),

              _row(
                2,
                icon: LucideIcons.navigation,
                title: l.navTitle,
                sub: navApp == 'in_app' ? l.navInApp : l.navGoogleMaps,
                right: ToggleSwitch(
                  on: navApp != 'in_app',
                  onColor: C.green,
                  onChanged: (v) {
                    _update('navigationApp', v ? 'google_maps' : 'in_app');
                  },
                ),
              ),

              DTxt(
                l.secAlerts,
                x: 20,
                y: 425,
                s: 11,
                wt: FontWeight.w700,
                lh: 15.4,
                c: C.accent,
                ls: 1.2,
              ),

              DBox(
                x: 20,
                y: 450,
                w: 372,
                h: 288,
                r: 24,
                bg: Theme.of(context).colorScheme.surface,
                border: Border.all(color: Theme.of(context).dividerColor),
                shadow: sh(8, 20, .04),
              ),

              _row(
                0,
                base: 450,
                h: 96,
                icon: LucideIcons.volume1,
                title: l.newOrderSoundTitle,
                sub: l.newOrderSoundSub,
                right: toggle('newOrderSound'),
              ),

              _row(
                1,
                base: 450,
                h: 96,
                icon: LucideIcons.wallet,
                title: l.payoutAlertsTitle,
                right: toggle('payoutAlerts'),
              ),

              _row(
                2,
                base: 450,
                h: 96,
                icon: LucideIcons.star,
                title: l.offersTitle,
                right: toggle('offersCampaigns'),
              ),

              DTxt(
                l.secApp,
                x: 20,
                y: 750,
                s: 11,
                wt: FontWeight.w700,
                lh: 15.4,
                c: C.accent,
                ls: 1.2,
              ),

              DBox(
                x: 20,
                y: 775,
                w: 372,
                h: 288,
                r: 24,
                bg: Theme.of(context).colorScheme.surface,
                border: Border.all(color: Theme.of(context).dividerColor),
                shadow: sh(8, 20, .04),
              ),

              _row(
                0,
                base: 775,
                h: 96,
                icon: LucideIcons.globe,
                title: l.languageTitle,
                right: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      langText(l, lang),
                      style: TextStyle(
                        fontFamily: 'Inter',
                        fontSize: 13,
                        fontWeight: FontWeight.w700,
                        color: Theme.of(context).colorScheme.onSurfaceVariant,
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
                onTap: () {
                  Navigator.of(context).push(
                    MaterialPageRoute(
                      builder: (_) => LanguageScreen(state: widget.state),
                    ),
                  );
                },
              ),

              _row(
                1,
                base: 775,
                h: 96,
                icon: LucideIcons.moon,
                title: l.darkModeTitle,
                right: toggle('darkModeAtNight'),
              ),

              _row(
                2,
                base: 775,
                h: 96,
                icon: LucideIcons.activity,
                title: l.dataSaverTitle,
                sub: l.dataSaverSub,
                right: toggle('dataSaver'),
              ),

              DTxt(
                l.secSecurity,
                x: 20,
                y: 1075,
                s: 11,
                wt: FontWeight.w700,
                lh: 15.4,
                c: C.accent,
                ls: 1.2,
              ),

              DBox(
                x: 20,
                y: 1100,
                w: 372,
                h: 192,
                r: 24,
                bg: Theme.of(context).colorScheme.surface,
                border: Border.all(color: Theme.of(context).dividerColor),
                shadow: sh(8, 20, .04),
              ),

              _row(
                0,
                base: 1100,
                h: 96,
                icon: LucideIcons.lock,
                title: l.changePasswordTitle,
                right: const Icon(
                  LucideIcons.chevronRight,
                  size: 16,
                  color: Color(0xFF8A988F),
                ),
                onTap: () {
                  Navigator.of(context).push(
                    MaterialPageRoute(
                      builder: (_) => ResetPasswordScreen(state: widget.state),
                    ),
                  );
                },
              ),

              _row(
                1,
                base: 1100,
                h: 96,
                icon: LucideIcons.shield,
                title: l.fingerprintTitle,
                right: toggle('fingerprintUnlock'),
              ),

              // About VP Nexues is placed below the Security card.
              DTxt(
                l.aboutApp,
                x: 20,
                y: 1415,
                w: 372,
                s: 14,
                wt: FontWeight.w700,
                lh: 20,
                c: C.green,
                align: TextAlign.center,
                onTap: () {
                  Navigator.of(context).push(
                    MaterialPageRoute(
                      builder: (_) => AboutScreen(state: widget.state),
                    ),
                  );
                },
              ),

              DBox(
                x: 20,
                y: 1304,
                w: 372,
                h: 96,
                r: 24,
                bg: Theme.of(context).colorScheme.surface,
                border: Border.all(color: Theme.of(context).dividerColor),
                shadow: sh(8, 20, .04),
              ),

              _row(
                0,
                base: 1304,
                h: 96,
                icon: LucideIcons.globe,
                title: l.apiServer,
                sub: widget.state.api.effectiveBaseUrl,
                right: const Icon(
                  LucideIcons.chevronRight,
                  size: 16,
                  color: Color(0xFF8A988F),
                ),
                onTap: () => _editApiBaseUrl(),
              ),

              if (_loading)
                DTxt(
                  l.loadingSettings,
                  x: 80,
                  y: 78,
                  s: 11,
                  lh: 15,
                  c: C.muted,
                ),
            ],
          ),
        ),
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
    double h = 96,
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
          crossAxisAlignment: CrossAxisAlignment.center,
          children: [
            SizedBox(
              width: 32,
              height: 32,
              child: Center(
                child: Icon(
                  icon,
                  size: 16,
                  color: Theme.of(context).colorScheme.primary,
                ),
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: 3),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  mainAxisAlignment: MainAxisAlignment.center,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      softWrap: true,
                      maxLines: 2,
                      style: TextStyle(
                        fontFamily: 'Inter',
                        fontSize: 13.5,
                        height: 1.3,
                        fontWeight: FontWeight.w700,
                        color: Theme.of(context).colorScheme.onSurface,
                      ),
                    ),
                    if (sub != null) ...[
                      const SizedBox(height: 2),
                      Text(
                        sub,
                        maxLines: 2,
                        style: TextStyle(
                          fontFamily: 'Inter',
                          fontSize: 11,
                          height: 1.3,
                          color: Theme.of(context).colorScheme.onSurfaceVariant,
                        ),
                      ),
                    ],
                  ],
                ),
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
  // Keep this list aligned with the backend app_language enum.
  // Supported languages: en, ta, hi, ml, te, kn.
  static const _langs = [
    ('Aa', 'English', 'Default', 'en', false),
    ('த', 'தமிழ்', 'Tamil', 'ta', false),
    ('हि', 'हिन्दी', 'Hindi', 'hi', false),
    ('മ', 'മലയാളം', 'Malayalam', 'ml', false),
    ('తె', 'తెలుగు', 'Telugu', 'te', false),
    ('ಕ', 'ಕನ್ನಡ', 'Kannada', 'kn', false),
  ];

  String _sel = 'en';
  bool _voice = true;
  bool _busy = false;

  @override
  void initState() {
    super.initState();

    // The selected language is stored on the partner profile.
    _sel = asString(
      widget.state.isLocalizationTestMode
          ? widget.state.settings['language']
          : widget.state.partner?['language'],
      asString(widget.state.settings['language'], 'en'),
    );

    // Guard against an old/unsupported value being returned by local state.
    if (!_langs.any((language) => language.$4 == _sel)) {
      _sel = 'en';
    }

    _voice = asBool(widget.state.settings['voiceNavigation'] ?? true);

    _load();
  }

  Future<void> _load() async {
    // Test mode: do not send API requests.
    if (widget.state.isLocalizationTestMode) {
      if (!mounted) return;

      setState(() {
        _voice = asBool(widget.state.settings['voiceNavigation'] ?? true);
      });

      return;
    }

    // Normal mode: get voice navigation preference from backend.
    try {
      final res = await widget.state.api.get('/v1/me/settings');

      if (!mounted) return;

      final m = res is Map
          ? Map<String, dynamic>.from(res)
          : <String, dynamic>{};

      if (m.containsKey('voiceNavigation')) {
        setState(() {
          _voice = asBool(m['voiceNavigation']);
        });
      }
    } catch (_) {}
  }

  /// Voice navigation is a preference, so save it the moment the switch is
  /// flipped instead of waiting for the APPLY button.
  Future<void> _saveVoice(bool value) async {
    final previous = _voice;
    setState(() => _voice = value);
    widget.state.updateLocalSettings({'voiceNavigation': value});

    if (widget.state.isLocalizationTestMode ||
        widget.state.api.isLocalSession) {
      return;
    }

    try {
      final saved = await widget.state.api.patch(
        '/v1/me/settings',
        body: {'voiceNavigation': value},
      );
      if (saved is Map) {
        widget.state.updateLocalSettings(Map<String, dynamic>.from(saved));
      }
    } catch (e) {
      if (!mounted) return;
      setState(() => _voice = previous);
      widget.state.updateLocalSettings({'voiceNavigation': previous});
      showToast(
        context,
        e is ApiException
            ? e.message
            : AppLocalizations.of(context).errSaveSetting,
      );
    }
  }

  Future<void> _apply() async {
    setState(() => _busy = true);

    try {
      if (widget.state.isLocalizationTestMode ||
          widget.state.api.isLocalSession) {
        // Test/local mode: update language locally.
        widget.state.updateLocalSettings({
          'language': _sel,
          'voiceNavigation': _voice,
        });
        widget.state.applyLocalLanguage(_sel);
      } else {
        // Language belongs to the partner profile, not partner_settings.
        // This also updates the app locale immediately, before the request.
        await widget.state.saveLanguage(_sel);

        // Voice navigation is normally saved as soon as the switch changes.
        // Retry it here so a previous offline toggle is not lost, but never
        // let it block the language change.
        try {
          await widget.state.api.patch(
            '/v1/me/settings',
            body: {'voiceNavigation': _voice},
          );
        } catch (_) {}
      }

      if (!mounted) return;

      showToast(
        context,
        AppLocalizations.of(context)
            .languageSetTo(langText(AppLocalizations.of(context), _sel)),
      );

      Navigator.of(context).maybePop();
    } catch (e) {
      if (mounted) {
        showToast(
          context,
          e is ApiException
              ? e.message
              : AppLocalizations.of(context).errChangeLanguage,
        );
      }
    } finally {
      if (mounted) {
        setState(() => _busy = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);

    return DesignCanvas(
      child: Stack(
        children: [
          const Backdrop(),

          BackBar(title: l.appLanguageTitle),

          DTxt(
            l.appLanguageDesc,
            x: 20,
            y: 102,
            w: 372,
            s: 13,
            lh: 18,
            c: C.muted,
            maxLines: 4,
          ),

          Positioned(
            left: 20,
            top: 186,
            width: 372,
            height: 474,
            child: ListView.separated(
              padding: EdgeInsets.zero,
              physics: const BouncingScrollPhysics(),
              itemCount: _langs.length,
              separatorBuilder: (_, __) => const SizedBox(height: 12),
              itemBuilder: (context, i) {
                final selected = _sel == _langs[i].$4;

                return GestureDetector(
                  behavior: HitTestBehavior.opaque,
                  onTap: _busy
                      ? null
                      : () {
                          setState(() {
                            _sel = _langs[i].$4;
                          });
                        },
                  child: Container(
                    constraints: const BoxConstraints(minHeight: 73),
                    padding: const EdgeInsets.symmetric(horizontal: 15, vertical: 10),
                    decoration: BoxDecoration(
                      color: selected
                          ? Theme.of(context).colorScheme.secondaryContainer
                          : Theme.of(context).colorScheme.surface,
                      borderRadius: BorderRadius.circular(22),
                      border: Border.all(
                        color: selected
                            ? Theme.of(context).colorScheme.primary
                                  .withValues(alpha: 0.35)
                            : Theme.of(context).dividerColor,
                      ),
                    ),
                    child: Row(
                      children: [
                        Container(
                          width: 48,
                          height: 48,
                          alignment: Alignment.center,
                          decoration: BoxDecoration(
                            color: selected
                                ? Theme.of(context).colorScheme.primary
                                : Theme.of(context)
                                      .colorScheme
                                      .surfaceContainerHighest,
                            borderRadius: BorderRadius.circular(14),
                          ),
                          child: Text(
                            _langs[i].$1,
                            style: TextStyle(
                              fontFamily: 'Inter',
                              fontSize: 20,
                              fontWeight: FontWeight.w700,
                              color: selected
                                  ? Theme.of(context).colorScheme.onPrimary
                                  : Theme.of(context).colorScheme.primary,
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
                                switch (_langs[i].$4) {
                                  'en' => l.langEnglish,
                                  'ta' => l.langTamil,
                                  'hi' => l.langHindi,
                                  'ml' => l.langMalayalam,
                                  'te' => l.langTelugu,
                                  'kn' => l.langKannada,
                                  _ => l.langDefault,
                                },
                                maxLines: 2,
                                style: TextStyle(
                                  fontFamily: 'Inter',
                                  fontSize: 17,
                                  fontWeight: FontWeight.w700,
                                  color: Theme.of(context)
                                      .colorScheme
                                      .onSurface,
                                ),
                              ),
                            ],
                          ),
                        ),
                        if (selected)
                          Icon(
                            LucideIcons.check,
                            size: 16,
                            color: Theme.of(context).colorScheme.primary,
                          ),
                      ],
                    ),
                  ),
                );
              },
            ),
          ),

          Positioned(
            left: 20,
            top: 680,
            width: 372,
            child: Container(
              constraints: const BoxConstraints(minHeight: 65),
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
              decoration: BoxDecoration(
                color: Theme.of(context).colorScheme.surfaceContainerHighest,
                borderRadius: BorderRadius.circular(22),
                border: Border.all(
                  color: Theme.of(context).colorScheme.outlineVariant,
                ),
              ),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          l.voiceNavTitle,
                          style: TextStyle(
                            fontFamily: 'Inter',
                            fontSize: 14,
                            fontWeight: FontWeight.w700,
                            height: 20 / 14,
                            color: Theme.of(context).colorScheme.onSurface,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          l.voiceNavSub,
                          style: TextStyle(
                            fontFamily: 'Inter',
                            fontSize: 12,
                            height: 16.8 / 12,
                            color: Theme.of(context).colorScheme.onSurface,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 12),
                  Padding(
                    padding: const EdgeInsets.only(top: 2),
                    child: ToggleSwitch(
                      on: _voice,
                      onColor: C.green,
                      onChanged: _saveVoice,
                    ),
                  ),
                ],
              ),
            ),
          ),

          Positioned(
            left: 20,
            right: 20,
            // Keep the button above DesignCanvas's 30px bottom safe area.
            bottom: 40,
            child: Btn(
              label: _busy ? l.saving : l.apply,
              onTap: _busy ? null : _apply,
            ),
          ),
        ],
      ),
    );
  }
}
