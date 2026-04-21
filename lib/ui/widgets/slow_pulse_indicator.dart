import 'package:flutter/material.dart';

class SlowPulseIndicator extends StatefulWidget {
  const SlowPulseIndicator({
    super.key,
    required this.color,
    this.size = 12,
    this.haloSize = 26,
  });

  final Color color;
  final double size;
  final double haloSize;

  @override
  State<SlowPulseIndicator> createState() => _SlowPulseIndicatorState();
}

class _SlowPulseIndicatorState extends State<SlowPulseIndicator>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 2400),
  )..repeat(reverse: true);

  late final Animation<double> _opacity = CurvedAnimation(
    parent: _controller,
    curve: Curves.easeInOut,
  );

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: widget.haloSize,
      height: widget.haloSize,
      child: Center(
        child: FadeTransition(
          opacity: Tween<double>(begin: 0.36, end: 0.9).animate(_opacity),
          child: ScaleTransition(
            scale: Tween<double>(begin: 0.92, end: 1.04).animate(_opacity),
            child: Stack(
              alignment: Alignment.center,
              children: [
                Container(
                  width: widget.haloSize,
                  height: widget.haloSize,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: widget.color.withValues(alpha: 0.08),
                  ),
                ),
                Container(
                  width: widget.size,
                  height: widget.size,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: widget.color,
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
