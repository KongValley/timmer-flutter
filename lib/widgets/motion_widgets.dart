import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';

/// Builds a subtle slide-and-fade route transition between pages.
PageRoute<T> buildSmoothPageRoute<T>({
  required WidgetBuilder builder,
  RouteSettings? settings,
}) {
  return PageRouteBuilder<T>(
    settings: settings,
    transitionDuration: const Duration(milliseconds: 260),
    reverseTransitionDuration: const Duration(milliseconds: 220),
    pageBuilder: (context, animation, secondaryAnimation) => builder(context),
    transitionsBuilder: (context, animation, secondaryAnimation, child) {
      final curved = CurvedAnimation(
        parent: animation,
        curve: Curves.easeOutCubic,
        reverseCurve: Curves.easeInCubic,
      );
      return FadeTransition(
        opacity: curved,
        child: SlideTransition(
          position: Tween<Offset>(
            begin: const Offset(0.05, 0),
            end: Offset.zero,
          ).animate(curved),
          child: child,
        ),
      );
    },
  );
}

/// Plays a single finite fade-and-slide entrance when first mounted.
class AnimatedEntrance extends StatefulWidget {
  const AnimatedEntrance({
    super.key,
    required this.child,
    this.delay = Duration.zero,
    this.duration = const Duration(milliseconds: 300),
    this.offset = const Offset(0, 0.04),
  });

  final Widget child;
  final Duration delay;
  final Duration duration;
  final Offset offset;

  @override
  State<AnimatedEntrance> createState() => _AnimatedEntranceState();
}

class _AnimatedEntranceState extends State<AnimatedEntrance>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;
  late final Animation<double> _opacity;
  late final Animation<Offset> _slide;
  Timer? _delayTimer;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: widget.duration,
    );
    final curved = CurvedAnimation(
      parent: _controller,
      curve: Curves.easeOutCubic,
    );
    _opacity = curved;
    _slide = Tween<Offset>(
      begin: widget.offset,
      end: Offset.zero,
    ).animate(curved);

    if (widget.delay == Duration.zero) {
      _controller.forward();
    } else {
      _delayTimer = Timer(widget.delay, () {
        if (mounted) {
          _controller.forward();
        }
      });
    }
  }

  @override
  void dispose() {
    _delayTimer?.cancel();
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return FadeTransition(
      opacity: _opacity,
      child: SlideTransition(
        position: _slide,
        child: widget.child,
      ),
    );
  }
}

/// Adds subtle tactile press scale feedback around interactive elements.
class BouncyPress extends StatefulWidget {
  const BouncyPress({
    super.key,
    required this.child,
    this.enabled = true,
    this.pressedScale = 0.97,
  });

  final Widget child;
  final bool enabled;
  final double pressedScale;

  @override
  State<BouncyPress> createState() => _BouncyPressState();
}

class _BouncyPressState extends State<BouncyPress> {
  bool _pressed = false;

  void _setPressed(bool value) {
    if (!mounted || !widget.enabled || _pressed == value) return;
    setState(() => _pressed = value);
  }

  @override
  Widget build(BuildContext context) {
    return Listener(
      behavior: HitTestBehavior.translucent,
      onPointerDown: (_) => _setPressed(true),
      onPointerUp: (_) => _setPressed(false),
      onPointerCancel: (_) => _setPressed(false),
      child: AnimatedScale(
        scale: _pressed ? widget.pressedScale : 1.0,
        duration: const Duration(milliseconds: 110),
        curve: Curves.easeOutCubic,
        child: widget.child,
      ),
    );
  }
}

/// Preserves child state like [IndexedStack] while smoothly fading and sliding
/// the newly selected tab into view.
class AnimatedIndexedStack extends StatefulWidget {
  const AnimatedIndexedStack({
    super.key,
    required this.index,
    required this.children,
    this.duration = const Duration(milliseconds: 220),
  });

  final int index;
  final List<Widget> children;
  final Duration duration;

  @override
  State<AnimatedIndexedStack> createState() => _AnimatedIndexedStackState();
}

