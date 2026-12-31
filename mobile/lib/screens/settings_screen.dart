import 'dart:math' as math;

import 'package:flutter/material.dart' hide Text;
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../core/api_client.dart';
import '../core/format.dart';
import '../l10n/generated/app_localizations.dart';
import '../state/app_state.dart';
import '../ui/design.dart';
import 'about_screen.dart';
import 'reset_password_screen.dart';
import 'zone_screen.dart';
import '../i18n/tr_text.dart';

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
    _s = Map<String, dynamic>.from(widget.state.settings);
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
    if (widget.state.isLocalizationTestMode) {
      setState(() {
        _s = Map<String, dynamic>.from(widget.state.settings);
        _loading = false;
      });
      return;
    }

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
        e is ApiException
            ? e.message
            : AppLocalizations.of(context).errLoadSettings,
      );
    }
  }

  bool _b(String key) => asBool(_s?[key]);

  Future<void> _update(String key, dynamic value) async {
    final previous = _s;
    final prevSettings = Map<String, dynamic>.from(widget.state.settings);
    setState(() {
      _s = {
        ...?_s,
        key: value,
      };
    });
    widget.state.updateLocalSettings({key: value});

    if (widget.state.isLocalizationTestMode || widget.state.api.isLocalSession) {
      return;
    }

    try {
      await widget.state.api.patch('/v1/me/settings', body: {key: value});
    } catch (e) {
      if (!mounted) return;
      setState(() => _s = previous);
      widget.state.updateLocalSettings(prevSettings);
      showToast(
        context,
        e is ApiException
            ? e.message
            : AppLocalizations.of(context).errSaveSetting,
      );
    }
  }

  Future<void> _pushAndRefresh(Widget screen) async {
    await Navigator.of(context).push(MaterialPageRoute(builder: (_) => screen));
    if (mounted) {
      setState(() {});
      _load();
    }
  }

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final me = widget.state.partner ?? {};

    final city =
        me['city'] is Map ? asString((me['city'] as Map)['name']) : '';
    final hub = me['hub'] is Map
        ? asString((me['hub'] as Map)['name'], l.noHub)
        : l.noHub;
    final km = asInt(me['deliveryRadiusKm'], 5);
    final navApp = asString(_s?['navigationApp'], 'google_maps');
    final lang = asString(
      widget.state.settings['language'],
      asString(me['language'], 'en'),
    );

    final theme = Theme.of(context);
    final cs = theme.colorScheme;
    final isDark = theme.brightness == Brightness.dark;
    final switchOnColor = isDark ? const Color(0xFF2E8555) : C.green;

    Widget toggle(String key) => ToggleSwitch(
          on: _b(key),
          onColor: switchOnColor,
          onChanged: (v) => _update(key, v),
        );

    return Scaffold(
      backgroundColor: theme.scaffoldBackgroundColor,
      body: SingleChildScrollView(
        physics: const ClampingScrollPhysics(),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            _SettingsHeader(
              title: l.settingsTitle,
              subtitle: _loading ? l.loadingSettings : null,
            ),
            Padding(
              padding: EdgeInsets.fromLTRB(
                20,
                22,
                20,
                28 + MediaQuery.of(context).padding.bottom,
              ),
              child: Column(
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
                                onColor: switchOnColor,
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
                              right: toggle('darkModeAtNight'),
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
                        color: cs.surface,
                        borderRadius: BorderRadius.circular(22),
                        border: Border.all(color: theme.dividerColor),
                        boxShadow: sh(6, 16, isDark ? .14 : .04),
                      ),
                      child: Row(
                        children: [
                          Container(
                            width: 36,
                            height: 36,
                            decoration: BoxDecoration(
                              color: isDark
                                  ? cs.primary.withValues(alpha: 0.16)
                                  : const Color(0xFFEEF5DB),
                              borderRadius: BorderRadius.circular(11),
                              border: Border.all(
                                color: isDark
                                    ? cs.outlineVariant
                                    : const Color(0xFFD9E8BE),
                              ),
                            ),
                            child: Icon(LucideIcons.info, size: 17, color: cs.primary),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Text(
                              l.aboutApp,
                              style: TextStyle(
                                fontFamily: 'Inter',
                                fontSize: 14,
                                fontWeight: FontWeight.w700,
                                color: cs.onSurface,
                              ),
                            ),
                          ),
                          Icon(LucideIcons.chevronRight, size: 16, color: cs.onSurfaceVariant),
                        ],
                      ),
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

class LanguageScreen extends StatefulWidget {
  const LanguageScreen({super.key, required this.state});

  final AppState state;

  @override
  State<LanguageScreen> createState() => _LanguageScreenState();
}

class _LanguageScreenState extends State<LanguageScreen> {
  static const _langs = [
    ('Aa', 'English', 'Default', 'en'),
    ('த', 'தமிழ்', 'Tamil', 'ta'),
    ('हि', 'हिन्दी', 'Hindi', 'hi'),
    ('മ', 'മലയാളം', 'Malayalam', 'ml'),
    ('తె', 'తెలుగు', 'Telugu', 'te'),
    ('ಕ', 'ಕನ್ನಡ', 'Kannada', 'kn'),
  ];

  String _sel = 'en';
  bool _voice = true;
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    _sel = asString(
      widget.state.isLocalizationTestMode
          ? widget.state.settings['language']
          : widget.state.partner?['language'],
      'en',
    );
    if (!_langs.any((language) => language.$4 == _sel)) {
      _sel = 'en';
    }
    _voice = asBool(widget.state.settings['voiceNavigation'] ?? true);
    _load();
  }

  Future<void> _load() async {
    if (widget.state.isLocalizationTestMode) {
      if (!mounted) return;
      setState(() {
        _voice = asBool(widget.state.settings['voiceNavigation'] ?? true);
      });
      return;
    }

    try {
      final res = await widget.state.api.get('/v1/me/settings');
      if (!mounted) return;
      final m = res is Map
          ? Map<String, dynamic>.from(res)
          : <String, dynamic>{};
      if (m.containsKey('voiceNavigation')) {
        setState(() => _voice = asBool(m['voiceNavigation']));
      }
    } catch (_) {}
  }

  Future<void> _apply() async {
    setState(() => _busy = true);
    try {
      if (widget.state.isLocalizationTestMode) {
        widget.state.updateLocalSettings({
          'language': _sel,
          'voiceNavigation': _voice,
        });
      } else {
        await widget.state.api.patch('/v1/me', body: {'language': _sel});
        await widget.state.api.patch(
          '/v1/me/settings',
          body: {'voiceNavigation': _voice},
        );
        await widget.state.loadMe();
      }

      if (!mounted) return;
      showToast(
        context,
        AppLocalizations.of(context).languageSetTo(langLabel(_sel)),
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
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final cs = theme.colorScheme;
    final isDark = theme.brightness == Brightness.dark;

    return Scaffold(
      backgroundColor: theme.scaffoldBackgroundColor,
      body: Column(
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
                          style: TextStyle(
                            fontFamily: 'Inter',
                            fontSize: 13.5,
                            height: 19 / 13.5,
                            color: cs.onSurfaceVariant,
                          ),
                        ),
                        const SizedBox(height: 16),

                        for (var i = 0; i < _langs.length; i++) ...[
                          if (i > 0) const SizedBox(height: 10),
                          _buildLangTile(_langs[i], cs, isDark),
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
                                      style: TextStyle(
                                        fontFamily: 'Inter',
                                        fontSize: 14,
                                        fontWeight: FontWeight.w700,
                                        color: cs.onSurface,
                                      ),
                                    ),
                                    const SizedBox(height: 2),
                                    Text(
                                      l.voiceNavSub,
                                      style: TextStyle(
                                        fontFamily: 'Inter',
                                        fontSize: 12,
                                        color: cs.onSurfaceVariant,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                              const SizedBox(width: 12),
                              ToggleSwitch(
                                on: _voice,
                                onColor: isDark ? const Color(0xFF2E8555) : C.green,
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
              color: theme.scaffoldBackgroundColor,
              border: Border(top: BorderSide(color: theme.dividerColor.withValues(alpha: 0.7))),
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

  Widget _buildLangTile((String, String, String, String) lang, ColorScheme cs, bool isDark) {
    final selected = _sel == lang.$4;

    return BouncyTap(
      onTap: _busy ? null : () => setState(() => _sel = lang.$4),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 220),
        curve: Curves.easeOutCubic,
        padding: const EdgeInsets.symmetric(horizontal: 15, vertical: 12),
        decoration: BoxDecoration(
          color: selected
              ? (isDark ? cs.primary.withValues(alpha: 0.16) : const Color(0xFFEEF5DB))
              : cs.surface,
          borderRadius: BorderRadius.circular(22),
          border: Border.all(
            color: selected
                ? (isDark ? cs.primary.withValues(alpha: 0.6) : C.accent.withValues(alpha: 0.45))
                : Theme.of(context).dividerColor,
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
                color: selected
                    ? (isDark ? cs.primary : C.green)
                    : (isDark ? const Color(0xFF233229) : const Color(0xFFF2F5EE)),
                borderRadius: BorderRadius.circular(14),
              ),
              child: Text(
                lang.$1,
                style: TextStyle(
                  fontFamily: 'Inter',
                  fontSize: 20,
                  fontWeight: FontWeight.w700,
                  color: selected
                      ? (isDark ? cs.onPrimary : Colors.white)
                      : cs.primary,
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
        style: TextStyle(
          fontFamily: 'Inter',
          fontSize: 11,
          fontWeight: FontWeight.w700,
          color: Theme.of(context).colorScheme.primary,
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
    final theme = Theme.of(context);
    final cs = theme.colorScheme;
    final isDark = theme.brightness == Brightness.dark;

    return Container(
      decoration: BoxDecoration(
        color: cs.surface,
        borderRadius: BorderRadius.circular(24),
        border: Border.all(color: theme.dividerColor),
        boxShadow: sh(8, 20, isDark ? .14 : .04),
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(24),
        child: Material(
          color: Colors.transparent,
          child: Column(
            children: [
              for (var i = 0; i < rows.length; i++) ...[
                if (i > 0)
                  Divider(
                    height: 1,
                    thickness: 1,
                    indent: 16,
                    endIndent: 16,
                    color: theme.dividerColor,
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
                            color: isDark
                                ? cs.primary.withValues(alpha: 0.16)
                                : const Color(0xFFEEF5DB),
                            borderRadius: BorderRadius.circular(12),
                            border: Border.all(
                              color: isDark
                                  ? cs.outlineVariant
                                  : const Color(0xFFD9E8BE),
                            ),
                          ),
                          alignment: Alignment.center,
                          child: Icon(
                            rows[i].icon,
                            size: 17,
                            color: cs.primary,
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                rows[i].title,
                                maxLines: 2,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  fontFamily: 'Inter',
                                  fontSize: 14,
                                  fontWeight: FontWeight.w700,
                                  color: cs.onSurface,
                                ),
                              ),
                              if (rows[i].sub != null) ...[
                                const SizedBox(height: 2),
                                Text(
                                  rows[i].sub!,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: TextStyle(
                                    fontFamily: 'Inter',
                                    fontSize: 11.5,
                                    color: cs.onSurfaceVariant,
                                  ),
                                ),
                              ],
                            ],
                          ),
                        ),
                        const SizedBox(width: 10),
                        rows[i].right,
                      ],
                    ),
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}