import 'dart:math' as math;

import 'package:flutter/material.dart' hide Text;
import 'package:flutter_svg/flutter_svg.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../l10n/generated/app_localizations.dart';
import '../i18n/tr_text.dart';

const double kDesignW = 412;
const double kDesignH = 915;
const double kBottomSlack = 30;
const double kMinCanvasH = 905;

/// Localized strings with an English fallback so isolated screens/widgets
/// still render when a host app omits [AppLocalizations.delegate].
AppLocalizations l10nOf(BuildContext context) {
  return Localizations.of<AppLocalizations>(context, AppLocalizations) ??
      lookupAppLocalizations(const Locale('en'));
}

class C {
  static const bg = Color(0xFFF7F8F1);
  static const ink = Color(0xFF173E30);
  static const green = Color(0xFF095334);
  static const accent = Color(0xFF247947);
  static const muted = Color(0xFF5E6B62);
  static const line = Color(0xFFDFE5DD);
  static const tint5 = Color(0xFFEDF0EA);
  static const surface = Colors.white;
  static const yellow = Color(0xFFF8D92F);
  static const lime = Color(0xFF9CC42C);
  static const danger = Color(0xFFC92526);
  static const inkSoft = Color(0xFF47594F);
}

const pillOk = (bg: Color(0xFFDDF2E4), fg: C.green);
const pillWarn = (bg: Color(0xFFFFF1CB), fg: Color(0xFF825605));
const pillBad = (bg: Color(0xFFFDE0DD), fg: Color(0xFFB3261E));
const pillInfo = (bg: Color(0xFFE5F3F8), fg: Color(0xFF145B73));

const kGrad = LinearGradient(
  begin: Alignment.topLeft,
  end: Alignment.bottomRight,
  colors: [Color(0xFF247947), Color(0xFF9CC42C)],
);

const kDarkGreenGrad = LinearGradient(
  colors: [Color(0xFF064E32), Color(0xFF0B6B43)],
  begin: Alignment.topLeft,
  end: Alignment.bottomRight,
);

List<BoxShadow> sh(double y, double blur, double opacity, [double x = 0]) => [
  BoxShadow(
    color: C.green.withValues(alpha: opacity),
    offset: Offset(x, y),
    blurRadius: blur,
  ),
];

/// 412x915 design canvas, uniformly scaled and centred like the original Phone.tsx.
class DesignCanvas extends StatelessWidget {
  const DesignCanvas({
    super.key,
    required this.child,
    this.background,
    this.bottomNav,
  });

