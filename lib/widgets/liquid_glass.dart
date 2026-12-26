import 'dart:ui';

import 'package:flutter/material.dart';

import '../theme/app_theme.dart';

/// Uppercase micro-header matching `.section-label` from the Liquid Glass spec.
class LiquidGlassSectionLabel extends StatelessWidget {
  const LiquidGlassSectionLabel(this.text, {super.key});

  final String text;

  @override
  Widget build(BuildContext context) {
    return Text(
      text.toUpperCase(),
      style: const TextStyle(
        fontSize: 11,
        fontWeight: FontWeight.w600,
        letterSpacing: 0.9,
        color: AppTheme.sectionLabel,
      ),
    );
  }
}

/// Capsule pill button matching `.lg-btn` (`clear` or `dark` `#171717` tint).
class LiquidGlassButton extends StatefulWidget {
  const LiquidGlassButton({
    super.key,
    required this.label,
    this.icon,
    this.onPressed,
    this.dark = false,
    this.large = false,
  });

  final String label;
  final IconData? icon;
  final VoidCallback? onPressed;
  final bool dark;
  final bool large;

  @override
  State<LiquidGlassButton> createState() => _LiquidGlassButtonState();
}

class _LiquidGlassButtonState extends State<LiquidGlassButton> {
  bool _pressed = false;