class _AnimatedIndexedStackState extends State<AnimatedIndexedStack>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;
  late final Animation<double> _fade;
  int _direction = 1;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: widget.duration,
      value: 1.0,
    );
    _fade = CurvedAnimation(
      parent: _controller,
      curve: Curves.easeOutCubic,
    );
  }

  @override
  void didUpdateWidget(covariant AnimatedIndexedStack oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.index != oldWidget.index) {
      _direction = widget.index > oldWidget.index ? 1 : -1;
      _controller.forward(from: 0.0);
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final slideTween = Tween<Offset>(
      begin: Offset(0.03 * _direction, 0),
      end: Offset.zero,
    );

    return Stack(
      fit: StackFit.expand,
      children: List<Widget>.generate(widget.children.length, (i) {
        final isActive = i == widget.index;
        Widget child = Offstage(
          offstage: !isActive,
          child: TickerMode(
            enabled: isActive,
            child: widget.children[i],
          ),
        );
        if (isActive) {
          child = FadeTransition(
            opacity: _fade,
            child: SlideTransition(
              position: slideTween.animate(_fade),
              child: child,
            ),
          );
        }
        return child;
      }),
    );
  }
}

/// Smoothly interpolates [LinearProgressIndicator] updates inside a rounded bar.
class AnimatedProgressBar extends StatelessWidget {
  const AnimatedProgressBar({
    super.key,
    required this.value,
    this.minHeight = 8,
    this.color,
    this.duration = const Duration(milliseconds: 420),
  });

  final double value;
  final double minHeight;
  final Color? color;
  final Duration duration;

  @override
  Widget build(BuildContext context) {
    return ClipRRect(
      borderRadius: BorderRadius.circular(999),
      child: TweenAnimationBuilder<double>(
        tween: Tween<double>(end: value.clamp(0.0, 1.0)),
        duration: duration,
        curve: Curves.easeOutCubic,
        builder: (context, animatedValue, _) {
          return LinearProgressIndicator(
            value: animatedValue,
            minHeight: minHeight,
            color: color,
          );
        },
      ),
    );
  }
}

/// Listens to [listenable] and rebuilds only when [selector] produces a
/// different value (compared with `==`), preventing unrelated tick rebuilds.
class SelectedListenableBuilder<T> extends StatefulWidget {
  const SelectedListenableBuilder({
    super.key,
    required this.listenable,
    required this.selector,
    required this.builder,
    this.child,
  });

  final Listenable listenable;
  final T Function() selector;
  final Widget Function(BuildContext context, T value, Widget? child) builder;
  final Widget? child;

  @override
  State<SelectedListenableBuilder<T>> createState() =>
      _SelectedListenableBuilderState<T>();
}

class _SelectedListenableBuilderState<T>
    extends State<SelectedListenableBuilder<T>> {
  late T _value;

  @override
  void initState() {
    super.initState();
    _value = widget.selector();
    widget.listenable.addListener(_onChanged);
  }

  @override
  void didUpdateWidget(covariant SelectedListenableBuilder<T> oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.listenable != oldWidget.listenable) {
      oldWidget.listenable.removeListener(_onChanged);
      widget.listenable.addListener(_onChanged);
    }
    _value = widget.selector();
  }

  @override
  void dispose() {
    widget.listenable.removeListener(_onChanged);
    super.dispose();
  }

  void _onChanged() {
    final next = widget.selector();
    if (next == _value) return;
    setState(() {
      _value = next;
    });
  }

  @override
  Widget build(BuildContext context) {
    return widget.builder(context, _value, widget.child);
  }
}

/// Preserves off-screen child state and scroll positions inside a [PageView].
class KeepAlivePage extends StatefulWidget {
  const KeepAlivePage({
    super.key,
    required this.child,
  });

  final Widget child;

  @override
  State<KeepAlivePage> createState() => _KeepAlivePageState();
}

class _KeepAlivePageState extends State<KeepAlivePage>
    with AutomaticKeepAliveClientMixin {
  @override
  bool get wantKeepAlive => true;

  @override
  Widget build(BuildContext context) {
    super.build(context);
    return widget.child;
  }
}

/// Applies a lightweight GPU-composite depth scale while a [PageView] page is
/// sliding in or out, returning [child] directly once settled at rest.
class ParallaxScalePage extends StatelessWidget {
  const ParallaxScalePage({
    super.key,
    required this.pageController,
    required this.index,
    required this.fallbackIndex,
    required this.child,
  });

  final PageController pageController;
  final int index;
  final int fallbackIndex;
  final Widget child;

  double _resolveProgress() {
    if (pageController.hasClients &&
        pageController.positions.length == 1 &&
        pageController.position.hasContentDimensions) {
      return pageController.page ?? fallbackIndex.toDouble();
    }
    return fallbackIndex.toDouble();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: pageController,
      child: child,
      builder: (context, builtChild) {
        final distance = (_resolveProgress() - index).abs().clamp(0.0, 1.0);
        final scale = distance < 0.001 ? 1.0 : 1.0 - (0.04 * distance);
        return Transform.scale(
          scale: scale,
          alignment: Alignment.center,
          child: builtChild,
        );
      },
    );
  }
}

