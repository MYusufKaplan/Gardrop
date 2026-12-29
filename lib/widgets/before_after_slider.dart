import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:lucide_icons/lucide_icons.dart';

import '../l10n/l10n_helper.dart';

/// Interactive before/after comparison curtain for Studio Touch-Up photos.
class BeforeAfterRevealSlider extends StatefulWidget {
  final Widget before;
  final Widget after;
  final String? beforeLabel;
  final String? afterLabel;
  final bool animateIntro;
  final BorderRadius borderRadius;

  const BeforeAfterRevealSlider({
    super.key,
    required this.before,
    required this.after,
    this.beforeLabel,
    this.afterLabel,
    this.animateIntro = true,
    this.borderRadius = const BorderRadius.all(Radius.circular(14)),
  });

  @override
  State<BeforeAfterRevealSlider> createState() =>
      _BeforeAfterRevealSliderState();
}

class _BeforeAfterRevealSliderState extends State<BeforeAfterRevealSlider>
    with SingleTickerProviderStateMixin {
  double _split = 0.5;
  AnimationController? _introController;
  bool _userInteracted = false;

  @override
  void initState() {
    super.initState();
    if (widget.animateIntro) {
      _split = 0.82;
      final controller = AnimationController(
        vsync: this,
        duration: const Duration(milliseconds: 850),
      );
      _introController = controller;
      final anim = Tween<double>(begin: 0.82, end: 0.18).animate(
        CurvedAnimation(parent: controller, curve: Curves.easeInOutCubic),
      );
      anim.addListener(() {
        if (!_userInteracted && mounted) {
          setState(() => _split = anim.value);
        }
      });
      controller.addStatusListener((status) {
        if (status == AnimationStatus.completed && !_userInteracted) {
          HapticFeedback.selectionClick();
        }
      });
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted && !_userInteracted) {
          controller.forward();
        }
      });
    }
  }

  @override
  void dispose() {
    _introController?.dispose();
    super.dispose();
  }

  void _updateSplit(double localX, double width) {
    if (width <= 0) return;
    if (!_userInteracted) {
      _userInteracted = true;
      _introController?.stop();
    }
    setState(() {
      _split = (localX / width).clamp(0.04, 0.96);
    });
  }

  @override
  Widget build(BuildContext context) {
    return ClipRRect(
      borderRadius: widget.borderRadius,
      child: LayoutBuilder(
        builder: (context, constraints) {
          final width = constraints.maxWidth;
          final handleX = width * _split;
          final showBeforeLabel = _split > 0.16;
          final showAfterLabel = _split < 0.84;

          return GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTapDown: (d) => _updateSplit(d.localPosition.dx, width),
            onHorizontalDragStart: (d) {
              HapticFeedback.selectionClick();
              _updateSplit(d.localPosition.dx, width);
            },
            onHorizontalDragUpdate: (d) =>
                _updateSplit(d.localPosition.dx, width),
            child: Stack(
              fit: StackFit.expand,
              children: [
                // Full-width "After" (Studio) layer underneath
                Positioned.fill(child: widget.after),
                // Clipped "Before" (Original) layer on the left
                Positioned.fill(
                  child: ClipRect(
                    clipper: _HorizontalSplitClipper(_split),
                    child: widget.before,
                  ),
                ),
                // Labels
                Positioned(
                  top: 10,
                  left: 10,
                  child: AnimatedOpacity(
                    opacity: showBeforeLabel ? 1.0 : 0.0,
                    duration: const Duration(milliseconds: 160),
                    child: _LabelPill(
                      label: widget.beforeLabel ?? context.l10n.commonOriginal,
                    ),
                  ),
                ),
                Positioned(
                  top: 10,
                  right: 10,
                  child: AnimatedOpacity(
                    opacity: showAfterLabel ? 1.0 : 0.0,
                    duration: const Duration(milliseconds: 160),
                    child: _LabelPill(
                      label: widget.afterLabel ?? context.l10n.commonStudio,
                    ),
                  ),
                ),
                // Crisp vertical divider line
                Positioned(
                  left: (handleX - 0.75).clamp(0.0, width),
                  top: 0,
                  bottom: 0,
                  child: Container(
                    width: 1.5,
                    decoration: BoxDecoration(
                      color: Colors.white.withValues(alpha: 0.92),
                      boxShadow: [
                        BoxShadow(
                          color: Colors.black.withValues(alpha: 0.30),
                          blurRadius: 4,
                        ),
                      ],
                    ),
                  ),
                ),
                // Centered frosted handle
                Positioned(
                  left: (handleX - 17).clamp(0.0, (width - 34).clamp(0.0, width)),
                  top: 0,
                  bottom: 0,
                  child: Center(
                    child: Container(
                      width: 34,
                      height: 34,
                      decoration: BoxDecoration(
                        color: Colors.black.withValues(alpha: 0.56),
                        shape: BoxShape.circle,
                        border: Border.all(
                          color: Colors.white.withValues(alpha: 0.92),
                          width: 1.4,
                        ),
                        boxShadow: [
                          BoxShadow(
                            color: Colors.black.withValues(alpha: 0.25),
                            blurRadius: 8,
                            offset: const Offset(0, 2),
                          ),
                        ],
                      ),
                      child: const Icon(
                        LucideIcons.moveHorizontal,
                        size: 16,
                        color: Colors.white,
                      ),
                    ),
                  ),
                ),
              ],
            ),
          );
        },
      ),
    );
  }
}

class _HorizontalSplitClipper extends CustomClipper<Rect> {
  final double split;

  const _HorizontalSplitClipper(this.split);

  @override
  Rect getClip(Size size) {
    return Rect.fromLTWH(0, 0, size.width * split, size.height);
  }

  @override
  bool shouldReclip(_HorizontalSplitClipper oldClipper) {
    return oldClipper.split != split;
  }
}

class _LabelPill extends StatelessWidget {
  final String label;

  const _LabelPill({required this.label});

  @override
  Widget build(BuildContext context) {
    return IgnorePointer(
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
        decoration: BoxDecoration(
          color: Colors.black.withValues(alpha: 0.56),
          borderRadius: BorderRadius.circular(14),
        ),
        child: Text(
          label,
          style: const TextStyle(
            color: Colors.white,
            fontSize: 10.5,
            fontWeight: FontWeight.w600,
            letterSpacing: 0.2,
          ),
        ),
      ),
    );
  }
}
