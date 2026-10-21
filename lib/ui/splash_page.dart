import 'dart:async';
import 'dart:math' as math;

import 'package:audioplayers/audioplayers.dart';
import 'package:flutter/material.dart';

/// XBOX 开机画面风格启动页：
/// 黑底 + 中央绿色发光球体 + 四周光点汇合 + 「VPS / Video Purchase S」标识，
/// 启动时播放 Peter Parker 进站音效，随后进入主页。
class SplashPage extends StatefulWidget {
  final VoidCallback onDone;
  const SplashPage({super.key, required this.onDone});

  @override
  State<SplashPage> createState() => _SplashPageState();
}

class _SplashPageState extends State<SplashPage>
    with SingleTickerProviderStateMixin {
  late final AnimationController _ctrl; // 循环：球体呼吸 + 汇合光
  late final AnimationController _reveal; // 一次性：文字渐显
  Timer? _timer;
  final AudioPlayer _player = AudioPlayer();

  @override
  void initState() {
    super.initState();
    _ctrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 2200),
    )..repeat();
    _reveal = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 900),
    )..forward();
    _timer = Timer(const Duration(milliseconds: 2600), widget.onDone);
    _playSound();
  }

  /// 播放 Peter Parker 进站音效（素材缺失或播放失败时静默跳过）。
  Future<void> _playSound() async {
    try {
      await _player.setReleaseMode(ReleaseMode.stop);
      await _player.play(AssetSource('audio/peter_parker.mp3'));
    } catch (_) {
      // 素材未就绪时静默忽略，不阻塞启动流程。
    }
  }

  @override
  void dispose() {
    _timer?.cancel();
    _ctrl.dispose();
    _reveal.dispose();
    _player.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFF050505),
      body: Stack(
        children: [
          // 环境微光
          Positioned.fill(
            child: AnimatedBuilder(
              animation: _ctrl,
              builder: (context, _) => CustomPaint(
                painter: _AmbientPainter(progress: _ctrl.value),
              ),
            ),
          ),
          Center(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                // XBOX 式绿色发光球体
                SizedBox(
                  width: 190,
                  height: 190,
                  child: AnimatedBuilder(
                    animation: _ctrl,
                    builder: (context, _) {
                      final t = _ctrl.value;
                      // 呼吸：光晕大小 1.0 -> 1.18
                      final halo =
                          1.0 + 0.18 * (0.5 - 0.5 * math.cos(t * 2 * math.pi));
                      return Stack(
                        alignment: Alignment.center,
                        children: [
                          // 外发光层
                          Container(
                            width: 190 * halo,
                            height: 190 * halo,
                            decoration: BoxDecoration(
                              shape: BoxShape.circle,
                              gradient: RadialGradient(
                                colors: [
                                  const Color(0xFF3FD93F)
                                      .withValues(alpha: 0.34),
                                  const Color(0xFF0E7A0E)
                                      .withValues(alpha: 0.0),
                                ],
                              ),
                            ),
                          ),
                          // 球体主体（顶部高光 -> 底部深绿）
                          Container(
                            width: 128,
                            height: 128,
                            decoration: BoxDecoration(
                              shape: BoxShape.circle,
                              gradient: const RadialGradient(
                                center: Alignment(-0.35, -0.45),
                                radius: 1.25,
                                colors: [
                                  Color(0xFF5BE85B),
                                  Color(0xFF1DBE1D),
                                  Color(0xFF0E6E0E),
                                ],
                                stops: [0.0, 0.55, 1.0],
                              ),
                              boxShadow: [
                                BoxShadow(
                                  color: const Color(0xFF2BD62B)
                                      .withValues(alpha: 0.55),
                                  blurRadius: 46,
                                  spreadRadius: 6,
                                ),
                              ],
                            ),
                            child: const Center(
                              child: Text(
                                'VPS',
                                style: TextStyle(
                                  fontSize: 40,
                                  fontWeight: FontWeight.w800,
                                  letterSpacing: 4,
                                  color: Colors.white,
                                  shadows: [
                                    Shadow(
                                      color: Color(0x66000000),
                                      blurRadius: 12,
                                      offset: Offset(0, 3),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          ),
                        ],
                      );
                    },
                  ),
                ),
                const SizedBox(height: 34),
                FadeTransition(
                  opacity: CurvedAnimation(
                      parent: _reveal, curve: Curves.easeOutCubic),
                  child: ScaleTransition(
                    scale: Tween(begin: 1.12, end: 1.0).animate(
                        CurvedAnimation(
                            parent: _reveal, curve: Curves.easeOutCubic)),
                    child: const Column(
                      children: [
                        Text(
                          'Video Purchase S',
                          style: TextStyle(
                            fontSize: 24,
                            fontWeight: FontWeight.w700,
                            letterSpacing: 3,
                            color: Colors.white,
                          ),
                        ),
                        SizedBox(height: 10),
                        Text(
                          '链接收集器 · VPS',
                          style: TextStyle(
                            fontSize: 13,
                            letterSpacing: 4,
                            color: Color(0x73FFFFFF),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// 环境微光：四周光点向中心汇合 + 极淡绿色氛围光。
class _AmbientPainter extends CustomPainter {
  final double progress;
  const _AmbientPainter({required this.progress});

  @override
  void paint(Canvas canvas, Size size) {
    final center = size.center(Offset.zero);
    // 氛围光
    canvas.drawCircle(
      center,
      size.shortestSide * 0.55,
      Paint()
        ..shader = RadialGradient(
          colors: [
            const Color(0xFF123612).withValues(alpha: 0.5),
            const Color(0xFF123612).withValues(alpha: 0.0),
          ],
        ).createShader(Rect.fromCircle(center: center, radius: size.shortestSide * 0.55)),
    );

    // 汇合光点：8 个方向向中心收拢
    final paint = Paint()..color = const Color(0xFF7CFC7C);
    for (var i = 0; i < 8; i++) {
      final angle = i * math.pi / 4;
      final dir = Offset(math.cos(angle), math.sin(angle));
      final dist = (size.shortestSide * 0.5) * (1 - 0.72 * progress);
      final p = center + dir * dist;
      final alpha = (0.85 * (1 - 0.65 * progress)).clamp(0.0, 1.0);
      paint.color = const Color(0xFF7CFC7C).withValues(alpha: alpha);
      canvas.drawCircle(p, 2.4, paint);
    }
  }

  @override
  bool shouldRepaint(covariant _AmbientPainter oldDelegate) =>
      oldDelegate.progress != progress;
}