/// Animates a bottom navigation icon with a spring-like scale bounce and smooth
/// cross-fade between [icon] and [selectedIcon] whenever [selected] flips.
class AnimatedNavBarIcon extends StatefulWidget {
  const AnimatedNavBarIcon({
    super.key,
    required this.selected,
    required this.icon,
    required this.selectedIcon,
    this.badgeLabel,
    this.showBadge = false,
  });

  final bool selected;
  final IconData icon;
  final IconData selectedIcon;
  final String? badgeLabel;
  final bool showBadge;

  @override
  State<AnimatedNavBarIcon> createState() => _AnimatedNavBarIconState();
}

class _AnimatedNavBarIconState extends State<AnimatedNavBarIcon>
    with SingleTickerProviderStateMixin {
  late final AnimationController _bounceController;
  late final Animation<double> _bounceScale;

  @override
  void initState() {
    super.initState();
    _bounceController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 340),
      value: 1.0,
    );
    _bounceScale = TweenSequence<double>([
      TweenSequenceItem(
        tween: Tween<double>(begin: 1.0, end: 0.86)
            .chain(CurveTween(curve: Curves.easeOut)),
        weight: 22,
      ),
      TweenSequenceItem(
        tween: Tween<double>(begin: 0.86, end: 1.16)
            .chain(CurveTween(curve: Curves.easeOutCubic)),
        weight: 43,
      ),
      TweenSequenceItem(
        tween: Tween<double>(begin: 1.16, end: 1.0)
            .chain(CurveTween(curve: Curves.easeOutCubic)),
        weight: 35,
      ),
    ]).animate(_bounceController);
  }

  @override
  void didUpdateWidget(covariant AnimatedNavBarIcon oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.selected && !oldWidget.selected) {
      _bounceController.forward(from: 0.0);
    }
  }

  @override
  void dispose() {
    _bounceController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final iconColor = IconTheme.of(context).color;
    final switcher = AnimatedSwitcher(
      duration: const Duration(milliseconds: 200),
      switchInCurve: Curves.easeOutCubic,
      switchOutCurve: Curves.easeInCubic,
      transitionBuilder: (child, animation) {
        return FadeTransition(
          opacity: animation,
          child: ScaleTransition(
            scale: Tween<double>(begin: 0.84, end: 1.0).animate(animation),
            child: child,
          ),
        );
      },
      child: Icon(
        widget.selected ? widget.selectedIcon : widget.icon,
        key: ValueKey<bool>(widget.selected),
        color: iconColor,
      ),
    );

    return ScaleTransition(
      scale: _bounceScale,
      child: Badge(
        isLabelVisible: widget.showBadge,
        label: widget.badgeLabel != null ? Text(widget.badgeLabel!) : null,
        child: switcher,
      ),
    );
  }
}

/// Wraps a transparent Material 3 [NavigationBar] with a continuous sliding pill
/// and top accent indicator synced to [pageController] drags and tab taps.
class SlidingNavPillBar extends StatefulWidget {
  const SlidingNavPillBar({
    super.key,
    required this.pageController,
    required this.selectedIndex,
    required this.destinationCount,
    required this.pillAnchorKey,
    required this.child,
    this.height,
    this.backgroundColor,
    this.borderColor,
    this.indicatorColor,
    this.accentColor,
  });

  final PageController pageController;
  final int selectedIndex;
  final int destinationCount;
  final GlobalKey pillAnchorKey;
  final Widget child;
  final double? height;
  final Color? backgroundColor;
  final Color? borderColor;
  final Color? indicatorColor;
  final Color? accentColor;

  @override
  State<SlidingNavPillBar> createState() => _SlidingNavPillBarState();
}

class _SlidingNavPillBarState extends State<SlidingNavPillBar> {
  final GlobalKey _stackKey = GlobalKey();
  double _pillTop = 13.5;
  double? _lastMeasuredWidth;
  bool _measureScheduled = false;

  @override
  void initState() {
    super.initState();
    _schedulePillMeasure();
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _schedulePillMeasure();
  }