  final Widget child;
  final Color? background;
  final Widget? bottomNav;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, c) {
        if (c.maxWidth <= 0 || c.maxHeight <= 0) return const SizedBox.shrink();
        final desk = c.maxWidth > 600;
        // Keep the canvas above the Android navigation bar / gesture area.
        // viewPadding does not change when the keyboard opens.
        final systemBottom = MediaQuery.viewPaddingOf(context).bottom;
        final usableHeight = math.max(0.0, c.maxHeight - systemBottom);
        final mediaHeight = MediaQuery.sizeOf(context).height;
        final screenH = math.max(
          0.0,
          (mediaHeight > 0 ? mediaHeight : c.maxHeight) - systemBottom,
        );
        final s = desk
            ? math.min(1.0, math.min(c.maxWidth / kDesignW, usableHeight / kDesignH))
            : math.min(c.maxWidth / kDesignW, screenH / kMinCanvasH);
        if (!s.isFinite || s <= 0) return const SizedBox.shrink();
        final w = kDesignW * s;
        final h = usableHeight;
        final canvasHeight = h / s;
        final left = (c.maxWidth - w) / 2;
        final bg = background ?? Theme.of(context).scaffoldBackgroundColor;
        return ColoredBox(
          color: desk ? Theme.of(context).colorScheme.surfaceContainer : bg,
          child: Stack(
            children: [
              Positioned(
                left: left,
                top: 0,
                width: w,
                height: h,
                child: FittedBox(
                  fit: BoxFit.fill,
                  alignment: Alignment.topLeft,
                  child: SizedBox(
                    width: kDesignW,
                    height: canvasHeight,
                    // Every screen sits inside a Scaffold so that toasts
                    // (ScaffoldMessenger), Material-dependent widgets and
                    // keyboard presentation always have a host.
                    // The inset is already reserved above, so children
                    // must not add it a second time.
                    child: MediaQuery.removePadding(
                      context: context,
                      removeBottom: true,
                      child: Scaffold(
                        backgroundColor: bg,
                        resizeToAvoidBottomInset: false,
                        body: SizedBox.expand(
                          child: ColoredBox(color: bg, child: child),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
              ?bottomNav,
            ],
          ),
        );
      },
    );
  }
}

class KeyboardAwareScrollView extends StatefulWidget {
  const KeyboardAwareScrollView({super.key, required this.child});

  final Widget child;

  @override
  State<KeyboardAwareScrollView> createState() =>
      _KeyboardAwareScrollViewState();
}

class _KeyboardAwareScrollViewState extends State<KeyboardAwareScrollView> {
  final ScrollController _scrollController = ScrollController();
  final GlobalKey _viewportKey = GlobalKey();
  double _lastBottomInset = 0;

  @override
  void dispose() {
    _scrollController.dispose();
    super.dispose();
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final bottomInset = MediaQuery.viewInsetsOf(context).bottom;
    if (bottomInset > _lastBottomInset && bottomInset > 0) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted || MediaQuery.viewInsetsOf(context).bottom <= 0) return;
        final focusedContext = FocusManager.instance.primaryFocus?.context;
        final focusedRenderBox =
            focusedContext?.findRenderObject() as RenderBox?;
        final viewportRenderBox =
            _viewportKey.currentContext?.findRenderObject() as RenderBox?;
        final position = _scrollController.hasClients
            ? _scrollController.position
            : null;
        if (focusedRenderBox == null ||
            viewportRenderBox == null ||
            position == null) {
          return;
        }
        final focusedRect =
            focusedRenderBox.localToGlobal(Offset.zero) & focusedRenderBox.size;
        final viewportBottom =
            viewportRenderBox.localToGlobal(Offset.zero).dy +
            position.viewportDimension -
            MediaQuery.viewInsetsOf(context).bottom;
        final scrollDelta = focusedRect.bottom - viewportBottom + 16;
        if (scrollDelta > 0) {
          _scrollController.animateTo(
            (_scrollController.offset + scrollDelta).clamp(
              0.0,
              position.maxScrollExtent,
            ),
            duration: const Duration(milliseconds: 180),
            curve: Curves.easeOut,
          );
        }
      });
    }
    _lastBottomInset = bottomInset;
  }

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        if (!constraints.hasBoundedHeight) return widget.child;
        final height = constraints.maxHeight;
        final bottomInset = MediaQuery.viewInsetsOf(context).bottom;
        return SizedBox(
          height: height,
          child: SingleChildScrollView(
            key: _viewportKey,
            controller: _scrollController,
            child: Padding(
              padding: EdgeInsets.only(bottom: bottomInset),
              child: SizedBox(height: height, child: widget.child),
            ),
          ),
        );
      },
    );
  }
}

class DBox extends StatelessWidget {
  const DBox({
    super.key,
    required this.x,
    required this.y,
    required this.w,
    required this.h,
    this.r = 0,
    this.bg,
    this.gradient,
    this.border,
    this.shadow,
    this.onTap,
    this.child,
  });

  final double x;
  final double y;
  final double w;
  final double h;
  final double r;
  final Color? bg;
  final Gradient? gradient;
  final BoxBorder? border;
  final List<BoxShadow>? shadow;
  final VoidCallback? onTap;
  final Widget? child;

  @override
  Widget build(BuildContext context) {
    final box = Container(
      width: w,
      height: h,
      decoration: BoxDecoration(
        color: bg,
        gradient: gradient,
        borderRadius: BorderRadius.circular(r),
        border: border,
        boxShadow: shadow,
      ),
      child: child,
    );
    return Positioned(
      left: x,
      top: y,
      width: w,
      height: h,
      child: onTap == null
          ? box
          : GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTap: onTap,
              child: box,
            ),
    );
  }
}

class DTxt extends StatelessWidget {
  const DTxt(
    this.text, {
    super.key,
    required this.x,
    required this.y,
    this.w = 372,
    this.s = 13,
    this.wt = FontWeight.w400,
    this.c,
    this.lh,
    this.align = TextAlign.left,
    this.ls,
    this.onTap,
    this.maxLines,
    this.overflow,
  });

  final String text;
  final double x;
  final double y;
  final double w;
  final double s;
  final FontWeight wt;
  final Color? c;
  final double? lh;
  final TextAlign align;
  final double? ls;
  final VoidCallback? onTap;
  final int? maxLines;
  final TextOverflow? overflow;

  @override
  Widget build(BuildContext context) {
    return Positioned(
      left: x,
      top: y,
      width: w,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: onTap,
        child: Text(
          text,
          textAlign: align,
          maxLines: maxLines,
          overflow:
              overflow ?? (maxLines != null ? TextOverflow.ellipsis : null),
          style: TextStyle(
            fontFamily: 'Inter',
            fontSize: s,
            fontWeight: wt,
            color: c ?? Theme.of(context).colorScheme.onSurface,
            height: lh == null ? 1.35 : lh! / s,
            letterSpacing: ls,
          ),
        ),
      ),
    );
  }
}

