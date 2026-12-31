import 'dart:async';

import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart' hide Text;
import 'package:flutter/services.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../core/api_client.dart';
import '../core/firebase_phone_auth.dart';
import '../state/app_state.dart';
import '../ui/design.dart';
import 'login_screen.dart';
import 'set_password_screen.dart';
import '../i18n/tr_text.dart';
import 'signup_screen.dart';

class OtpScreen extends StatefulWidget {
  const OtpScreen({
    super.key,
    required this.state,
    required this.phone,
    required this.purpose,
    this.verificationId = '',
    this.resendToken,
    this.initialSendFuture,
    this.otpService,
  });

  final AppState state;
  final String phone;
  final String purpose; // signup | login
  final String verificationId;
  final int? resendToken;
  final Future<FirebasePhoneSendResult>? initialSendFuture;
  final PhoneOtpService? otpService;

  @override
  State<OtpScreen> createState() => _OtpScreenState();
}

class _OtpScreenState extends State<OtpScreen> {
  final _controllers = List.generate(6, (_) => TextEditingController());
  final _focus = List.generate(6, (_) => FocusNode());
  final _otpRowKey = GlobalKey();
  final _scrollController = ScrollController();
  PhoneOtpService? _lazyOtpService;
  PhoneOtpService get _otpService =>
      widget.otpService ?? (_lazyOtpService ??= PhoneOtpService());

  late final TapGestureRecognizer _editTapRecognizer;

  bool _busy = false;
  bool _sendingInitial = false;
  late String _verificationId;
  int _wait = 60;
  Timer? _timer;
  String? _errorText;

  bool get _isSignup => widget.purpose == 'signup';

  @override
  void initState() {
    super.initState();
    _editTapRecognizer = TapGestureRecognizer()..onTap = () => Navigator.of(context).maybePop();
    _verificationId = widget.verificationId;
    for (final node in _focus) {
      node.addListener(() => _handleFocus(node));
    }
    _startTimer();
    final pendingSend = widget.initialSendFuture;
    if (pendingSend != null && _verificationId.isEmpty) {
      _sendingInitial = true;
      pendingSend.then((sent) {
        if (!mounted) return;
        setState(() {
          _verificationId = sent.verificationId;
          _sendingInitial = false;
        });
      }).catchError((Object e) {
        if (!mounted) return;
        _timer?.cancel();
        setState(() {
          _sendingInitial = false;
          _wait = 0;
          _errorText = _friendlyError(e);
        });
      });
    }
  }

