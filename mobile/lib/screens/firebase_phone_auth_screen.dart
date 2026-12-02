import 'dart:async';

import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../core/firebase_phone_auth.dart';
import '../state/app_state.dart';
import '../ui/design.dart';
import '../widgets/international_phone_field.dart';
import 'set_password_screen.dart';

enum _Step { phone, code, signedIn }

class FirebaseSignupProfile {
  const FirebaseSignupProfile({
    required this.fullName,
    required this.cityId,
    required this.vehicleType,
    this.referralCode,
  });

  final String fullName;
  final int cityId;
  final String vehicleType;
  final String? referralCode;
}

/// Firebase Phone OTP flow that exchanges the verified Firebase identity for
/// the existing Spring Boot partner session before navigating onwards.
class FirebasePhoneAuthScreen extends StatefulWidget {
  const FirebasePhoneAuthScreen({
    super.key,
    required this.state,
    this.service,
    this.initialPhoneNumber,
    this.signupProfile,
  });

  final AppState state;
  final PhoneOtpService? service;
  final String? initialPhoneNumber;
  final FirebaseSignupProfile? signupProfile;

  bool get isSignup => signupProfile != null;

  @override
  State<FirebasePhoneAuthScreen> createState() =>
      _FirebasePhoneAuthScreenState();
}

class _FirebasePhoneAuthScreenState extends State<FirebasePhoneAuthScreen> {
  static const xs = [20.0, 83.8, 147.6, 211.4, 275.2, 339.0];

  final _phone = TextEditingController();
  final _otp = List.generate(6, (_) => TextEditingController());
  final _focus = List.generate(6, (_) => FocusNode());

  PhoneOtpService? _defaultService;
  PhoneOtpService get _service =>
      widget.service ?? (_defaultService ??= FirebasePhoneOtpService());

  _Step _step = _Step.phone;
  bool _busy = false;
  String? _error;
  String? _status;
  String? _verificationId;
  int? _resendToken;
  bool _sendLocked = false;
  bool _verifyLocked = false;
  bool _exchangeLocked = false;
  String? _phoneE164;
  bool _phoneValid = false;
  int _wait = 30;
  Timer? _timer;

