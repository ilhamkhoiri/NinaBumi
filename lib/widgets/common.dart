import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../core/sleep_analyzer.dart';
import '../models/sleep_models.dart';
import '../theme/app_theme.dart';

/// Latar langit malam berbintang dengan siluet perbukitan bumi.
class NightSkyBackground extends StatelessWidget {
  final Widget child;
  final bool showHills;
  const NightSkyBackground(
      {super.key, required this.child, this.showHills = true});

  @override
  Widget build(BuildContext context) {
    return Stack(
      children: [
        Positioned.fill(
          child: CustomPaint(painter: _SkyPainter(showHills: showHills)),
        ),
        child,
      ],
    );
  }
}

class _SkyPainter extends CustomPainter {
  final bool showHills;
  _SkyPainter({required this.showHills});

  @override
  void paint(Canvas canvas, Size size) {
    final rect = Offset.zero & size;
    canvas.drawRect(
      rect,
      Paint()
        ..shader = const LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [Color(0xFF070F1C), NbColors.night, Color(0xFF13283A)],
        ).createShader(rect),
    );
    final rnd = math.Random(7);
    final star = Paint()..color = Colors.white;
    for (var i = 0; i < 70; i++) {
      final dx = rnd.nextDouble() * size.width;
      final dy = rnd.nextDouble() * size.height * 0.6;
      star.color = Colors.white.withValues(alpha: 0.15 + rnd.nextDouble() * 0.5);
      canvas.drawCircle(Offset(dx, dy), rnd.nextDouble() * 1.3 + 0.3, star);
    }
    // Bulan
    final moonC = Offset(size.width * 0.82, size.height * 0.08);
    canvas.drawCircle(moonC, 46,
        Paint()..color = NbColors.moon.withValues(alpha: 0.06));
    canvas.drawCircle(moonC, 30,
        Paint()..color = NbColors.moon.withValues(alpha: 0.10));
    canvas.drawCircle(moonC, 16, Paint()..color = NbColors.moon.withValues(alpha: 0.85));
    canvas.drawCircle(moonC.translate(6, -4), 14, Paint()..color = const Color(0xFF070F1C));

    if (!showHills) return;
    void hill(double baseY, double amp, Color c, double phase) {
      final p = Path()..moveTo(0, size.height);
      for (double x = 0; x <= size.width; x += 8) {
        final y = baseY +
            math.sin(x / size.width * math.pi * 2 + phase) * amp +
            math.sin(x / size.width * math.pi * 5 + phase * 2) * amp * 0.3;
        p.lineTo(x, y);
      }
      p
        ..lineTo(size.width, size.height)
        ..close();
      canvas.drawPath(p, Paint()..color = c);
    }

    hill(size.height * 0.86, 18, const Color(0xFF16323A), 0.6);
    hill(size.height * 0.92, 14, const Color(0xFF1B3D3A), 2.1);
  }

  @override
  bool shouldRepaint(covariant _SkyPainter old) => old.showHills != showHills;
}

/// Cincin skor tidur.
class ScoreRing extends StatelessWidget {
  final int score;
  final double size;
  final String? label;
  const ScoreRing({super.key, required this.score, this.size = 150, this.label});

  @override
  Widget build(BuildContext context) {
    final color = NbColors.score(score);
    return SizedBox(
      width: size,
      height: size,
      child: CustomPaint(
        painter: _RingPainter(score / 100, color),
        child: Center(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text('$score',
                  key: const Key('score_value'),
                  style: TextStyle(
                      fontSize: size * 0.28,
                      fontWeight: FontWeight.w700,
                      color: NbColors.text)),
              if (label != null)
                Text(label!,
                    style: TextStyle(fontSize: size * 0.09, color: color)),
            ],
          ),
        ),
      ),
    );
  }
}

class _RingPainter extends CustomPainter {
  final double value;
  final Color color;
  _RingPainter(this.value, this.color);

  @override
  void paint(Canvas canvas, Size size) {
    final stroke = size.width * 0.08;
    final rect = Rect.fromLTWH(stroke / 2, stroke / 2, size.width - stroke,
        size.height - stroke);
    canvas.drawArc(
        rect,
        0,
        math.pi * 2,
        false,
        Paint()
          ..color = Colors.white10
          ..style = PaintingStyle.stroke
          ..strokeWidth = stroke);
    canvas.drawArc(
        rect,
        -math.pi / 2,
        math.pi * 2 * value.clamp(0, 1),
        false,
        Paint()
          ..color = color
          ..style = PaintingStyle.stroke
          ..strokeCap = StrokeCap.round
          ..strokeWidth = stroke);
  }

