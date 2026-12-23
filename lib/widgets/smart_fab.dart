import 'dart:math' as math;
import 'dart:ui';
import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';

class AppPageItem {
  final String title;
  final IconData icon;
  final Color color;
  final int index;

  const AppPageItem({
    required this.title,
    required this.icon,
    required this.color,
    required this.index,
  });
}

class SmartCenterFabButton extends StatefulWidget {
  final double size;
  final VoidCallback onNormalTap;
  final List<AppPageItem> pages;
  final int currentIndex;
  final ValueChanged<int> onPageSelected;

  const SmartCenterFabButton({
    super.key,
    required this.size,
    required this.onNormalTap,
    required this.pages,
    required this.currentIndex,
    required this.onPageSelected,
  });

  @override
  State<SmartCenterFabButton> createState() => _SmartCenterFabButtonState();
}

class _SmartCenterFabButtonState extends State<SmartCenterFabButton> {
  void _openRotaryOverlay() {
    HapticFeedback.mediumImpact();
    Navigator.of(context, rootNavigator: true).push(
      PageRouteBuilder(
        opaque: false,
        barrierDismissible: true,
        barrierColor: const Color(0xFF020617).withValues(alpha: 0.36),
        pageBuilder: (ctx, anim, secondaryAnim) => _RotaryDialOverlay(
          pages: widget.pages,
          currentIndex: widget.currentIndex,
          onPageSelected: widget.onPageSelected,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: () {
        HapticFeedback.lightImpact();
        widget.onNormalTap();
      },
      onLongPress: _openRotaryOverlay,
      child: Container(
        width: widget.size,
        height: widget.size,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          gradient: const LinearGradient(
            colors: [Color(0xFF10B981), Color(0xFF0F766E)],
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
          ),
          boxShadow: [
            BoxShadow(
              color: const Color(0xFF10B981).withValues(alpha: 0.38),
              blurRadius: 10,
              offset: const Offset(0, 2),
            ),
          ],
        ),
        child: const Icon(
          Icons.add_rounded,
          color: Colors.white,
          size: 30,
        ),
      ),
    );
  }
}

class _RotaryDialOverlay extends StatefulWidget {
  final List<AppPageItem> pages;
  final int currentIndex;
  final ValueChanged<int> onPageSelected;

  const _RotaryDialOverlay({
    required this.pages,
    required this.currentIndex,
    required this.onPageSelected,
  });

  @override
  State<_RotaryDialOverlay> createState() => _RotaryDialOverlayState();
}

class _RotaryDialOverlayState extends State<_RotaryDialOverlay>
    with TickerProviderStateMixin {
  double _rotationAngle = 0.0;
  double _dragStartAngle = 0.0;
  late int _highlightedIndex;

  late final AnimationController _openCtrl;
  late final Animation<double> _openAnim;
  late final AnimationController _snapCtrl;
  Animation<double>? _snapAnim;

  @override
  void initState() {
    super.initState();
    _highlightedIndex = widget.currentIndex;
    _rotationAngle = _angleForPageIndex(widget.currentIndex);

    _openCtrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 250),
    )..forward();
    _openAnim = CurvedAnimation(
      parent: _openCtrl,
      curve: Curves.easeOutBack,
      reverseCurve: Curves.easeInCubic,
    );

