import 'package:flutter/material.dart';

class BakeryLoadingIndicator extends StatefulWidget {
  const BakeryLoadingIndicator({
    this.size = 46,
    this.color = const Color(0xFFB9573F),
    this.label = 'Cargando...',
    this.compact = false,
    super.key,
  });

  final double size;
  final Color color;
  final String? label;
  final bool compact;

  @override
  State<BakeryLoadingIndicator> createState() => _BakeryLoadingIndicatorState();
}

class _BakeryLoadingIndicatorState extends State<BakeryLoadingIndicator>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1250),
  )..repeat();

  late final Animation<double> _rotation = Tween<double>(
    begin: 0,
    end: 1,
  ).animate(CurvedAnimation(parent: _controller, curve: Curves.easeInOutCubic));

  late final Animation<double> _scale = Tween<double>(
    begin: 0.88,
    end: 1,
  ).animate(CurvedAnimation(parent: _controller, curve: Curves.easeInOut));

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final label = widget.label;
    return Semantics(
      label: label ?? 'Cargando',
      liveRegion: true,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          AnimatedBuilder(
            animation: _controller,
            builder: (context, child) => Transform.rotate(
              angle: _rotation.value * 0.22,
              child: Transform.scale(scale: _scale.value, child: child),
            ),
            child: widget.compact
                ? Icon(
                    Icons.bakery_dining,
                    size: widget.size,
                    color: widget.color,
                  )
                : Container(
                    width: widget.size + 18,
                    height: widget.size + 18,
                    decoration: BoxDecoration(
                      color: widget.color.withValues(alpha: 0.10),
                      shape: BoxShape.circle,
                    ),
                    alignment: Alignment.center,
                    child: Icon(
                      Icons.bakery_dining,
                      size: widget.size,
                      color: widget.color,
                    ),
                  ),
          ),
          if (label != null) ...[
            const SizedBox(height: 12),
            Text(
              label,
              style: TextStyle(
                color: widget.color,
                fontSize: 13,
                fontWeight: FontWeight.w600,
              ),
            ),
          ],
        ],
      ),
    );
  }
}
