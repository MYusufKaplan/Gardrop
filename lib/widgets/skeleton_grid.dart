import 'package:flutter/material.dart';

/// Borderless Warm Atelier shimmer skeleton grid matching clothing & outfit cards.
class SkeletonGrid extends StatefulWidget {
  final int itemCount;
  final double childAspectRatio;
  final int crossAxisCount;
  final EdgeInsets padding;

  const SkeletonGrid({
    super.key,
    this.itemCount = 6,
    this.childAspectRatio = 0.72,
    this.crossAxisCount = 2,
    this.padding = const EdgeInsets.all(12),
  });

  @override
  State<SkeletonGrid> createState() => _SkeletonGridState();
}

class _SkeletonGridState extends State<SkeletonGrid>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1250),
    )..repeat();
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final base = isDark ? const Color(0xFF25221E) : const Color(0xFFECE7DE);
    final highlight =
        isDark ? const Color(0xFF312D28) : const Color(0xFFF6F2EC);

    return AnimatedBuilder(
      animation: _controller,
      builder: (context, _) {
        final slide = _controller.value * 2.4 - 1.2;
        final gradient = LinearGradient(
          begin: Alignment(slide - 0.8, -0.3),
          end: Alignment(slide + 0.8, 0.3),
          colors: [base, highlight, base],
          stops: const [0.15, 0.5, 0.85],
        );

        Widget shimmerBox({
          double? height,
          double? widthFactor,
          double radius = 6,
        }) {
          final box = Container(
            height: height,
            decoration: BoxDecoration(
              gradient: gradient,
              borderRadius: BorderRadius.circular(radius),
            ),
          );
          if (widthFactor != null) {
            return FractionallySizedBox(
              alignment: Alignment.centerLeft,
              widthFactor: widthFactor,
              child: box,
            );
          }
          return box;
        }

        return GridView.builder(
          padding: widget.padding,
          physics: const NeverScrollableScrollPhysics(),
          gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
            crossAxisCount: widget.crossAxisCount,
            childAspectRatio: widget.childAspectRatio,
            crossAxisSpacing: 11,
            mainAxisSpacing: 16,
          ),
          itemCount: widget.itemCount,
          itemBuilder: (_, _) => Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Expanded(child: shimmerBox(radius: 6)),
              Padding(
                padding: const EdgeInsets.fromLTRB(2, 7, 2, 0),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    shimmerBox(height: 11, widthFactor: 0.78, radius: 5),
                    const SizedBox(height: 6),
                    shimmerBox(height: 9, widthFactor: 0.46, radius: 4),
                  ],
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}
