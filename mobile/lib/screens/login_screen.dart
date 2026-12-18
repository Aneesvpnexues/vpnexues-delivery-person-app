import 'package:flutter/material.dart';

import '../state/app_state.dart';
import '../ui/design.dart';
import '../widgets/international_phone_field.dart';
import 'firebase_phone_auth_screen.dart';
import 'signup_screen.dart';

class LoginScreen extends StatefulWidget {
  const LoginScreen({super.key, required this.state, this.initialPhoneNumber});

  final AppState state;
  final String? initialPhoneNumber;

  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen> {
  final _mobile = TextEditingController();
  final _mobileFocus = FocusNode();
  String? _phoneE164;
  String? _error;
  bool _valid = false;
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    final phone = widget.initialPhoneNumber;
    if (phone != null && phone.isNotEmpty) {
      final digits = phone.replaceAll(RegExp(r'\D'), '');
      _mobile.text = digits.startsWith('91') && digits.length == 12
          ? digits.substring(2)
          : digits;
      final parsed = InternationalPhoneField.parse(_mobile.text, 'IN');
      _phoneE164 = parsed.e164;
      _valid = parsed.isValid;
    }
  }

  @override
  void dispose() {
    _mobile.dispose();
    _mobileFocus.dispose();
    super.dispose();
  }

  void _onPhoneChanged(InternationalPhoneValue value) {
    setState(() {
      _phoneE164 = value.e164;
      _valid = value.isValid;
      _error = null;
    });
  }