class DImg extends StatelessWidget {
  const DImg(
    this.asset, {
    super.key,
    this.x,
    this.right,
    required this.y,
    required this.w,
    required this.h,
    this.fit = BoxFit.fill,
    this.opacity = 1,
  });

  final String asset;
  final double? x;
  final double? right;
  final double y;
  final double w;
  final double h;
  final BoxFit fit;
  final double opacity;

  @override
  Widget build(BuildContext context) {
    return Positioned(
      left: x,
      right: right,
      top: y,
      width: w,
      height: h,
      child: Opacity(
        opacity: opacity,
        child: Image.asset(asset, fit: fit, gaplessPlayback: true),
      ),
    );
  }
}

class DSvg extends StatelessWidget {
  const DSvg(
    this.asset, {
    super.key,
    required this.x,
    required this.y,
    required this.w,
    required this.h,
    this.opacity = 1,
    this.fit = BoxFit.fill,
  });

  final String asset;
  final double x;
  final double y;
  final double w;
  final double h;
  final double opacity;
  final BoxFit fit;

  @override
  Widget build(BuildContext context) {
    return Positioned(
      left: x,
      top: y,
      width: w,
      height: h,
      child: Opacity(
        opacity: opacity,
        child: SvgPicture.asset(asset, fit: fit),
      ),
    );
  }
}

class DIcon extends StatelessWidget {
  const DIcon(
    this.icon, {
    super.key,
    this.x,
    this.y,
    this.s = 20,
    this.c = C.green,
    this.sw = 1.7,
  });

  final IconData icon;
  final double? x;
  final double? y;
  final double s;
  final Color c;
  final double sw;

  @override
  Widget build(BuildContext context) {
    final ic = Icon(icon, size: s, color: c);
    if (x == null) return ic;
    return Positioned(left: x, top: y ?? 0, child: ic);
  }
}

class Logo extends StatelessWidget {
  const Logo({super.key, this.x, this.y, required this.s});

  final double? x;
  final double? y;
  final double s;

  @override
  Widget build(BuildContext context) {
    final body = SizedBox(
      width: s,
      height: s,
      child: Image.asset(
        'assets/vpnexues_official_logo.png',
        fit: BoxFit.contain,
        gaplessPlayback: true,
        filterQuality: FilterQuality.high,
      ),
    );
    if (x == null || y == null) return body;
    return Positioned(left: x, top: y, width: s, height: s, child: body);
  }
}

class Backdrop extends StatelessWidget {
  const Backdrop({
    super.key,
    this.outlines = const [],
    this.showLeaf = true,
    this.leafX = 326,
    this.leafRight,
    this.leafY = 0,
  });

  final List<Rect> outlines;
  final bool showLeaf;
  final double? leafX;
  final double? leafRight;
  final double leafY;

  @override
  Widget build(BuildContext context) {
    return Stack(
      children: [
        const DSvg('assets/glow-top.svg', x: 190, y: -150, w: 370, h: 370),
        const DSvg('assets/glow-soft.svg', x: -150, y: 250, w: 330, h: 330),
        if (showLeaf)
          DImg(
            'assets/art/leaves.png',
            x: leafRight == null ? leafX : null,
            right: leafRight,
            y: leafY,
            w: 86,
            h: 86,
          ),
        for (final o in outlines)
          DSvg('assets/ui/outline.svg', x: o.left, y: o.top, w: 178, h: 136),
      ],
    );
  }
}

class CornerLeaves extends StatelessWidget {
  const CornerLeaves({super.key});

  @override
  Widget build(BuildContext context) =>
      const DImg('assets/art/leaves.png', x: 326, y: 0, w: 86, h: 86);
}

class BackBar extends StatelessWidget {
  const BackBar({
    super.key,
    this.title,
    this.onBack,
    this.right,
    this.step,
    this.totalSteps = 5,
  });

  final String? title;
  final VoidCallback? onBack;
  final Widget? right;
  final int? step;
  final int totalSteps;

  @override
  Widget build(BuildContext context) {
    // Tolerate contexts without an AppLocalizations ancestor (e.g. standalone
    // widgets/tests); fall back to a plain "Step X of 5" label.
    final AppLocalizations? l = Localizations.of<AppLocalizations>(
      context,
      AppLocalizations,
    );
    return Stack(
      children: [
        Positioned(
          left: 20,
          top: 41,
          width: 48,
          height: 48,
          child: GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTap: onBack ?? () => Navigator.of(context).maybePop(),
            child: Stack(
              children: const [
                DSvg('assets/ui/back-button.svg', x: -12, y: -8, w: 72, h: 72),
                DSvg('assets/ui/back-icon.svg', x: 15, y: 14, w: 20, h: 20),
              ],
            ),
          ),
        ),
        if (title != null)
          DTxt(
            title!,
            x: 80,
            y: 51,
            w: 246,
            s: 20,
            wt: FontWeight.w700,
            lh: 28,
          ),
        if (step != null)
          DTxt(
            totalSteps == 5
                ? (l?.stepOf5(step!) ?? 'Step ${step!} of 5')
                : 'Step $step of $totalSteps',
            x: 325,
            y: 57,
            w: 68,
            s: 11,
            wt: FontWeight.w700,
            lh: 15.4,
            c: C.muted,
            align: TextAlign.right,
          ),
        ?right,
      ],
    );
  }
}

