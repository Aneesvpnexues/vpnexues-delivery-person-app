import 'dart:math' as math;

import 'package:flutter/material.dart' hide Text;
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../core/api_client.dart';
import '../core/format.dart';
import '../state/app_state.dart';
import '../ui/design.dart';
import 'add_payout_screen.dart';
import '../i18n/tr_text.dart';

class BankScreen extends StatefulWidget {
  const BankScreen({super.key, required this.state});

  final AppState state;

  @override
  State<BankScreen> createState() => _BankScreenState();
}

class _BankScreenState extends State<BankScreen> {
  List _methods = [];
  Map<String, dynamic>? _pan;
  bool _loading = true;
  bool _methodsFailed = false;
  bool _documentsFailed = false;
  int _loadGeneration = 0;
  late int _session;
  // One payout-method mutation at a time so a double tap cannot fire two
  // conflicting requests (e.g. make-primary then remove).
  bool _actionBusy = false;
  Map<String, dynamic>? _pick;

  @override
  void initState() {
    super.initState();
    _session = widget.state.sessionRevision;
    widget.state.addListener(_onStateChanged);
    _load();
  }

  @override
  void dispose() {
    widget.state.removeListener(_onStateChanged);
    super.dispose();
  }

  void _onStateChanged() {
    if (!mounted) return;
    if (_session != widget.state.sessionRevision) {
      _onSessionChanged();
    }
    final localPan = widget.state.getLocalDocument('pan');
    if (localPan != null && !_samePan(_pan, localPan)) {
      setState(() => _pan = localPan);
    }
  }

  void _onSessionChanged() {
    _session = widget.state.sessionRevision;
    _loadGeneration++;
    setState(() {
      _methods = [];
      _pan = null;
      _pick = null;
      _loading = false;
      _methodsFailed = false;
      _documentsFailed = false;
    });
    if (widget.state.loggedIn) _load();
  }

  static bool _samePan(Map<String, dynamic>? a, Map<String, dynamic>? b) {
    if (identical(a, b)) return true;
    if (a == null || b == null) return a == b;
    return asString(a['status']) == asString(b['status']) &&
        asString(a['numberMasked']) == asString(b['numberMasked']) &&
        asString(a['fileName']) == asString(b['fileName']);
  }

  static bool _panIsAdded(Map<String, dynamic>? pan) {
    if (pan == null) return false;
    final status = asString(pan['status']).toLowerCase().replaceAll(' ', '_');
    return const {
      'uploaded',
      'submitted',
      'under_review',
      'in_review',
      'verified',
      'pending',
    }.contains(status);
  }

  Future<void> _load() async {
    if (!mounted) return;
    final generation = ++_loadGeneration;
    final session = widget.state.sessionRevision;
    setState(() {
      _loading = true;
      _methodsFailed = false;
      _documentsFailed = false;
    });
    bool current() => mounted && generation == _loadGeneration &&
        session == widget.state.sessionRevision;
    Future<void> methods() async {
      try {
        final result = await widget.state.api.get('/v1/payout-methods');
        if (current()) setState(() => _methods = mapList(result));
      } catch (_) {
        if (current()) setState(() => _methodsFailed = true);
      }
    }
    Future<void> documents() async {
      try {
        final result = await widget.state.loadDocumentStatus();
        final pan = result.documents.where((d) => asString(d['type']) == 'pan');
        // Local session/selected PAN overlays backend so uploaded PAN is reflected.
        final localPan = widget.state.getLocalDocument('pan');
        if (current()) {
          setState(() {
            _pan = localPan ?? (pan.isEmpty ? null : pan.first);
          });
        }
      } catch (_) {
        if (current()) {
          // Fall back to any locally saved PAN so the screen still reflects uploads.
          final localPan = widget.state.getLocalDocument('pan');
          setState(() {
            _pan = localPan ?? _pan;
            _documentsFailed = true;
          });
        }
      }
    }
    await Future.wait([methods(), documents()]);
    if (current()) setState(() => _loading = false);
  }

