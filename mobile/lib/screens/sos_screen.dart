import 'dart:async';

import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:url_launcher/url_launcher.dart';

import '../core/api_client.dart';
import '../core/format.dart';
import '../l10n/generated/app_localizations.dart';
import '../state/app_state.dart';
import '../ui/design.dart';
import 'support_screen.dart';

class SosScreen extends StatefulWidget {
  const SosScreen({super.key, required this.state});

  final AppState state;

  @override
  State<SosScreen> createState() => _SosScreenState();
}

class _SosScreenState extends State<SosScreen> {
  static const _incidents = [
    'road_accident',
    'vehicle_breakdown',
    'harassment',
    'medical',
    'other',
  ];
  static const _relationships = [
    'parent',
    'spouse',
    'sibling',
    'friend',
    'relative',
    'other',
  ];

  static String _incidentLabel(AppLocalizations l, String code) =>
      switch (code) {
        'road_accident' => l.incidentRoad,
        'vehicle_breakdown' => l.incidentBreakdown,
        'harassment' => l.incidentHarassment,
        'medical' => l.incidentMedical,
        _ => l.incidentOther,
      };

  static String _relationshipLabel(AppLocalizations l, String code) =>
      switch (code) {
        'parent' => l.relParent,
        'spouse' => l.relSpouse,
        'sibling' => l.relSibling,
        'friend' => l.relFriend,
        'relative' => l.relRelative,
        _ => l.relOther,
      };

  Timer? _holdTimer;
  double _hold = 0;
  String _incident = 'road_accident';
  List<Map<String, dynamic>> _contacts = [];
  final _name = TextEditingController();
  final _phone = TextEditingController();
  String _relationship = 'parent';
  bool _saving = false;
  String? _nameError;
  String? _phoneError;

  bool get _localMode =>
      widget.state.isLocalizationTestMode || widget.state.api.isLocalSession;

  @override
  void initState() {
    super.initState();
    _loadContacts();
  }

  Future<void> _loadContacts() async {
    if (_localMode) {
      _contacts = widget.state.api.getLocalContacts();
      return;
    }
    try {
      final res = await widget.state.api.get('/v1/emergency-contacts');
      if (!mounted) return;
      setState(() => _contacts = mapList(res));
    } catch (e) {
      if (mounted) {
        showToast(
          context,
          e is ApiException
              ? e.message
              : AppLocalizations.of(context).errLoadContacts,
        );
      }
    }
  }

  static final _namePattern = RegExp(r"^[\p{L}\p{M} .'-]+$", unicode: true);
  static final _letterPattern = RegExp(r'\p{L}', unicode: true);

  String? _validateName(String value) {
    final l = AppLocalizations.of(context);
    final name = value.trim();
    if (name.isEmpty) return l.contactNameRequired;
    if (name.length < 2) return l.nameMin2;
    if (!_namePattern.hasMatch(name) || !_letterPattern.hasMatch(name)) {
      return l.nameInvalid;
    }
    return null;
  }

  String _normalisePhone(String value) {
    var digits = value.replaceAll(RegExp(r'\D'), '');
    if (digits.length == 12 && digits.startsWith('91')) {
      digits = digits.substring(2);
    }
    if (digits.length == 11 && digits.startsWith('0')) {
      digits = digits.substring(1);
    }
    return digits;
  }

  String? _validatePhone(String value) {
    final digits = _normalisePhone(value);
    if (digits.length < 10 || digits.length > 15) {
      return AppLocalizations.of(context).phoneInvalid;
    }
    return null;
  }

  @override
  void dispose() {
    _holdTimer?.cancel();
    _name.dispose();
    _phone.dispose();
    super.dispose();
  }

  void _holdStart() {
    _resetHold();
    final t0 = DateTime.now();
    _holdTimer = Timer.periodic(const Duration(milliseconds: 50), (t) {
      final p = DateTime.now().difference(t0).inMilliseconds / 3000;
      if (p >= 1) {
        _resetHold();
        _raise('sos');
      } else {
        setState(() => _hold = p);
      }
    });
  }

  void _resetHold() {
    _holdTimer?.cancel();
    _holdTimer = null;
    if (mounted) setState(() => _hold = 0);
  }

  Future<void> _raise(String kind, [String? details]) async {
    try {
      final body = <String, dynamic>{'kind': kind};
      if (details != null) body['details'] = details;
      await widget.state.api.post('/v1/sos', body: body);
      if (!mounted) return;
      showToast(
        context,
        kind == 'sos'
            ? AppLocalizations.of(context).sosSentToast
            : AppLocalizations.of(context).incidentReportedToast,
      );
    } catch (e) {
      if (mounted) {
        showToast(
          context,
          e is ApiException
              ? e.message
              : AppLocalizations.of(context).errSendAlert,
        );
      }
    }
  }

