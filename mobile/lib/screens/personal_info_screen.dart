import 'emergency_contact_editor.dart';

import 'package:flutter/material.dart' hide Text;
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../core/api_client.dart';
import '../core/validators.dart';
import '../core/format.dart';
import '../core/personal_phone.dart';
import '../state/app_state.dart';
import '../ui/design.dart';
import '../i18n/tr_text.dart';

class PersonalInfoScreen extends StatefulWidget {
  const PersonalInfoScreen({super.key, required this.state});

  final AppState state;

  @override
  State<PersonalInfoScreen> createState() => _PersonalInfoScreenState();
}

class _PersonalInfoScreenState extends State<PersonalInfoScreen> {
  late final TextEditingController _email;
  late final TextEditingController _addr;
  final _addressFocus = FocusNode();
  final _addressKey = GlobalKey();
  final _viewportKey = GlobalKey();
  final _scroll = ScrollController();
  DateTime? _dob;
  String _blood = '';
  Map<String, dynamic>? _ec;
  bool _contactsLoading = true;
  bool _contactsError = false;
  late int _contactSession;
  int _contactGeneration = 0;
  bool _busy = false;
  String? _emailError;

  @override
  void initState() {
    super.initState();
    _contactSession = widget.state.sessionRevision;
    widget.state.addListener(_onContactSessionChanged);
    final me = widget.state.partner ?? {};
    _email = TextEditingController(text: asString(me['email']));
    _email.addListener(_clearEmailError);
    _addr = TextEditingController(text: asString(me['address']));
    _addressFocus.addListener(_scheduleAddressReveal);
    _dob = parseDate(me['dateOfBirth']);
    _blood = _normalizeBlood(me['bloodGroup']);
    _loadContacts();
  }

  static const _bloodGroups = {
    'A+',
    'A-',
    'B+',
    'B-',
    'O+',
    'O-',
    'AB+',
    'AB-',
  };

  static String _normalizeBlood(dynamic raw) {
    final value = asString(raw).trim();
    final compact = value.toUpperCase().replaceAll(' ', '');
    return _bloodGroups.contains(compact) ? compact : value;
  }

  @override
  void dispose() {
    _addressFocus.removeListener(_scheduleAddressReveal);
    _addressFocus.dispose();
    _scroll.dispose();
    widget.state.removeListener(_onContactSessionChanged);
    _email.removeListener(_clearEmailError);
    _email.dispose();
    _addr.dispose();
    super.dispose();
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (MediaQuery.viewInsetsOf(context).bottom > 0) _scheduleAddressReveal();
  }