  static String methodName(Map<String, dynamic> m) =>
      asString(m['type']) == 'upi'
          ? scalarText(m['upiVpa'])
          : '${asString(m['bankName'], 'Bank')} •• ${asString(m['accountLast4'])}';

  Future<void> _makePrimary(Map<String, dynamic> m) async {
    if (_actionBusy) return;
    setState(() => _actionBusy = true);
    try {
      await widget.state.api
          .put('/v1/payout-methods/${asString(m['id'])}/primary');
      if (!mounted) return;
      setState(() => _pick = null);
      showToast(context, asString(m['type']) == 'upi'
          ? 'Your primary UPI account has been updated successfully.'
          : 'Your primary bank account has been updated successfully.');
      await _load();
    } catch (e) {
      if (mounted) {
        showToast(
          context,
          e is ApiException ? e.message : 'Could not update the account',
        );
      }
    } finally {
      if (mounted) setState(() => _actionBusy = false);
    }
  }

  Future<void> _remove(Map<String, dynamic> m) async {
    if (_actionBusy) return;
    setState(() => _actionBusy = true);
    try {
      await widget.state.api.delete('/v1/payout-methods/${asString(m['id'])}');
      if (!mounted) return;
      setState(() => _pick = null);
      showToast(context, 'Payout method removed');
      await _load();
    } catch (e) {
      if (mounted) {
        showToast(
          context,
          e is ApiException ? e.message : 'Could not remove the account',
        );
      }
    } finally {
      if (mounted) setState(() => _actionBusy = false);
    }
  }

  Future<void> _add(String mode) async {
    final session = widget.state.sessionRevision;
    final saved = await Navigator.of(context).push<bool>(
      MaterialPageRoute(
        builder: (_) => AddPayoutScreen(state: widget.state, mode: mode),
      ),
    );
    if (mounted && session == widget.state.sessionRevision && saved == true) {
      await _load();
    }
  }

