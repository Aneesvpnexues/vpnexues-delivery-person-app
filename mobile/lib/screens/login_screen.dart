import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../core/api_client.dart';
import '../state/app_state.dart';
import '../ui/design.dart';
import 'firebase_phone_auth_screen.dart';
import 'otp_screen.dart';
import 'reset_password_screen.dart';
import 'signup_screen.dart';

Duration _motion(BuildContext context, int milliseconds) =>
    (MediaQuery.maybeDisableAnimationsOf(context) ?? false)
    ? Duration.zero
    : Duration(milliseconds: milliseconds);

class LoginScreen extends StatefulWidget {
  const LoginScreen({super.key, required this.state});

  final AppState state;

  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen>
    with SingleTickerProviderStateMixin, WidgetsBindingObserver {
  final _mobile = TextEditingController();
  final _password = TextEditingController();
  final _mobileFocus = FocusNode();
  final _passwordFocus = FocusNode();
  late final AnimationController _intro;

  String _tab = 'password';
  bool _show = false;
  bool _busy = false;
  String _focused = '';
  String? _mobileError;
  String? _passwordError;
  String? _formError;

  ModalRoute<dynamic>? _route;
  bool _introStarted = false;

  @override
  void initState() {
    super.initState();
    _intro = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 780),
    );
    _mobileFocus.addListener(() => _trackFocus(_mobileFocus, 'mobile'));
    _passwordFocus.addListener(() => _trackFocus(_passwordFocus, 'password'));
    WidgetsBinding.instance.addObserver(this);
  }

  void _trackFocus(FocusNode node, String key) {
    if (!mounted) return;
    setState(
      () => _focused = node.hasFocus ? key : (_focused == key ? '' : _focused),
    );
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    // ModalRoute.of keeps this State dependent on route status changes, so
    // didChangeDependencies runs when this screen is covered or revealed.
    _route = ModalRoute.of(context);
    if (!_introStarted) {
      _introStarted = true;
      if (MediaQuery.maybeDisableAnimationsOf(context) ?? false) {
        _intro.value = 1;
      } else {
        _intro.forward(from: 0);
      }
    }
    _syncPlayback();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) => _syncPlayback();

  void _syncPlayback() {
    if (!mounted) return;
    if (MediaQuery.maybeDisableAnimationsOf(context) ?? false) {
      _intro.stop();
      _intro.value = 1;
      return;
    }
    final lifecycle = WidgetsBinding.instance.lifecycleState;
    final onScreen =
        (_route?.isCurrent ?? true) &&
        (lifecycle == null || lifecycle == AppLifecycleState.resumed);
    if (!onScreen) {
      _intro.stop();
      return;
    }
    if (_intro.value < 1 && !_intro.isAnimating) {
      _intro.forward();
    }
  }

  double _section(double begin, double end) {
    final raw = ((_intro.value - begin) / (end - begin)).clamp(0.0, 1.0);
    return Curves.easeOutCubic.transform(raw.toDouble());
  }

  Widget _entry(double begin, double end, double slide, Widget child) {
    return AnimatedBuilder(
      animation: _intro,
      builder: (context, slot) => _LoginEntrance(
        progress: _section(begin, end),
        slide: slide,
        child: slot!,
      ),
      child: child,
    );
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _mobile.dispose();
    _password.dispose();
    _mobileFocus.dispose();
    _passwordFocus.dispose();
    _intro.dispose();
    super.dispose();
  }

  void _changeTab(String value) {
    if (value == _tab) return;
    setState(() {
      _tab = value;
      _mobileError = null;
      _passwordError = null;
      _formError = null;
    });
  }

  void _onMobileChanged(String _) {
    if (_mobileError == null && _formError == null) return;
    setState(() {
      _mobileError = null;
      _formError = null;
    });
  }

  void _onPasswordChanged(String _) {
    if (_passwordError == null && _formError == null) return;
    setState(() {
      _passwordError = null;
      _formError = null;
    });
  }

  Future<void> _submit() async {
    setState(() {
      _mobileError = null;
      _passwordError = null;
      _formError = null;
    });
    final phone = _mobile.text.replaceAll(RegExp(r'\D'), '');
    if (phone.length < 10) {
      final message = 'Enter your 10-digit mobile number';
      setState(() => _mobileError = message);
      showToast(context, message);
      return;
    }
    if (_tab == 'password' && _password.text.isEmpty) {
      final message = 'Enter your password';
      setState(() => _passwordError = message);
      showToast(context, message);
      return;
    }
    setState(() => _busy = true);
    try {
      if (_tab == 'password') {
        await widget.state.login(phone, _password.text);
        if (!mounted) return;
        Navigator.of(context).popUntil((r) => r.isFirst);
      } else {
        final res = await widget.state.loginOtpStart(phone);
        if (!mounted) return;
        Navigator.of(context).push(
          MaterialPageRoute(
            builder: (_) => OtpScreen(
              state: widget.state,
              phone: phone,
              purpose: 'login',
              devCode: res['devCode']?.toString(),
              onResend: () => widget.state.loginOtpStart(phone),
            ),
          ),
        );
      }
    } catch (e) {
      if (!mounted) return;
      final message = e is ApiException ? e.message : 'Could not log you in';
      setState(() => _formError = message);
      showToast(context, message);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  void _showHelp() {
    showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
        title: const Text(
          'Need help signing in?',
          style: TextStyle(
            fontFamily: 'Inter',
            fontSize: 17,
            fontWeight: FontWeight.w800,
            color: C.ink,
          ),
        ),
        content: const Text(
          'If you forgot your password, use Forgot password below. Support chat becomes available after you sign in.',
          style: TextStyle(
            fontFamily: 'Inter',
            fontSize: 13.5,
            color: C.muted,
            height: 1.4,
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(),
            child: const Text('GOT IT'),
          ),
        ],
      ),
    );
  }

  void _openFirebaseOtp() {
    Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => FirebasePhoneAuthScreen(state: widget.state),
      ),
    );
  }

  void _openSignup() {
    Navigator.of(context).push(
      MaterialPageRoute(builder: (_) => SignupScreen(state: widget.state)),
    );
  }

  void _openResetPassword() {
    Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => ResetPasswordScreen(state: widget.state),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final focusDuration = _motion(context, 180);
    final tabDuration = _motion(context, 220);
    final entryDuration = _motion(context, 320);
    final actionDuration = _motion(context, 200);

    return Scaffold(
      backgroundColor: const Color(0xFFF7FBF3),
      // The outer Scaffold shrinks with the keyboard; the inner scroll view
      // handles anything that still cannot fit on a short device.
      resizeToAvoidBottomInset: true,
      body: SafeArea(
        child: LayoutBuilder(
          builder: (context, constraints) {
            final horizontal = constraints.maxWidth < 360 ? 16.0 : 20.0;

            return Stack(
              children: [
                Positioned.fill(
                  child: IgnorePointer(
                    child: CustomPaint(painter: const _LoginBackdropPainter()),
                  ),
                ),
                Positioned(
                  right: -8,
                  bottom: 8,
                  child: IgnorePointer(
                    child: Opacity(
                      opacity: .26,
                      child: Transform.rotate(
                        angle: .5,
                        child: SvgPicture.asset(
                          'assets/leaf-deco.svg',
                          width: 46,
                          height: 70,
                        ),
                      ),
                    ),
                  ),
                ),
                SingleChildScrollView(
                  keyboardDismissBehavior:
                      ScrollViewKeyboardDismissBehavior.onDrag,
                  child: Center(
                    child: ConstrainedBox(
                      constraints: BoxConstraints(
                        maxWidth: 460,
                        minHeight: constraints.maxHeight,
                      ),
                      child: Padding(
                        padding: EdgeInsets.symmetric(
                          horizontal: horizontal,
                          vertical: 12,
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            _entry(
                              0,
                              .22,
                              10,
                              Row(
                                children: [
                                  Semantics(
                                    button: true,
                                    label: 'Back',
                                    child: SizedBox(
                                      width: 48,
                                      height: 48,
                                      child: GestureDetector(
                                        behavior: HitTestBehavior.opaque,
                                        onTap: () =>
                                            Navigator.of(context).maybePop(),
                                        child: Container(
                                          decoration: BoxDecoration(
                                            color: Colors.white,
                                            shape: BoxShape.circle,
                                            boxShadow: sh(4, 12, .10),
                                          ),
                                          alignment: Alignment.center,
                                          child: const Icon(
                                            Icons.arrow_back_ios_new,
                                            size: 18,
                                            color: C.green,
                                          ),
                                        ),
                                      ),
                                    ),
                                  ),
                                  const Spacer(),
                                  TextButton.icon(
                                    onPressed: _showHelp,
                                    icon: const Icon(
                                      Icons.support_agent,
                                      size: 16,
                                      color: C.green,
                                    ),
                                    label: const Text(
                                      'Need help?',
                                      style: TextStyle(
                                        fontFamily: 'Inter',
                                        fontSize: 12.5,
                                        fontWeight: FontWeight.w700,
                                        color: C.green,
                                      ),
                                    ),
                                    style: TextButton.styleFrom(
                                      backgroundColor: Colors.white,
                                      minimumSize: const Size(104, 44),
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 14,
                                        vertical: 8,
                                      ),
                                      shape: StadiumBorder(
                                        side: BorderSide(color: C.line),
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            const SizedBox(height: 16),
                            _entry(
                              .10,
                              .34,
                              10,
                              Row(
                                children: const [
                                  Logo(key: Key('login-logo'), s: 44),
                                  SizedBox(width: 11),
                                  Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        'VP NEXUES',
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        style: TextStyle(
                                          fontFamily: 'Inter',
                                          fontSize: 21,
                                          fontWeight: FontWeight.w800,
                                          color: C.green,
                                          letterSpacing: .4,
                                          height: 1.2,
                                        ),
                                      ),
                                      SizedBox(height: 3),
                                      Text(
                                        'DELIVERY PARTNER',
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        style: TextStyle(
                                          fontFamily: 'Inter',
                                          fontSize: 10,
                                          fontWeight: FontWeight.w700,
                                          color: C.accent,
                                          letterSpacing: 1.1,
                                          height: 1.2,
                                        ),
                                      ),
                                    ],
                                  ),
                                ],
                              ),
                            ),
                            const SizedBox(height: 22),
                            _entry(
                              .20,
                              .48,
                              14,
                              const Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    'Welcome back!',
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: TextStyle(
                                      fontFamily: 'Inter',
                                      fontSize: 28,
                                      fontWeight: FontWeight.w800,
                                      color: C.ink,
                                      height: 1.12,
                                      letterSpacing: -.4,
                                    ),
                                  ),
                                  SizedBox(height: 6),
                                  Text(
                                    'Sign in to manage your deliveries and earnings.',
                                    maxLines: 2,
                                    overflow: TextOverflow.ellipsis,
                                    style: TextStyle(
                                      fontFamily: 'Inter',
                                      fontSize: 13.5,
                                      fontWeight: FontWeight.w500,
                                      color: C.muted,
                                      height: 1.35,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            const SizedBox(height: 20),
                            _entry(
                              .30,
                              .60,
                              14,
                              _SegmentedTabs(
                                tab: _tab,
                                duration: tabDuration,
                                onChanged: _changeTab,
                              ),
                            ),
                            const SizedBox(height: 20),
                            _entry(
                              .40,
                              .76,
                              16,
                              Column(
                                crossAxisAlignment: CrossAxisAlignment.stretch,
                                children: [
                                  const Text(
                                    'Mobile number',
                                    style: TextStyle(
                                      fontFamily: 'Inter',
                                      fontSize: 13,
                                      fontWeight: FontWeight.w600,
                                      color: C.ink,
                                      height: 1.35,
                                    ),
                                  ),
                                  const SizedBox(height: 8),
                                  _InputCard(
                                    focused: _focused == 'mobile',
                                    error: _mobileError != null,
                                    duration: focusDuration,
                                    prefix: const Row(
                                      mainAxisSize: MainAxisSize.min,
                                      children: [
                                        Text(
                                          '+91',
                                          style: TextStyle(
                                            fontFamily: 'Inter',
                                            fontSize: 15,
                                            fontWeight: FontWeight.w700,
                                            color: C.ink,
                                          ),
                                        ),
                                        SizedBox(width: 9),
                                        SizedBox(
                                          width: 1,
                                          height: 22,
                                          child: ColoredBox(color: C.line),
                                        ),
                                        SizedBox(width: 11),
                                      ],
                                    ),
                                    child: TextField(
                                      controller: _mobile,
                                      focusNode: _mobileFocus,
                                      keyboardType: TextInputType.phone,
                                      maxLength: 11,
                                      cursorColor: C.green,
                                      onChanged: _onMobileChanged,
                                      style: const TextStyle(
                                        fontFamily: 'Inter',
                                        fontSize: 16,
                                        fontWeight: FontWeight.w600,
                                        color: C.ink,
                                      ),
                                      decoration: const InputDecoration(
                                        isDense: true,
                                        counterText: '',
                                        filled: false,
                                        border: InputBorder.none,
                                        enabledBorder: InputBorder.none,
                                        focusedBorder: InputBorder.none,
                                        disabledBorder: InputBorder.none,
                                        errorBorder: InputBorder.none,
                                        focusedErrorBorder: InputBorder.none,
                                        hintText: '10-digit number',
                                        hintStyle: TextStyle(
                                          fontFamily: 'Inter',
                                          fontSize: 16,
                                          fontWeight: FontWeight.w500,
                                          color: Color(0xFF9AA69E),
                                        ),
                                        contentPadding: EdgeInsets.zero,
                                      ),
                                    ),
                                  ),
                                  _ErrorLine(
                                    text: _mobileError,
                                    duration: entryDuration,
                                    errorKey: const Key('mobile-error'),
                                  ),
                                  if (_tab == 'password') ...[
                                    const SizedBox(height: 16),
                                    Row(
                                      children: [
                                        const Text(
                                          'Password',
                                          style: TextStyle(
                                            fontFamily: 'Inter',
                                            fontSize: 13,
                                            fontWeight: FontWeight.w600,
                                            color: C.ink,
                                            height: 1.35,
                                          ),
                                        ),
                                        const Spacer(),
                                        GestureDetector(
                                          behavior: HitTestBehavior.opaque,
                                          onTap: _openResetPassword,
                                          child: const Padding(
                                            padding: EdgeInsets.symmetric(
                                              vertical: 6,
                                            ),
                                            child: Text(
                                              'Forgot password?',
                                              style: TextStyle(
                                                fontFamily: 'Inter',
                                                fontSize: 12.5,
                                                fontWeight: FontWeight.w700,
                                                color: C.green,
                                              ),
                                            ),
                                          ),
                                        ),
                                      ],
                                    ),
                                    const SizedBox(height: 8),
                                    _InputCard(
                                      focused: _focused == 'password',
                                      error: _passwordError != null,
                                      duration: focusDuration,
                                      prefix: Padding(
                                        padding: const EdgeInsets.only(
                                          right: 11,
                                        ),
                                        child: SvgPicture.asset(
                                          'assets/ui/lock.svg',
                                          width: 18,
                                          height: 18,
                                        ),
                                      ),
                                      suffix: Semantics(
                                        button: true,
                                        label: _show
                                            ? 'Hide password'
                                            : 'Show password',
                                        child: SizedBox(
                                          width: 48,
                                          height: 48,
                                          child: GestureDetector(
                                            behavior: HitTestBehavior.opaque,
                                            onTap: () =>
                                                setState(() => _show = !_show),
                                            child: Stack(
                                              children: [
                                                Positioned.fill(
                                                  child: SvgPicture.asset(
                                                    'assets/ui/eye-button.svg',
                                                    fit: BoxFit.fill,
                                                  ),
                                                ),
                                                Positioned.fill(
                                                  child: SvgPicture.asset(
                                                    _show
                                                        ? 'assets/ui/eye.svg'
                                                        : 'assets/ui/eye-slash.svg',
                                                    width: 16,
                                                    height: 16,
                                                    fit: BoxFit.scaleDown,
                                                  ),
                                                ),
                                              ],
                                            ),
                                          ),
                                        ),
                                      ),
                                      child: TextField(
                                        controller: _password,
                                        focusNode: _passwordFocus,
                                        obscureText: !_show,
                                        cursorColor: C.green,
                                        onChanged: _onPasswordChanged,
                                        onSubmitted: (_) =>
                                            _busy ? null : _submit(),
                                        style: const TextStyle(
                                          fontFamily: 'Inter',
                                          fontSize: 16,
                                          fontWeight: FontWeight.w600,
                                          color: C.ink,
                                        ),
                                        decoration: const InputDecoration(
                                          isDense: true,
                                          filled: false,
                                          border: InputBorder.none,
                                          enabledBorder: InputBorder.none,
                                          focusedBorder: InputBorder.none,
                                          disabledBorder: InputBorder.none,
                                          errorBorder: InputBorder.none,
                                          focusedErrorBorder: InputBorder.none,
                                          hintText: 'Enter your password',
                                          hintStyle: TextStyle(
                                            fontFamily: 'Inter',
                                            fontSize: 16,
                                            fontWeight: FontWeight.w500,
                                            color: Color(0xFF9AA69E),
                                          ),
                                          contentPadding: EdgeInsets.zero,
                                        ),
                                      ),
                                    ),
                                    _ErrorLine(
                                      text: _passwordError,
                                      duration: entryDuration,
                                      errorKey: const Key('password-error'),
                                    ),
                                  ] else
                                    const Padding(
                                      padding: EdgeInsets.only(top: 16),
                                      child: Text(
                                        'We will text a 6-digit one-time code to this number.',
                                        style: TextStyle(
                                          fontFamily: 'Inter',
                                          fontSize: 12.5,
                                          fontWeight: FontWeight.w500,
                                          color: C.muted,
                                          height: 1.4,
                                        ),
                                      ),
                                    ),
                                ],
                              ),
                            ),
                            const SizedBox(height: 18),
                            _entry(
                              .56,
                              .94,
                              16,
                              Column(
                                crossAxisAlignment: CrossAxisAlignment.stretch,
                                children: [
                                  _ErrorLine(
                                    text: _formError,
                                    duration: entryDuration,
                                    errorKey: const Key('form-error'),
                                  ),
                                  _LoginButton(
                                    busy: _busy,
                                    label: _tab == 'password'
                                        ? 'LOG IN →'
                                        : 'SEND CODE →',
                                    duration: actionDuration,
                                    onTap: _busy ? null : _submit,
                                  ),
                                  const SizedBox(height: 14),
                                  const Row(
                                    children: [
                                      Expanded(
                                        child: Divider(
                                          color: C.line,
                                          height: 1,
                                        ),
                                      ),
                                      Padding(
                                        padding: EdgeInsets.symmetric(
                                          horizontal: 12,
                                        ),
                                        child: Text(
                                          'OR',
                                          style: TextStyle(
                                            fontFamily: 'Inter',
                                            fontSize: 11,
                                            fontWeight: FontWeight.w800,
                                            color: C.muted,
                                            letterSpacing: 1.2,
                                          ),
                                        ),
                                      ),
                                      Expanded(
                                        child: Divider(
                                          color: C.line,
                                          height: 1,
                                        ),
                                      ),
                                    ],
                                  ),
                                  const SizedBox(height: 14),
                                  GestureDetector(
                                    behavior: HitTestBehavior.opaque,
                                    onTap: _openFirebaseOtp,
                                    child: Container(
                                      height: 52,
                                      decoration: BoxDecoration(
                                        color: const Color(0xFFEAF4DD),
                                        borderRadius: BorderRadius.circular(26),
                                        border: Border.all(
                                          color: const Color(0xFFD3E8C1),
                                        ),
                                      ),
                                      child: const Row(
                                        mainAxisAlignment:
                                            MainAxisAlignment.center,
                                        children: [
                                          Icon(
                                            LucideIcons.shield,
                                            size: 17,
                                            color: C.green,
                                          ),
                                          SizedBox(width: 9),
                                          Text(
                                            'VERIFY WITH FIREBASE OTP',
                                            style: TextStyle(
                                              fontFamily: 'Inter',
                                              fontSize: 12.5,
                                              fontWeight: FontWeight.w800,
                                              color: C.green,
                                              letterSpacing: .2,
                                            ),
                                          ),
                                        ],
                                      ),
                                    ),
                                  ),
                                  const SizedBox(height: 18),
                                  const Center(
                                    child: Text(
                                      'New to VP Nexues?',
                                      style: TextStyle(
                                        fontFamily: 'Inter',
                                        fontSize: 12,
                                        fontWeight: FontWeight.w500,
                                        color: C.muted,
                                      ),
                                    ),
                                  ),
                                  const SizedBox(height: 8),
                                  Btn(
                                    kind: BtnKind.outline,
                                    w: double.infinity,
                                    h: 52,
                                    fs: 12.5,
                                    label: 'CREATE A PARTNER ACCOUNT',
                                    onTap: _openSignup,
                                  ),
                                ],
                              ),
                            ),
                            const SizedBox(height: 24),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
              ],
            );
          },
        ),
      ),
    );
  }
}

class _LoginEntrance extends StatelessWidget {
  const _LoginEntrance({
    required this.progress,
    required this.slide,
    required this.child,
  });

  final double progress;
  final double slide;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return Opacity(
      opacity: progress,
      alwaysIncludeSemantics: true,
      child: Transform.translate(
        offset: Offset(0, (1 - progress) * slide),
        child: child,
      ),
    );
  }
}

class _ErrorLine extends StatelessWidget {
  const _ErrorLine({required this.text, required this.duration, this.errorKey});

  final String? text;
  final Duration duration;
  final Key? errorKey;

  @override
  Widget build(BuildContext context) {
    return AnimatedSize(
      duration: duration,
      curve: Curves.easeOutCubic,
      alignment: Alignment.centerLeft,
      child: text == null
          ? const SizedBox(width: double.infinity)
          : Padding(
              padding: const EdgeInsets.only(top: 6),
              child: Row(
                children: [
                  Icon(LucideIcons.circleAlert, size: 13, color: C.danger),
                  const SizedBox(width: 5),
                  Expanded(
                    child: Text(
                      text!,
                      key: errorKey,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontFamily: 'Inter',
                        fontSize: 11.5,
                        fontWeight: FontWeight.w600,
                        color: C.danger,
                        height: 1.3,
                      ),
                    ),
                  ),
                ],
              ),
            ),
    );
  }
}

class _SegmentedTabs extends StatelessWidget {
  const _SegmentedTabs({
    required this.tab,
    required this.duration,
    required this.onChanged,
  });

  final String tab;
  final Duration duration;
  final ValueChanged<String> onChanged;

  @override
  Widget build(BuildContext context) {
    return Container(
      height: 56,
      padding: const EdgeInsets.all(4),
      decoration: BoxDecoration(
        color: const Color(0xFFEAF4DD),
        borderRadius: BorderRadius.circular(28),
      ),
      child: LayoutBuilder(
        builder: (context, constraints) {
          final segmentWidth = (constraints.maxWidth - 8) / 2;
          return Stack(
            children: [
              AnimatedAlign(
                duration: duration,
                curve: Curves.easeOutCubic,
                alignment: tab == 'otp'
                    ? Alignment.centerRight
                    : Alignment.centerLeft,
                child: Container(
                  width: segmentWidth,
                  height: 48,
                  decoration: BoxDecoration(
                    color: C.green,
                    borderRadius: BorderRadius.circular(24),
                    boxShadow: sh(4, 9, .12),
                  ),
                ),
              ),
              Row(
                children: [
                  _segment('Password', 'password', segmentWidth),
                  _segment('One-time code', 'otp', segmentWidth),
                ],
              ),
            ],
          );
        },
      ),
    );
  }

  Widget _segment(String label, String value, double width) {
    final selected = tab == value;
    return SizedBox(
      width: width,
      height: 48,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: () => onChanged(value),
        child: Container(
          alignment: Alignment.center,
          child: AnimatedDefaultTextStyle(
            duration: duration,
            curve: Curves.easeOutCubic,
            style: TextStyle(
              fontFamily: 'Inter',
              fontSize: 13,
              fontWeight: FontWeight.w700,
              color: selected ? Colors.white : C.inkSoft,
            ),
            child: Text(label, maxLines: 1, overflow: TextOverflow.ellipsis),
          ),
        ),
      ),
    );
  }
}

class _InputCard extends StatelessWidget {
  const _InputCard({
    required this.focused,
    required this.duration,
    required this.child,
    this.error = false,
    this.prefix,
    this.suffix,
  });

  final bool focused;
  final bool error;
  final Duration duration;
  final Widget? prefix;
  final Widget? suffix;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final active = focused || error;
    final accent = error ? C.danger : C.green;
    return AnimatedContainer(
      duration: duration,
      curve: Curves.easeOutCubic,
      height: 56,
      padding: const EdgeInsets.symmetric(horizontal: 14),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(
          color: active ? accent : C.line,
          width: active ? 1.6 : 1.2,
        ),
        boxShadow: [
          BoxShadow(
            color: accent.withValues(alpha: active ? .08 : 0),
            offset: const Offset(0, 6),
            blurRadius: 14,
          ),
        ],
      ),
      child: Row(
        children: [
          ?prefix,
          Expanded(child: child),
          ?suffix,
        ],
      ),
    );
  }
}

class _LoginButton extends StatelessWidget {
  const _LoginButton({
    required this.busy,
    required this.label,
    required this.duration,
    required this.onTap,
  });

  final bool busy;
  final String label;
  final Duration duration;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      label: busy ? 'Please wait' : label,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: onTap,
        child: AnimatedContainer(
          duration: duration,
          curve: Curves.easeOutCubic,
          height: 56,
          decoration: BoxDecoration(
            color: busy ? C.green.withValues(alpha: .94) : C.green,
            borderRadius: BorderRadius.circular(28),
            boxShadow: sh(10, 18, busy ? .12 : .18),
          ),
          alignment: Alignment.center,
          // The container colour/elevation transition above carries the loading
          // feedback; keeping a single label node avoids duplicate semantics
          // during a fast tab switch.
          child: busy
              ? const SizedBox(
                  width: 22,
                  height: 22,
                  child: CircularProgressIndicator(
                    strokeWidth: 2.4,
                    color: Colors.white,
                  ),
                )
              : Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontFamily: 'Inter',
                    fontSize: 14,
                    fontWeight: FontWeight.w700,
                    color: Colors.white,
                    letterSpacing: .2,
                  ),
                ),
        ),
      ),
    );
  }
}

class _LoginBackdropPainter extends CustomPainter {
  const _LoginBackdropPainter();

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;

    final back = Path()
      ..moveTo(0, h * .86)
      ..quadraticBezierTo(w * .26, h * .74, w * .54, h * .86)
      ..quadraticBezierTo(w * .78, h * .96, w, h * .82)
      ..lineTo(w, h)
      ..lineTo(0, h)
      ..close();
    canvas.drawPath(
      back,
      Paint()..color = const Color(0xFFDCEEC9).withValues(alpha: .30),
    );

    final front = Path()
      ..moveTo(0, h * .93)
      ..quadraticBezierTo(w * .30, h * .84, w * .58, h * .93)
      ..quadraticBezierTo(w * .82, h * .99, w, h * .90)
      ..lineTo(w, h)
      ..lineTo(0, h)
      ..close();
    canvas.drawPath(
      front,
      Paint()..color = const Color(0xFFCDE8C0).withValues(alpha: .24),
    );
  }

  @override
  bool shouldRepaint(covariant _LoginBackdropPainter oldDelegate) => false;
}