  @override
  void initState() {
    super.initState();
    final initial = widget.initialPhoneNumber;
    if (widget.isSignup && initial != null) {
      _phoneE164 = initial;
      _phoneValid = true; // The signup form's country-aware field validated it.
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _sendCode();
      });
    }
  }

  String get _maskedPhone {
    final phone = _phoneE164 ?? '';
    if (phone.length < 5) return phone;
    return '${phone.substring(0, phone.length - 4)}••••';
  }

  @override
  void dispose() {
    _timer?.cancel();
    _phone.dispose();
    for (final c in _otp) {
      c.dispose();
    }
    for (final f in _focus) {
      f.dispose();
    }
    super.dispose();
  }

  void _clearCode() {
    for (final c in _otp) {
      c.clear();
    }
  }

  void _startTimer() {
    _timer?.cancel();
    _wait = 30;
    _timer = Timer.periodic(const Duration(seconds: 1), (timer) {
      if (!mounted) return timer.cancel();
      setState(() {
        _wait -= 1;
        if (_wait <= 0) timer.cancel();
      });
    });
  }

  Future<void> _sendCode({bool resend = false}) async {
    if (_busy || _sendLocked) return;
    _sendLocked = true;
    final phone = _phoneE164;
    if (!_phoneValid || phone == null) {
      _sendLocked = false;
      setState(
        () => _error = 'Enter a valid mobile number for the selected country',
      );
      return;
    }

    setState(() {
      _busy = true;
      _error = null;
      if (!resend) _status = null;
    });

    try {
      await _service.sendCode(
        phoneNumber: phone,
        resendToken: resend ? _resendToken : null,
        onCodeSent: (verificationId, resendToken) {
          if (!mounted) return;
          setState(() {
            _verificationId = verificationId;
            _resendToken = resendToken;
            _step = _Step.code;
            _error = null;
            _status = resend
                ? 'A new code was sent by Firebase SMS.'
                : 'Code sent by Firebase SMS.';
            _clearCode();
            _startTimer();
          });
        },
        onError: (message) {
          if (!mounted) return;
          setState(() {
            _error = message;
            _status = null;
          });
        },
        onAutoSignedIn: _complete,
        onTimeout: (verificationId) {
          if (!mounted) return;
          setState(() {
            _verificationId ??= verificationId;
            _status = 'Auto-retrieval timed out. Enter the code manually.';
          });
        },
      );
    } catch (e) {
      if (!mounted) return;
      setState(() => _error = firebasePhoneOtpMessage(e));
    } finally {
      _sendLocked = false;
      if (mounted && _step != _Step.signedIn) {
        setState(() => _busy = false);
      }
    }
  }

  Future<void> _verifyCode() async {
    if (_busy || _verifyLocked) return;
    _verifyLocked = true;
    final verificationId = _verificationId;
    if (verificationId == null || verificationId.isEmpty) {
      _verifyLocked = false;
      setState(() => _error = 'Request a Firebase code first');
      return;
    }
    final code = _otp.map((c) => c.text).join();
    if (!RegExp(r'^\d{6}$').hasMatch(code)) {
      _verifyLocked = false;
      setState(() => _error = 'Enter all 6 digits');
      return;
    }

    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      final result = await _service.verifyCode(verificationId, code);
      _complete(result);
    } catch (e) {
      if (!mounted) return;
      setState(() => _error = firebasePhoneOtpMessage(e));
    } finally {
      _verifyLocked = false;
      if (mounted && _step != _Step.signedIn) {
        setState(() => _busy = false);
      }
    }
  }

  void _complete(FirebasePhoneOtpResult result) {
    if (!mounted) return;
    _timer?.cancel();
    if (!result.currentUserAvailable) {
      setState(() {
        _error = 'Firebase sign-in did not return a current user.';
        _busy = false;
      });
      return;
    }
    if (kIsWeb && !result.idTokenAvailable) {
      setState(() {
        _error = 'Firebase verification did not return a usable token.';
        _busy = false;
      });
      return;
    }
    if (!result.idTokenAvailable) {
      setState(() {
        _error = 'Firebase verification did not return a usable token.';
        _busy = false;
      });
      return;
    }
    unawaited(_exchange(result.idToken));
  }

  /// Navigates only after the backend has issued and stored a partner session.
  Future<void> _exchange(String idToken) async {
    if (!mounted || _exchangeLocked) return;
    _exchangeLocked = true;
    setState(() {
      _step = _Step.signedIn;
      _busy = true;
      _error = null;
      _status = 'Exchanging Firebase verification for your partner session…';
    });
    try {
      if (widget.isSignup) {
        final profile = widget.signupProfile!;
        await widget.state.signupWithFirebaseIdToken(
          idToken,
          fullName: profile.fullName,
          cityId: profile.cityId,
          vehicleType: profile.vehicleType,
          referralCode: profile.referralCode,
        );
      } else {
        await widget.state.loginWithFirebaseIdToken(idToken);
      }
      // Firebase sign-out is best-effort after backend authorisation; a local
      // sign-out failure must not strand an already-approved partner.
      try {
        await _service.signOut();
      } catch (_) {}
      _clearExchangeToken();
      if (!mounted) return;
      setState(() {
        _busy = false;
        _status = 'Partner session ready.';
      });
      if (!mounted) return;
      if (widget.isSignup) {
        Navigator.of(context).pushReplacement(
          MaterialPageRoute(
            builder: (_) => SetPasswordScreen(state: widget.state),
          ),
        );
      } else {
        Navigator.of(context).popUntil((route) => route.isFirst);
      }
    } catch (e) {
      // The Firebase token is short-lived and must not survive a failed
      // backend exchange. A retry requires a fresh verification.
      _clearExchangeToken();
      if (!mounted) return;
      setState(() {
        _busy = false;
        _error = firebaseSignInMessage(e);
        _status = null;
      });
    } finally {
      _exchangeLocked = false;
      if (mounted && _step != _Step.signedIn) {
        setState(() => _busy = false);
      }
    }
  }

  void _clearExchangeToken() {
    _verificationId = null;
    _resendToken = null;
    _clearCode();
  }

  Future<void> _retryWithNewCode() async {
    if (_busy || _exchangeLocked) return;
    _timer?.cancel();
    setState(() {
      _step = _Step.phone;
      _error = null;
      _status = null;
      _wait = 30;
      _verificationId = null;
      _resendToken = null;
      _clearCode();
    });
    await _sendCode();
  }

  void _backToPhone() {
    _timer?.cancel();
    setState(() {
      _step = _Step.phone;
      _error = null;
      _status = null;
      _wait = 30;
      _clearCode();
    });
  }

  Future<void> _signOut() async {
    if (_busy) return;
    setState(() => _busy = true);
    try {
      await _service.signOut();
      if (!mounted) return;
      setState(() {
        _timer?.cancel();
        _phone.clear();
        _clearCode();
        _verificationId = null;
        _resendToken = null;
        _wait = 30;
        _error = null;
        _status = null;
        _step = _Step.phone;
      });
      showToast(context, 'Signed out of Firebase');
    } catch (e) {
      if (!mounted) return;
      setState(() => _error = firebasePhoneOtpMessage(e));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final stepWidgets = switch (_step) {
      _Step.phone => _phoneStep(),
      _Step.code => _codeStep(),
      _Step.signedIn => _signedInStep(),
    };
    return Scaffold(
      body: DesignCanvas(
        child: Stack(
          children: [
            const Backdrop(
              outlines: [
                Rect.fromLTWH(89.6, 80, 261.7, 444.2),
                Rect.fromLTWH(239.1, 470.9, 112.2, 53.3),
              ],
            ),
            ...stepWidgets,
          ],
        ),
      ),
    );
  }

  List<Widget> _phoneStep() => [
    BackBar(
      title: widget.isSignup ? 'Verify your number' : 'Firebase OTP',
      onBack: () => Navigator.of(context).maybePop(),
    ),
    const Logo(x: 20, y: 110, s: 56),
    const DTxt(
      'VP NEXUES PARTNER',
      x: 90,
      y: 122,
      w: 280,
      s: 11,
      wt: FontWeight.w700,
      lh: 15.4,
      c: C.accent,
      ls: .9,
    ),
    const DTxt(
      'Delivery partner app',
      x: 90,
      y: 137,
      w: 280,
      s: 12,
      wt: FontWeight.w500,
      lh: 16.8,
      c: C.muted,
    ),
    DTxt(
      widget.isSignup ? 'Verify your number' : 'Verify with Firebase',
      x: 20,
      y: 181,
      w: 372,
      s: 29,
      wt: FontWeight.w700,
      lh: 40.6,
    ),
    DTxt(
      widget.isSignup
          ? 'Confirm your mobile number to create your partner account.'
          : 'Use your mobile number to sign in. Existing password and OTP login stay available.',
      x: 20,
      y: 224,
      w: 380,
      s: 14,
      wt: FontWeight.w500,
      lh: 20,
      c: C.muted,
    ),
    DTxt(
      widget.isSignup ? 'Signup mobile number' : 'Mobile number',
      x: 20,
      y: 334,
      w: 372,
      wt: FontWeight.w600,
      lh: 18.2,
    ),
    if (widget.isSignup)
      DTxt(
        _maskedPhone,
        x: 20,
        y: 360,
        w: 372,
        s: 18,
        wt: FontWeight.w700,
        lh: 25,
      )
    else
      Positioned(
        left: 20,
        top: 360,
        width: 372,
        height: 55,
        child: InternationalPhoneField(
          controller: _phone,
          borderColor: C.line,
          onChanged: (value) => setState(() {
            _phoneE164 = value.e164;
            _phoneValid = value.isValid;
          }),
        ),
      ),
    DBox(
      x: 20,
      y: 432,
      w: 372,
      h: 58,
      r: 16,
      bg: const Color(0xFFE5F4E9),
      border: Border.all(color: const Color(0xFFC4E7CE)),
    ),
    const Positioned(
      left: 38,
      top: 450,
      child: Icon(Icons.verified_user_outlined, size: 20, color: C.green),
    ),
    DTxt(
      kIsWeb
          ? 'Firebase Web verifies this browser with reCAPTCHA before sending SMS.'
          : 'Real Firebase SMS verification. No OTP is compared or stored in the app.',
      x: 68,
      y: 445,
      w: 306,
      s: 12.5,
      wt: FontWeight.w500,
      lh: 18.2,
      c: C.green,
    ),
    if (_error != null)
      DTxt(
        _error!,
        x: 20,
        y: 500,
        w: 372,
        s: 13,
        wt: FontWeight.w600,
        lh: 18.2,
        c: C.danger,
        maxLines: 2,
      ),
    PrimaryButton(
      y: 548,
      label: _busy
          ? 'SENDING…'
          : kIsWeb
          ? 'VERIFY BROWSER & SEND CODE'
          : 'SEND FIREBASE CODE',
      onTap: _busy ? null : () => _sendCode(),
    ),
    OutlineButton(
      y: 620,
      label: widget.isSignup ? 'BACK TO SIGNUP' : 'BACK TO LOGIN',
      onTap: () => Navigator.of(context).maybePop(),
    ),
    DTxt(
      widget.isSignup
          ? 'Your partner account is created only after Spring Boot verifies Firebase.'
          : 'Firebase sign-in is verified separately from the Spring Boot partner session.',
      x: 30,
      y: 700,
      w: 352,
      s: 12,
      wt: FontWeight.w500,
      lh: 17,
      c: C.muted,
      align: TextAlign.center,
    ),
  ];

  List<Widget> _codeStep() => [
    BackBar(
      title: widget.isSignup ? 'Verify signup code' : 'Verify with Firebase',
      onBack: () => Navigator.of(context).maybePop(),
    ),
    const Backdrop(
      outlines: [
        Rect.fromLTWH(13.5, 453, 338, 71.1),
        Rect.fromLTWH(193.2, 62.2, 158.1, 462),
        Rect.fromLTWH(325.6, 453, 25.8, 71.1),
      ],
    ),
    const DSvg('assets/ui/halo-outer.svg', x: 126, y: 130, w: 160, h: 160),
    const DSvg('assets/ui/halo-inner.svg', x: 140, y: 144, w: 132, h: 132),
    const DSvg('assets/ui/halo-disc.svg', x: 146, y: 162, w: 120, h: 120),
    DBox(
      x: 170,
      y: 174,
      w: 72,
      h: 72,
      r: 24,
      gradient: const LinearGradient(
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
        colors: [Color(0xFF1F7945), Color(0xFF095334)],
      ),
      shadow: sh(12, 20, .22),
    ),
    const Positioned(
      left: 188,
      top: 192,
      child: Icon(Icons.smartphone, size: 36, color: Colors.white),
    ),
    DBox(
      x: 222,
      y: 164,
      w: 30,
      h: 30,
      r: 15,
      bg: C.yellow,
      border: Border.all(color: C.bg, width: 3),
      shadow: sh(4, 10, .18),
      child: const Icon(Icons.message_outlined, size: 15, color: C.green),
    ),
    const DTxt(
      'Enter the 6-digit code',
      x: 20,
      y: 294,
      w: 372,
      s: 28,
      wt: FontWeight.w700,
      lh: 36.4,
      align: TextAlign.center,
    ),
    Positioned(
      left: 20,
      top: 334,
      width: 372,
      child: Text.rich(
        TextSpan(
          children: [
            TextSpan(text: 'Sent to $_maskedPhone · '),
            const TextSpan(
              text: 'Edit',
              style: TextStyle(color: C.green, fontWeight: FontWeight.w700),
            ),
          ],
        ),
        textAlign: TextAlign.center,
        style: const TextStyle(
          fontFamily: 'Inter',
          fontSize: 14.5,
          fontWeight: FontWeight.w500,
          color: C.muted,
          height: 20.3 / 14.5,
        ),
      ),
    ),
    DTxt(
      'Edit',
      x: 216,
      y: 332,
      w: 50,
      s: 14.5,
      wt: FontWeight.w700,
      lh: 20.3,
      c: C.green,
      align: TextAlign.right,
      onTap: _busy ? null : _backToPhone,
    ),
    for (var i = 0; i < 6; i++)
      Positioned(
        left: xs[i],
        top: 381,
        width: 53,
        height: 61,
        child: TextField(
          controller: _otp[i],
          focusNode: _focus[i],
          keyboardType: TextInputType.number,
          textAlign: TextAlign.center,
          maxLength: 1,
          inputFormatters: [FilteringTextInputFormatter.digitsOnly],
          cursorColor: C.green,
          onChanged: (v) {
            if (v.isNotEmpty && i < 5) _focus[i + 1].requestFocus();
            if (v.isEmpty && i > 0) _focus[i - 1].requestFocus();
            setState(() {});
          },
          style: const TextStyle(
            fontFamily: 'Inter',
            fontSize: 24,
            fontWeight: FontWeight.w700,
            color: C.ink,
          ),
          decoration: InputDecoration(
            counterText: '',
            isDense: true,
            contentPadding: const EdgeInsets.symmetric(vertical: 16),
            filled: true,
            fillColor: Colors.white,
            enabledBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(15),
              borderSide: const BorderSide(color: C.line),
            ),
            focusedBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(15),
              borderSide: const BorderSide(color: C.green, width: 1.4),
            ),
            border: OutlineInputBorder(borderRadius: BorderRadius.circular(15)),
          ),
        ),
      ),
    _infoBanner(),
    DBox(
      x: 20,
      y: 524,
      w: 372,
      h: 64,
      r: 23,
      bg: Colors.white,
      border: Border.all(color: const Color(0xFFE9ECE5)),
      shadow: sh(8, 15, .04),
    ),
    const DSvg('assets/ui/clock.svg', x: 37, y: 548, w: 16, h: 16),
    const DTxt(
      'Need another code?',
      x: 64,
      y: 547,
      w: 200,
      s: 13.5,
      lh: 18.9,
      c: Color(0xFF222222),
    ),
    DTxt(
      _wait > 0 ? 'Resend in ${_wait}s' : 'Resend',
      x: 267,
      y: 547,
      w: 101,
      s: 13.5,
      wt: FontWeight.w700,
      lh: 18.9,
      c: _wait > 0 || _busy ? const Color(0xFF90A496) : C.green,
      align: TextAlign.right,
      onTap: _wait > 0 || _busy ? null : () => _sendCode(resend: true),
    ),
    DTxt(
      'Sign out of Firebase',
      x: 20,
      y: 706,
      w: 372,
      s: 13,
      wt: FontWeight.w600,
      lh: 18.2,
      c: C.muted,
      align: TextAlign.center,
      onTap: _busy ? null : _signOut,
    ),
    PrimaryButton(
      y: 808,
      label: _busy
          ? 'VERIFYING…'
          : widget.isSignup
          ? 'VERIFY & CREATE ACCOUNT'
          : 'VERIFY & SIGN IN',
      onTap: _busy ? null : _verifyCode,
    ),
  ];

  Widget _infoBanner() {
    final isError = _error != null;
    final message =
        _error ?? _status ?? 'Code sent by Firebase SMS · valid for 5 minutes';
    return DBox(
      x: 20,
      y: 459,
      w: 372,
      h: 48,
      r: 16,
      bg: isError ? const Color(0xFFFFECEC) : const Color(0xFFE5F4E9),
      border: Border.all(
        color: isError ? const Color(0xFFF3C2C2) : const Color(0xFFC4E7CE),
      ),
      child: Stack(
        children: [
          Positioned(
            left: 16,
            top: 14,
            child: Icon(
              isError ? Icons.error_outline : Icons.check_circle_outline,
              size: 18,
              color: isError ? C.danger : C.green,
            ),
          ),
          Positioned(
            left: 44,
            top: 9,
            width: 312,
            height: 30,
            child: Text(
              message,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontFamily: 'Inter',
                fontSize: 12.5,
                fontWeight: FontWeight.w600,
                color: isError ? C.danger : C.green,
                height: 17.5 / 12.5,
              ),
            ),
          ),
        ],
      ),
    );
  }

  List<Widget> _signedInStep() => [
    BackBar(
      title: 'Firebase verified',
      onBack: () => Navigator.of(context).maybePop(),
    ),
    const Backdrop(outlines: [Rect.fromLTWH(89.6, 80, 261.7, 444.2)]),
    const DSvg('assets/ui/halo-outer.svg', x: 126, y: 130, w: 160, h: 160),
    const DSvg('assets/ui/halo-inner.svg', x: 140, y: 144, w: 132, h: 132),
    const DSvg('assets/ui/halo-disc.svg', x: 146, y: 162, w: 120, h: 120),
    DBox(
      x: 170,
      y: 174,
      w: 72,
      h: 72,
      r: 24,
      gradient: const LinearGradient(
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
        colors: [Color(0xFF1F7945), Color(0xFF095334)],
      ),
      shadow: sh(12, 20, .22),
    ),
    const Positioned(
      left: 188,
      top: 192,
      child: Icon(Icons.check_circle_outline, size: 36, color: Colors.white),
    ),
    DTxt(
      _error == null
          ? (widget.isSignup
                ? 'Partner account created'
                : 'Firebase sign-in complete')
          : (widget.isSignup
                ? 'Signup could not complete'
                : 'Partner sign-in failed'),
      x: 20,
      y: 294,
      w: 372,
      s: 27,
      wt: FontWeight.w700,
      lh: 35.1,
      align: TextAlign.center,
    ),
    DTxt(
      _error == null
          ? widget.isSignup
                ? 'Preparing your secure partner session.'
                : 'Signing in to your partner account.'
          : 'Firebase verification succeeded. Check the message below.',
      x: 20,
      y: 334,
      w: 372,
      s: 14.5,
      wt: FontWeight.w500,
      lh: 20.3,
      c: C.muted,
      align: TextAlign.center,
    ),
    DBox(
      x: 20,
      y: 420,
      w: 372,
      h: 70,
      r: 18,
      bg: _error == null ? const Color(0xFFE5F4E9) : const Color(0xFFFFECEC),
      border: Border.all(
        color: _error == null
            ? const Color(0xFFC4E7CE)
            : const Color(0xFFF3C2C2),
      ),
    ),
    Positioned(
      left: 38,
      top: 442,
      child: Icon(
        _error == null ? Icons.lock_outline : Icons.error_outline,
        size: 20,
        color: _error == null ? C.green : C.danger,
      ),
    ),
    DTxt(
      _error ?? _status ?? 'Finishing sign-in…',
      x: 68,
      y: 434,
      w: 306,
      s: 13,
      wt: FontWeight.w500,
      lh: 18.2,
      c: _error == null ? C.green : C.danger,
      maxLines: 3,
    ),
    PrimaryButton(
      y: 548,
      label: _busy
          ? (widget.isSignup ? 'CREATING ACCOUNT…' : 'SIGNING IN…')
          : _error == null
          ? 'SIGN OUT OF FIREBASE'
          : 'REQUEST A NEW CODE',
      onTap: _busy
          ? null
          : _error == null
          ? _signOut
          : _retryWithNewCode,
    ),
    OutlineButton(
      y: 620,
      label: _error == null ? 'CANCEL' : 'SIGN OUT OF FIREBASE',
      onTap: _busy
          ? null
          : _error == null
          ? _backToPhone
          : _signOut,
    ),
    const DTxt(
      'Partner access opens only after the server verifies your identity.',
      x: 30,
      y: 700,
      w: 352,
      s: 12,
      wt: FontWeight.w500,
      lh: 17,
      c: C.muted,
      align: TextAlign.center,
    ),
  ];
}