  @override
  Widget build(BuildContext context) {
    final enabled = widget.onPressed != null;
    final height = widget.large ? 48.0 : 44.0;
    final horizontalPad = widget.large ? 26.0 : 22.0;
    final fg = widget.dark ? AppTheme.background : AppTheme.ink;
    final bg = widget.dark ? AppTheme.ink : AppTheme.glassButton;

    return GestureDetector(
      onTapDown: enabled ? (_) => setState(() => _pressed = true) : null,
      onTapUp: enabled ? (_) => setState(() => _pressed = false) : null,
      onTapCancel: enabled ? () => setState(() => _pressed = false) : null,
      onTap: widget.onPressed,
      child: AnimatedScale(
        scale: _pressed ? 0.96 : 1.0,
        duration: const Duration(milliseconds: 140),
        curve: Curves.easeOutCubic,
        child: Opacity(
          opacity: enabled ? 1.0 : 0.45,
          child: Container(
            height: height,
            padding: EdgeInsets.symmetric(horizontal: horizontalPad),
            decoration: BoxDecoration(
              color: bg,
              borderRadius: BorderRadius.circular(9999),
              border: widget.dark
                  ? null
                  : Border.all(color: AppTheme.border, width: 1),
              boxShadow: const [
                BoxShadow(
                  color: Color(0x0D000000),
                  blurRadius: 2,
                  offset: Offset(0, 1),
                ),
              ],
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                if (widget.icon != null) ...[
                  Icon(widget.icon, size: 16, color: fg),
                  const SizedBox(width: 8),
                ],
                Text(
                  widget.label,
                  style: TextStyle(
                    fontSize: widget.large ? 15 : 14,
                    fontWeight: FontWeight.w600,
                    height: 1,
                    letterSpacing: -0.15,
                    color: fg,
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

/// Elevated Liquid Glass surface matching `.lg-card` (`borderRadius: 28`,
/// frosted white fill, soft dual drop shadows, and hairline border).
class LiquidGlassCard extends StatelessWidget {
  const LiquidGlassCard({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.symmetric(horizontal: 22, vertical: 20),
    this.radius = 28,
    this.onTap,
  });

  final Widget child;
  final EdgeInsetsGeometry padding;
  final double radius;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final content = Container(
      decoration: BoxDecoration(
        color: AppTheme.glassCard,
        borderRadius: BorderRadius.circular(radius),
        border: Border.all(color: AppTheme.hairline, width: 1),
        boxShadow: const [
          BoxShadow(
            color: Color(0x4D000000),
            blurRadius: 36,
            offset: Offset(0, 16.5),
          ),
          BoxShadow(
            color: Color(0x3D000000),
            blurRadius: 56,
            offset: Offset(0, 26.4),
          ),
        ],
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(radius),
        child: Material(
          color: Colors.transparent,
          child: InkWell(
            onTap: onTap,
            borderRadius: BorderRadius.circular(radius),
            child: Padding(padding: padding, child: child),
          ),
        ),
      ),
    );

    return content;
  }
}

/// Segmented capsule tabs matching `.lg-tabs` + `.lg-tab-hl` from the HTML spec.
class LiquidGlassSegmentedTabs extends StatelessWidget {
  const LiquidGlassSegmentedTabs({
    super.key,
    required this.labels,
    required this.selectedIndex,
    required this.onChanged,
  });

  final List<String> labels;
  final int selectedIndex;
  final ValueChanged<int> onChanged;

  @override
  Widget build(BuildContext context) {
    return Container(
      height: 44,
      padding: const EdgeInsets.all(4),
      decoration: BoxDecoration(
        color: const Color(0x0FFFFFFF), // rgba(255,255,255,0.06)
        borderRadius: BorderRadius.circular(9999),
      ),
      child: LayoutBuilder(
        builder: (context, constraints) {
          final count = labels.length;
          final slotW = constraints.maxWidth / count;
          return Stack(
            children: [
              AnimatedPositioned(
                duration: const Duration(milliseconds: 280),
                curve: Curves.easeOutCubic,
                left: selectedIndex * slotW,
                top: 0,
                bottom: 0,
                width: slotW,
                child: Container(
                  decoration: BoxDecoration(
                    color: AppTheme.glassHighlight,
                    borderRadius: BorderRadius.circular(9999),
                    border: Border.all(color: AppTheme.hairline, width: 0.8),
                    boxShadow: const [
                      BoxShadow(
                        color: Color(0x33000000),
                        blurRadius: 4,
                        offset: Offset(0, 1),
                      ),
                    ],
                  ),
                ),
              ),
              Row(
                children: List.generate(count, (i) {
                  final selected = i == selectedIndex;
                  return Expanded(
                    child: GestureDetector(
                      behavior: HitTestBehavior.opaque,
                      onTap: () => onChanged(i),
                      child: Center(
                        child: AnimatedDefaultTextStyle(
                          duration: const Duration(milliseconds: 200),
                          style: TextStyle(
                            fontFamily: AppTheme.fontFamily,
                            fontFamilyFallback: AppTheme.fontFallback,
                            fontSize: 13.5,
                            fontWeight: FontWeight.w600,
                            color: selected ? AppTheme.ink : AppTheme.muted,
                          ),
                          child: Text(labels[i]),
                        ),
                      ),
                    ),
                  );
                }),
              ),
            ],
          );
        },
      ),
    );
  }
}

/// Tab descriptor for [LiquidGlassTabBar].
class LiquidGlassTabItem {
  const LiquidGlassTabItem({
    required this.icon,
    required this.label,
  });

  final IconData icon;
  final String label;
}

/// 1:1 port of the floating iOS Liquid Glass Tab Bar (`.lg-tabbar-wrap` + `.lg-tabbar`
/// + sliding `.lg-tabbar-hl` capsule with frosted BackdropFilter and drag-to-scrub).
class LiquidGlassTabBar extends StatefulWidget {
  const LiquidGlassTabBar({
    super.key,
    required this.items,
    required this.selectedIndex,
    required this.onSelected,
  });

  final List<LiquidGlassTabItem> items;
  final int selectedIndex;
  final ValueChanged<int> onSelected;

  @override
  State<LiquidGlassTabBar> createState() => _LiquidGlassTabBarState();
}

class _LiquidGlassTabBarState extends State<LiquidGlassTabBar> {
  double? _dragIndex;
  bool _pressing = false;

  void _updateDrag(Offset localPos, double innerWidth) {
    final slotW = innerWidth / widget.items.length;
    final raw = (localPos.dx / slotW) - 0.5;
    final clamped = raw.clamp(0.0, (widget.items.length - 1).toDouble());
    setState(() => _dragIndex = clamped);
    final nearest = clamped.round();
    if (nearest != widget.selectedIndex) {
      widget.onSelected(nearest);
    }
  }

  @override
  Widget build(BuildContext context) {
    final count = widget.items.length;
    final activePos = _dragIndex ?? widget.selectedIndex.toDouble();

    return SafeArea(
      top: false,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 0, 16, 18),
        child: Center(
          heightFactor: 1,
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 400),
            child: Container(
              height: 64,
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(9999),
                boxShadow: const [
                  BoxShadow(
                    color: Color(0x66000000),
                    blurRadius: 32,
                    offset: Offset(0, 12),
                  ),
                  BoxShadow(
                    color: Color(0x33000000),
                    blurRadius: 6,
                    offset: Offset(0, 2),
                  ),
                ],
              ),
              child: ClipRRect(
                borderRadius: BorderRadius.circular(9999),
                child: BackdropFilter(
                  filter: ImageFilter.blur(sigmaX: 22, sigmaY: 22),
                  child: Container(
                    padding: const EdgeInsets.all(5),
                    decoration: BoxDecoration(
                      color: AppTheme.glassTabBar,
                      borderRadius: BorderRadius.circular(9999),
                      border: Border.all(
                        color: AppTheme.border,
                        width: 1,
                      ),
                    ),
                    child: LayoutBuilder(
                      builder: (context, constraints) {
                        final innerW = constraints.maxWidth;
                        final slotW = innerW / count;
                        final pillLeft = activePos * slotW;

                        return GestureDetector(
                          behavior: HitTestBehavior.opaque,
                          onHorizontalDragStart: (d) {
                            setState(() => _pressing = true);
                            _updateDrag(d.localPosition, innerW);
                          },
                          onHorizontalDragUpdate: (d) {
                            _updateDrag(d.localPosition, innerW);
                          },
                          onHorizontalDragEnd: (_) {
                            setState(() {
                              _pressing = false;
                              _dragIndex = null;
                            });
                          },
                          onHorizontalDragCancel: () {
                            setState(() {
                              _pressing = false;
                              _dragIndex = null;
                            });
                          },
                          child: Stack(
                            children: [
                              AnimatedPositioned(
                                duration: _dragIndex != null
                                    ? Duration.zero
                                    : const Duration(milliseconds: 320),
                                curve: Curves.easeOutCubic,
                                left: pillLeft,
                                top: 0,
                                bottom: 0,
                                width: slotW,
                                child: AnimatedScale(
                                  scale: _pressing ? 1.04 : 1.0,
                                  duration: const Duration(milliseconds: 160),
                                  child: Container(
                                    decoration: BoxDecoration(
                                      color: AppTheme.glassHighlight,
                                      borderRadius: BorderRadius.circular(9999),
                                      border: Border.all(
                                        color: AppTheme.hairline,
                                        width: 0.8,
                                      ),
                                      boxShadow: const [
                                        BoxShadow(
                                          color: Color(0x40000000),
                                          blurRadius: 8,
                                          offset: Offset(0, 2),
                                        ),
                                      ],
                                    ),
                                  ),
                                ),
                              ),
                              Row(
                                children: List.generate(count, (i) {
                                  final item = widget.items[i];
                                  final selected = i == widget.selectedIndex;
                                  final color = selected
                                      ? AppTheme.ink
                                      : AppTheme.tabMuted;
                                  return Expanded(
                                    child: GestureDetector(
                                      behavior: HitTestBehavior.opaque,
                                      onTap: () => widget.onSelected(i),
                                      child: Column(
                                        mainAxisAlignment:
                                            MainAxisAlignment.center,
                                        children: [
                                          Icon(
                                            item.icon,
                                            size: 21,
                                            color: color,
                                          ),
                                          const SizedBox(height: 3),
                                          Text(
                                            item.label,
                                            maxLines: 1,
                                            overflow: TextOverflow.ellipsis,
                                            style: TextStyle(
                                              fontSize: 10.5,
                                              fontWeight: FontWeight.w600,
                                              letterSpacing: 0.01,
                                              color: color,
                                            ),
                                          ),
                                        ],
                                      ),
                                    ),
                                  );
                                }),
                              ),
                            ],
                          ),
                        );
                      },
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