  @override
  void didUpdateWidget(covariant SlidingNavPillBar oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.height != widget.height ||
        oldWidget.destinationCount != widget.destinationCount ||
        oldWidget.selectedIndex != widget.selectedIndex) {
      _schedulePillMeasure();
    }
  }

  void _schedulePillMeasure() {
    if (_measureScheduled) return;
    _measureScheduled = true;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _measureScheduled = false;
      if (!mounted) return;
      final stackBox =
          _stackKey.currentContext?.findRenderObject() as RenderBox?;
      final iconBox =
          widget.pillAnchorKey.currentContext?.findRenderObject() as RenderBox?;
      if (stackBox == null ||
          iconBox == null ||
          !stackBox.hasSize ||
          !iconBox.hasSize) {
        return;
      }
      final offsetInStack = iconBox.localToGlobal(
        Offset.zero,
        ancestor: stackBox,
      );
      final measuredTop =
          (offsetInStack.dy + iconBox.size.height / 2) - 16.0;
      if ((measuredTop - _pillTop).abs() > 0.5) {
        setState(() => _pillTop = measuredTop);
      }
    });
  }

  double _resolveProgress() {
    if (widget.pageController.hasClients &&
        widget.pageController.positions.length == 1 &&
        widget.pageController.position.hasContentDimensions) {
      return widget.pageController.page ?? widget.selectedIndex.toDouble();
    }
    return widget.selectedIndex.toDouble();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final navTheme = theme.navigationBarTheme;
    final colorScheme = theme.colorScheme;
    final effectiveBackground =
        widget.backgroundColor ??
        navTheme.backgroundColor ??
        colorScheme.surface;
    final effectiveIndicator =
        widget.indicatorColor ??
        navTheme.indicatorColor ??
        colorScheme.secondaryContainer;
    final effectiveAccent = widget.accentColor ?? colorScheme.primary;
    final effectiveBorder =
        widget.borderColor ??
        theme.colorScheme.outlineVariant.withValues(alpha: 0.45);
    final effectiveHeight = widget.height ?? navTheme.height ?? 80.0;

    return DecoratedBox(
      decoration: BoxDecoration(
        color: effectiveBackground,
        border: Border(
          top: BorderSide(color: effectiveBorder, width: 0.8),
        ),
      ),
      child: SafeArea(
        top: false,
        child: SizedBox(
          height: effectiveHeight,
          child: Stack(
            key: _stackKey,
            children: [
              Positioned.fill(
                child: IgnorePointer(
                  child: LayoutBuilder(
                    builder: (context, constraints) {
                      if (_lastMeasuredWidth != constraints.maxWidth) {
                        _lastMeasuredWidth = constraints.maxWidth;
                        _schedulePillMeasure();
                      }
                      final count = math.max(1, widget.destinationCount);
                      final slotWidth = constraints.maxWidth / count;
                      return AnimatedBuilder(
                        animation: widget.pageController,
                        builder: (context, _) {
                          final progress = _resolveProgress()
                              .clamp(0.0, (count - 1).toDouble());
                          final fraction =
                              (progress - progress.floorToDouble())
                                  .clamp(0.0, 1.0);
                          final stretch = math.sin(fraction * math.pi);
                          final centerX = (progress + 0.5) * slotWidth;
                          final pillWidth = 64.0 + 18.0 * stretch;
                          final accentWidth = 22.0 + 12.0 * stretch;

                          return Stack(
                            children: [
                              Positioned(
                                top: 0,
                                left: (centerX - accentWidth / 2).clamp(
                                  0.0,
                                  math.max(
                                    0.0,
                                    constraints.maxWidth - accentWidth,
                                  ),
                                ),
                                width: accentWidth,
                                height: 3,
                                child: DecoratedBox(
                                  key: const Key('sliding_nav_bar_accent'),
                                  decoration: BoxDecoration(
                                    color: effectiveAccent,
                                    borderRadius: const BorderRadius.vertical(
                                      bottom: Radius.circular(999),
                                    ),
                                  ),
                                ),
                              ),
                              Positioned(
                                top: _pillTop,
                                left: (centerX - pillWidth / 2).clamp(
                                  0.0,
                                  math.max(
                                    0.0,
                                    constraints.maxWidth - pillWidth,
                                  ),
                                ),
                                width: pillWidth,
                                height: 32,
                                child: DecoratedBox(
                                  key: const Key('sliding_nav_pill'),
                                  decoration: BoxDecoration(
                                    color: effectiveIndicator,
                                    borderRadius: BorderRadius.circular(16),
                                    border: Border.all(
                                      color: effectiveAccent.withValues(
                                        alpha: 0.12 + 0.14 * stretch,
                                      ),
                                    ),
                                  ),
                                ),
                              ),
                            ],
                          );
                        },
                      );
                    },
                  ),
                ),
              ),
              MediaQuery.removePadding(
                context: context,
                removeBottom: true,
                child: widget.child,
              ),
            ],
          ),
        ),
      ),
    );
  }
}