    _snapCtrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 200),
    )..addListener(() {
        if (_snapAnim != null) {
          setState(() {
            _rotationAngle = _snapAnim!.value;
            _updateHighlightedFromAngle();
          });
        }
      });
  }

  @override
  void dispose() {
    _openCtrl.dispose();
    _snapCtrl.dispose();
    super.dispose();
  }

  double _angleForPageIndex(int pageIdx) {
    final count = widget.pages.length;
    if (count == 0) return 0.0;
    final step = (2 * math.pi) / count;
    final pos = widget.pages.indexWhere((p) => p.index == pageIdx);
    if (pos == -1) return 0.0;
    return -pos * step;
  }

  void _updateHighlightedFromAngle() {
    final count = widget.pages.length;
    if (count == 0) return;
    final step = (2 * math.pi) / count;
    int bestPos = 0;
    double bestDist = double.infinity;

    for (int i = 0; i < count; i++) {
      final rawAngle = -math.pi / 2 + (i * step) + _rotationAngle;
      double diff = (rawAngle - (-math.pi / 2)) % (2 * math.pi);
      if (diff > math.pi) diff -= 2 * math.pi;
      if (diff < -math.pi) diff += 2 * math.pi;
      if (diff.abs() < bestDist) {
        bestDist = diff.abs();
        bestPos = i;
      }
    }

    final newIdx = widget.pages[bestPos].index;
    if (newIdx != _highlightedIndex) {
      _highlightedIndex = newIdx;
      HapticFeedback.selectionClick();
    }
  }

  void _snapToNearest() {
    final count = widget.pages.length;
    if (count == 0) return;
    final step = (2 * math.pi) / count;
    final snapped = (_rotationAngle / step).round() * step;

    _snapAnim = Tween<double>(
      begin: _rotationAngle,
      end: snapped,
    ).animate(CurvedAnimation(parent: _snapCtrl, curve: Curves.easeOutCubic));

    _snapCtrl.forward(from: 0);
  }

  void _dismissWith([int? pageIndex]) {
    HapticFeedback.lightImpact();
    _snapCtrl.stop();
    _openCtrl.reverse().then((_) {
      if (!mounted) return;
      Navigator.of(context).pop();
      if (pageIndex != null) {
        widget.onPageSelected(pageIndex);
      }
    });
  }

  void _onPanStart(DragStartDetails details, Offset wheelCenter) {
    _snapCtrl.stop();
    final dx = details.globalPosition.dx - wheelCenter.dx;
    final dy = details.globalPosition.dy - wheelCenter.dy;
    _dragStartAngle = math.atan2(dy, dx) - _rotationAngle;
  }

  void _onPanUpdate(DragUpdateDetails details, Offset wheelCenter) {
    final dx = details.globalPosition.dx - wheelCenter.dx;
    final dy = details.globalPosition.dy - wheelCenter.dy;
    final current = math.atan2(dy, dx);
    setState(() {
      _rotationAngle = current - _dragStartAngle;
      _updateHighlightedFromAngle();
    });
  }

  @override
  Widget build(BuildContext context) {
    final size = MediaQuery.of(context).size;
    final bottomInset = MediaQuery.of(context).padding.bottom;
    final double wheelRadius = math.min(size.width * 0.42, 170.0);
    final Offset wheelCenter = Offset(
      size.width / 2,
      size.height - bottomInset - 86 - wheelRadius,
    );

    final int count = widget.pages.length;
    final double step = count > 0 ? (2 * math.pi) / count : 0.0;
    final activeItem = widget.pages.firstWhere(
      (p) => p.index == _highlightedIndex,
      orElse: () => widget.pages.first,
    );

    return Scaffold(
      backgroundColor: Colors.transparent,
      body: Stack(
        children: [
          Positioned.fill(
            child: GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTap: () => _dismissWith(),
              child: const SizedBox.expand(),
            ),
          ),
          AnimatedBuilder(
            animation: _openAnim,
            builder: (context, _) {
              final progress = _openAnim.value.clamp(0.0, 1.0);
              return Positioned(
                left: wheelCenter.dx - wheelRadius,
                top: wheelCenter.dy - wheelRadius,
                width: wheelRadius * 2,
                height: wheelRadius * 2,
                child: Transform.scale(
                  scale: 0.55 + (0.45 * progress),
                  child: Opacity(
                    opacity: progress,
                    child: GestureDetector(
                      behavior: HitTestBehavior.opaque,
                      onPanStart: (d) => _onPanStart(d, wheelCenter),
                      onPanUpdate: (d) => _onPanUpdate(d, wheelCenter),
                      onPanEnd: (_) => _snapToNearest(),
                      child: ClipOval(
                        child: BackdropFilter(
                          filter: ImageFilter.blur(sigmaX: 16, sigmaY: 16),
                          child: Container(
                            decoration: BoxDecoration(
                              shape: BoxShape.circle,
                              gradient: RadialGradient(
                                colors: [
                                  const Color(0xFF0F172A).withValues(alpha: 0.58),
                                  const Color(0xFF0F766E).withValues(alpha: 0.34),
                                  const Color(0xFF020617).withValues(alpha: 0.78),
                                ],
                              ),
                              border: Border.all(
                                color: const Color(0xFF5EEAD4)
                                    .withValues(alpha: 0.55),
                                width: 1.6,
                              ),
                            ),
                            child: Stack(
                              alignment: Alignment.center,
                              children: [
                                Positioned.fill(
                                  child: CustomPaint(
                                    painter: _RotaryDialPainter(
                                      rotation: _rotationAngle,
                                      accentColor: activeItem.color,
                                    ),
                                  ),
                                ),
                                ...List.generate(count, (i) {
                                  final page = widget.pages[i];
                                  final angle = -math.pi / 2 +
                                      (i * step) +
                                      _rotationAngle;
                                  final orbitRadius = wheelRadius * 0.65;
                                  final dx = math.cos(angle) * orbitRadius;
                                  final dy = math.sin(angle) * orbitRadius;
                                  final isFocused =
                                      _highlightedIndex == page.index;

                                  return Transform.translate(
                                    offset: Offset(dx, dy),
                                    child: OverflowBox(
                                      maxWidth: 96,
                                      maxHeight: 92,
                                      child: GestureDetector(
                                        behavior: HitTestBehavior.opaque,
                                        onTap: () => _dismissWith(page.index),
                                        child: Column(
                                          mainAxisSize: MainAxisSize.min,
                                          children: [
                                            AnimatedContainer(
                                              duration: const Duration(
                                                milliseconds: 160,
                                              ),
                                              width: isFocused ? 54 : 46,
                                              height: isFocused ? 54 : 46,
                                              decoration: BoxDecoration(
                                                shape: BoxShape.circle,
                                                color: isFocused
                                                    ? page.color
                                                    : Colors.white.withValues(
                                                        alpha: 0.14,
                                                      ),
                                                border: Border.all(
                                                  color: isFocused
                                                      ? Colors.white
                                                      : page.color.withValues(
                                                          alpha: 0.78,
                                                        ),
                                                  width: isFocused ? 2.2 : 1.4,
                                                ),
                                              ),
                                              child: Icon(
                                                page.icon,
                                                color: Colors.white,
                                                size: isFocused ? 26 : 22,
                                              ),
                                            ),
                                            const SizedBox(height: 3),
                                            Container(
                                              padding: const EdgeInsets.symmetric(
                                                horizontal: 7,
                                                vertical: 1.5,
                                              ),
                                              decoration: BoxDecoration(
                                                color: isFocused
                                                    ? const Color(0xFF0F172A)
                                                        .withValues(alpha: 0.92)
                                                    : const Color(0xFF020617)
                                                        .withValues(alpha: 0.55),
                                                borderRadius:
                                                    BorderRadius.circular(8),
                                              ),
                                              child: Text(
                                                page.title,
                                                maxLines: 1,
                                                softWrap: false,
                                                style: TextStyle(
                                                  color: isFocused
                                                      ? const Color(0xFF5EEAD4)
                                                      : Colors.white70,
                                                  fontSize:
                                                      isFocused ? 10.5 : 9.5,
                                                  fontWeight: FontWeight.bold,
                                                ),
                                              ),
                                            ),
                                          ],
                                        ),
                                      ),
                                    ),
                                  );
                                }),
                                GestureDetector(
                                  behavior: HitTestBehavior.opaque,
                                  onTap: () => _dismissWith(_highlightedIndex),
                                  child: Container(
                                    width: wheelRadius * 0.54,
                                    height: wheelRadius * 0.54,
                                    decoration: BoxDecoration(
                                      shape: BoxShape.circle,
                                      color: const Color(0xFF0F172A)
                                          .withValues(alpha: 0.88),
                                      border: Border.all(
                                        color: activeItem.color
                                            .withValues(alpha: 0.75),
                                        width: 1.5,
                                      ),
                                    ),
                                    child: Column(
                                      mainAxisAlignment:
                                          MainAxisAlignment.center,
                                      children: [
                                        Icon(
                                          activeItem.icon,
                                          color: activeItem.color,
                                          size: 22,
                                        ),
                                        const SizedBox(height: 3),
                                        Text(
                                          activeItem.title,
                                          maxLines: 1,
                                          overflow: TextOverflow.ellipsis,
                                          style: const TextStyle(
                                            color: Colors.white,
                                            fontSize: 11,
                                            fontWeight: FontWeight.bold,
                                          ),
                                        ),
                                        const Text(
                                          'ادخل',
                                          style: TextStyle(
                                            color: Color(0xFF5EEAD4),
                                            fontSize: 9.5,
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              );
            },
          ),
        ],
      ),
    );
  }
}

class _RotaryDialPainter extends CustomPainter {
  final double rotation;
  final Color accentColor;

  _RotaryDialPainter({
    required this.rotation,
    required this.accentColor,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height / 2);
    final radius = size.width / 2;

    final ringPaint = Paint()
      ..color = Colors.white.withValues(alpha: 0.14)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.2;
    canvas.drawCircle(center, radius * 0.65, ringPaint);

    final pointerPaint = Paint()
      ..color = accentColor
      ..style = PaintingStyle.fill;
    final path = Path()
      ..moveTo(center.dx, 6)
      ..lineTo(center.dx - 7, 16)
      ..lineTo(center.dx + 7, 16)
      ..close();
    canvas.drawPath(path, pointerPaint);

    final tickPaint = Paint()
      ..color = Colors.white.withValues(alpha: 0.22)
      ..strokeWidth = 1.3
      ..strokeCap = StrokeCap.round;

    const int ticks = 24;
    for (int i = 0; i < ticks; i++) {
      final a = (i * (2 * math.pi / ticks)) + rotation;
      final p1 = Offset(
        center.dx + math.cos(a) * (radius - 10),
        center.dy + math.sin(a) * (radius - 10),
      );
      final p2 = Offset(
        center.dx + math.cos(a) * (radius - 4),
        center.dy + math.sin(a) * (radius - 4),
      );
      canvas.drawLine(p1, p2, tickPaint);
    }
  }

  @override
  bool shouldRepaint(covariant _RotaryDialPainter oldDelegate) {
    return oldDelegate.rotation != rotation ||
        oldDelegate.accentColor != accentColor;
  }
}