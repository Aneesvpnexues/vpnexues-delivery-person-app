import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../core/api_client.dart';
import '../state/app_state.dart';
import '../ui/design.dart';

class ResetPasswordScreen extends StatefulWidget {
  const ResetPasswordScreen({super.key, required this.state});

  final AppState state;

  @override
  State<ResetPasswordScreen> createState() => _ResetPasswordScreenState();
}

class _ResetPasswordScreenState extends State<ResetPasswordScreen> {
  final _phone = TextEditingController();
  final _code = TextEditingController();
  final _password = TextEditingController();
  bool _sent = false;
  bool _loading = false;
  bool _obscurePw = true;
  String? _devCode;

  @override
  void dispose() {
    _phone.dispose();
    _code.dispose();
    _password.dispose();
    super.dispose();
  }

  Future<void> _send() async {
    final phone = _phone.text.trim();
    if (phone.replaceAll(RegExp(r'\D'), '').length != 10) {
      showToast(context, 'Enter your 10-digit mobile number');
      return;
    }
    setState(() => _loading = true);
    try {
      final res = await widget.state.resetStart(phone);
      if (!mounted) return;
      final dev = res['devCode']?.toString();
      setState(() {
        _sent = true;
        _devCode = dev;
        if (dev != null) _code.text = dev;
      });
    } catch (e) {
      if (!mounted) return;
      showToast(context, e is ApiException ? e.message : 'Could not send the code');
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _reset() async {
    final phone = _phone.text.trim();
    final code = _code.text.trim();
    if (code.length != 6) {
      showToast(context, 'Enter the 6-digit code');
      return;
    }
    final pw = _password.text;
    if (pw.length < 8 ||
        !RegExp(r'[A-Z]').hasMatch(pw) ||
        !RegExp(r'\d').hasMatch(pw) ||
        !RegExp(r'[^A-Za-z0-9]').hasMatch(pw)) {
      showToast(context, 'Use 8+ characters with an uppercase letter, a number and a symbol');
      return;
    }
    setState(() => _loading = true);
    try {
      await widget.state.resetVerify(phone, code, pw);
      if (!mounted) return;
      showToast(context, 'Password updated. Sign in with your new password.');
      Navigator.of(context).pop();
    } catch (e) {
      if (!mounted) return;
      showToast(context, e is ApiException ? e.message : 'Could not reset the password');
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final media = MediaQuery.of(context);
    final keyboardInset = media.viewInsets.bottom;
    final bottomSafe = media.padding.bottom;
    final topPad = math.max(14.0, media.padding.top + 10);

    return GestureDetector(
      onTap: () => FocusScope.of(context).unfocus(),
      behavior: HitTestBehavior.translucent,
      child: Scaffold(
        resizeToAvoidBottomInset: false,
        backgroundColor: C.bg,
        body: Stack(
          children: [
            // Full-bleed decorative backdrop immune to keyboard resizing
            const Positioned.fill(
              child: IgnorePointer(
                child: FittedBox(
                  fit: BoxFit.cover,
                  alignment: Alignment.topCenter,
                  child: SizedBox(
                    width: kDesignW,
                    height: kDesignH,
                    child: Backdrop(),
                  ),
                ),
              ),
            ),

            Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                // Top navigation bar safely below the system status bar
                Padding(
                  padding: EdgeInsets.fromLTRB(20, topPad, 20, 12),
                  child: Row(
                    children: [
                      BouncyTap(
                        onTap: () => Navigator.of(context).maybePop(),
                        child: Container(
                          width: 44,
                          height: 44,
                          decoration: BoxDecoration(
                            color: Colors.white,
                            shape: BoxShape.circle,
                            border: Border.all(color: C.line),
                            boxShadow: sh(6, 14, .06),
                          ),
                          child: const Icon(LucideIcons.arrowLeft, size: 19, color: C.ink),
                        ),
                      ),
                      const SizedBox(width: 14),
                      const Expanded(
                        child: Text(
                          'Reset password',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontFamily: 'Inter',
                            fontSize: 20,
                            fontWeight: FontWeight.w700,
                            color: C.ink,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),

                // Scrollable form body
                Expanded(
                  child: SingleChildScrollView(
                    keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
                    physics: const ClampingScrollPhysics(),
                    padding: const EdgeInsets.fromLTRB(20, 12, 20, 24),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Row(
                          crossAxisAlignment: CrossAxisAlignment.center,
                          children: [
                            Container(
                              width: 54,
                              height: 54,
                              decoration: BoxDecoration(
                                color: const Color(0xFFEEF5DB),
                                borderRadius: BorderRadius.circular(16),
                                border: Border.all(color: const Color(0xFFD5E5B4)),
                              ),
                              child: const Icon(LucideIcons.shieldCheck, size: 24, color: C.green),
                            ),
                            const SizedBox(width: 14),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  const Text(
                                    'Forgot your password?',
                                    style: TextStyle(
                                      fontFamily: 'Inter',
                                      fontSize: 20,
                                      fontWeight: FontWeight.w700,
                                      height: 26 / 20,
                                      color: C.ink,
                                    ),
                                  ),
                                  const SizedBox(height: 3),
                                  Text(
                                    _sent
                                        ? 'Enter the code we sent and choose a new password.'
                                        : 'We will text you a 6-digit code to reset it.',
                                    style: const TextStyle(
                                      fontFamily: 'Inter',
                                      fontSize: 13,
                                      fontWeight: FontWeight.w500,
                                      height: 18.2 / 13,
                                      color: C.muted,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 24),
                        Field(
                          label: 'Mobile number',
                          controller: _phone,
                          icon: LucideIcons.smartphone,
                          placeholder: '10-digit number',
                          keyboard: TextInputType.phone,
                          readOnly: _sent,
                        ),
                        if (_sent) ...[
                          const SizedBox(height: 16),
                          Field(
                            label: 'Verification code',
                            controller: _code,
                            icon: LucideIcons.keyRound,
                            placeholder: '6-digit code',
                            keyboard: TextInputType.number,
                          ),
                          const SizedBox(height: 16),
                          Field(
                            label: 'New password',
                            controller: _password,
                            icon: LucideIcons.lock,
                            placeholder: 'New password',
                            obscure: _obscurePw,
                            suffix: GestureDetector(
                              behavior: HitTestBehavior.opaque,
                              onTap: () => setState(() => _obscurePw = !_obscurePw),
                              child: Padding(
                                padding: const EdgeInsets.only(left: 8),
                                child: Icon(
                                  _obscurePw ? LucideIcons.eye : LucideIcons.eyeOff,
                                  size: 18,
                                  color: C.muted,
                                ),
                              ),
                            ),
                          ),
                          if (_devCode != null) ...[
                            const SizedBox(height: 16),
                            Container(
                              height: 48,
                              padding: const EdgeInsets.symmetric(horizontal: 14),
                              decoration: BoxDecoration(
                                color: const Color(0xFFE5F4E9),
                                borderRadius: BorderRadius.circular(16),
                                border: Border.all(color: const Color(0xFFC4E7CE)),
                              ),
                              child: Row(
                                children: [
                                  const Icon(LucideIcons.checkCircle2, size: 17, color: C.green),
                                  const SizedBox(width: 10),
                                  Expanded(
                                    child: Text(
                                      'Trial code: $_devCode',
                                      style: const TextStyle(
                                        fontFamily: 'Inter',
                                        fontSize: 13.5,
                                        fontWeight: FontWeight.w600,
                                        color: C.green,
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ],
                      ],
                    ),
                  ),
                ),

                // Pinned CTA stays above the keyboard without zooming out the UI
                AnimatedPadding(
                  duration: const Duration(milliseconds: 180),
                  curve: Curves.easeOutCubic,
                  padding: EdgeInsets.fromLTRB(
                    20,
                    8,
                    20,
                    (keyboardInset > 0 ? keyboardInset : bottomSafe) + 18,
                  ),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      if (_sent) ...[
                        GestureDetector(
                          behavior: HitTestBehavior.opaque,
                          onTap: _loading
                              ? null
                              : () => setState(() {
                                    _sent = false;
                                    _devCode = null;
                                    _code.clear();
                                  }),
                          child: const Padding(
                            padding: EdgeInsets.symmetric(vertical: 8),
                            child: Text(
                              'Use a different number',
                              textAlign: TextAlign.center,
                              style: TextStyle(
                                fontFamily: 'Inter',
                                fontSize: 13,
                                fontWeight: FontWeight.w700,
                                color: C.green,
                              ),
                            ),
                          ),
                        ),
                        const SizedBox(height: 6),
                      ],
                      BouncyTap(
                        onTap: _loading ? null : (_sent ? _reset : _send),
                        child: Container(
                          height: 54,
                          width: double.infinity,
                          decoration: BoxDecoration(
                            gradient: const LinearGradient(
                              begin: Alignment.topLeft,
                              end: Alignment.bottomRight,
                              colors: [C.green, C.accent],
                            ),
                            borderRadius: BorderRadius.circular(27),
                            boxShadow: sh(10, 18, .18),
                          ),
                          alignment: Alignment.center,
                          child: Text(
                            _loading ? 'PLEASE WAIT…' : (_sent ? 'UPDATE PASSWORD' : 'SEND CODE'),
                            style: const TextStyle(
                              fontFamily: 'Inter',
                              fontSize: 14,
                              fontWeight: FontWeight.w700,
                              color: Colors.white,
                              letterSpacing: .3,
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
