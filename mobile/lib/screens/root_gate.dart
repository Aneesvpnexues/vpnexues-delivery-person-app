import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../state/app_state.dart';
import '../ui/design.dart';
import 'home_shell.dart';
import 'login_screen.dart';
import 'signup_screen.dart';
import 'docs_screen.dart';
import 'personal_info_screen.dart';

class RootGate extends StatelessWidget {
  const RootGate({super.key, required this.state});

  final AppState state;

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: state,
      builder: (context, _) {
        final Widget content;
        if (state.booting) {
          content = const SplashScreen(loading: true);
        } else if (!state.loggedIn) {
          content = SplashScreen(state: state);
        } else if (state.accountStatus == 'suspended' ||
            state.accountStatus == 'deactivated') {
          content = _AccountStatusScreen(
            state: state,
            title: 'Account unavailable',
            message:
                'Your partner account is restricted. Contact support for help.',
          );
        } else if (state.accountStatus != 'active' ||
            state.kycStatus != 'verified') {
          content = _AccountStatusScreen(
            state: state,
            title: state.kycStatus == 'in_review'
                ? 'Application under review'
                : state.kycStatus == 'rejected'
                ? 'Documents need attention'
                : 'Complete your verification',
            message: state.kycStatus == 'in_review'
                ? 'Your documents are with our team. We’ll update you when review is complete.'
                : state.kycStatus == 'rejected'
                ? 'Review the document feedback and upload corrected documents.'
                : state.kycStatus == 'verified'
                ? 'Your profile is still being reviewed before delivery access is enabled.'
                : 'Complete your partner profile and submit the required documents to activate your account.',
            showProfile: state.accountStatus == 'onboarding',
            showDocuments: state.kycStatus != 'verified',
          );
        } else {
          content = HomeShell(state: state);
        }
        if (!state.offline && state.firebaseNotice == null) return content;
        return Stack(
          children: [
            content,
            _StatusBanner(state: state),
          ],
        );
      },
    );
  }
}

class _AccountStatusScreen extends StatelessWidget {
  const _AccountStatusScreen({
    required this.state,
    required this.title,
    required this.message,
    this.showDocuments = false,
    this.showProfile = false,
  });