  Future<void> _sendCode() async {
    if (_busy) return;
    if (!_valid || _phoneE164 == null) {
      setState(
        () => _error = 'Enter a valid mobile number for the selected country.',
      );
      return;
    }
    if (!widget.state.firebaseReady) {
      setState(
        () => _error = widget.state.firebaseNotice ?? 'Phone verification is temporarily unavailable. Please try again later.',
      );
      return;
    }
    FocusScope.of(context).unfocus();
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      if (!mounted) return;
      await Navigator.of(context).push<void>(
        MaterialPageRoute(
          builder: (_) => FirebasePhoneAuthScreen(
            state: widget.state,
            initialPhoneNumber: _phoneE164,
          ),
        ),
      );
    } catch (_) {
      if (mounted) {
        setState(
          () =>
              _error = 'Could not start phone verification. Please try again.',
        );
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  void _openSignup() => Navigator.of(
    context,
  ).push(MaterialPageRoute(builder: (_) => SignupScreen(state: widget.state)));

  void _showHelp() => showDialog<void>(
    context: context,
    builder: (context) => AlertDialog(
      title: const Text('Need help signing in?'),
      content: const Text(
        'Use the mobile number registered to your partner account. If you still need help, contact partner support.',
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('GOT IT'),
        ),
      ],
    ),
  );

  @override
  Widget build(BuildContext context) {
    final narrow = MediaQuery.sizeOf(context).width < 360;
    return Scaffold(
      backgroundColor: const Color(0xFFF7FBF3),
      resizeToAvoidBottomInset: true,
      body: SafeArea(
        child: LayoutBuilder(
          builder: (context, constraints) => SingleChildScrollView(
            keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
            child: Center(
              child: SizedBox(
                width: constraints.maxWidth.isFinite
                    ? constraints.maxWidth.clamp(0.0, 460.0)
                    : 460,
                child: ConstrainedBox(
                  constraints: BoxConstraints(minHeight: constraints.maxHeight),
                  child: Padding(
                    padding: EdgeInsets.symmetric(
                      horizontal: narrow ? 16 : 24,
                      vertical: 20,
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Semantics(
                              button: true,
                              label: 'Back',
                              child: IconButton(
                                onPressed: () =>
                                    Navigator.of(context).maybePop(),
                                icon: const Icon(
                                  Icons.arrow_back_ios_new,
                                  color: C.green,
                                ),
                                style: IconButton.styleFrom(
                                  backgroundColor: Colors.white,
                                  minimumSize: const Size(48, 48),
                                ),
                              ),
                            ),
                            SizedBox(
                              width: 116,
                              height: 44,
                              child: OutlinedButton.icon(
                                onPressed: _showHelp,
                                icon: const Icon(Icons.support_agent, size: 18),
                                label: const Text('Need help?'),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 22),
                        const Row(
                          children: [
                            Logo(s: 48),
                            SizedBox(width: 12),
                            Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  'VP NEXUES',
                                  style: TextStyle(
                                    fontFamily: 'Inter',
                                    fontSize: 21,
                                    fontWeight: FontWeight.w800,
                                    color: C.green,
                                  ),
                                ),
                                Text(
                                  'DELIVERY PARTNER',
                                  style: TextStyle(
                                    fontFamily: 'Inter',
                                    fontSize: 10,
                                    fontWeight: FontWeight.w700,
                                    letterSpacing: 1.1,
                                    color: C.accent,
                                  ),
                                ),
                              ],
                            ),
                          ],
                        ),
                        const SizedBox(height: 28),
                        const Text(
                          'Welcome back!',
                          style: TextStyle(
                            fontFamily: 'Inter',
                            fontSize: 28,
                            height: 1.15,
                            fontWeight: FontWeight.w800,
                            color: C.ink,
                          ),
                        ),
                        const SizedBox(height: 8),
                        const Text(
                          'Enter your mobile number to securely access your partner account.',
                          style: TextStyle(
                            fontFamily: 'Inter',
                            fontSize: 14,
                            height: 1.45,
                            color: C.muted,
                          ),
                        ),
                        const SizedBox(height: 28),
                        const Text(
                          'Mobile number',
                          style: TextStyle(
                            fontFamily: 'Inter',
                            fontSize: 14,
                            fontWeight: FontWeight.w700,
                            color: C.ink,
                          ),
                        ),
                        const SizedBox(height: 9),
                        InternationalPhoneField(
                          controller: _mobile,
                          focusNode: _mobileFocus,
                          borderColor: _error == null ? C.line : C.danger,
                          onChanged: _onPhoneChanged,
                        ),
                        if (_error != null) ...[
                          const SizedBox(height: 8),
                          Semantics(
                            liveRegion: true,
                            child: Text(
                              _error!,
                              key: const Key('mobile-error'),
                              style: const TextStyle(
                                fontFamily: 'Inter',
                                color: C.danger,
                                fontSize: 12,
                                height: 1.4,
                              ),
                            ),
                          ),
                        ],
                        const SizedBox(height: 12),
                        const Text(
                          'We’ll send a 6-digit verification code to this number.',
                          style: TextStyle(
                            fontFamily: 'Inter',
                            fontSize: 12.5,
                            height: 1.4,
                            color: C.muted,
                          ),
                        ),
                        const SizedBox(height: 24),
                        SizedBox(
                          height: 56,
                          child: FilledButton(
                            onPressed: _busy ? null : _sendCode,
                            style: FilledButton.styleFrom(
                              backgroundColor: C.green,
                              disabledBackgroundColor: C.green.withValues(
                                alpha: .6,
                              ),
                              shape: const StadiumBorder(),
                            ),
                            child: _busy
                                ? const SizedBox.square(
                                    dimension: 22,
                                    child: CircularProgressIndicator(
                                      strokeWidth: 2,
                                      color: Colors.white,
                                    ),
                                  )
                                : const Text(
                                    'SEND OTP',
                                    style: TextStyle(
                                      fontFamily: 'Inter',
                                      fontWeight: FontWeight.w800,
                                      letterSpacing: .3,
                                    ),
                                  ),
                          ),
                        ),
                        const SizedBox(height: 14),
                        const Row(
                          children: [
                            Expanded(child: Divider(color: C.line)),
                            Padding(
                              padding: EdgeInsets.symmetric(horizontal: 12),
                              child: Text(
                                'SECURE PHONE VERIFICATION',
                                style: TextStyle(
                                  fontFamily: 'Inter',
                                  fontSize: 10,
                                  fontWeight: FontWeight.w700,
                                  letterSpacing: .6,
                                  color: C.muted,
                                ),
                              ),
                            ),
                            Expanded(child: Divider(color: C.line)),
                          ],
                        ),
                        const SizedBox(height: 56),
                        const Center(
                          child: Text(
                            'New to VP Nexues?',
                            style: TextStyle(
                              fontFamily: 'Inter',
                              fontSize: 13,
                              color: C.muted,
                            ),
                          ),
                        ),
                        const SizedBox(height: 8),
                        SizedBox(
                          height: 52,
                          child: OutlinedButton(
                            onPressed: _busy ? null : _openSignup,
                            style: OutlinedButton.styleFrom(
                              foregroundColor: C.green,
                              side: const BorderSide(
                                color: C.green,
                                width: 1.5,
                              ),
                              shape: const StadiumBorder(),
                            ),
                            child: const Text(
                              'CREATE PARTNER ACCOUNT',
                              style: TextStyle(
                                fontFamily: 'Inter',
                                fontSize: 12.5,
                                fontWeight: FontWeight.w800,
                              ),
                            ),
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
      ),
    );
  }
}