  Future<void> _openAddContact() async {
    if (_saving || _contacts.length >= 2) return;

    _name.clear();
    _phone.clear();
    _relationship = 'parent';
    _nameError = null;
    _phoneError = null;
    FocusScope.of(context).unfocus();

    await showDialog<void>(
      context: context,
      barrierDismissible: !_saving,
      builder: (dialogContext) {
        return StatefulBuilder(
          builder: (dialogContext, setDialogState) {
            final l = AppLocalizations.of(dialogContext);
            return AlertDialog(
              title: Text(l.addEmergencyContact),
              content: SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    TextField(
                      controller: _name,
                      textCapitalization: TextCapitalization.words,
                      onChanged: (_) {
                        if (_nameError != null) {
                          setDialogState(() => _nameError = null);
                        }
                      },
                      decoration: InputDecoration(
                        labelText: l.fullName,
                        hintText: l.enterContactNameHint,
                        errorText: _nameError,
                        border: const OutlineInputBorder(),
                      ),
                    ),
                    const SizedBox(height: 14),
                    Text(l.relationship),
                    const SizedBox(height: 8),
                    Wrap(
                      spacing: 6,
                      runSpacing: 6,
                      children: [
                        for (final relationship in _relationships)
                          ChoiceChip(
                            label: Text(
                              _relationshipLabel(l, relationship),
                              maxLines: 1,
                            ),
                            selected: _relationship == relationship,
                            onSelected: _saving
                                ? null
                                : (_) {
                                    setDialogState(() {
                                      _relationship = relationship;
                                    });
                                  },
                          ),
                      ],
                    ),
                    const SizedBox(height: 14),
                    TextField(
                      controller: _phone,
                      keyboardType: TextInputType.phone,
                      onChanged: (_) {
                        if (_phoneError != null) {
                          setDialogState(() => _phoneError = null);
                        }
                      },
                      decoration: InputDecoration(
                        labelText: l.mobileNumber,
                        hintText: l.enterPhoneHint,
                        errorText: _phoneError,
                        border: const OutlineInputBorder(),
                      ),
                    ),
                  ],
                ),
              ),
              actions: [
                TextButton(
                  onPressed: _saving
                      ? null
                      : () => Navigator.of(dialogContext).pop(),
                  child: Text(l.cancelBtn),
                ),
                FilledButton(
                  onPressed: _saving
                      ? null
                      : () => _saveContact(dialogContext, setDialogState),
                  child: Text(_saving ? l.savingEllipsis : l.saveContactBtn),
                ),
              ],
            );
          },
        );
      },
    );
  }

  Future<void> _saveContact(
    BuildContext dialogContext,
    StateSetter setDialogState,
  ) async {
    if (_saving) return;

    final name = _name.text.trim();
    final nameError = _validateName(name);
    final phoneError = _validatePhone(_phone.text);
    final digits = _normalisePhone(_phone.text);

    if (nameError != null || phoneError != null) {
      setDialogState(() {
        _nameError = nameError;
        _phoneError = phoneError;
      });
      return;
    }

    setDialogState(() => _saving = true);

    try {
      Map<String, dynamic> saved;

      if (_localMode) {
        // Offline/test sessions keep the contact in memory only.
        saved = {
          'id':
              'local-emergency-contact-${DateTime.now().microsecondsSinceEpoch}',
          'name': name,
          'relationship': _relationship,
          'phone': digits,
          'isPrimary': _contacts.isEmpty,
        };
      } else {
        final res = await widget.state.api.post(
          '/v1/emergency-contacts',
          body: {
            'name': name,
            'relationship': _relationship,
            'phone': digits,
            'isPrimary': _contacts.isEmpty,
          },
        );
        saved = res is Map
            ? Map<String, dynamic>.from(res)
            : {
                'id':
                    'emergency-contact-${DateTime.now().microsecondsSinceEpoch}',
                'name': name,
                'relationship': _relationship,
                'phone': digits,
                'isPrimary': _contacts.isEmpty,
              };
      }

      if (!mounted) return;
      setState(() => _contacts = [..._contacts, saved]);
      if (_localMode) {
        await widget.state.api.saveLocalContacts(_contacts);
        if (!mounted) return;
      }

      if (dialogContext.mounted) {
        Navigator.of(dialogContext).pop();
      }
      _name.clear();
      _phone.clear();
      showToast(context, AppLocalizations.of(context).contactSaved);
    } catch (e) {
      if (!mounted) return;
      showToast(
        context,
        e is ApiException
            ? e.message
            : AppLocalizations.of(context).errSaveContact,
      );
    } finally {
      if (dialogContext.mounted) {
        setDialogState(() => _saving = false);
      } else {
        _saving = false;
      }
    }
  }

  Future<void> _removeContact(Map<String, dynamic> contact) async {
    final id = asString(contact['id']);
    try {
      if (!_localMode && id.isNotEmpty) {
        await widget.state.api.delete('/v1/emergency-contacts/$id');
      }
      if (!mounted) return;
      setState(() {
        _contacts.removeWhere((item) => item['id'] == contact['id']);
      });
      if (_localMode) {
        await widget.state.api.saveLocalContacts(_contacts);
        if (!mounted) return;
      }
      showToast(context, AppLocalizations.of(context).contactRemoved);
    } catch (e) {
      if (!mounted) return;
      showToast(
        context,
        e is ApiException
            ? e.message
            : AppLocalizations.of(context).errRemoveContact,
      );
    }
  }

  Future<void> _dial(String phone) async {
    final uri = Uri.parse('tel:$phone');
    try {
      await launchUrl(uri);
    } catch (_) {
      if (mounted)
        showToast(context, AppLocalizations.of(context).errOpenDialler);
    }
  }

  String _mask(String phone) {
    final digits = phone.replaceAll(RegExp(r'\D'), '');
    if (digits.length < 4) return phone;
    return '•••••• ${digits.substring(digits.length - 4)}';
  }

  @override
  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final contacts = _contacts.take(2).toList();

    return DesignCanvas(
      background: C.bg,
      outerColor: const Color(0xFFFDE6E4),
      outerDecoration: const BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [Color(0xFFFDE6E4), Color(0xFFF9F4F2), C.bg],
          stops: [0, 0.45, 1],
        ),
      ),
      child: Stack(
        children: [
          const Positioned(
            left: 0,
            top: 0,
            width: 412,
            height: 420,
            child: DecoratedBox(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: [
                    Color(0xFFFDE6E4),
                    Color(0x99FDE6E4),
                    Color(0x00FDE6E4),
                  ],
                  stops: [0, 0.45, 1],
                ),
              ),
            ),
          ),
          SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(20, 24, 20, 24),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  crossAxisAlignment: CrossAxisAlignment.center,
                  children: [
                    GestureDetector(
                      behavior: HitTestBehavior.opaque,
                      onTap: () => Navigator.of(context).maybePop(),
                      child: SizedBox(
                        width: 48,
                        height: 48,
                        child: Stack(
                          children: const [
                            DSvg('assets/ui/back-button.svg', x: -12, y: -8, w: 72, h: 72),
                            DSvg('assets/ui/back-icon.svg', x: 15, y: 14, w: 20, h: 20),
                          ],
                        ),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Text(
                        l.safetySosTitle,
                        style: TextStyle(
                          fontFamily: 'Inter',
                          fontSize: 20,
                          fontWeight: FontWeight.w700,
                          height: 28 / 20,
                          color: Theme.of(context).colorScheme.onSurface,
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Pill(
                      label: l.coverActive,
                      bg: pillOk.bg,
                      fg: pillOk.fg,
                      dot: pillOk.fg,
                    ),
                  ],
                ),
                const SizedBox(height: 18),
                Center(
                  child: SizedBox(
                    width: 190,
                    height: 190,
                    child: Stack(
                      alignment: Alignment.center,
                      children: [
                        Positioned(
                          left: 0,
                          top: 0,
                          width: 190,
                          height: 190,
                          child: Transform.scale(
                            scale: 1 + _hold * 0.12,
                            child: const DecoratedBox(
                              decoration: BoxDecoration(
                                shape: BoxShape.circle,
                                color: Color(0x17E5484D),
                              ),
                            ),
                          ),
                        ),
                        Container(
                          width: 160,
                          height: 160,
                          decoration: const BoxDecoration(
                            shape: BoxShape.circle,
                            color: Color(0x26E5484D),
                          ),
                        ),
                        GestureDetector(
                          behavior: HitTestBehavior.opaque,
                          onTapDown: (_) => _holdStart(),
                          onTapUp: (_) => _resetHold(),
                          onTapCancel: _resetHold,
                          child: Container(
                            width: 133,
                            height: 133,
                            decoration: BoxDecoration(
                              gradient: const LinearGradient(
                                begin: Alignment.topLeft,
                                end: Alignment.bottomRight,
                                colors: [Color(0xFFE7393C), Color(0xFFB1171A)],
                              ),
                              shape: BoxShape.circle,
                              boxShadow: const [
                                BoxShadow(
                                  color: Color(0x59BE1E1E),
                                  offset: Offset(0, 16),
                                  blurRadius: 30,
                                ),
                              ],
                            ),
                            alignment: Alignment.center,
                            child: Column(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Text(
                                  l.sosLabel,
                                  style: const TextStyle(
                                    fontFamily: 'Inter',
                                    fontSize: 30,
                                    fontWeight: FontWeight.w700,
                                    color: Colors.white,
                                    height: 38 / 30,
                                  ),
                                ),
                                const SizedBox(height: 2),
                                Padding(
                                  padding: const EdgeInsets.symmetric(horizontal: 10),
                                  child: Text(
                                    _hold > 0
                                        ? l.sosSendingIn((3 - _hold * 3).ceil())
                                        : l.sosHold3,
                                    textAlign: TextAlign.center,
                                    style: const TextStyle(
                                      fontFamily: 'Inter',
                                      fontSize: 10.5,
                                      fontWeight: FontWeight.w700,
                                      color: Colors.white,
                                      height: 17 / 10.5,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 10),
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 20),
                  child: Text(
                    l.sosHelpText,
                    textAlign: TextAlign.center,
                    style: const TextStyle(
                      fontFamily: 'Inter',
                      fontSize: 13,
                      height: 19 / 13,
                      color: Color(0xFF7A1F1F),
                    ),
                  ),
                ),
                const SizedBox(height: 18),
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    for (var i = 0; i < 3; i++) ...[
                      Expanded(
                        child: GestureDetector(
                          behavior: HitTestBehavior.opaque,
                          onTap: () {
                            switch (i) {
                              case 0:
                                _dial('112');
                              case 1:
                                Navigator.of(context).push(
                                  MaterialPageRoute(
                                    builder: (_) => SupportScreen(state: widget.state),
                                  ),
                                );
                              case 2:
                                _raise('other', 'Shared live location from SOS screen');
                            }
                          },
                          child: Container(
                            constraints: const BoxConstraints(minHeight: 106),
                            padding: const EdgeInsets.fromLTRB(8, 12, 8, 10),
                            decoration: BoxDecoration(
                              color: Colors.white,
                              borderRadius: BorderRadius.circular(22),
                              border: Border.all(color: const Color(0xFFF3D6D2)),
                            ),
                            child: Column(
                              mainAxisAlignment: MainAxisAlignment.start,
                              children: [
                                SizedBox(
                                  width: 44,
                                  height: 40,
                                  child: Center(
                                    child: Icon(
                                      [
                                        LucideIcons.phone,
                                        LucideIcons.shield,
                                        LucideIcons.navigation,
                                      ][i],
                                      size: 19,
                                      color: [
                                        const Color(0xFFC92526),
                                        C.green,
                                        const Color(0xFF145B73),
                                      ][i],
                                    ),
                                  ),
                                ),
                                const SizedBox(height: 4),
                                Text(
                                  [l.call112, l.safetyTeam, l.shareLiveLocation][i],
                                  textAlign: TextAlign.center,
                                  style: const TextStyle(
                                    fontFamily: 'Inter',
                                    fontSize: 11.5,
                                    fontWeight: FontWeight.w700,
                                    color: C.ink,
                                    height: 1.35,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),
                      if (i < 2) const SizedBox(width: 10),
                    ],
                  ],
                ),
                const SizedBox(height: 16),
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.fromLTRB(16, 14, 16, 16),
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(24),
                    border: Border.all(color: C.line),
                    boxShadow: sh(8, 20, .04),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        l.reportIncident,
                        style: const TextStyle(
                          fontFamily: 'Inter',
                          fontSize: 15,
                          fontWeight: FontWeight.w700,
                          height: 21 / 15,
                          color: C.ink,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        l.reportIncidentSub,
                        style: const TextStyle(
                          fontFamily: 'Inter',
                          fontSize: 12,
                          height: 16.8 / 12,
                          color: C.muted,
                        ),
                      ),
                      const SizedBox(height: 12),
                      Wrap(
                        spacing: 7,
                        runSpacing: 8,
                        children: [
                          for (final item in _incidents)
                            GestureDetector(
                              onTap: () => setState(() => _incident = item),
                              child: Container(
                                constraints: const BoxConstraints(minHeight: 34),
                                padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 7),
                                decoration: BoxDecoration(
                                  color: _incident == item ? C.green : Colors.white,
                                  borderRadius: BorderRadius.circular(20),
                                  border: _incident == item ? null : Border.all(color: C.line),
                                ),
                                child: Text(
                                  _incidentLabel(l, item),
                                  style: TextStyle(
                                    fontFamily: 'Inter',
                                    fontSize: 13,
                                    fontWeight: FontWeight.w700,
                                    color: _incident == item ? Colors.white : C.ink,
                                  ),
                                ),
                              ),
                            ),
                        ],
                      ),
                      const SizedBox(height: 16),
                      Btn(
                        w: double.infinity,
                        h: 55,
                        kind: BtnKind.outline,
                        label: l.sendReportBtn,
                        onTap: () => _raise(_incident, _incidentLabel(l, _incident)),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 16),
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(24),
                    border: Border.all(color: C.line),
                    boxShadow: sh(8, 20, .04),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Expanded(
                            child: Text(
                              l.emergencyContacts,
                              style: const TextStyle(
                                fontFamily: 'Inter',
                                fontSize: 11,
                                fontWeight: FontWeight.w700,
                                letterSpacing: 1.2,
                                color: C.accent,
                              ),
                            ),
                          ),
                          if (_contacts.length < 2)
                            Material(
                              color: Colors.transparent,
                              child: InkWell(
                                onTap: () => _openAddContact(),
                                borderRadius: BorderRadius.circular(10),
                                child: Padding(
                                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
                                  child: Row(
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      const Icon(LucideIcons.plus, size: 15, color: C.green),
                                      const SizedBox(width: 3),
                                      Text(
                                        l.addShort,
                                        style: const TextStyle(
                                          fontFamily: 'Inter',
                                          fontSize: 13,
                                          fontWeight: FontWeight.w700,
                                          color: C.green,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                            ),
                        ],
                      ),
                      const SizedBox(height: 8),
                      if (contacts.isEmpty)
                        Padding(
                          padding: const EdgeInsets.symmetric(vertical: 10),
                          child: Text(
                            l.addContactHint,
                            style: const TextStyle(
                              fontFamily: 'Inter',
                              fontSize: 12,
                              height: 1.35,
                              color: C.muted,
                            ),
                          ),
                        )
                      else
                        for (var i = 0; i < contacts.length; i++) ...[
                          if (i > 0) const Divider(height: 1, thickness: 1, color: C.tint5),
                          Padding(
                            padding: const EdgeInsets.symmetric(vertical: 8),
                            child: Row(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Container(
                                  width: 32,
                                  height: 32,
                                  alignment: Alignment.center,
                                  decoration: BoxDecoration(
                                    color: i.isOdd ? C.yellow : C.green,
                                    shape: BoxShape.circle,
                                  ),
                                  child: Text(
                                    initials(asString(contacts[i]['name'], 'C')),
                                    style: TextStyle(
                                      fontFamily: 'Inter',
                                      fontSize: 12,
                                      fontWeight: FontWeight.w700,
                                      color: i.isOdd ? C.ink : Colors.white,
                                    ),
                                  ),
                                ),
                                const SizedBox(width: 10),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment: CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        '${asString(contacts[i]['name'])} • ${_relationshipLabel(l, asString(contacts[i]['relationship']))}',
                                        style: const TextStyle(
                                          fontFamily: 'Inter',
                                          fontSize: 13,
                                          fontWeight: FontWeight.w700,
                                          color: C.ink,
                                        ),
                                      ),
                                      const SizedBox(height: 2),
                                      Text(
                                        _mask(asString(contacts[i]['phone'])),
                                        style: const TextStyle(
                                          fontFamily: 'Inter',
                                          fontSize: 11,
                                          color: C.muted,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                                const SizedBox(width: 6),
                                if (asBool(contacts[i]['isPrimary']))
                                  Pill(label: l.primaryLabel, bg: pillOk.bg, fg: pillOk.fg, dot: pillOk.fg)
                                else
                                  IconButton(
                                    tooltip: l.removeContact,
                                    onPressed: () => _removeContact(contacts[i]),
                                    icon: const Icon(LucideIcons.trash2, size: 16, color: C.muted),
                                    constraints: const BoxConstraints(minWidth: 32, minHeight: 32),
                                    padding: EdgeInsets.zero,
                                  ),
                              ],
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
    );
  }
}
