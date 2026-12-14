import 'dart:async';

import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../core/api_client.dart';
import '../core/format.dart';
import '../l10n/generated/app_localizations.dart';
import '../state/app_state.dart';
import '../ui/design.dart';
import 'sos_screen.dart';

class SupportScreen extends StatefulWidget {
  const SupportScreen({super.key, required this.state});

  final AppState state;

  @override
  State<SupportScreen> createState() => _SupportScreenState();
}

class _SupportScreenState extends State<SupportScreen> {
  static const _issueKeys = ['unreachable', 'wrong_address', 'damaged', 'hub_delay'];

  static List<(IconData, String, String)> _faqList(AppLocalizations l) => [
        (LucideIcons.wallet, l.faqPaidQ, l.faqPaidA),
        (LucideIcons.fileText, l.faqDocQ, l.faqDocA),
        (LucideIcons.lock, l.faqCodeQ, l.faqCodeA),
        (LucideIcons.mapPin, l.faqZoneQ, l.faqZoneA),
        (LucideIcons.shield, l.faqCoverQ, l.faqCoverA),
      ];

  static String _issueLabel(AppLocalizations l, String key) => switch (key) {
        'unreachable' => l.issueUnreachable,
        'wrong_address' => l.issueWrongAddress,
        'damaged' => l.issueDamaged,
        _ => l.issueHubDelay,
      };

  static String _issueTopic(AppLocalizations l, String key) => switch (key) {
        'unreachable' => l.issueUnreachable,
        'wrong_address' => l.issueWrongAddress,
        'damaged' => l.issueDamaged,
        _ => l.issueHubDelay,
      };