class RoundBtn extends StatelessWidget {
  const RoundBtn({
    super.key,
    required this.icon,
    this.x = 344,
    this.y = 40,
    this.dot = false,
    this.onTap,
  });

  final IconData icon;
  final double x;
  final double y;
  final bool dot;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    return DBox(
      x: x,
      y: y,
      w: 48,
      h: 48,
      r: 24,
      bg: Theme.of(context).colorScheme.surface,
      shadow: sh(4, 12, .05),
      onTap: onTap,
      child: Stack(
        children: [
          Positioned(
            left: 14,
            top: 14,
            child: Icon(
              icon,
              size: 20,
              color: Theme.of(context).colorScheme.primary,
            ),
          ),
          if (dot)
            Positioned(
              left: 29,
              top: 21,
              child: Container(
                width: 5,
                height: 5,
                decoration: const BoxDecoration(
                  color: Color(0xFFE5484D),
                  shape: BoxShape.circle,
                ),
              ),
            ),
        ],
      ),
    );
  }
}

class Pill extends StatelessWidget {
  const Pill({
    super.key,
    this.x,
    this.y,
    this.w,
    required this.label,
    this.bg = C.green,
    this.fg = const Color(0xFFD6EE75),
    this.dot,
  });

  final double? x;
  final double? y;
  final double? w;
  final String label;
  final Color bg;
  final Color fg;
  final Color? dot;

  @override
  Widget build(BuildContext context) {
    final body = Container(
      width: w,
      height: 24,
      padding: const EdgeInsets.symmetric(horizontal: 11),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(12),
      ),
      child: Row(
        mainAxisSize: w == null ? MainAxisSize.min : MainAxisSize.max,
        mainAxisAlignment: w == null
            ? MainAxisAlignment.start
            : MainAxisAlignment.center,
        children: [
          Container(
            width: 7,
            height: 7,
            decoration: BoxDecoration(color: dot ?? fg, shape: BoxShape.circle),
          ),
          const SizedBox(width: 6),
          Flexible(
            child: Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontFamily: 'Inter',
                fontSize: 11,
                fontWeight: FontWeight.w700,
                color: fg,
                height: 15.4 / 11,
              ),
            ),
          ),
        ],
      ),
    );
    if (x == null) return body;
    return Positioned(left: x, top: y ?? 0, child: body);
  }
}

class Tile extends StatelessWidget {
  const Tile({
    super.key,
    this.x,
    this.y,
    this.s = 36,
    this.bg = const Color(0xFFEEF5DB),
    required this.icon,
    this.c,
    this.r = 14,
    this.isize = 21,
  });

  final double? x;
  final double? y;
  final double s;
  final Color bg;
  final IconData icon;
  final Color? c;
  final double r;
  final double isize;

  @override
  Widget build(BuildContext context) {
    final body = SizedBox(
      width: s,
      height: s,
      child: Center(
        child: Icon(icon, size: isize, color: c ?? C.green),
      ),
    );
    if (x == null) return body;
    return Positioned(left: x, top: y ?? 0, child: body);
  }
}

class ToggleSwitch extends StatefulWidget {
  const ToggleSwitch({
    super.key,
    this.x,
    this.y,
    required this.on,
    required this.onChanged,
    this.onColor = C.accent,
    this.semanticLabel,
  });

  final double? x;
  final double? y;
  final bool on;
  final ValueChanged<bool> onChanged;
  final Color onColor;
  final String? semanticLabel;

  @override
  State<ToggleSwitch> createState() => _ToggleSwitchState();
}

class _ToggleSwitchState extends State<ToggleSwitch> {
  bool _pressed = false;