  final AppState state;
  final String title;
  final String message;
  final bool showDocuments;
  final bool showProfile;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFF7FBF3),
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 440),
            child: Padding(
              padding: const EdgeInsets.all(28),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Icon(
                    Icons.verified_user_outlined,
                    size: 54,
                    color: Color(0xFF247947),
                  ),
                  const SizedBox(height: 20),
                  Text(
                    title,
                    textAlign: TextAlign.center,
                    style: const TextStyle(
                      fontFamily: 'Inter',
                      fontSize: 24,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const SizedBox(height: 12),
                  Text(
                    message,
                    textAlign: TextAlign.center,
                    style: const TextStyle(
                      fontFamily: 'Inter',
                      fontSize: 15,
                      height: 1.5,
                      color: Color(0xFF64756A),
                    ),
                  ),
                  if (showProfile) ...[
                    const SizedBox(height: 24),
                    OutlinedButton(
                      onPressed: () => Navigator.of(context).push(
                        MaterialPageRoute(
                          builder: (_) => PersonalInfoScreen(state: state),
                        ),
                      ),
                      child: const Text('Complete personal information'),
                    ),
                  ],
                  if (showDocuments) ...[
                    const SizedBox(height: 24),
                    FilledButton(
                      onPressed: () => Navigator.of(context).push(
                        MaterialPageRoute(
                          builder: (_) => DocsScreen(state: state),
                        ),
                      ),
                      child: const Text('Continue verification'),
                    ),
                  ],
                  const SizedBox(height: 18),
                  TextButton(
                    onPressed: state.logout,
                    child: const Text('Log out'),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _StatusBanner extends StatelessWidget {
  const _StatusBanner({required this.state});

  final AppState state;

  @override
  Widget build(BuildContext context) {
    return Positioned(
      left: 16,
      right: 16,
      bottom: 12,
      child: SafeArea(
        top: false,
        child: Material(
          elevation: 6,
          borderRadius: BorderRadius.circular(14),
          color: const Color(0xFF1E352A),
          child: Padding(
            padding: const EdgeInsets.fromLTRB(14, 10, 10, 10),
            child: Row(
              children: [
                const Icon(
                  Icons.cloud_off_outlined,
                  color: Colors.white,
                  size: 20,
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    state.offline
                        ? 'You are offline. Your saved session is safe.'
                        : state.firebaseNotice ?? '',
                    style: const TextStyle(
                      fontFamily: 'Inter',
                      fontSize: 12.5,
                      color: Colors.white,
                    ),
                  ),
                ),
                if (state.offline)
                  TextButton(
                    onPressed: state.retrying
                        ? null
                        : () => state.retryAfterOffline(),
                    child: Text(
                      state.retrying ? 'RETRYING' : 'RETRY',
                      style: const TextStyle(
                        fontFamily: 'Inter',
                        fontWeight: FontWeight.w700,
                        color: Color(0xFFD8F27B),
                      ),
                    ),
                  )
                else
                  TextButton(
                    onPressed: state.dismissFirebaseNotice,
                    child: const Text(
                      'OK',
                      style: TextStyle(
                        fontFamily: 'Inter',
                        fontWeight: FontWeight.w700,
                        color: Color(0xFFD8F27B),
                      ),
                    ),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class SplashScreen extends StatefulWidget {
  const SplashScreen({super.key, this.state, this.loading = false});

  final AppState? state;
  final bool loading;

  @override
  State<SplashScreen> createState() => _SplashScreenState();
}

class _SplashScreenState extends State<SplashScreen>
    with TickerProviderStateMixin, WidgetsBindingObserver {
  late final AnimationController _logoEntrance;
  late final AnimationController _intro;
  late final AnimationController _deliveryMotion;
  late final Image _hero;

  ModalRoute<dynamic>? _route;
  bool _introStarted = false;

  @override
  void initState() {
    super.initState();
    _logoEntrance = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 600),
    );
    _intro = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 700),
    );
    _deliveryMotion = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 2600),
    );
    _hero = Image.asset(
      'assets/vpnexues_delivery_hero.png',
      key: const Key('delivery-rider-art'),
      fit: BoxFit.contain,
      filterQuality: FilterQuality.high,
      gaplessPlayback: true,
    );
    WidgetsBinding.instance.addObserver(this);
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
        _logoEntrance.value = 1;
        _intro.value = 1;
        _deliveryMotion.value = .5;
      } else {
        _logoEntrance.forward(from: 0);
        _intro.forward(from: 0);
        _deliveryMotion.repeat(reverse: true);
      }
    }
    _syncPlayback();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    _syncPlayback();
  }

  void _syncPlayback() {
    if (!mounted) return;
    final reduced = MediaQuery.maybeDisableAnimationsOf(context) ?? false;
    if (reduced) {
      _intro.stop();
      _logoEntrance.stop();
      _deliveryMotion.stop();
      _logoEntrance.value = 1;
      _intro.value = 1;
      _deliveryMotion.value = .5;
      return;
    }
    final lifecycle = WidgetsBinding.instance.lifecycleState;
    final onScreen =
        (_route?.isCurrent ?? true) &&
        (lifecycle == null || lifecycle == AppLifecycleState.resumed);
    if (!onScreen) {
      _intro.stop();
      _logoEntrance.stop();
      _deliveryMotion.stop();
      return;
    }
    if (_logoEntrance.value < 1 && !_logoEntrance.isAnimating) {
      _logoEntrance.forward();
    }
    if (_intro.value < 1 && !_intro.isAnimating) {
      _intro.forward();
    }
    if (!_deliveryMotion.isAnimating) {
      _deliveryMotion.repeat(reverse: true);
    }
  }

  double _section(double begin, double end) {
    final raw = ((_intro.value - begin) / (end - begin)).clamp(0.0, 1.0);
    return Curves.easeOutCubic.transform(raw.toDouble());
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _logoEntrance.dispose();
    _intro.dispose();
    _deliveryMotion.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    void openSignup() {
      final current = widget.state;
      if (current == null) return;
      Navigator.of(
        context,
      ).push(MaterialPageRoute(builder: (_) => SignupScreen(state: current)));
    }

    void openLogin() {
      final current = widget.state;
      if (current == null) return;
      Navigator.of(context)
          .push(MaterialPageRoute(builder: (_) => LoginScreen(state: current)));
    }

    return Scaffold(
      backgroundColor: const Color(0xFFF7FBF3),
      body: SafeArea(
        child: LayoutBuilder(
          builder: (context, constraints) {
            final horizontal = constraints.maxWidth < 360 ? 16.0 : 24.0;
            final contentWidth = math.min(
              constraints.maxWidth - horizontal * 2,
              460.0,
            );
            final heroHeight = math.max(
              225.0,
              math.min(contentWidth * .98, constraints.maxHeight * .40),
            );
            final actionGap = math.max(
              18.0,
              math.min(26.0, constraints.maxHeight * .03),
            );

            return Stack(
              children: [
                const Positioned.fill(
                  child: DecoratedBox(
                    decoration: BoxDecoration(
                      gradient: LinearGradient(
                        begin: Alignment.topCenter,
                        end: Alignment.bottomCenter,
                        colors: [
                          Color(0xFFDDF4FF),
                          Color(0xFFF5FAF4),
                          Color(0xFFF8F9F3),
                        ],
                        stops: [0, .34, 1],
                      ),
                    ),
                  ),
                ),
                Positioned(
                  left: 0,
                  right: 0,
                  bottom: 0,
                  height: 96,
                  child: IgnorePointer(
                    child: CustomPaint(painter: _WelcomeFooterPainter()),
                  ),
                ),
                Positioned(
                  left: 6,
                  top: 10,
                  child: IgnorePointer(
                    child: Opacity(
                      opacity: .34,
                      child: Transform.flip(
                        flipX: true,
                        child: SvgPicture.asset(
                          'assets/leaf-deco.svg',
                          width: 34,
                          height: 52,
                        ),
                      ),
                    ),
                  ),
                ),
                Positioned(
                  right: 6,
                  top: 10,
                  child: IgnorePointer(
                    child: Opacity(
                      opacity: .34,
                      child: SvgPicture.asset(
                        'assets/leaf-deco.svg',
                        width: 34,
                        height: 52,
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
                          vertical: 10,
                        ),
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          crossAxisAlignment: CrossAxisAlignment.center,
                          children: [
                            AnimatedBuilder(
                              animation: _logoEntrance,
                              builder: (context, child) {
                                final progress = Curves.easeOutCubic.transform(
                                  _logoEntrance.value,
                                );
                                return Opacity(
                                  key: const Key('welcome-logo-fade'),
                                  opacity: progress,
                                  alwaysIncludeSemantics: true,
                                  child: Transform.scale(
                                    key: const Key('welcome-logo-scale'),
                                    scale: .94 + (.06 * progress),
                                    child: child,
                                  ),
                                );
                              },
                              child: Column(
                                mainAxisSize: MainAxisSize.min,
                                crossAxisAlignment: CrossAxisAlignment.center,
                                children: [
                                  const Logo(key: Key('welcome-logo'), s: 76),
                                  const SizedBox(height: 5),
                                  const Text(
                                    'VP NEXUES',
                                    maxLines: 1,
                                    style: TextStyle(
                                      fontFamily: 'Inter',
                                      fontSize: 25,
                                      fontWeight: FontWeight.w800,
                                      color: C.green,
                                      letterSpacing: .2,
                                      height: 1.1,
                                    ),
                                  ),
                                  const SizedBox(height: 7),
                                  Container(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 14,
                                      vertical: 6,
                                    ),
                                    decoration: BoxDecoration(
                                      color: C.yellow,
                                      borderRadius: BorderRadius.circular(20),
                                      boxShadow: sh(3, 9, .12),
                                    ),
                                    child: const Text(
                                      'Delivery Partner App',
                                      style: TextStyle(
                                        fontFamily: 'Inter',
                                        fontSize: 12,
                                        fontWeight: FontWeight.w700,
                                        color: C.green,
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            const SizedBox(height: 10),
                            AnimatedBuilder(
                              animation: _intro,
                              builder: (context, _) => _SplashEntrance(
                                progress: _section(.12, .58),
                                slide: 10,
                                child: RepaintBoundary(
                                  child: SizedBox(
                                    width: contentWidth,
                                    height: heroHeight,
                                    key: const Key('welcome-hero-artwork'),
                                    child: AnimatedBuilder(
                                      animation: _deliveryMotion,
                                      builder: (context, child) =>
                                          Transform.translate(
                                            offset: Offset(
                                              0,
                                              -math.cos(
                                                    _deliveryMotion.value *
                                                        math.pi,
                                                  ) *
                                                  5,
                                            ),
                                            child: child,
                                          ),
                                      child: _hero,
                                    ),
                                  ),
                                ),
                              ),
                            ),
                            const SizedBox(height: 14),
                            const Text(
                              'DELIVER FRESH. DELIVER JOY.',
                              textAlign: TextAlign.center,
                              style: TextStyle(
                                fontFamily: 'Inter',
                                fontSize: 10,
                                fontWeight: FontWeight.w800,
                                color: C.accent,
                                letterSpacing: 2,
                              ),
                            ),
                            const SizedBox(height: 6),
                            AnimatedBuilder(
                              animation: _intro,
                              builder: (context, child) => _SplashEntrance(
                                progress: _section(.34, .72),
                                slide: 18,
                                child: child!,
                              ),
                              child: SizedBox(
                                width: contentWidth,
                                child: GradientText(
                                  'Fresh Deliveries',
                                  align: TextAlign.center,
                                  gradient: const LinearGradient(
                                    colors: [
                                      Color(0xFF075338),
                                      Color(0xFF2E8B57),
                                      Color(0xFF8BBE24),
                                    ],
                                    stops: [0, .52, 1],
                                  ),
                                  style: TextStyle(
                                    fontFamily: 'Inter',
                                    fontSize: contentWidth < 340 ? 34 : 39,
                                    fontWeight: FontWeight.w800,
                                    fontStyle: FontStyle.italic,
                                    height: 1.06,
                                    letterSpacing: -.8,
                                  ),
                                ),
                              ),
                            ),
                            Container(
                              key: const Key('welcome-title-accent'),
                              width: 72,
                              height: 3,
                              margin: const EdgeInsets.only(top: 5),
                              decoration: BoxDecoration(
                                gradient: const LinearGradient(
                                  colors: [
                                    Color(0xFF9CC42C),
                                    Color(0xFFFFDF35),
                                  ],
                                ),
                                borderRadius: BorderRadius.circular(3),
                              ),
                            ),
                            AnimatedBuilder(
                              animation: _intro,
                              builder: (context, child) => _SplashEntrance(
                                progress: _section(.46, .82),
                                slide: 14,
                                child: child!,
                              ),
                              child: const Text(
                                'Every journey brings something good.\n'
                                'Your next delivery starts here.',
                                maxLines: 2,
                                textAlign: TextAlign.center,
                                style: TextStyle(
                                  fontFamily: 'Inter',
                                  fontSize: 14.5,
                                  fontWeight: FontWeight.w600,
                                  color: C.inkSoft,
                                  height: 1.3,
                                ),
                              ),
                            ),
                            SizedBox(height: actionGap),
                            AnimatedBuilder(
                              animation: _intro,
                              builder: (context, child) => _SplashEntrance(
                                progress: _section(.58, .98),
                                slide: 20,
                                child: child!,
                              ),
                              child: SizedBox(
                                width: contentWidth,
                                child: Column(
                                  crossAxisAlignment:
                                      CrossAxisAlignment.stretch,
                                  children: [
                                    if (widget.loading)
                                      const SizedBox(
                                        height: 58,
                                        child: Center(
                                          child: CircularProgressIndicator(
                                            strokeWidth: 2.6,
                                            color: C.green,
                                          ),
                                        ),
                                      )
                                    else ...[
                                      if (widget.state?.offline == true &&
                                          widget.state?.cachedPartner !=
                                              null) ...[
                                        Container(
                                          key: const Key(
                                            'offline-profile-cache',
                                          ),
                                          width: contentWidth,
                                          padding: const EdgeInsets.symmetric(
                                            horizontal: 14,
                                            vertical: 11,
                                          ),
                                          margin: const EdgeInsets.only(
                                            bottom: 12,
                                          ),
                                          decoration: BoxDecoration(
                                            color: const Color(0xFFEAF4DE),
                                            borderRadius: BorderRadius.circular(
                                              14,
                                            ),
                                            border: Border.all(
                                              color: const Color(0xFFD7E7C8),
                                            ),
                                          ),
                                          child: Text(
                                            'Saved profile: ${widget.state!.cachedPartner!.fullName}. Reconnect to verify your session.',
                                            textAlign: TextAlign.center,
                                            style: const TextStyle(
                                              fontFamily: 'Inter',
                                              fontSize: 12,
                                              fontWeight: FontWeight.w600,
                                              color: C.inkSoft,
                                            ),
                                          ),
                                        ),
                                      ],
                                      _WelcomePressFeedback(
                                        key: const Key(
                                          'welcome-get-started-press',
                                        ),
                                        child: Btn(
                                          kind: BtnKind.yellow,
                                          w: contentWidth,
                                          h: 58,
                                          label: 'GET STARTED',
                                          icon: LucideIcons.arrowRight,
                                          iconAfter: true,
                                          onTap: widget.state == null
                                              ? null
                                              : openSignup,
                                        ),
                                      ),
                                      const SizedBox(height: 12),
                                      _WelcomePressFeedback(
                                        key: const Key('welcome-login-press'),
                                        child: Btn(
                                          kind: BtnKind.outline,
                                          w: contentWidth,
                                          h: 52,
                                          fs: 12,
                                          label: 'I ALREADY HAVE AN ACCOUNT',
                                          onTap: widget.state == null
                                              ? null
                                              : openLogin,
                                        ),
                                      ),
                                    ],
                                  ],
                                ),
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

class _WelcomeFooterPainter extends CustomPainter {
  const _WelcomeFooterPainter();

  @override
  void paint(Canvas canvas, Size size) {
    final firstWave = Path()
      ..moveTo(0, size.height * .48)
      ..quadraticBezierTo(
        size.width * .28,
        size.height * .08,
        size.width * .55,
        size.height * .45,
      )
      ..quadraticBezierTo(
        size.width * .82,
        size.height * .82,
        size.width,
        size.height * .32,
      )
      ..lineTo(size.width, size.height)
      ..lineTo(0, size.height)
      ..close();
    final secondWave = Path()
      ..moveTo(0, size.height * .7)
      ..quadraticBezierTo(
        size.width * .32,
        size.height * .34,
        size.width * .62,
        size.height * .68,
      )
      ..quadraticBezierTo(
        size.width * .86,
        size.height * .95,
        size.width,
        size.height * .62,
      )
      ..lineTo(size.width, size.height)
      ..lineTo(0, size.height)
      ..close();
    canvas
      ..drawPath(firstWave, Paint()..color = const Color(0x55CDE6B7))
      ..drawPath(secondWave, Paint()..color = const Color(0x44A9D38C));
  }

  @override
  bool shouldRepaint(covariant _WelcomeFooterPainter oldDelegate) => false;
}

class _SplashEntrance extends StatelessWidget {
  const _SplashEntrance({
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

class _WelcomePressFeedback extends StatefulWidget {
  const _WelcomePressFeedback({super.key, required this.child});

  final Widget child;

  @override
  State<_WelcomePressFeedback> createState() => _WelcomePressFeedbackState();
}

class _WelcomePressFeedbackState extends State<_WelcomePressFeedback> {
  bool _pressed = false;

  void _setPressed(bool value) {
    if (_pressed == value) return;
    setState(() => _pressed = value);
  }

  @override
  Widget build(BuildContext context) {
    final reduceMotion = MediaQuery.maybeDisableAnimationsOf(context) ?? false;
    return Listener(
      onPointerDown: (_) => _setPressed(true),
      onPointerUp: (_) => _setPressed(false),
      onPointerCancel: (_) => _setPressed(false),
      child: AnimatedScale(
        scale: _pressed ? .985 : 1,
        duration: reduceMotion
            ? Duration.zero
            : const Duration(milliseconds: 120),
        curve: Curves.easeOutCubic,
        child: widget.child,
      ),
    );
  }
}