  void _scheduleAddressReveal() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted ||
          !_addressFocus.hasFocus ||
          !_scroll.hasClients ||
          MediaQuery.viewInsetsOf(context).bottom <= 0) {
        return;
      }
      final field = _addressKey.currentContext?.findRenderObject();
      final viewport = _viewportKey.currentContext?.findRenderObject();
      if (field is! RenderBox || viewport is! RenderBox) return;
      final bottom = field
          .localToGlobal(field.size.bottomRight(Offset.zero))
          .dy;
      final viewportBottom = viewport
          .localToGlobal(viewport.size.bottomRight(Offset.zero))
          .dy;
      final delta = bottom + 24 - viewportBottom;
      if (delta > 0) {
        _scroll.jumpTo(
          (_scroll.offset + delta).clamp(0.0, _scroll.position.maxScrollExtent),
        );
      }
    });
  }

  void _clearEmailError() {
    if (_emailError != null && mounted) setState(() => _emailError = null);
  }

  void _onContactSessionChanged() {
    if (!mounted || _contactSession == widget.state.sessionRevision) return;
    _contactSession = widget.state.sessionRevision;
    _contactGeneration++;
    setState(() {
      _ec = null;
      _contactsLoading = false;
      _contactsError = false;
    });
    if (widget.state.loggedIn) _loadContacts();
  }

  Future<void> _loadContacts() async {
    final session = widget.state.sessionRevision;
    final generation = ++_contactGeneration;
    if (mounted) {
      setState(() {
        _contactsLoading = true;
        _contactsError = false;
      });
    }
    try {
      final res = await widget.state.api.get('/v1/emergency-contacts');
      if (res is! List) {
        throw const FormatException('Invalid contacts response');
      }
      final list = mapList(res);
      if (!mounted ||
          session != widget.state.sessionRevision ||
          generation != _contactGeneration) {
        return;
      }
      setState(() {
        _contactsLoading = false;
        _ec =
            list.where((c) => asBool(c['isPrimary'])).toList().firstOrNull ??
            (list.isNotEmpty ? list.first : null);
      });
    } catch (_) {
      if (mounted &&
          session == widget.state.sessionRevision &&
          generation == _contactGeneration) {
        setState(() {
          _contactsLoading = false;
          _contactsError = true;
        });
      }
    }
  }

  Future<void> _pickDob() async {
    final now = DateTime.now();
    final first = DateTime(1940);
    final last = DateTime(now.year - 18, now.month, now.day);
    var initial = _dob ?? DateTime(now.year - 24, now.month, now.day);
    if (initial.isBefore(first)) initial = first;
    if (initial.isAfter(last)) initial = last;
    final picked = await showDatePicker(
      context: context,
      initialDate: initial,
      firstDate: first,
      lastDate: last,
    );
    if (mounted && picked != null) setState(() => _dob = picked);
  }

  Future<void> _save() async {
    if (_busy) return;
    final email = _email.text.trim();
    final emailError = Validators.email(email);
    if (emailError != null) {
      setState(() => _emailError = emailError);
      return;
    }
    final bad = Validators.dob(_dob) ?? Validators.address(_addr.text);
    if (bad != null) {
      showToast(context, bad);
      return;
    }
    setState(() => _busy = true);
    final session = widget.state.sessionRevision;
    try {
      await widget.state.api.patch(
        '/v1/me',
        body: {
          'email': email,
          'dateOfBirth': _dob?.toIso8601String().substring(0, 10),
          'bloodGroup': _blood.isEmpty ? null : _blood,
          'address': _addr.text.trim(),
        },
      );
      if (!mounted || session != widget.state.sessionRevision) return;
      try {
        await widget.state.loadMe();
      } catch (_) {
        if (!mounted) return;
        showToast(
          context,
          'Changes saved, but your profile could not be refreshed.',
        );
        Navigator.of(context).pop();
        return;
      }
      if (!mounted) return;
      showToast(context, 'Changes saved');
      Navigator.of(context).pop();
    } catch (e) {
      if (mounted) {
        if (e is ApiException &&
            email.isNotEmpty &&
            (e.code == 'INVALID_EMAIL' ||
                e.code == 'ALREADY_EXISTS' ||
                e.code == 'EMAIL_IN_USE')) {
          setState(
            () => _emailError = e.code == 'INVALID_EMAIL'
                ? 'Enter a valid email address'
                : 'This email may already be linked to another account.',
          );
          return;
        }
        // Never surface raw SQL/database internals to the user.
        if (e is ApiException && (e.status == 0 || e.status >= 500)) {
          showToast(context, 'Could not save changes. Please try again.');
        } else {
          showToast(
            context,
            e is ApiException ? e.message : 'Could not save changes',
          );
        }
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  static String _displayName(String raw, String phone) {
    final name = raw.trim();
    if (name.isEmpty) return 'Not added';
    final nameDigits = name.replaceAll(RegExp(r'\D'), '');
    final phoneDigits = phone.replaceAll(RegExp(r'\D'), '');
    if (nameDigits.length >= 10 &&
        (nameDigits == phoneDigits ||
            phoneDigits.endsWith(nameDigits) ||
            nameDigits.endsWith(phoneDigits))) {
      return 'Not added';
    }
    return name;
  }

  static const _labelStyle = TextStyle(
    fontFamily: 'Inter',
    fontSize: 13,
    fontWeight: FontWeight.w600,
    color: C.ink,
  );
  static const _valueStyle = TextStyle(
    fontFamily: 'Inter',
    fontSize: 16,
    fontWeight: FontWeight.w600,
    color: C.ink,
  );

  Widget _label(String text) => Padding(
    padding: const EdgeInsets.only(bottom: 8),
    child: Text(text, style: _labelStyle),
  );

  Widget _surface(
    Widget child, {
    Color color = Colors.white,
    VoidCallback? onTap,
  }) {
    final radius = BorderRadius.circular(16);
    return Material(
      color: color,
      shape: RoundedRectangleBorder(
        borderRadius: radius,
        side: const BorderSide(color: C.line),
      ),
      child: InkWell(
        borderRadius: radius,
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
          child: child,
        ),
      ),
    );
  }

  Widget _dateField() => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      _label('Date of birth'),
      _surface(
        Row(
          children: [
            Expanded(
              child: Text(
                _dob == null ? 'Select date' : dateOnly(_dob),
                style: _valueStyle,
              ),
            ),
            const SizedBox(width: 8),
            const Icon(LucideIcons.calendar, size: 16, color: C.muted),
          ],
        ),
        onTap: _pickDob,
      ),
    ],
  );

  Widget _bloodField() => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      _label('Blood group'),
      _surface(
        DropdownButtonHideUnderline(
          child: DropdownButton<String>(
            value: _blood,
            isExpanded: true,
            isDense: true,
            icon: const Icon(LucideIcons.chevronDown, size: 15, color: C.muted),
            style: _valueStyle,
            items: [
              const DropdownMenuItem(value: '', child: Text('—')),
              for (final b in {
                'A+',
                'A-',
                'B+',
                'B-',
                'O+',
                'O-',
                'AB+',
                'AB-',
                if (_blood.isNotEmpty) _blood,
              })
                DropdownMenuItem(value: b, child: Text(b)),
            ],
            onChanged: (v) => setState(() => _blood = v ?? ''),
          ),
        ),
      ),
    ],
  );

  Future<void> _editContact() async {
    if (_contactsLoading) return;
    if (_contactsError) {
      await _loadContacts();
      return;
    }
    final session = widget.state.sessionRevision;
    final saved = await showDialog<bool>(
      context: context,
      builder: (_) => EmergencyContactEditor(state: widget.state, contact: _ec),
    );
    if (saved != true || !mounted || session != widget.state.sessionRevision) {
      return;
    }
    await _loadContacts();
    if (!mounted || session != widget.state.sessionRevision) return;
    showToast(
      context,
      _contactsError
          ? 'Contact saved, but the list could not be refreshed. Tap Retry.'
          : 'Emergency contact saved',
    );
  }

  @override
  Widget build(BuildContext context) {
    final me = widget.state.partner ?? {};
    final rawPhone = asString(me['phone']).trim().isNotEmpty
        ? asString(me['phone'])
        : (widget.state.api.getLoginPhone() ?? '');
    final masked = displayPersonalPhone(rawPhone);
    final verified = rawPhone.trim().isEmpty
        ? null
        : personalPhoneVerification(me);
    final displayName = _displayName(asString(me['fullName']), rawPhone);
    return Scaffold(
      backgroundColor: C.bg,
      resizeToAvoidBottomInset: true,
      appBar: AppBar(
        backgroundColor: C.bg,
        elevation: 0,
        leading: IconButton(
          tooltip: 'Back',
          icon: const Icon(LucideIcons.arrowLeft, color: C.ink),
          onPressed: () => Navigator.of(context).maybePop(),
        ),
        title: const Text(
          'Personal info',
          style: TextStyle(
            fontFamily: 'Inter',
            fontSize: 20,
            fontWeight: FontWeight.w700,
            color: C.ink,
          ),
        ),
      ),
      body: Stack(
        children: [
          const Positioned.fill(child: IgnorePointer(child: Backdrop())),
          SafeArea(
            top: false,
            child: SizedBox.expand(
              key: _viewportKey,
              child: SingleChildScrollView(
                controller: _scroll,
                keyboardDismissBehavior:
                    ScrollViewKeyboardDismissBehavior.manual,
                child: Center(
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 600),
                    child: Padding(
                      padding: const EdgeInsets.fromLTRB(20, 12, 20, 24),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          Center(
                            child: Stack(
                              children: [
                                Container(
                                  width: 104,
                                  height: 104,
                                  decoration: const BoxDecoration(
                                    color: Color(0xFFEAF2D6),
                                    shape: BoxShape.circle,
                                  ),
                                  alignment: Alignment.center,
                                  child: Container(
                                    width: 96,
                                    height: 96,
                                    alignment: Alignment.center,
                                    decoration: const BoxDecoration(
                                      shape: BoxShape.circle,
                                      gradient: LinearGradient(
                                        begin: Alignment.topLeft,
                                        end: Alignment.bottomRight,
                                        colors: [
                                          Color(0xFF9CC42C),
                                          Color(0xFF247947),
                                        ],
                                      ),
                                    ),
                                    child: Text(
                                      initials(widget.state.name),
                                      style: const TextStyle(
                                        fontFamily: 'Inter',
                                        fontSize: 30,
                                        fontWeight: FontWeight.w700,
                                        color: Colors.white,
                                      ),
                                    ),
                                  ),
                                ),
                                Positioned(
                                  right: 0,
                                  bottom: 0,
                                  child: IconButton(
                                    tooltip: 'Profile photo',
                                    onPressed: () => showToast(
                                      context,
                                      'Profile photos are provided during identity verification',
                                    ),
                                    style: IconButton.styleFrom(
                                      backgroundColor: C.green,
                                      foregroundColor: Colors.white,
                                      side: const BorderSide(
                                        color: Colors.white,
                                        width: 3,
                                      ),
                                    ),
                                    icon: const Icon(
                                      LucideIcons.camera,
                                      size: 16,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(height: 4),
                          const Text(
                            'Photo must match your identity selfie',
                            textAlign: TextAlign.center,
                            style: TextStyle(
                              fontFamily: 'Inter',
                              fontSize: 12,
                              color: C.muted,
                            ),
                          ),
                          const SizedBox(height: 20),
                          _label('Full name'),
                          _surface(
                            Row(
                              children: [
                                Expanded(
                                  child: Text(displayName, style: _valueStyle),
                                ),
                                if (displayName != 'Not added' &&
                                    asBool(me['aadhaarNameVerified']))
                                  Flexible(
                                    child: Text(
                                      'As on Aadhaar',
                                      style: _labelStyle,
                                    ),
                                  ),
                              ],
                            ),
                            color: const Color(0xFFF4F6EE),
                          ),
                          const SizedBox(height: 16),
                          _label('Mobile number'),
                          _surface(
                            Row(
                              children: [
                                Expanded(
                                  child: Text(masked, style: _valueStyle),
                                ),
                                Flexible(
                                  child: Text(
                                    verified == true
                                        ? 'Verified'
                                        : verified == false
                                        ? 'Not verified'
                                        : 'Status unavailable',
                                    style: TextStyle(
                                      fontFamily: 'Inter',
                                      fontSize: 13,
                                      fontWeight: FontWeight.w700,
                                      color: verified == true
                                          ? C.accent
                                          : C.muted,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                            color: const Color(0xFFF4F6EE),
                          ),
                          const SizedBox(height: 16),
                          _label('Email (for payout statements)'),
                          TextField(
                            controller: _email,
                            keyboardType: TextInputType.emailAddress,
                            style: _valueStyle,
                            decoration: _decoration(
                              'you@example.com',
                              icon: LucideIcons.mail,
                            ).copyWith(errorText: _emailError),
                          ),
                          const SizedBox(height: 16),
                          LayoutBuilder(
                            builder: (context, c) {
                              if (c.maxWidth < 320) {
                                return Column(
                                  crossAxisAlignment:
                                      CrossAxisAlignment.stretch,
                                  children: [
                                    _dateField(),
                                    const SizedBox(height: 16),
                                    _bloodField(),
                                  ],
                                );
                              }
                              return Row(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Expanded(flex: 2, child: _dateField()),
                                  const SizedBox(width: 12),
                                  Expanded(child: _bloodField()),
                                ],
                              );
                            },
                          ),
                          const SizedBox(height: 16),
                          _label('Current address'),
                          Semantics(
                            key: _addressKey,
                            label: 'Current address',
                            child: TextField(
                              controller: _addr,
                              focusNode: _addressFocus,
                              keyboardType: TextInputType.multiline,
                              textInputAction: TextInputAction.newline,
                              scrollPadding: const EdgeInsets.all(24),
                              minLines: 3,
                              maxLines: 3,
                              style: _valueStyle.copyWith(
                                fontSize: 15,
                                height: 22 / 15,
                              ),
                              decoration: _decoration(
                                'House, street, area, city, PIN',
                                icon: LucideIcons.mapPin,
                              ),
                            ),
                          ),
                          const SizedBox(height: 16),
                          _surface(
                            Row(
                              children: [
                                const Tile(
                                  s: 44,
                                  bg: Colors.white,
                                  icon: LucideIcons.users,
                                  r: 14,
                                ),
                                const SizedBox(width: 12),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      const Text(
                                        'Emergency contact',
                                        style: TextStyle(
                                          fontFamily: 'Inter',
                                          fontSize: 15,
                                          fontWeight: FontWeight.w700,
                                          color: C.ink,
                                        ),
                                      ),
                                      const SizedBox(height: 2),
                                      Text(
                                        _contactsLoading
                                            ? 'Loading contacts…'
                                            : _contactsError
                                            ? 'Could not load contacts'
                                            : _ec == null
                                            ? 'Not added yet'
                                            : '${asString(_ec!['name'])} (${asString(_ec!['relationship'])}) · ${_mask(asString(_ec!['phone']))}',
                                        maxLines: 2,
                                        overflow: TextOverflow.ellipsis,
                                        style: const TextStyle(
                                          fontFamily: 'Inter',
                                          fontSize: 12,
                                          color: Color(0xFF333333),
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                                const SizedBox(width: 8),
                                Text(
                                  _contactsError
                                      ? 'Retry'
                                      : _ec == null
                                      ? 'Add'
                                      : 'Edit',
                                  style: const TextStyle(
                                    fontFamily: 'Inter',
                                    fontSize: 14,
                                    fontWeight: FontWeight.w700,
                                    color: C.green,
                                  ),
                                ),
                              ],
                            ),
                            color: const Color(0xFFEEF5DB),
                            onTap: _editContact,
                          ),
                          const SizedBox(height: 24),
                          SizedBox(
                            height: 56,
                            child: ElevatedButton(
                              onPressed: _busy ? null : _save,
                              style: ElevatedButton.styleFrom(
                                backgroundColor: C.green,
                                foregroundColor: Colors.white,
                                shape: const StadiumBorder(),
                                textStyle: const TextStyle(
                                  fontFamily: 'Inter',
                                  fontSize: 14,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                              child: Text(_busy ? 'SAVING…' : 'SAVE CHANGES'),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  InputDecoration _decoration(String hint, {required IconData icon}) =>
      InputDecoration(
        hintText: hint,
        hintStyle: const TextStyle(
          fontFamily: 'Inter',
          fontSize: 15,
          color: C.muted,
        ),
        prefixIcon: Icon(icon, size: 18, color: C.muted),
        filled: true,
        fillColor: Colors.white,
        contentPadding: const EdgeInsets.symmetric(
          horizontal: 16,
          vertical: 16,
        ),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(16),
          borderSide: const BorderSide(color: C.line),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(16),
          borderSide: const BorderSide(color: C.line),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(16),
          borderSide: const BorderSide(color: C.accent),
        ),
      );

  static String _mask(String phone) {
    final digits = phone.replaceAll(RegExp(r'\D'), '');
    if (digits.length < 10) return phone;
    return '+91 ••••• ${digits.substring(digits.length - 5)}';
  }
}
