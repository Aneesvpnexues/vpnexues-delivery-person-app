import 'dart:async';
import 'dart:math' as math;
import 'dart:ui' show ImageFilter;

import 'package:flutter/material.dart';

import '../state/app_state.dart';
import '../ui/design.dart';
import 'home_shell.dart';
import 'login_screen.dart';
import 'signup_screen.dart';
import 'docs_screen.dart';
import 'personal_info_screen.dart';
import 'verification_dashboard_screen.dart';

class RootGate extends StatefulWidget {
  const RootGate({super.key, required this.state});

  final AppState state;

  @override
  State<RootGate> createState() => _RootGateState();
}

class _RootGateState extends State<RootGate> {
  @override
  void initState() {
    super.initState();
    // Save in the background. Never block the UI.
    unawaited(
      widget.state.api.markSplashSeen().catchError((Object error) {
        debugPrint('Unable to save splash preference: $error');
      }),
    );
  }

  @override
  Widget build(BuildContext context) {
    final state = widget.state;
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
                    const SizedBox(height: 8),
                    OutlinedButton.icon(
                      onPressed: () => Navigator.of(context).push(
                        MaterialPageRoute(
                          builder: (_) =>
                              VerificationDashboardScreen(state: state),
                        ),
                      ),
                      icon: const Icon(Icons.fact_check_outlined),
                      label: const Text('View verification status'),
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

class SplashScreen extends StatelessWidget {
  const SplashScreen({super.key, this.state, this.loading = false});

  final AppState? state;
  final bool loading;

  @override
  Widget build(BuildContext context) {
    void openSignup() {
      final current = state;
      if (current == null) return;
      Navigator.of(
        context,
      ).push(MaterialPageRoute(builder: (_) => SignupScreen(state: current)));
    }

    void openLogin() {
      final current = state;
      if (current == null) return;
      Navigator.of(context)
          .push(MaterialPageRoute(builder: (_) => LoginScreen(state: current)));
    }

    return Scaffold(
      backgroundColor: const Color(0xFFEAF3EB),
      body: DecoratedBox(
        decoration: const BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [Color(0xFFE4F1E8), Color(0xFFF6FAF6), Color(0xFFE6F2E8)],
            stops: [0, .52, 1],
          ),
        ),
        child: Stack(
          children: [
            const Positioned(
              top: -92,
              right: -86,
              child: _WelcomeGlow(size: 260, opacity: .34),
            ),
            const Positioned(
              left: -132,
              bottom: -112,
              child: _WelcomeGlow(size: 310, opacity: .3),
            ),
            SafeArea(
              child: LayoutBuilder(
                builder: (context, constraints) {
                  final horizontal = constraints.maxWidth < 360 ? 16.0 : 24.0;
                  final contentWidth = math.min(
                    constraints.maxWidth - horizontal * 2,
                    480.0,
                  );
                  final heroHeight = math.max(
                    170.0,
                    math.min(contentWidth * .9, constraints.maxHeight * .32),
                  );
                  final titleSize = contentWidth < 350 ? 32.0 : 38.0;

                  return SingleChildScrollView(
                    keyboardDismissBehavior:
                        ScrollViewKeyboardDismissBehavior.onDrag,
                    child: Center(
                      child: ConstrainedBox(
                        constraints: BoxConstraints(
                          maxWidth: 480,
                          minHeight: constraints.maxHeight,
                        ),
                        child: Padding(
                          padding: EdgeInsets.symmetric(
                            horizontal: horizontal,
                            vertical: 12,
                          ),
                          child: Column(
                            mainAxisAlignment: MainAxisAlignment.center,
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              const _WelcomeBrandHeader(),
                              SizedBox(
                                height: constraints.maxHeight < 680 ? 2 : 8,
                              ),
                              SizedBox(
                                key: const Key('welcome-hero-artwork'),
                                height: heroHeight,
                                child: Stack(
                                  alignment: Alignment.center,
                                  children: [
                                    Positioned.fill(
                                      child: DecoratedBox(
                                        decoration: BoxDecoration(
                                          shape: BoxShape.circle,
                                          gradient: RadialGradient(
                                            colors: [
                                              const Color(0xFFB9DCC2)
                                                  .withValues(alpha: .5),
                                              const Color(0xFFEAF3EB)
                                                  .withValues(alpha: 0),
                                            ],
                                          ),
                                        ),
                                      ),
                                    ),
                                    Image.asset(
                                      'assets/images/welcome_hero.png',
                                      key: const Key('welcome-hero-asset'),
                                      semanticLabel: 'Fresh fruits and vegetables in a green delivery basket',
                                      fit: BoxFit.contain,
                                      filterQuality: FilterQuality.medium,
                                    ),
                                  ],
                                ),
                              ),
                              ClipRRect(
                                borderRadius: BorderRadius.circular(30),
                                child: BackdropFilter(
                                  filter: ImageFilter.blur(
                                    sigmaX: 12,
                                    sigmaY: 12,
                                  ),
                                  child: Container(
                                    width: contentWidth,
                                    padding: const EdgeInsets.fromLTRB(
                                      22,
                                      18,
                                      22,
                                      16,
                                    ),
                                    decoration: BoxDecoration(
                                      gradient: LinearGradient(
                                        begin: Alignment.topLeft,
                                        end: Alignment.bottomRight,
                                        colors: [
                                          Colors.white.withValues(alpha: .78),
                                          const Color(0xFFF8FCF8)
                                              .withValues(alpha: .68),
                                        ],
                                      ),
                                      borderRadius: BorderRadius.circular(30),
                                      border: Border.all(
                                        color: Colors.white.withValues(
                                          alpha: .9,
                                        ),
                                        width: 1.2,
                                      ),
                                      boxShadow: const [
                                        BoxShadow(
                                          color: Color(0x1E175B39),
                                          blurRadius: 30,
                                          offset: Offset(0, 14),
                                        ),
                                      ],
                                    ),
                                    child: Column(
                                      mainAxisSize: MainAxisSize.min,
                                      children: [
                                        Text.rich(
                                          TextSpan(
                                            children: [
                                              TextSpan(
                                                text: 'Fresh deliveries,\n',
                                                style: TextStyle(
                                                  color: const Color(
                                                    0xFF095239,
                                                  ),
                                                  fontSize: titleSize,
                                                  fontWeight: FontWeight.w800,
                                                  height: 1.02,
                                                  letterSpacing: -1.2,
                                                ),
                                              ),
                                              TextSpan(
                                                text: 'made easy',
                                                style: TextStyle(
                                                  color: const Color(
                                                    0xFF5F951F,
                                                  ),
                                                  fontSize: titleSize + 2,
                                                  fontWeight: FontWeight.w800,
                                                  height: 1.02,
                                                  letterSpacing: -1.2,
                                                ),
                                              ),
                                            ],
                                          ),
                                          key: const Key('welcome-headline'),
                                          textAlign: TextAlign.center,
                                        ),
                                        const SizedBox(height: 16),
                                        const _WelcomeDivider(),
                                        const SizedBox(height: 14),
                                        const Text(
                                          'Deliver farm-fresh fruits and vegetables to every doorstep with speed, care, and confidence.',
                                          textAlign: TextAlign.center,
                                          style: TextStyle(
                                            color: Color(0xFF3E6556),
                                            fontSize: 15,
                                            height: 1.42,
                                            fontWeight: FontWeight.w500,
                                          ),
                                        ),
                                        const SizedBox(height: 22),
                                        if (state?.offline == true &&
                                            state?.cachedPartner != null)
                                          Container(
                                            key: const Key(
                                              'offline-profile-cache',
                                            ),
                                            width: double.infinity,
                                            margin: const EdgeInsets.only(
                                              bottom: 12,
                                            ),
                                            padding: const EdgeInsets.all(12),
                                            decoration: BoxDecoration(
                                              color: const Color(0xFFEAF4DE),
                                              borderRadius:
                                                  BorderRadius.circular(14),
                                              border: Border.all(
                                                color: const Color(0xFFD7E7C8),
                                              ),
                                            ),
                                            child: Text(
                                              'Saved profile: ${state!.cachedPartner!.fullName}. Reconnect to verify your session.',
                                              textAlign: TextAlign.center,
                                              style: const TextStyle(
                                                color: Color(0xFF3E6556),
                                                fontSize: 12,
                                                fontWeight: FontWeight.w600,
                                              ),
                                            ),
                                          ),
                                        if (loading)
                                          const SizedBox(
                                            height: 58,
                                            child: Center(
                                              child: CircularProgressIndicator(
                                                strokeWidth: 2.6,
                                                color: Color(0xFF095239),
                                              ),
                                            ),
                                          )
                                        else
                                          SizedBox(
                                            width: double.infinity,
                                            height: 58,
                                            child: DecoratedBox(
                                              decoration: BoxDecoration(
                                                gradient: const LinearGradient(
                                                  begin: Alignment.topLeft,
                                                  end: Alignment.bottomRight,
                                                  colors: [
                                                    Color(0xFF247947),
                                                    Color(0xFF095239),
                                                  ],
                                                ),
                                                borderRadius:
                                                    BorderRadius.circular(32),
                                                border: Border.all(
                                                  color: const Color(
                                                    0xFF5C9C68,
                                                  ),
                                                  width: 1,
                                                ),
                                                boxShadow: const [
                                                  BoxShadow(
                                                    color: Color(0x33247947),
                                                    blurRadius: 18,
                                                    offset: Offset(0, 8),
                                                  ),
                                                ],
                                              ),
                                              child: ElevatedButton(
                                                key: const Key(
                                                  'welcome-get-started',
                                                ),
                                                onPressed: state == null
                                                    ? null
                                                    : openSignup,
                                                style: ElevatedButton.styleFrom(
                                                  backgroundColor:
                                                      Colors.transparent,
                                                  foregroundColor: Colors.white,
                                                  disabledBackgroundColor:
                                                      Colors.transparent,
                                                  shadowColor:
                                                      Colors.transparent,
                                                  padding: EdgeInsets.zero,
                                                  minimumSize: const Size(
                                                    48,
                                                    48,
                                                  ),
                                                  shape: const StadiumBorder(),
                                                  textStyle: const TextStyle(
                                                    fontSize: 18,
                                                    fontWeight: FontWeight.w700,
                                                  ),
                                                ),
                                                child: const Row(
                                                  mainAxisAlignment:
                                                      MainAxisAlignment.center,
                                                  children: [
                                                    Flexible(
                                                      child: Text(
                                                        'Get Started',
                                                        maxLines: 1,
                                                        overflow: TextOverflow
                                                            .ellipsis,
                                                        textAlign:
                                                            TextAlign.center,
                                                      ),
                                                    ),
                                                    SizedBox(width: 12),
                                                    Icon(
                                                      Icons
                                                          .arrow_forward_rounded,
                                                      size: 22,
                                                    ),
                                                  ],
                                                ),
                                              ),
                                            ),
                                          ),
                                        if (!loading) ...[
                                          const SizedBox(height: 10),
                                          Wrap(
                                            alignment: WrapAlignment.center,
                                            crossAxisAlignment:
                                                WrapCrossAlignment.center,
                                            children: [
                                              const Text(
                                                'Already a partner?',
                                                style: TextStyle(
                                                  color: Color(0xFF245744),
                                                  fontSize: 14,
                                                  fontWeight: FontWeight.w600,
                                                ),
                                              ),
                                              TextButton(
                                                key: const Key(
                                                  'welcome-sign-in',
                                                ),
                                                onPressed: state == null
                                                    ? null
                                                    : openLogin,
                                                style: TextButton.styleFrom(
                                                  foregroundColor: const Color(
                                                    0xFF4C941F,
                                                  ),
                                                  minimumSize: const Size(
                                                    48,
                                                    48,
                                                  ),
                                                  padding:
                                                      const EdgeInsets.symmetric(
                                                        horizontal: 8,
                                                      ),
                                                  textStyle: const TextStyle(
                                                    fontSize: 14,
                                                    fontWeight: FontWeight.w700,
                                                    decoration: TextDecoration
                                                        .underline,
                                                  ),
                                                ),
                                                child: const Text('Sign in'),
                                              ),
                                            ],
                                          ),
                                        ],
                                      ],
                                    ),
                                  ),
                                ),
                              ),
                              const SizedBox(height: 18),
                            ],
                          ),
                        ),
                      ),
                    ),
                  );
                },
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _WelcomeBrandHeader extends StatelessWidget {
  const _WelcomeBrandHeader();

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        const Logo(key: Key('welcome-logo'), s: 54),
        Container(
          height: 42,
          width: 1,
          margin: const EdgeInsets.symmetric(horizontal: 14),
          color: const Color(0xFF83A28E),
        ),
        const Flexible(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              FittedBox(
                fit: BoxFit.scaleDown,
                alignment: Alignment.centerLeft,
                child: Text(
                  'VP NEXUES',
                  style: TextStyle(
                    color: Color(0xFF095239),
                    fontSize: 24,
                    fontWeight: FontWeight.w800,
                    letterSpacing: .2,
                    height: 1.05,
                  ),
                ),
              ),
              SizedBox(height: 4),
              Text(
                'DELIVERY PARTNER',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  color: Color(0xFF587969),
                  fontSize: 11,
                  letterSpacing: 2.2,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class _WelcomeDivider extends StatelessWidget {
  const _WelcomeDivider();

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        const Expanded(child: Divider(color: Color(0xFF9BB8A2), height: 1)),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 12),
          child: Icon(
            Icons.eco_rounded,
            color: const Color(0xFF62A52B),
            size: 24,
            semanticLabel: 'Fresh produce',
          ),
        ),
        const Expanded(child: Divider(color: Color(0xFF9BB8A2), height: 1)),
      ],
    );
  }
}

class _WelcomeGlow extends StatelessWidget {
  const _WelcomeGlow({required this.size, required this.opacity});

  final double size;
  final double opacity;

  @override
  Widget build(BuildContext context) {
    return IgnorePointer(
      child: Container(
        width: size,
        height: size,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          color: const Color(0xFFA9D67C).withValues(alpha: opacity),
          boxShadow: [
            BoxShadow(
              color: const Color(0xFF8BCB74).withValues(alpha: opacity * .5),
              blurRadius: 60,
              spreadRadius: 18,
            ),
          ],
        ),
      ),
    );
  }
}