  @override
  Widget build(BuildContext context) {
    final primary = _methods.where((m) => asBool(m['isPrimary'])).toList();
    final main = primary.isNotEmpty
        ? primary.first
        : (_methods.isNotEmpty ? _methods.first : null);
    final others = _methods.where((m) => m != main).toList();
    final ordered = main == null ? [] : [main, ...others];
    final pan = _pan;

    return Scaffold(
      backgroundColor: C.bg,
      body: Stack(
        children: [
          SingleChildScrollView(
            physics: const ClampingScrollPhysics(),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                _buildHeader(context),
                Padding(
                  padding: EdgeInsets.fromLTRB(
                    20,
                    20,
                    20,
                    28 + MediaQuery.of(context).padding.bottom,
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      // Primary payout card
                      if (_methodsFailed || _documentsFailed)
                        TextButton(
                          onPressed: _load,
                          child: Text(_methodsFailed
                              ? 'Could not load payout methods. Retry'
                              : 'Could not load document status. Retry'),
                        ),
                      _buildPrimaryCard(main),
                      const SizedBox(height: 18),

                      // Saved payout methods list
                      if (ordered.isNotEmpty) ...[
                        for (var i = 0; i < ordered.length; i++) ...[
                          if (i > 0) const SizedBox(height: 10),
                          _buildMethodTile(ordered[i]),
                        ],
                        const SizedBox(height: 18),
                      ],

                      // Payout info & settings card
                      Container(
                        decoration: BoxDecoration(
                          color: Colors.white,
                          borderRadius: BorderRadius.circular(24),
                          border: Border.all(color: C.line),
                          boxShadow: sh(8, 20, .04),
                        ),
                        child: ClipRRect(
                          borderRadius: BorderRadius.circular(24),
                          child: Material(
                            color: Colors.transparent,
                            child: Column(
                              children: [
                                InkWell(
                                  onTap: () => showToast(
                                    context,
                                    'Instant withdrawals are available in the Earnings tab',
                                  ),
                                  child: Padding(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 16,
                                      vertical: 15,
                                    ),
                                    child: Row(
                                      children: [
                                        const Expanded(
                                          child: Column(
                                            crossAxisAlignment:
                                                CrossAxisAlignment.start,
                                            children: [
                                              Text(
                                                'Payout schedule',
                                                style: TextStyle(
                                                  fontFamily: 'Inter',
                                                  fontSize: 15,
                                                  fontWeight: FontWeight.w700,
                                                  color: C.ink,
                                                ),
                                              ),
                                              SizedBox(height: 3),
                                              Text(
                                                'Every Monday · automatic',
                                                style: TextStyle(
                                                  fontFamily: 'Inter',
                                                  fontSize: 12,
                                                  color: C.muted,
                                                ),
                                              ),
                                            ],
                                          ),
                                        ),
                                        const SizedBox(width: 10),
                                        const Text(
                                          'Withdraw',
                                          style: TextStyle(
                                            fontFamily: 'Inter',
                                            fontSize: 14,
                                            fontWeight: FontWeight.w700,
                                            color: C.green,
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                ),
                                const Divider(
                                  height: 1,
                                  thickness: 1,
                                  indent: 16,
                                  endIndent: 16,
                                  color: C.tint5,
                                ),
                                InkWell(
                                  onTap: () => showToast(
                                    context,
                                    !_panIsAdded(pan)
                                        ? 'Upload your PAN in My documents'
                                        : 'PAN ${asString(pan?['numberMasked']).isNotEmpty ? asString(pan?['numberMasked']) : 'document'} is ${asString(pan?['status'], 'uploaded').replaceAll('_', ' ')}',
                                  ),
                                  child: Padding(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 16,
                                      vertical: 15,
                                    ),
                                    child: Row(
                                      children: [
                                        Expanded(
                                          child: Column(
                                            crossAxisAlignment:
                                                CrossAxisAlignment.start,
                                            children: [
                                              const Text(
                                                'PAN linked for TDS',
                                                style: TextStyle(
                                                  fontFamily: 'Inter',
                                                  fontSize: 15,
                                                  fontWeight: FontWeight.w700,
                                                  color: C.ink,
                                                ),
                                              ),
                                              const SizedBox(height: 3),
                                              Text(
                                                !_panIsAdded(pan)
                                                    ? 'Add your PAN in Documents'
                                                    : asString(pan?['numberMasked']).isNotEmpty
                                                        ? '${asString(pan?['numberMasked'])} - ${asString(pan?['status'], 'uploaded').replaceAll('_', ' ')}'
                                                        : 'PAN ${asString(pan?['status'], 'uploaded').replaceAll('_', ' ')}',
                                                maxLines: 1,
                                                overflow: TextOverflow.ellipsis,
                                                style: const TextStyle(
                                                  fontFamily: 'Inter',
                                                  fontSize: 12,
                                                  color: C.muted,
                                                ),
                                              ),
                                            ],
                                          ),
                                        ),
                                        if (_panIsAdded(pan)) ...[
                                          const SizedBox(width: 10),
                                          Builder(builder: (_) {
                                            final status = asString(pan?['status']).toLowerCase().replaceAll(' ', '_');
                                            final verified = status == 'verified';
                                            return Pill(
                                              label: verified
                                                  ? 'Linked'
                                                  : (status == 'uploaded' ? 'Uploaded' : 'In review'),
                                              bg: verified ? pillOk.bg : pillWarn.bg,
                                              fg: verified ? pillOk.fg : pillWarn.fg,
                                              dot: verified ? pillOk.fg : pillWarn.fg,
                                            );
                                          }),
                                        ],
                                      ],
                                    ),
                                  ),
                                ),
                                const Divider(
                                  height: 1,
                                  thickness: 1,
                                  indent: 16,
                                  endIndent: 16,
                                  color: C.tint5,
                                ),
                                InkWell(
                                  onTap: () => showToast(
                                    context,
                                    'View full payout history in the Earnings tab',
                                  ),
                                  child: const Padding(
                                    padding: EdgeInsets.symmetric(
                                      horizontal: 16,
                                      vertical: 15,
                                    ),
                                    child: Row(
                                      children: [
                                        Expanded(
                                          child: Column(
                                            crossAxisAlignment:
                                                CrossAxisAlignment.start,
                                            children: [
                                              Text(
                                                'Payout history',
                                                style: TextStyle(
                                                  fontFamily: 'Inter',
                                                  fontSize: 15,
                                                  fontWeight: FontWeight.w700,
                                                  color: C.ink,
                                                ),
                                              ),
                                              SizedBox(height: 3),
                                              Text(
                                                'Every payout with its bank reference',
                                                style: TextStyle(
                                                  fontFamily: 'Inter',
                                                  fontSize: 12,
                                                  color: C.muted,
                                                ),
                                              ),
                                            ],
                                          ),
                                        ),
                                        SizedBox(width: 8),
                                        Icon(
                                          LucideIcons.chevronRight,
                                          size: 16,
                                          color: Color(0xFF8A988F),
                                        ),
                                      ],
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(height: 20),

                      // Action buttons
                      _OutlineActionButton(
                        icon: LucideIcons.plus,
                        label: 'ADD BANK ACCOUNT',
                        onTap: () => _add('bank'),
                      ),
                      const SizedBox(height: 12),
                      _OutlineActionButton(
                        icon: LucideIcons.zap,
                        label: 'ADD UPI ID',
                        onTap: () => _add('upi'),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),

          if (_pick != null)
            Modal(
              onClose: () => setState(() => _pick = null),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text(
                    methodName(_pick!),
                    style: const TextStyle(
                      fontFamily: 'Inter',
                      fontSize: 18,
                      fontWeight: FontWeight.w700,
                      color: C.ink,
                    ),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    asBool(_pick!['isPrimary'])
                        ? 'This is your primary payout account.'
                        : 'Make this your primary account, or remove it.',
                    style: const TextStyle(
                      fontFamily: 'Inter',
                      fontSize: 13,
                      fontWeight: FontWeight.w500,
                      color: C.muted,
                      height: 19 / 13,
                    ),
                  ),
                  const SizedBox(height: 18),
                  if (!asBool(_pick!['isPrimary'])) ...[
                    SizedBox(
                      height: 48,
                      child: ElevatedButton.icon(
                        onPressed:
                            _actionBusy ? null : () => _makePrimary(_pick!),
                        icon: const Icon(LucideIcons.star, size: 17),
                        label: Text(
                          _actionBusy ? 'PLEASE WAIT…' : 'MAKE PRIMARY',
                          style: TextStyle(
                            fontFamily: 'Inter',
                            fontSize: 13.5,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        style: ElevatedButton.styleFrom(
                          backgroundColor: C.green,
                          foregroundColor: Colors.white,
                          elevation: 0,
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(16),
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(height: 10),
                  ],
                  SizedBox(
                    height: 48,
                    child: ElevatedButton.icon(
                      onPressed: _actionBusy
                          ? null
                          : asBool(_pick!['isPrimary'])
                              ? () => showToast(
                                    context,
                                    'Choose another primary account first',
                                  )
                              : () => _remove(_pick!),
                      icon: const Icon(LucideIcons.trash2, size: 17),
                      label: Text(
                        _actionBusy
                            ? 'PLEASE WAIT…'
                            : asBool(_pick!['isPrimary'])
                                ? 'PRIMARY CAN’T BE REMOVED'
                                : 'REMOVE',
                        style: const TextStyle(
                          fontFamily: 'Inter',
                          fontSize: 13.5,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      style: ElevatedButton.styleFrom(
                        backgroundColor: asBool(_pick!['isPrimary'])
                            ? const Color(0xFFE7ECE6)
                            : const Color(0xFFC92526),
                        foregroundColor: asBool(_pick!['isPrimary'])
                            ? C.muted
                            : Colors.white,
                        elevation: 0,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(16),
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
        ],
      ),
    );
  }

  Widget _buildHeader(BuildContext context) {
    final topPad = MediaQuery.of(context).padding.top;

    return ClipRRect(
      borderRadius: const BorderRadius.vertical(bottom: Radius.circular(32)),
      child: Container(
        width: double.infinity,
        decoration: const BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [Color(0xFF083F2A), Color(0xFF1F7945)],
          ),
        ),
        child: Stack(
          children: [
            Positioned(
              right: 15,
              top: 18,
              width: 90,
              height: 120,
              child: Transform.rotate(
                angle: 25 * math.pi / 180,
                child: Container(
                  decoration: BoxDecoration(
                    color: const Color(0x3878B43C),
                    borderRadius: BorderRadius.circular(65),
                  ),
                ),
              ),
            ),
            Padding(
              padding: EdgeInsets.fromLTRB(20, topPad + 14, 20, 22),
              child: Row(
                children: [
                  Material(
                    color: const Color(0x24FFFFFF),
                    shape: const CircleBorder(),
                    child: InkWell(
                      customBorder: const CircleBorder(),
                      onTap: () => Navigator.of(context).maybePop(),
                      child: const SizedBox(
                        width: 42,
                        height: 42,
                        child: Icon(
                          LucideIcons.arrowLeft,
                          size: 19,
                          color: Colors.white,
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 14),
                  const Expanded(
                    child: Text(
                      'Bank & UPI',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontFamily: 'Inter',
                        fontSize: 20,
                        fontWeight: FontWeight.w700,
                        color: Colors.white,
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

  Widget _buildPrimaryCard(Map<String, dynamic>? main) {
    final isUpi = main != null && asString(main['type']) == 'upi';

    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(28),
        gradient: const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [Color(0xFF0A4A30), Color(0xFF2F7A3B), Color(0xFF479440)],
        ),
        boxShadow: sh(18, 28, .2),
      ),
      child: main != null
          ? Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        isUpi
                            ? 'UPI'
                            : asString(main['bankName'], 'Bank account'),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontFamily: 'Inter',
                          fontSize: 17,
                          fontWeight: FontWeight.w700,
                          color: Colors.white,
                        ),
                      ),
                    ),
                    const SizedBox(width: 10),
                    if (asBool(main['isPrimary']))
                      Pill(
                        label: 'Primary',
                        bg: C.yellow,
                        fg: const Color(0xFF3A3E34),
                        dot: C.green,
                      ),
                  ],
                ),
                const SizedBox(height: 18),
                Container(
                  width: 40,
                  height: 30,
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(8),
                    gradient: const LinearGradient(
                      begin: Alignment.topLeft,
                      end: Alignment.bottomRight,
                      colors: [Color(0xFFF3D721), Color(0xFFC4A300)],
                    ),
                  ),
                ),
                const SizedBox(height: 14),
                Text(
                  isUpi
                      ? scalarText(main['upiVpa'])
                      : '••••  ••••  ${asString(main['accountLast4'])}',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontFamily: 'Inter',
                    fontSize: isUpi ? 18 : 22,
                    fontWeight: FontWeight.w700,
                    color: Colors.white,
                    letterSpacing: isUpi ? 0 : 3.5,
                  ),
                ),
                const SizedBox(height: 18),
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        isUpi
                            ? (asString(main['verification']) == 'verified'
                                ? 'VERIFIED'
                                : asString(main['verification']) == 'failed' ||
                                      asString(main['verification']) == 'rejected'
                                    ? 'VERIFICATION FAILED'
                                    : asString(main['verification']) == 'pending'
                                        ? 'VERIFICATION PENDING'
                                        : 'VERIFICATION STATUS UNAVAILABLE')
                            : '${asString(main['accountHolderName']).toUpperCase()} · ${asString(main['accountType']).toUpperCase()}',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontFamily: 'Inter',
                          fontSize: 12,
                          fontWeight: FontWeight.w500,
                          color: Color(0xFFDFEEE0),
                        ),
                      ),
                    ),
                    if (!isUpi && asString(main['ifsc']).isNotEmpty) ...[
                      const SizedBox(width: 10),
                      Text(
                        asString(main['ifsc']),
                        style: const TextStyle(
                          fontFamily: 'Inter',
                          fontSize: 12,
                          fontWeight: FontWeight.w500,
                          color: Color(0xFFDFEEE0),
                        ),
                      ),
                    ],
                  ],
                ),
              ],
            )
          : Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  _loading ? 'Loading…' : _methodsFailed ? 'Payout accounts unavailable' : 'No payout account yet',
                  style: const TextStyle(
                    fontFamily: 'Inter',
                    fontSize: 20,
                    fontWeight: FontWeight.w700,
                    color: Colors.white,
                  ),
                ),
                const SizedBox(height: 8),
                const Text(
                  'Add a bank account or UPI ID to receive your weekly and instant payouts.',
                  style: TextStyle(
                    fontFamily: 'Inter',
                    fontSize: 13,
                    height: 19 / 13,
                    color: Color(0xFFDFEEE0),
                  ),
                ),
                if (!_loading) ...[
                  const SizedBox(height: 20),
                  ElevatedButton.icon(
                    onPressed: () => _add('bank'),
                    icon: const Icon(LucideIcons.plus, size: 16),
                    label: const Text(
                      'ADD ACCOUNT',
                      style: TextStyle(
                        fontFamily: 'Inter',
                        fontSize: 12.5,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: C.yellow,
                      foregroundColor: const Color(0xFF3A3E34),
                      elevation: 0,
                      padding: const EdgeInsets.symmetric(
                        horizontal: 18,
                        vertical: 12,
                      ),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(14),
                      ),
                    ),
                  ),
                ],
              ],
            ),
    );
  }

  Widget _buildMethodTile(Map<String, dynamic> m) {
    final verified = asString(m['verification']) == 'verified';
    final failed = asString(m['verification']) == 'failed';
    final pending = asString(m['verification']) == 'pending';

    return Material(
      color: Colors.white,
      borderRadius: BorderRadius.circular(24),
      child: InkWell(
        onTap: () => setState(() => _pick = m),
        borderRadius: BorderRadius.circular(24),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(24),
            border: Border.all(color: C.line),
            boxShadow: sh(8, 20, .04),
          ),
          child: Row(
            children: [
              Container(
                width: 44,
                height: 44,
                decoration: BoxDecoration(
                  color: const Color(0xFFEEF5DB),
                  borderRadius: BorderRadius.circular(14),
                ),
                alignment: Alignment.center,
                child: Icon(
                  asString(m['type']) == 'upi'
                      ? LucideIcons.zap
                      : LucideIcons.landmark,
                  size: 19,
                  color: C.green,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      methodName(m),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontFamily: 'Inter',
                        fontSize: 15,
                        fontWeight: FontWeight.w700,
                        color: C.ink,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      '${asString(m['type']) == 'upi' ? 'UPI' : 'Bank'}${parseDate(m['createdAt']) == null ? '' : ' · added ${dateOnly(m['createdAt'])}'}${asBool(m['isPrimary']) ? ' · primary' : asBool(m['isBackup']) ? ' · backup' : ''}',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontFamily: 'Inter',
                        fontSize: 12,
                        color: C.muted,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              Pill(
                label: verified ? 'Verified' : failed ? 'Failed' : pending ? 'Pending' : 'Unknown',
                bg: verified
                    ? pillOk.bg
                    : failed
                        ? pillBad.bg
                        : pillWarn.bg,
                fg: verified
                    ? pillOk.fg
                    : failed
                        ? pillBad.fg
                        : pillWarn.fg,
                dot: verified
                    ? pillOk.fg
                    : failed
                        ? pillBad.fg
                        : pillWarn.fg,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _OutlineActionButton extends StatelessWidget {
  const _OutlineActionButton({
    required this.icon,
    required this.label,
    required this.onTap,
  });

  final IconData icon;
  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: 54,
      child: OutlinedButton.icon(
        onPressed: onTap,
        icon: Icon(icon, size: 18, color: C.green),
        label: Text(
          label,
          style: const TextStyle(
            fontFamily: 'Inter',
            fontSize: 14,
            fontWeight: FontWeight.w700,
            letterSpacing: 0.5,
            color: C.green,
          ),
        ),
        style: OutlinedButton.styleFrom(
          backgroundColor: Colors.white,
          side: const BorderSide(color: C.line, width: 1.3),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(18),
          ),
        ),
      ),
    );
  }
}