  void _handleFocus(FocusNode node) {
    if (mounted) setState(() {});
    if (!node.hasFocus) return;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      Future<void>.delayed(const Duration(milliseconds: 180), () {
        if (!mounted || !node.hasFocus) return;
        final ctx = _otpRowKey.currentContext;
        if (ctx != null && ctx.mounted) {
          Scrollable.ensureVisible(ctx, duration: const Duration(milliseconds: 280), curve: Curves.easeOutCubic, alignment: 0.3);
        }
      });
    });
  }

  void _startTimer() {
    _timer?.cancel();
    _wait = 60;
    _timer = Timer.periodic(const Duration(seconds: 1), (t) {
      if (!mounted) return t.cancel();
      setState(() {
        _wait -= 1;
        if (_wait <= 0) t.cancel();
      });
    });
  }

  @override
  void dispose() {
    _timer?.cancel();
    _editTapRecognizer.dispose();
    _scrollController.dispose();
    for (final c in _controllers) { c.dispose(); }
    for (final f in _focus) { f.dispose(); }
    super.dispose();
  }

  String get _code => _controllers.map((c) => c.text).join();

  void _onDigitChanged(int index, String value) {
    final digits = value.replaceAll(RegExp(r'\D'), '');
    if (digits.length > 1) {
      for (var i = 0; i < 6; i++) {
        _controllers[i].text = i < digits.length ? digits[i] : '';
      }
      final nextIndex = digits.length.clamp(0, 5);
      _focus[nextIndex].requestFocus();
      setState(() => _errorText = null);
      return;
    }
    if (digits.isNotEmpty) {
      _controllers[index].text = digits;
      _controllers[index].selection = const TextSelection.collapsed(offset: 1);
      if (index < 5) {
        _focus[index + 1].requestFocus();
      } else {
        _focus[index].unfocus();
      }
    } else if (index > 0) {
      _focus[index - 1].requestFocus();
    }
    setState(() => _errorText = null);
  }

  Future<void> _verify() async {
    FocusScope.of(context).unfocus();
    if (!RegExp(r'^\d{6}$').hasMatch(_code)) {
      HapticFeedback.lightImpact();
      setState(() => _errorText = 'Enter all 6 digits');
      return;
    }
    HapticFeedback.mediumImpact();
    setState(() { _busy = true; _errorText = null; });
    try {
      if (_verificationId.isEmpty && widget.initialSendFuture != null) {
        final sent = await widget.initialSendFuture!;
        _verificationId = sent.verificationId;
        _sendingInitial = false;
      }
      final result = await _otpService.verifyCode(_verificationId, _code);
      if (_isSignup) {
        await widget.state.firebaseSignup(idToken: result.idToken);
        if (!mounted) return;
        Navigator.of(context).pushReplacement(MaterialPageRoute(builder: (_) => SetPasswordScreen(state: widget.state)));
      } else {
        await widget.state.firebaseLogin(idToken: result.idToken, phone: widget.phone);
        if (!mounted) return;
        Navigator.of(context).popUntil((route) => route.isFirst);
      }
    } catch (e) {
      if (!mounted) return;
      if (e is ApiException && e.code == 'ACCOUNT_ALREADY_EXISTS') {
        showToast(context, e.message);
        Navigator.of(context).pushAndRemoveUntil(
          MaterialPageRoute(builder: (_) => LoginScreen(state: widget.state)),
          (route) => route.isFirst,
        );
        return;
      }
      if (e is ApiException && e.code == 'ACCOUNT_NOT_FOUND') {
        showToast(context, e.message);
        Navigator.of(context).pushAndRemoveUntil(
          MaterialPageRoute(builder: (_) => SignupScreen(state: widget.state)),
          (route) => route.isFirst,
        );
        return;
      }
      final msg = _friendlyError(e);
      setState(() => _errorText = msg);
      showToast(context, msg);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _resend() async {
    if (_wait > 0 || _busy || _sendingInitial) return;
    HapticFeedback.selectionClick();
    setState(() {
      _busy = true;
      _errorText = null;
      _verificationId = '';
    });
    try {
      // Omit forceResendingToken so Firebase initiates a fresh verification
      // session rather than re-sending the previously cached OTP code.
      final sent = await _otpService.sendCode(
        phoneNumber: widget.phone,
        resendToken: null,
        onAutoVerified: (result) async {
          if (!mounted || _busy) return;
          setState(() => _busy = true);
          try {
            if (_isSignup) {
              await widget.state.firebaseSignup(idToken: result.idToken);
              if (!mounted) return;
              Navigator.of(context).pushReplacement(MaterialPageRoute(builder: (_) => SetPasswordScreen(state: widget.state)));
            } else {
              await widget.state.firebaseLogin(idToken: result.idToken, phone: widget.phone);
              if (!mounted) return;
              Navigator.of(context).popUntil((route) => route.isFirst);
            }
          } catch (e) {
            if (!mounted) return;
            showToast(context, _friendlyError(e));
          } finally {
            if (mounted) setState(() => _busy = false);
          }
        },
      );
      if (!mounted) return;
      _verificationId = sent.verificationId;
      for (final c in _controllers) { c.clear(); }
      _focus.first.requestFocus();
      setState(() {});
      _startTimer();
      showToast(context, 'A new verification code has been sent.');
    } catch (e) {
      if (!mounted) return;
      if (e is ApiException && e.code == 'ACCOUNT_ALREADY_EXISTS') {
        showToast(context, e.message);
        Navigator.of(context).pushAndRemoveUntil(
          MaterialPageRoute(builder: (_) => LoginScreen(state: widget.state)),
          (route) => route.isFirst,
        );
        return;
      }
      if (e is ApiException && e.code == 'ACCOUNT_NOT_FOUND') {
        showToast(context, e.message);
        Navigator.of(context).pushAndRemoveUntil(
          MaterialPageRoute(builder: (_) => SignupScreen(state: widget.state)),
          (route) => route.isFirst,
        );
        return;
      }
      final msg = _friendlyError(e);
      setState(() => _errorText = msg);
      showToast(context, msg);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  String _friendlyError(Object e) {
    if (e is ApiException) return e.message;
    if (e is FirebaseAuthException) {
      return firebasePhoneOtpMessage(e, packageName: 'com.vpnexues.vpnexues_partner', firebaseProjectId: 'vpnexues-otp-and-img-s');
    }
    if (e is FormatException || e is ArgumentError || e is StateError) {
      return firebasePhoneOtpMessage(e);
    }
    final msg = e.toString().replaceFirst('Exception: ', '');
    if (msg.contains('SHA') || msg.contains('app certificate') || msg.contains('app-not-authorized')) {
      return firebasePhoneOtpMessage(e, packageName: 'com.vpnexues.vpnexues_partner', firebaseProjectId: 'vpnexues-otp-and-img-s');
    }
    return msg.isEmpty ? 'Verification failed. Please try again.' : msg;
  }

  String get _masked {
    final trimmed = widget.phone.trim();
    final digits = trimmed.replaceAll(RegExp(r'\D'), '');
    if (digits.length < 4) return trimmed;
    final visible = digits.substring(digits.length - 4);
    final parts = trimmed.split(RegExp(r'\s+'));
    if (parts.length > 1 && parts.first.startsWith('+')) {
      final natDigits = parts.skip(1).join().replaceAll(RegExp(r'\D'), '');
      final maskLen = (natDigits.length - 4).clamp(4, 8);
      return '${parts.first} ${'•' * maskLen}$visible';
    }
    if (digits.length > 10) {
      final cc = digits.substring(0, digits.length - 10);
      return '+$cc ${'•' * 6}$visible';
    }
    final maskLen = (digits.length - 4).clamp(4, 6);
    return '${trimmed.startsWith('+') ? '+' : ''}${'•' * maskLen}$visible';
  }

  @override
  Widget build(BuildContext context) {
    final media = MediaQuery.of(context);
    final keyboardInset = media.viewInsets.bottom;
    final bottomSafe = media.padding.bottom;

    return GestureDetector(
      onTap: () => FocusScope.of(context).unfocus(),
      behavior: HitTestBehavior.translucent,
      child: Scaffold(
        resizeToAvoidBottomInset: false,
        backgroundColor: Colors.white,
        body: Stack(
          children: [
            const Positioned.fill(
              child: IgnorePointer(
                child: FittedBox(
                  fit: BoxFit.cover,
                  alignment: Alignment.topCenter,
                  child: SizedBox(
                    width: 412,
                    height: 915,
                    child: Stack(
                      children: [
                        Backdrop(),
                      ],
                    ),
                  ),
                ),
              ),
            ),
            SafeArea(
              bottom: false,
              child: Column(
                children: [
                  _OtpTopBar(
                    title: 'Verify mobile',
                    stepLabel: _isSignup ? 'Step 2 of 5' : null,
                    onBack: () => Navigator.of(context).maybePop(),
                  ),
                  if (_isSignup)
                    const Padding(
                      padding: EdgeInsets.fromLTRB(20, 4, 20, 12),
                      child: _OtpStepProgressBar(totalSteps: 5, currentIndex: 1),
                    ),
                  Expanded(
                    child: Align(
                      alignment: Alignment.topCenter,
                      child: ConstrainedBox(
                        constraints: const BoxConstraints(maxWidth: 520),
                        child: SingleChildScrollView(
                          controller: _scrollController,
                          keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
                          physics: const BouncingScrollPhysics(parent: AlwaysScrollableScrollPhysics()),
                          padding: const EdgeInsets.fromLTRB(20, 10, 20, 28),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              _buildHeroBadge(),
                              const SizedBox(height: 16),
                              const Text(
                                'Enter the 6-digit code',
                                textAlign: TextAlign.center,
                                style: TextStyle(fontFamily: 'Inter', fontSize: 26, fontWeight: FontWeight.w700, height: 1.3, color: C.ink),
                              ),
                              const SizedBox(height: 6),
                              Text.rich(
                                TextSpan(children: [
                                  TextSpan(text: tr(context, 'Sent to $_masked • ')),
                                  TextSpan(text: tr(context, 'Edit'), style: const TextStyle(color: C.green, fontWeight: FontWeight.w700), recognizer: _editTapRecognizer),
                                ]),
                                textAlign: TextAlign.center,
                                style: const TextStyle(fontFamily: 'Inter', fontSize: 14.5, fontWeight: FontWeight.w500, color: C.muted, height: 1.4),
                              ),
                              const SizedBox(height: 28),
                              _buildOtpRow(),
                              if (_sendingInitial) ...[
                                const SizedBox(height: 12),
                                const Text(
                                  'Sending verification code to your mobile…',
                                  textAlign: TextAlign.center,
                                  style: TextStyle(fontFamily: 'Inter', fontSize: 12.5, fontWeight: FontWeight.w600, color: C.accent),
                                ),
                              ],
                              if (_errorText != null) ...[
                                const SizedBox(height: 12),
                                Text(_errorText!, textAlign: TextAlign.center, style: const TextStyle(fontFamily: 'Inter', fontSize: 12.5, fontWeight: FontWeight.w500, color: Color(0xFFB3261E))),
                              ],
                              const SizedBox(height: 18),
                              _buildResendCard(),
                              const SizedBox(height: 14),
                              InkWell(
                                borderRadius: BorderRadius.circular(12),
                                onTap: () => showToast(context, 'If SMS does not arrive, check the number and try Resend.'),
                                child: const Padding(
                                  padding: EdgeInsets.symmetric(vertical: 10, horizontal: 12),
                                  child: Text(
                                    "Didn't get it? Check your number and resend",
                                    textAlign: TextAlign.center,
                                    style: TextStyle(fontFamily: 'Inter', fontSize: 13.5, fontWeight: FontWeight.w500, height: 1.4, color: C.muted),
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ),
                  AnimatedContainer(
                    duration: const Duration(milliseconds: 180),
                    curve: Curves.easeOutCubic,
                    padding: EdgeInsets.fromLTRB(20, 12, 20, keyboardInset > 0 ? keyboardInset + 12 : (bottomSafe > 0 ? bottomSafe + 12 : 20)),
                    decoration: BoxDecoration(
                      color: Colors.white.withValues(alpha: 0.94),
                      border: Border(top: BorderSide(color: C.line.withValues(alpha: 0.7), width: 1)),
                    ),
                    child: Align(
                      alignment: Alignment.center,
                      child: ConstrainedBox(
                        constraints: const BoxConstraints(maxWidth: 520),
                        child: _OtpPrimaryButton(
                          label: _busy ? 'VERIFYING...' : (_isSignup ? 'VERIFY & CONTINUE' : 'VERIFY & LOG IN'),
                          busy: _busy,
                          onTap: _busy ? null : _verify,
                        ),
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

  Widget _buildHeroBadge() {
    return Center(
      child: SizedBox(
        width: 160,
        height: 160,
        child: Stack(
          alignment: Alignment.center,
          clipBehavior: Clip.none,
          children: [
            const _OtpDesignAsset('assets/ui/halo-outer.svg', width: 160, height: 160),
            const _OtpDesignAsset('assets/ui/halo-inner.svg', width: 132, height: 132),
            const Positioned(top: 32, child: _OtpDesignAsset('assets/ui/halo-disc.svg', width: 120, height: 120)),
            Container(
              width: 72,
              height: 72,
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(24),
                gradient: const LinearGradient(begin: Alignment.topLeft, end: Alignment.bottomRight, colors: [Color(0xFF1F7945), Color(0xFF095334)]),
                boxShadow: sh(12, 20, .22),
              ),
              alignment: Alignment.center,
              child: const Icon(LucideIcons.smartphone, size: 36, color: Colors.white),
            ),
            Positioned(
              right: 34,
              top: 34,
              child: Container(
                width: 30,
                height: 30,
                decoration: BoxDecoration(color: C.yellow, shape: BoxShape.circle, border: Border.all(color: C.bg, width: 3), boxShadow: sh(4, 10, .18)),
                alignment: Alignment.center,
                child: const Icon(LucideIcons.messageSquare, size: 14, color: C.green),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildOtpRow() {
    return Row(
      key: _otpRowKey,
      children: [
        for (var i = 0; i < 6; i++) ...[
          if (i > 0) const SizedBox(width: 8),
          Expanded(
            child: AnimatedContainer(
              duration: const Duration(milliseconds: 180),
              curve: Curves.easeOutCubic,
              height: 60,
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(15),
                border: Border.all(color: _focus[i].hasFocus ? C.green : (_controllers[i].text.isNotEmpty ? C.green.withValues(alpha: 0.45) : C.line), width: _focus[i].hasFocus ? 1.6 : 1.0),
                boxShadow: _focus[i].hasFocus ? [BoxShadow(color: C.green.withValues(alpha: 0.09), spreadRadius: 3.5, blurRadius: 0)] : null,
              ),
              alignment: Alignment.center,
              child: TextField(
                controller: _controllers[i],
                focusNode: _focus[i],
                enabled: !_busy,
                keyboardType: TextInputType.number,
                textAlign: TextAlign.center,
                textAlignVertical: TextAlignVertical.center,
                textInputAction: i < 5 ? TextInputAction.next : TextInputAction.done,
                inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                cursorColor: C.green,
                style: const TextStyle(fontFamily: 'Inter', fontSize: 22, fontWeight: FontWeight.w700, height: 1.2, color: C.ink),
                onChanged: (v) => _onDigitChanged(i, v),
                onSubmitted: (_) { if (i == 5 && !_busy) _verify(); },
                decoration: const InputDecoration(isDense: true, counterText: '', filled: false, border: InputBorder.none, enabledBorder: InputBorder.none, focusedBorder: InputBorder.none, contentPadding: EdgeInsets.symmetric(vertical: 14)),
              ),
            ),
          ),
        ],
      ],
    );
  }

  Widget _buildResendCard() {
    final canResend = _wait <= 0 && !_busy && !_sendingInitial;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
      decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(23), border: Border.all(color: const Color(0xFFE9ECE5)), boxShadow: sh(8, 15, .04)),
      child: Row(
        children: [
          const _OtpDesignAsset('assets/ui/clock.svg', width: 16, height: 16),
          const SizedBox(width: 12),
          const Expanded(child: Text('Need another code?', style: TextStyle(fontFamily: 'Inter', fontSize: 13.5, fontWeight: FontWeight.w500, color: Color(0xFF222222)))),
          InkWell(
            borderRadius: BorderRadius.circular(10),
            onTap: canResend ? _resend : null,
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
              child: Text(_wait > 0 ? 'Resend in ${_wait}s' : 'Resend', style: TextStyle(fontFamily: 'Inter', fontSize: 13.5, fontWeight: FontWeight.w700, color: canResend ? C.green : const Color(0xFF90A496))),
            ),
          ),
        ],
      ),
    );
  }
}

class _OtpDesignAsset extends StatelessWidget {
  const _OtpDesignAsset(this.asset, {required this.width, required this.height});
  final String asset;
  final double width;
  final double height;
  @override
  Widget build(BuildContext context) {
    return SizedBox(width: width, height: height, child: Stack(clipBehavior: Clip.none, children: [DSvg(asset, x: 0, y: 0, w: width, h: height)]));
  }
}

class _OtpTopBar extends StatelessWidget {
  const _OtpTopBar({required this.title, required this.onBack, this.stepLabel});
  final String title;
  final String? stepLabel;
  final VoidCallback onBack;
  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(12, 8, 20, 8),
      child: Row(children: [
        Semantics(button: true, label: 'Back', child: InkResponse(onTap: onBack, radius: 24, child: const SizedBox(width: 48, height: 48, child: Icon(Icons.arrow_back_ios_new_rounded, size: 20, color: C.ink)))),
        const SizedBox(width: 4),
        Expanded(child: Text(title, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontFamily: 'Inter', fontSize: 18, fontWeight: FontWeight.w700, color: C.ink))),
        if (stepLabel != null)
          Container(padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5), decoration: BoxDecoration(color: const Color(0xFFEEF5DB), borderRadius: BorderRadius.circular(20)), child: Text(stepLabel!, style: const TextStyle(fontFamily: 'Inter', fontSize: 12, fontWeight: FontWeight.w700, color: C.accent))),
      ]),
    );
  }
}

class _OtpStepProgressBar extends StatelessWidget {
  const _OtpStepProgressBar({required this.totalSteps, required this.currentIndex});
  final int totalSteps;
  final int currentIndex;
  @override
  Widget build(BuildContext context) {
    return Row(children: List.generate(totalSteps, (i) {
      final color = i < currentIndex ? C.green : (i == currentIndex ? C.lime : C.line);
      return Expanded(child: Padding(padding: EdgeInsets.only(right: i < totalSteps - 1 ? 6 : 0), child: Container(height: 6, decoration: BoxDecoration(color: color, borderRadius: BorderRadius.circular(3)))));
    }));
  }
}

class _OtpPrimaryButton extends StatelessWidget {
  const _OtpPrimaryButton({required this.label, required this.busy, required this.onTap});
  final String label;
  final bool busy;
  final VoidCallback? onTap;
  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      enabled: onTap != null,
      label: label,
      child: AnimatedOpacity(
        duration: const Duration(milliseconds: 180),
        opacity: busy ? 0.82 : 1.0,
        child: Material(
          color: Colors.transparent,
          borderRadius: BorderRadius.circular(18),
          child: Ink(
            height: 56,
            decoration: BoxDecoration(gradient: kDarkGreenGrad, borderRadius: BorderRadius.circular(18), boxShadow: [BoxShadow(color: C.green.withValues(alpha: 0.24), blurRadius: 16, offset: const Offset(0, 6))]),
            child: InkWell(
              onTap: onTap,
              borderRadius: BorderRadius.circular(18),
              child: Center(
                child: Row(mainAxisSize: MainAxisSize.min, children: [
                  if (busy) ...[
                    const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2.2, valueColor: AlwaysStoppedAnimation<Color>(Colors.white))),
                    const SizedBox(width: 10),
                  ],
                  Text(label, style: const TextStyle(fontFamily: 'Inter', fontSize: 15, fontWeight: FontWeight.w700, letterSpacing: 0.6, color: Colors.white)),
                ]),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