  @override
  Widget build(BuildContext context) {
    final on = widget.on;
    final onColor = widget.onColor;
    final body = GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTapDown: (_) => setState(() => _pressed = true),
      onTapUp: (_) => setState(() => _pressed = false),
      onTapCancel: () => setState(() => _pressed = false),
      onTap: () => widget.onChanged(!on),
      child: AnimatedScale(
        scale: _pressed ? 0.93 : 1.0,
        duration: const Duration(milliseconds: 110),
        curve: Curves.easeOutCubic,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 240),
          curve: Curves.easeOutCubic,
          width: 50,
          height: 30,
          decoration: BoxDecoration(
            gradient: on
                ? LinearGradient(
                    begin: Alignment.centerLeft,
                    end: Alignment.centerRight,
                    colors: [onColor, Color.lerp(onColor, C.lime, 0.35)!],
                  )
                : const LinearGradient(
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                    colors: [Color(0xFFD5DDD7), Color(0xFFC6D0C8)],
                  ),
            borderRadius: BorderRadius.circular(15),
            border: Border.all(
              color: on ? onColor.withValues(alpha: 0.45) : const Color(0xFFB9C4BC),
              width: 1,
            ),
            boxShadow: on
                ? [
                    BoxShadow(
                      color: onColor.withValues(alpha: 0.28),
                      offset: const Offset(0, 3),
                      blurRadius: 8,
                    ),
                  ]
                : null,
          ),
          child: AnimatedAlign(
            duration: const Duration(milliseconds: 260),
            curve: Curves.easeOutBack,
            alignment: on ? Alignment.centerRight : Alignment.centerLeft,
            child: Container(
              margin: const EdgeInsets.all(2.5),
              width: 23,
              height: 23,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                color: Colors.white,
                shape: BoxShape.circle,
                boxShadow: [
                  BoxShadow(
                    color: Colors.black.withValues(alpha: 0.16),
                    offset: const Offset(0, 2),
                    blurRadius: 4,
                  ),
                ],
              ),
              child: AnimatedContainer(
                duration: const Duration(milliseconds: 220),
                width: 6,
                height: 6,
                decoration: BoxDecoration(
                  color: on ? onColor : const Color(0xFFAEB9B1),
                  shape: BoxShape.circle,
                ),
              ),
            ),
          ),
        ),
      ),
    );
    final accessibleBody = widget.semanticLabel == null
        ? body
        : Semantics(
            label: widget.semanticLabel,
            button: true,
            toggled: on,
            onTap: () => widget.onChanged(!on),
            child: ExcludeSemantics(child: body),
          );
    if (widget.x == null) return accessibleBody;
    return Positioned(
      left: widget.x,
      top: widget.y ?? 0,
      child: accessibleBody,
    );
  }
}

class PrimaryButton extends StatelessWidget {
  const PrimaryButton({
    super.key,
    this.x = 20,
    required this.y,
    this.w = 372,
    required this.label,
    this.onTap,
    this.bg = C.green,
    this.color = Colors.white,
    this.height = 56,
  });

  final double x;
  final double y;
  final double w;
  final String label;
  final VoidCallback? onTap;
  final Color bg;
  final Color color;
  final double height;

  @override
  Widget build(BuildContext context) {
    return Positioned(
      left: x,
      top: y,
      width: w,
      height: height,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: onTap,
        child: Container(
          decoration: BoxDecoration(
            color: bg,
            borderRadius: BorderRadius.circular(height / 2),
            boxShadow: sh(10, 18, .18),
          ),
          alignment: Alignment.center,
          child: Text(
            label,
            style: TextStyle(
              fontFamily: 'Inter',
              fontSize: 14,
              fontWeight: FontWeight.w700,
              color: color,
              letterSpacing: .2,
            ),
          ),
        ),
      ),
    );
  }
}

class OutlineButton extends StatelessWidget {
  const OutlineButton({
    super.key,
    required this.y,
    required this.label,
    this.onTap,
  });

  final double y;
  final String label;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    return Positioned(
      left: 20,
      top: y,
      width: 372,
      height: 56,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: onTap,
        child: Container(
          decoration: BoxDecoration(
            color: Theme.of(context).colorScheme.surface,
            borderRadius: BorderRadius.circular(28),
            border: Border.all(
              color: Theme.of(context).colorScheme.primary,
              width: 2,
            ),
          ),
          alignment: Alignment.center,
          child: Text(
            label,
            style: TextStyle(
              fontFamily: 'Inter',
              fontSize: 14,
              fontWeight: FontWeight.w700,
              color: Theme.of(context).colorScheme.primary,
            ),
          ),
        ),
      ),
    );
  }
}

enum BtnKind { primary, outline, yellow, muted, danger }

class Btn extends StatelessWidget {
  const Btn({
    super.key,
    this.x = 20,
    this.y,
    this.w = 372,
    this.h = 56,
    required this.label,
    this.onTap,
    this.kind = BtnKind.primary,
    this.fs = 14,
    this.icon,
    this.iconAfter = false,
  });

  final double x;
  final double? y;
  final double w;
  final double h;
  final String label;
  final VoidCallback? onTap;
  final BtnKind kind;
  final double fs;
  final IconData? icon;
  final bool iconAfter;