  @override
  bool shouldRepaint(covariant _RingPainter old) =>
      old.value != value || old.color != color;
}

/// Hipnogram: grafik tahapan tidur sepanjang malam.
class Hypnogram extends StatelessWidget {
  final SleepReport report;
  final double height;
  const Hypnogram({super.key, required this.report, this.height = 160});

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SizedBox(
          height: height,
          child: Row(
            children: [
              Column(
                mainAxisAlignment: MainAxisAlignment.spaceAround,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: _order
                    .map((s) => Text(s.label,
                        style: const TextStyle(
                            fontSize: 10, color: NbColors.textDim)))
                    .toList(),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: CustomPaint(
                  painter: _HypnoPainter(report),
                  size: Size.infinite,
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 6),
        Padding(
          padding: const EdgeInsets.only(left: 52),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(_hm(report.start),
                  style:
                      const TextStyle(fontSize: 11, color: NbColors.textDim)),
              Text(_hm(report.end),
                  style:
                      const TextStyle(fontSize: 11, color: NbColors.textDim)),
            ],
          ),
        ),
      ],
    );
  }

  static const _order = [
    SleepStage.awake,
    SleepStage.rem,
    SleepStage.light,
    SleepStage.deep
  ];

  static String _hm(DateTime t) =>
      '${t.hour.toString().padLeft(2, '0')}:${t.minute.toString().padLeft(2, '0')}';
}

class _HypnoPainter extends CustomPainter {
  final SleepReport report;
  _HypnoPainter(this.report);

  @override
  void paint(Canvas canvas, Size size) {
    final total = report.stages.length;
    if (total == 0) return;
    final rowH = size.height / 4;
    int row(SleepStage s) => Hypnogram._order.indexOf(s);
    for (final seg in report.segments) {
      final x0 = seg.startMinute / total * size.width;
      final x1 = seg.endMinute / total * size.width;
      final r = row(seg.stage);
      final rect = RRect.fromRectAndRadius(
        Rect.fromLTRB(x0, r * rowH + rowH * 0.2, math.max(x1, x0 + 1),
            r * rowH + rowH * 0.8),
        const Radius.circular(3),
      );
      canvas.drawRRect(rect, Paint()..color = NbColors.stage(seg.stage));
    }
  }

  @override
  bool shouldRepaint(covariant _HypnoPainter old) => old.report != report;
}

/// Kartu metrik kecil.
class MetricTile extends StatelessWidget {
  final String title;
  final String value;
  final IconData icon;
  final Color? color;
  final String? valueKey;
  const MetricTile({
    super.key,
    required this.title,
    required this.value,
    required this.icon,
    this.color,
    this.valueKey,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: NbColors.card,
        borderRadius: BorderRadius.circular(18),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, size: 20, color: color ?? NbColors.forest),
          const SizedBox(height: 8),
          Text(value,
              key: valueKey == null ? null : Key(valueKey!),
              style: const TextStyle(
                  fontSize: 18,
                  fontWeight: FontWeight.w700,
                  color: NbColors.text)),
          const SizedBox(height: 2),
          Text(title,
              style: const TextStyle(fontSize: 12, color: NbColors.textDim)),
        ],
      ),
    );
  }
}

String formatDuration(int minutes) {
  final h = minutes ~/ 60;
  final m = minutes % 60;
  if (h == 0) return '${m}m';
  return '${h}j ${m}m';
}

String hhmm(DateTime t) =>
    '${t.hour.toString().padLeft(2, '0')}:${t.minute.toString().padLeft(2, '0')}';

const _hari = ['Senin', 'Selasa', 'Rabu', 'Kamis', 'Jumat', 'Sabtu', 'Minggu'];
const _bulan = [
  'Jan', 'Feb', 'Mar', 'Apr', 'Mei', 'Jun',
  'Jul', 'Agu', 'Sep', 'Okt', 'Nov', 'Des'
];

String formatDate(DateTime t) =>
    '${_hari[t.weekday - 1]}, ${t.day} ${_bulan[t.month - 1]} ${t.year}';

String formatShortDate(DateTime t) => '${t.day} ${_bulan[t.month - 1]}';