  final _search = TextEditingController();
  Map<String, dynamic>? _order;
  String _issue = '';
  int _open = 0;
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _search.addListener(() => setState(() {}));
    _loadOrder();
  }

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  Future<void> _loadOrder() async {
    try {
      final res = await widget.state.api.get('/v1/orders', query: {'tab': 'active', 'limit': '1'});
      if (!mounted) return;
      final list = mapList(res);
      setState(() {
        _order = list.isEmpty ? null : list.first;
        _loading = false;
      });
    } catch (_) {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _report(String issueKey) async {
    final order = _order;
    if (order == null) {
      _chat();
      return;
    }
    final topic = _issueTopic(AppLocalizations.of(context), issueKey);
    setState(() => _issue = issueKey);
    try {
      final res = await widget.state.api.post('/v1/support/tickets', body: {
        'topic': topic,
        'message': '$topic on order #${asString(order['orderCode'])}.',
        'orderId': asString(order['id']),
      });
      if (!mounted) return;
      showToast(context, AppLocalizations.of(context).supportReported);
      final map = res is Map ? Map<String, dynamic>.from(res) : null;
      final ticket = map?['ticket'] is Map ? Map<String, dynamic>.from(map!['ticket'] as Map) : null;
      await Navigator.of(context).push(MaterialPageRoute(
        builder: (_) => SupportChatScreen(state: widget.state, ticketId: asString(ticket?['id']).isEmpty ? null : asString(ticket?['id'])),
      ));
    } catch (e) {
      if (mounted) {
        setState(() => _issue = '');
        showToast(context, e is ApiException ? e.message : AppLocalizations.of(context).errReport);
      }
    }
  }

  void _chat() {
    Navigator.of(context).push(MaterialPageRoute(
      builder: (_) => SupportChatScreen(state: widget.state),
    ));
  }

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final faqs = _faqList(l);
    final q = _search.text.trim().toLowerCase();
    final list = faqs.where((f) => q.isEmpty || '${f.$2} ${f.$3}'.toLowerCase().contains(q)).toList();
    final order = _order;
    final me = widget.state.partner ?? {};

    final issueLabels = _issueKeys.map((k) => _issueLabel(l, k)).toList();
    final scaler = MediaQuery.textScalerOf(context);
    var rowW = 0.0;
    var rows = 1;
    for (final label in issueLabels) {
      final tp = TextPainter(
        text: TextSpan(text: label, style: const TextStyle(fontFamily: 'Inter', fontSize: 13, fontWeight: FontWeight.w700)),
        textDirection: Directionality.of(context),
        textScaler: scaler,
      )..layout();
      final w = tp.width + 32 > 338 ? 338.0 : tp.width + 32;
      if (rowW > 0 && rowW + 9 + w > 338) {
        rows += 1;
        rowW = w;
      } else {
        rowW += (rowW > 0 ? 9 : 0) + w;
      }
    }
    final chipsH = rows * 40.0 + (rows - 1) * 8.0;
    final cardH = 65 + chipsH < 168 ? 168.0 : 65 + chipsH;
    final topicsLabelY = 409 + cardH + 15;
    final topicsTop = topicsLabelY + 22;
    final topicsH = 915 - topicsTop;

    return DesignCanvas(
      child: Stack(
        children: [
          const Backdrop(),
          BackBar(title: l.helpSupport),

          DBox(x: 20, y: 102, w: 372, h: 132, r: 28, gradient: const LinearGradient(colors: [Color(0xFF063A2A), Color(0xFF1F7945)], begin: Alignment.topLeft, end: Alignment.bottomRight), shadow: sh(18, 28, .2)),
          Positioned(
            left: 38,
            top: 121,
            width: 340,
            height: 28,
            child: FittedBox(
              fit: BoxFit.scaleDown,
              alignment: Alignment.centerLeft,
              child: Text(
                l.supportGreeting(firstName(asString(me['fullName']))),
                style: const TextStyle(fontFamily: 'Inter', fontSize: 20, fontWeight: FontWeight.w700, height: 28 / 20, color: Colors.white),
              ),
            ),
          ),
          DBox(
            x: 38,
            y: 160,
            w: 336,
            h: 56,
            r: 28,
            bg: Colors.white,
            child: Row(
              children: [
                const SizedBox(width: 16),
                const Icon(LucideIcons.search, size: 18, color: C.muted),
                const SizedBox(width: 10),
                Expanded(
                  child: TextField(
                    controller: _search,
                    style: const TextStyle(fontFamily: 'Inter', fontSize: 15, fontWeight: FontWeight.w600, color: C.ink),
                    decoration: InputDecoration(
                      filled: false,
                      border: InputBorder.none,
                      enabledBorder: InputBorder.none,
                      focusedBorder: InputBorder.none,
                      disabledBorder: InputBorder.none,
                      errorBorder: InputBorder.none,
                      focusedErrorBorder: InputBorder.none,
                      isDense: true,
                      contentPadding: EdgeInsets.zero,
                      hintText: l.searchSupportHint,
                      hintMaxLines: 1,
                      hintStyle: const TextStyle(color: C.muted, fontSize: 15, fontWeight: FontWeight.w600),
                    ),
                  ),
                ),
              ],
            ),
          ),

          for (var i = 0; i < 3; i++)
            Positioned(
              left: 20 + i * 127.5,
              top: 248,
              width: 117,
              height: 150,
              child: GestureDetector(
                behavior: HitTestBehavior.opaque,
                onTap: () {
                  switch (i) {
                    case 0:
                      _chat();
                    case 1:
                      showToast(context, l.helplineSoon);
                    case 2:
                      Navigator.of(context).push(MaterialPageRoute(builder: (_) => SosScreen(state: widget.state)));
                  }
                },
                child: Container(
                  padding: const EdgeInsets.fromLTRB(12, 12, 10, 8),
                  decoration: BoxDecoration(
                    color: i == 2 ? const Color(0xFFFFF5F3) : Colors.white,
                    borderRadius: BorderRadius.circular(22),
                    border: Border.all(color: i == 2 ? const Color(0xFFF5C9C4) : C.line),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      SizedBox(
                        width: 44,
                        height: 44,
                        child: Center(
                          child: Icon(
                            [LucideIcons.messageCircle, LucideIcons.phone, LucideIcons.alertTriangle][i],
                            size: 19,
                            color: i == 2 ? const Color(0xFFC92526) : C.green,
                          ),
                        ),
                      ),
                      const SizedBox(height: 8),
                      Text([l.chatLabel, l.callLabel, l.sosLabel][i],
                          style: TextStyle(fontFamily: 'Inter', fontSize: 14, fontWeight: FontWeight.w700, color: i == 2 ? const Color(0xFFC92526) : C.ink)),
                      const SizedBox(height: 4),
                      Text([l.chatSub, l.callSub, l.sosSub][i],
                          maxLines: 2,
                          style: const TextStyle(fontFamily: 'Inter', fontSize: 12, color: C.muted, height: 16 / 12)),
                    ],
                  ),
                ),
              ),
            ),

          DBox(x: 20, y: 409, w: 372, h: cardH, r: 24, bg: const Color(0xFFEEF5DB), border: Border.all(color: const Color(0xFFDDEBC3))),
          if (_loading)
            DTxt(l.checkingOrders, x: 36, y: 426, w: 340, s: 13, c: C.muted)
          else if (order != null) ...[
            DTxt(l.problemWithOrder(asString(order['orderCode'])), x: 36, y: 426, w: 334, s: 15, wt: FontWeight.w700, lh: 21, maxLines: 1, overflow: TextOverflow.ellipsis),
            Positioned(
              left: 37,
              top: 454,
              width: 338,
              child: Wrap(
                spacing: 9,
                runSpacing: 8,
                children: [
                  for (final key in _issueKeys)
                    GestureDetector(
                      onTap: () => _report(key),
                      child: ConstrainedBox(
                        constraints: const BoxConstraints(maxWidth: 338),
                        child: Container(
                          height: 40,
                          padding: const EdgeInsets.symmetric(horizontal: 15),
                          alignment: Alignment.center,
                          decoration: BoxDecoration(
                            color: _issue == key ? C.green : Colors.white,
                            borderRadius: BorderRadius.circular(20),
                            border: _issue == key ? null : Border.all(color: C.line),
                          ),
                          child: Text(
                            _issueLabel(l, key),
                            style: TextStyle(
                              fontFamily: 'Inter',
                              fontSize: 13,
                              fontWeight: FontWeight.w700,
                              color: _issue == key ? Colors.white : C.ink,
                            ),
                          ),
                        ),
                      ),
                    ),
                ],
              ),
            ),
          ] else ...[
            DTxt(l.noActiveOrder, x: 36, y: 426, s: 15, wt: FontWeight.w700, lh: 21),
            DTxt(l.supportNoOrderBody,
                x: 36, y: 452, w: 330, s: 13, lh: 19, c: C.muted, maxLines: 3),
            Btn(x: 36, y: 514, w: 160, h: 40, fs: 12, label: l.startChat, onTap: _chat),
          ],

          DTxt(l.popularTopics, x: 20, y: topicsLabelY, s: 11, wt: FontWeight.w700, lh: 15.4, c: C.accent, ls: 1.2),
          Positioned(
            left: 20,
            top: topicsTop,
            width: 372,
            height: topicsH,
            child: list.isEmpty
                ? SizedBox(
                    width: double.infinity,
                    child: Padding(
                      padding: const EdgeInsets.only(top: 24),
                      child: Text(
                        l.noTopicsMatch(_search.text.trim()),
                        textAlign: TextAlign.center,
                        style: const TextStyle(
                          fontFamily: 'Inter',
                          fontSize: 13,
                          fontWeight: FontWeight.w500,
                          color: C.muted,
                          height: 20 / 13,
                        ),
                      ),
                    ),
                  )
                : ListView.separated(
                    scrollDirection: Axis.vertical,
                    padding: const EdgeInsets.only(bottom: 96),
                    physics: const AlwaysScrollableScrollPhysics(
                      parent: ClampingScrollPhysics(),
                    ),
                    itemCount: list.length,
                    separatorBuilder: (_, _) =>
                        const SizedBox(height: 10),
                    itemBuilder: (_, i) => _faq(
                      list[i],
                      faqs.indexOf(list[i]),
                    ),
                  ),
          ),
        ],
      ),
    );
  }

  Widget _faq((IconData, String, String) f, int index) {
    final open = _open == index;

    return Container(
      width: double.infinity,
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: C.line, width: 1),
      ),
      child: Material(
        color: Colors.transparent,
        borderRadius: BorderRadius.circular(18),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: () => setState(() => _open = open ? -1 : index),
          child: Padding(
            padding: const EdgeInsets.fromLTRB(14, 10, 14, 10),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Row(
                  crossAxisAlignment: CrossAxisAlignment.center,
                  children: [
                    SizedBox(
                      width: 40,
                      height: 40,
                      child: Center(
                        child: Icon(f.$1, size: 19, color: C.green),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Text(
                        f.$2,
                        textAlign: TextAlign.left,
                        softWrap: true,
                        style: const TextStyle(
                          fontFamily: 'Inter',
                          fontSize: 14,
                          fontWeight: FontWeight.w700,
                          color: C.ink,
                          height: 1.35,
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    SizedBox(
                      width: 24,
                      height: 40,
                      child: Center(
                        child: Icon(
                          open
                              ? LucideIcons.chevronUp
                              : LucideIcons.chevronDown,
                          size: 17,
                          color: const Color(0xFF8A988F),
                        ),
                      ),
                    ),
                  ],
                ),
                if (open) ...[
                  const SizedBox(height: 8),
                  Padding(
                    // Start the answer exactly below the question text.
                    padding: const EdgeInsets.only(left: 50, right: 32),
                    child: SizedBox(
                      width: double.infinity,
                      child: Text(
                        f.$3,
                        textAlign: TextAlign.left,
                        softWrap: true,
                        style: const TextStyle(
                          fontFamily: 'Inter',
                          fontSize: 12.5,
                          color: C.muted,
                          height: 1.45,
                        ),
                      ),
                    ),
                  ),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class SupportChatScreen extends StatefulWidget {
  const SupportChatScreen({super.key, required this.state, this.ticketId, this.topic});

  final AppState state;
  final String? ticketId;
  final String? topic;

  @override
  State<SupportChatScreen> createState() => _SupportChatScreenState();
}

class _SupportChatScreenState extends State<SupportChatScreen> {
  String? _ticketId;
  List<Map<String, dynamic>> _messages = [];
  final _draft = TextEditingController();
  bool _busy = false;
  Timer? _poll;

  @override
  void initState() {
    super.initState();
    _ticketId = widget.ticketId;
    _load();
    _poll = Timer.periodic(const Duration(seconds: 10), (_) => _load(quiet: true));
  }

  @override
  void dispose() {
    _poll?.cancel();
    _draft.dispose();
    super.dispose();
  }

  Future<void> _load({bool quiet = false}) async {
    try {
      if (_ticketId == null) {
        final res = await widget.state.api.get('/v1/support/tickets');
        if (!mounted) return;
        final tickets = mapList(res);
        Map<String, dynamic>? open;
        for (final t in tickets) {
          if (asString(t['status']) != 'closed') {
            open = t;
            break;
          }
        }
        if (open != null) {
          _ticketId = asString(open['id']);
        } else {
          return;
        }
      }
      final res = await widget.state.api.get('/v1/support/tickets/$_ticketId');
      if (!mounted) return;
      final map = res is Map ? Map<String, dynamic>.from(res) : null;
      setState(() => _messages = mapList(map?['messages']));
    } catch (e) {
      if (!quiet && mounted) showToast(context, e is ApiException ? e.message : AppLocalizations.of(context).errLoadConversation);
    }
  }

  Future<void> _send([String? text]) async {
    final msg = (text ?? _draft.text).trim();
    if (msg.isEmpty || _busy) return;
    setState(() => _busy = true);
    try {
      if (_ticketId == null) {
        final res = await widget.state.api.post('/v1/support/tickets', body: {
          'topic': widget.topic ?? AppLocalizations.of(context).generalHelp,
          'message': msg,
        });
        final map = res is Map ? Map<String, dynamic>.from(res) : null;
        final ticket = map?['ticket'] is Map ? Map<String, dynamic>.from(map!['ticket'] as Map) : null;
        _ticketId = asString(ticket?['id']);
        _messages = mapList(map?['messages']);
      } else {
        final res = await widget.state.api.post('/v1/support/tickets/$_ticketId/messages', body: {'message': msg});
        if (res is Map) _messages = [..._messages, Map<String, dynamic>.from(res)];
      }
      if (!mounted) return;
      _draft.clear();
      setState(() {});
    } catch (e) {
      if (mounted) showToast(context, e is ApiException ? e.message : AppLocalizations.of(context).errSendMessage);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final me = widget.state.partner ?? {};
    final greeting = {
      'id': '0',
      'sender': 'bot',
      'body': l.supportBotGreeting(firstName(asString(me['fullName']))),
      'createdAt': '',
    };
    final all = [greeting, ..._messages];

    return DesignCanvas(
      child: Stack(
        children: [
          const Backdrop(),
          BackBar(title: l.supportChatTitle),
          DTxt(
            _ticketId != null ? l.agentsReplySoon : l.startConversation,
            x: 20,
            y: 108,
            w: 372,
            s: 10.5,
            wt: FontWeight.w700,
            lh: 14,
            c: C.green,
            ls: 1,
          ),
          Positioned(
            left: 20,
            top: 142,
            width: 372,
            height: 540,
            child: ListView.separated(
              reverse: false,
              itemCount: all.length,
              separatorBuilder: (_, _) => const SizedBox(height: 10),
              itemBuilder: (_, i) {
                final m = all[i];
                final mine = asString(m['sender']) == 'partner';
                return Align(
                  alignment: mine ? Alignment.centerRight : Alignment.centerLeft,
                  child: Container(
                    constraints: const BoxConstraints(maxWidth: 300),
                    padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                    decoration: BoxDecoration(
                      color: mine ? C.green : Colors.white,
                      borderRadius: BorderRadius.circular(20),
                      border: mine ? null : Border.all(color: C.line),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(asString(m['body']),
                            style: TextStyle(
                                fontFamily: 'Inter', fontSize: 14.5, color: mine ? Colors.white : C.ink, height: 22 / 14.5)),
                        if (asString(m['createdAt']).isNotEmpty) ...[
                          const SizedBox(height: 4),
                          Text(dateTime(m['createdAt']),
                              style: TextStyle(
                                  fontFamily: 'Inter', fontSize: 10.5, fontWeight: FontWeight.w600,
                                  color: mine ? const Color(0xCCFFFFFF) : C.muted)),
                        ],
                      ],
                    ),
                  ),
                );
              },
            ),
          ),
          Positioned(
            left: 20,
            top: 696,
            width: 274,
            height: 92,
            child: Container(
              decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(20), border: Border.all(color: C.line)),
              padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 14),
              child: TextField(
                controller: _draft,
                maxLines: null,
                textAlignVertical: TextAlignVertical.top,
                style: const TextStyle(fontFamily: 'Inter', fontSize: 13, color: C.ink, height: 19 / 13),
                decoration: InputDecoration(
                  filled: false,
                  border: InputBorder.none,
                  enabledBorder: InputBorder.none,
                  focusedBorder: InputBorder.none,
                  disabledBorder: InputBorder.none,
                  errorBorder: InputBorder.none,
                  focusedErrorBorder: InputBorder.none,
                  isCollapsed: true,
                  contentPadding: EdgeInsets.zero,
                  hintText: l.typeYourMessage,
                  hintStyle: const TextStyle(color: C.muted, fontSize: 13),
                ),
                onSubmitted: (_) => _send(),
              ),
            ),
          ),
          Positioned(
            left: 304,
            top: 696,
            width: 88,
            height: 92,
            child: GestureDetector(
              onTap: _busy ? null : () => _send(),
              child: Container(
                decoration: BoxDecoration(color: _busy ? C.tint5 : C.green, borderRadius: BorderRadius.circular(20)),
                alignment: Alignment.center,
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 6),
                  child: FittedBox(
                    fit: BoxFit.scaleDown,
                    child: Text(
                      _busy ? '...' : l.sendBtn,
                      style: const TextStyle(fontFamily: 'Inter', fontSize: 12, fontWeight: FontWeight.w700, color: Colors.white),
                    ),
                  ),
                ),
              ),
            ),
          ),
          for (var i = 0; i < 2; i++)
            Positioned(
              left: 20 + i * 192,
              top: 812,
              width: 180,
              height: 52,
              child: GestureDetector(
                onTap: () => _send(l.chatNeedHelp([l.verificationBtn, l.payoutsBtn][i])),
                child: Container(
                  decoration: BoxDecoration(color: C.green, borderRadius: BorderRadius.circular(20)),
                  alignment: Alignment.center,
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 8),
                    child: FittedBox(
                      fit: BoxFit.scaleDown,
                      child: Text(
                        [l.verificationBtn, l.payoutsBtn][i],
                        style: const TextStyle(fontFamily: 'Inter', fontSize: 13, fontWeight: FontWeight.w700, color: Colors.white),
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
}