  @override
  Widget build(BuildContext context) {
    final (bg, fg, border, shadow) = switch (kind) {
      BtnKind.primary => (C.green, Colors.white, null, sh(10, 18, .18)),
      BtnKind.outline => (
        Colors.white,
        C.green,
        Border.all(color: C.green, width: 2),
        null,
      ),
      BtnKind.yellow => (C.yellow, C.green, null, sh(10, 18, .18)),
      BtnKind.muted => (
        const Color(0xFFE3EBDE),
        const Color(0xFF405947),
        null,
        null,
      ),
      BtnKind.danger => (C.danger, Colors.white, null, sh(10, 18, .2)),
    };
    final body = GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: onTap,
      child: Container(
        width: w,
        height: h,
        decoration: BoxDecoration(
          color: bg,
          borderRadius: BorderRadius.circular(h / 2),
          border: border,
          boxShadow: shadow,
        ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            if (icon != null && !iconAfter) ...[
              Icon(icon, size: 16, color: fg),
              const SizedBox(width: 8),
            ],
            Flexible(
              child: Text(
                label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontFamily: 'Inter',
                  fontSize: fs,
                  fontWeight: FontWeight.w700,
                  color: fg,
                ),
              ),
            ),
            if (icon != null && iconAfter) ...[const SizedBox(width: 8), Icon(icon, size: 16, color: fg)],
          ],
        ),
      ),
    );
    if (y == null) return body;
    return Positioned(left: x, top: y!, child: body);
  }
}

class Field extends StatelessWidget {
  const Field({
    super.key,
    this.x = 20,
    this.y,
    this.w = 372,
    this.label,
    this.controller,
    this.icon,
    this.placeholder,
    this.obscure = false,
    this.keyboard,
    this.suffix,
    this.ok = false,
    this.h = 55,
    this.readOnly = false,
    this.onTap,
  });

  final double x;
  final double? y;
  final double w;
  final String? label;
  final TextEditingController? controller;
  final IconData? icon;
  final String? placeholder;
  final bool obscure;
  final TextInputType? keyboard;
  final Widget? suffix;
  final bool ok;
  final double h;
  final bool readOnly;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final field = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        if (label != null) ...[
          Text(
            label!,
            style: TextStyle(
              fontFamily: 'Inter',
              fontSize: 13,
              fontWeight: FontWeight.w600,
              color: Theme.of(context).colorScheme.onSurface,
              height: 18.2 / 13,
            ),
          ),
          const SizedBox(height: 8),
        ],
        Container(
          height: h,
          padding: const EdgeInsets.symmetric(horizontal: 17),
          decoration: BoxDecoration(
            color: Theme.of(context).colorScheme.surface,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(
              color: ok
                  ? const Color(0xFF81C895)
                  : Theme.of(context).dividerColor,
            ),
          ),
          child: Row(
            children: [
              if (icon != null) ...[
                Icon(
                  icon,
                  size: 18,
                  color: Theme.of(context).colorScheme.onSurfaceVariant,
                ),
                const SizedBox(width: 11),
              ],
              Expanded(
                child: TextField(
                  controller: controller,
                  readOnly: readOnly,
                  onTap: onTap,
                  obscureText: obscure,
                  keyboardType: keyboard,
                  cursorColor: Theme.of(context).colorScheme.primary,
                  style: TextStyle(
                    fontFamily: 'Inter',
                    fontSize: 16,
                    fontWeight: FontWeight.w600,
                    color: Theme.of(context).colorScheme.onSurface,
                  ),
                  decoration: InputDecoration(
                    isDense: true,
                    filled: false,
                    border: InputBorder.none,
                    enabledBorder: InputBorder.none,
                    focusedBorder: InputBorder.none,
                    disabledBorder: InputBorder.none,
                    errorBorder: InputBorder.none,
                    focusedErrorBorder: InputBorder.none,
                    hintText: placeholder == null
                        ? null
                        : tr(context, placeholder!),
                    hintStyle: const TextStyle(
                      fontFamily: 'Inter',
                      fontSize: 16,
                      fontWeight: FontWeight.w500,
                      color: Color(0xFF9AA69E),
                    ),
                    contentPadding: EdgeInsets.zero,
                  ),
                ),
              ),
              ?suffix,
            ],
          ),
        ),
      ],
    );
    if (y == null) return field;
    return Positioned(left: x, top: y!, width: w, child: field);
  }
}

class BottomNav extends StatelessWidget {
  const BottomNav({super.key, required this.active, required this.onTap});

  final String active;
  final ValueChanged<String> onTap;

  static const tabs = [
    ('home', 'Home', LucideIcons.home),
    ('orders', 'Orders', LucideIcons.package),
    ('earnings', 'Earnings', LucideIcons.wallet),
    ('profile', 'Profile', LucideIcons.user),
  ];

  static String _label(AppLocalizations l, String key) {
    switch (key) {
      case 'orders':
        return l.navOrders;
      case 'earnings':
        return l.navEarnings;
      case 'profile':
        return l.navProfile;
      default:
        return l.navHome;
    }
  }

