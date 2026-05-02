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
    duration: const Duration(milliseconds: 3200),
  )..repeat(reverse: true);

  late final Animation<double> _opacity = CurvedAnimation(
    parent: _controller,
    curve: Curves.easeInOutCubic,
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
        child: Stack(
          alignment: Alignment.center,
          children: [
            FadeTransition(
              opacity: Tween<double>(begin: 0.16, end: 0.38).animate(_opacity),
              child: Container(
                width: widget.haloSize,
                height: widget.haloSize,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: widget.color,
                ),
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
    );
  }
}