  @override
  Widget build(BuildContext context) {
    final l = l10nOf(context);
    final bottomInset = MediaQuery.of(context).padding.bottom;
    // Keep navigation above the system inset.
    final bottom = 16.0 + bottomInset;

    return Positioned(
      left: 20,
      right: 20,
      bottom: bottom,
      child: Material(
        type: MaterialType.transparency,
        child: Container(
          height: 68,
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
          decoration: BoxDecoration(
            color: C.green,
            borderRadius: BorderRadius.circular(26),
            boxShadow: sh(12, 24, .2),
          ),
          child: Row(
            children: [
              for (var i = 0; i < tabs.length; i++)
                Expanded(
                  child: GestureDetector(
                    behavior: HitTestBehavior.opaque,
                    onTap: () => onTap(tabs[i].$1),
                    child: AnimatedContainer(
                      duration: const Duration(milliseconds: 220),
                      curve: Curves.easeOutCubic,
                      decoration: BoxDecoration(
                        color: tabs[i].$1 == active
                            ? const Color(0xFF246849)
                            : Colors.transparent,
                        borderRadius: BorderRadius.circular(18),
                      ),
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          AnimatedScale(
                            scale: tabs[i].$1 == active ? 1.06 : 1.0,
                            duration: const Duration(milliseconds: 220),
                            curve: Curves.easeOutBack,
                            child: Icon(
                              tabs[i].$3,
                              size: 20,
                              color: tabs[i].$1 == active
                                  ? C.yellow
                                  : const Color(0xFFCEE3D0),
                            ),
                          ),
                          const SizedBox(height: 4),
                          Text(
                            _label(l, tabs[i].$1),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontFamily: 'Inter',
                              fontSize: 11,
                              fontWeight: FontWeight.w600,
                              color: tabs[i].$1 == active
                                  ? C.yellow
                                  : const Color(0xFFCEE3D0),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

class Steps extends StatelessWidget {
  const Steps({super.key, required this.step, this.totalSteps = 5});

  final int step;
  final int totalSteps;

  @override
  Widget build(BuildContext context) {
    final AppLocalizations? l =
        Localizations.of<AppLocalizations>(context, AppLocalizations);
    return Stack(
      children: [
        DTxt(
          totalSteps == 5
              ? (l?.stepOf5(step) ?? 'Step $step of 5')
              : 'Step $step of $totalSteps',
          x: 325,
          y: 57,
          w: 68,
          s: 11,
          wt: FontWeight.w700,
          lh: 15.4,
          c: C.muted,
          align: TextAlign.right,
        ),
        for (var i = 0; i < totalSteps; i++)
          DBox(
            x: totalSteps == 2 ? 20 + i * 192.0 : 20 + i * 76.0,
            y: 104,
            w: totalSteps == 2 ? 180 : 70,
            h: 6,
            r: 3,
            bg: i < step - 1 ? C.green : (i == step - 1 ? C.lime : C.line),
          ),
      ],
    );
  }
}

/// Displays a centered modal above the root overlay, including navigation.
class Modal extends StatefulWidget {
  const Modal({
    super.key,
    required this.onClose,
    required this.child,
    this.w = 372,
  });

  final VoidCallback onClose;
  final Widget child;
  final double w;

  @override
  State<Modal> createState() => _ModalState();
}

class _ModalState extends State<Modal> {
  final _controller = OverlayPortalController();

  @override
  void initState() {
    super.initState();
    _controller.show();
  }

  @override
  Widget build(BuildContext context) {
    return Positioned.fill(
      child: PopScope(
        canPop: false,
        onPopInvokedWithResult: (didPop, result) {
          if (!didPop) widget.onClose();
        },
        child: OverlayPortal.targetsRootOverlay(
          controller: _controller,
          overlayChildBuilder: (context) => Positioned.fill(
            child: Material(
              type: MaterialType.transparency,
              child: Stack(
                fit: StackFit.expand,
                children: [
                  ModalBarrier(
                    color: const Color(0x730A1E16),
                    dismissible: true,
                    onDismiss: widget.onClose,
                    semanticsLabel: MaterialLocalizations.of(context)
                        .modalBarrierDismissLabel,
                  ),
                  SafeArea(
                    child: AnimatedPadding(
                      duration: const Duration(milliseconds: 150),
                      padding: EdgeInsets.only(
                        bottom: MediaQuery.viewInsetsOf(context).bottom,
                      ),
                      child: Center(
                        child: SingleChildScrollView(
                          padding: const EdgeInsets.all(16),
                          child: GestureDetector(
                            onTap: () {},
                            child: Container(
                              width: widget.w,
                              padding: const EdgeInsets.all(24),
                              decoration: BoxDecoration(
                                color: Theme.of(context).colorScheme.surface,
                                borderRadius: BorderRadius.circular(28),
                                boxShadow: [
                                  BoxShadow(
                                    color: Colors.black.withValues(alpha: .25),
                                    blurRadius: 60,
                                    offset: const Offset(0, 24),
                                  ),
                                ],
                              ),
                              child: widget.child,
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
          child: const SizedBox.expand(),
        ),
      ),
    );
  }
}

void showToast(BuildContext context, String message) {
  final messenger = ScaffoldMessenger.maybeOf(context) ??
      (Navigator.maybeOf(context)?.context != null
          ? ScaffoldMessenger.maybeOf(Navigator.of(context).context)
          : null);
  if (messenger == null) return;
  final isCanvas =
      context.findAncestorWidgetOfExactType<DesignCanvas>() != null;
  final bottomInset = MediaQuery.paddingOf(context).bottom;
  final screenSize = MediaQuery.sizeOf(context);
  final screenH = screenSize.height;
  // Keep floating alerts clear of BottomNav, swipe bars and bottom action
  // buttons. Canvas screens place their primary action button at y=781 in
  // design coordinates; on tall phones the canvas stretches vertically, so
  // account for the rendered scale instead of using a fixed margin.
  final canvasScale = screenSize.width > 600
      ? math.min(1.0, math.min(screenSize.width / kDesignW, screenH / kDesignH))
      : math.min(screenSize.width / kDesignW, screenH / kMinCanvasH);
  final buttonClearance = isCanvas
      ? screenH - (781.0 * canvasScale) + 8.0
      : 112.0 + bottomInset;
  final bottomMargin = math.min(
    screenH * 0.28,
    isCanvas ? math.max(144.0, buttonClearance) : buttonClearance,
  );
  messenger
    ..hideCurrentSnackBar()
    ..showSnackBar(
      SnackBar(
        content: Text(
          message,
          style: const TextStyle(
            fontFamily: 'Inter',
            fontSize: 13,
            fontWeight: FontWeight.w600,
            color: Colors.white,
          ),
        ),
        backgroundColor: Theme.of(context).colorScheme.primary,
        behavior: SnackBarBehavior.floating,
        margin: EdgeInsets.fromLTRB(20, 0, 20, bottomMargin),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
        duration: const Duration(seconds: 3),
      ),
    );
}

class GradientText extends StatelessWidget {
  const GradientText(
    this.text, {
    super.key,
    required this.style,
    this.gradient = kGrad,
    this.align = TextAlign.start,
  });

  final String text;
  final TextStyle style;
  final Gradient gradient;
  final TextAlign align;

  @override
  Widget build(BuildContext context) {
    return ShaderMask(
      blendMode: BlendMode.srcIn,
      shaderCallback: (bounds) => gradient.createShader(
        Rect.fromLTWH(0, 0, bounds.width, bounds.height),
      ),
      child: Text(text, textAlign: align, style: style),
    );
  }
}

/// Tactile press-scale wrapper shared across interactive cards and buttons.
class BouncyTap extends StatefulWidget {
  const BouncyTap({super.key, required this.child, this.onTap, this.pressedScale = 0.965});

  final Widget child;
  final VoidCallback? onTap;
  final double pressedScale;

  @override
  State<BouncyTap> createState() => _BouncyTapState();
}

class _BouncyTapState extends State<BouncyTap> {
  bool _down = false;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTapDown: widget.onTap == null ? null : (_) => setState(() => _down = true),
      onTapUp: widget.onTap == null ? null : (_) => setState(() => _down = false),
      onTapCancel: widget.onTap == null ? null : () => setState(() => _down = false),
      onTap: widget.onTap,
      child: AnimatedScale(
        scale: _down ? widget.pressedScale : 1.0,
        duration: const Duration(milliseconds: 110),
        curve: Curves.easeOutCubic,
        child: widget.child,
      ),
    );
  }
}

/// Staggered fade + subtle upward slide entrance tied to a parent controller.
class StaggerFadeSlide extends StatelessWidget {
  const StaggerFadeSlide({
    super.key,
    required this.animation,
    required this.tier,
    required this.child,
    this.step = 0.12,
  });

  final Animation<double> animation;
  final int tier;
  final Widget child;
  final double step;

  @override
  Widget build(BuildContext context) {
    final start = (tier * step).clamp(0.0, 0.58);
    final end = (start + 0.42).clamp(0.0, 1.0);
    final curve = CurvedAnimation(
      parent: animation,
      curve: Interval(start, end, curve: Curves.easeOutCubic),
    );
    return FadeTransition(
      opacity: curve,
      child: SlideTransition(
        position: Tween<Offset>(begin: const Offset(0, 0.03), end: Offset.zero).animate(curve),
        child: child,
      ),
    );
  }
}
