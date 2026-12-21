import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../core/sleep_analyzer.dart';
import '../models/sleep_models.dart';
import '../services/app_controller.dart';
import '../theme/app_theme.dart';

/// Latar atmosferik "Nocturne Serenity": Midnight canvas dengan pendar cahaya
/// Lavender & Mint bioluminescent yang menenangkan saraf optik.
class NightSkyBackground extends StatelessWidget {
  final Widget child;
  final bool showHills;
  const NightSkyBackground({
    super.key,
    required this.child,
    this.showHills = false,
  });

  @override
  Widget build(BuildContext context) {
    return Stack(
      children: [
        Positioned.fill(
          child: CustomPaint(painter: _NocturnePainter(showHills: showHills)),
        ),
        child,
      ],
    );
  }
}

class _NocturnePainter extends CustomPainter {
  final bool showHills;
  _NocturnePainter({required this.showHills});

  @override
  void paint(Canvas canvas, Size size) {
    final rect = Offset.zero & size;
    canvas.drawRect(
      rect,
      Paint()
        ..shader = const LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [
            NbColors.surfaceLowest,
            NbColors.surface,
            Color(0xFF0E1832),
          ],
        ).createShader(rect),
    );

    // Ambient Lavender Glow (atas tengah)
    final lavCenter = Offset(size.width * 0.45, size.height * 0.14);
    canvas.drawCircle(
      lavCenter,
      size.width * 0.65,
      Paint()
        ..shader = RadialGradient(
          colors: [
            NbColors.primary.withValues(alpha: 0.14),
            NbColors.softPurple.withValues(alpha: 0.05),
            Colors.transparent,
          ],
        ).createShader(
            Rect.fromCircle(center: lavCenter, radius: size.width * 0.65)),
    );

    // Ambient Mint Glow (tengah kanan)
    final mintCenter = Offset(size.width * 0.88, size.height * 0.46);
    canvas.drawCircle(
      mintCenter,
      size.width * 0.52,
      Paint()
        ..shader = RadialGradient(
          colors: [
            NbColors.tertiary.withValues(alpha: 0.10),
            Colors.transparent,
          ],
        ).createShader(
            Rect.fromCircle(center: mintCenter, radius: size.width * 0.52)),
    );

    // Bintang mikro yang sangat halus
    final rnd = math.Random(13);
    final star = Paint();
    for (var i = 0; i < 38; i++) {
      final dx = rnd.nextDouble() * size.width;
      final dy = rnd.nextDouble() * size.height * 0.48;
      star.color =
          NbColors.onSurface.withValues(alpha: 0.08 + rnd.nextDouble() * 0.22);
      canvas.drawCircle(Offset(dx, dy), rnd.nextDouble() * 1.1 + 0.3, star);
    }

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

    hill(size.height * 0.88, 14, const Color(0xFF111C38), 0.7);
    hill(size.height * 0.93, 10, const Color(0xFF152242), 2.2);
  }

  @override
  bool shouldRepaint(covariant _NocturnePainter old) =>
      old.showHills != showHills;
}

/// Kartu Kaca (Frosted Glass Container) sesuai DESIGN.md Level 1 / Level 2.
class GlassCard extends StatelessWidget {
  final Widget child;
  final EdgeInsetsGeometry padding;
  final VoidCallback? onTap;
  final Color? backgroundColor;
  final Color? borderColor;
  final double borderRadius;
  final bool elevatedGlow;

  const GlassCard({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.all(18),
    this.onTap,
    this.backgroundColor,
    this.borderColor,
    this.borderRadius = 22,
    this.elevatedGlow = false,
  });

  @override
  Widget build(BuildContext context) {
    final bg = backgroundColor ??
        (elevatedGlow
            ? NbColors.glassElevated
            : NbColors.surfaceContainer.withValues(alpha: 0.72));
    final border = borderColor ?? NbColors.glassBorder;
    final box = Container(
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(borderRadius),
        border: Border.all(color: border, width: 1),
        boxShadow: elevatedGlow
            ? [
                BoxShadow(
                  color: NbColors.primary.withValues(alpha: 0.14),
                  blurRadius: 28,
                  offset: const Offset(0, 10),
                )
              ]
            : null,
      ),
      child: Material(
        color: Colors.transparent,
        child: onTap != null
            ? InkWell(
                borderRadius: BorderRadius.circular(borderRadius),
                onTap: onTap,
                child: Padding(padding: padding, child: child),
              )
            : Padding(padding: padding, child: child),
      ),
    );
    final k = key;
    if (k is ValueKey<String>) {
      return Semantics(
        identifier: k.value,
        child: box,
      );
    }
    return box;
  }
}

/// Top Header Bar Ninabumi (Logo Bulan & Bumi, Subjudul, Badge Streak 🔥, Avatar).
class NinabumiTopBar extends StatelessWidget {
  final String sectionTitle;
  final VoidCallback? onAvatarTap;
  final Widget? trailingAction;

  const NinabumiTopBar({
    super.key,
    required this.sectionTitle,
    this.onAvatarTap,
    this.trailingAction,
  });

  @override
  Widget build(BuildContext context) {
    final c = AppController.instance;
    return ListenableBuilder(
      listenable: c,
      builder: (context, _) {
        final initials = c.profile.name.trim().isEmpty
            ? 'NB'
            : c.profile.name
                .trim()
                .split(RegExp(r'\s+'))
                .take(2)
                .map((s) => s[0].toUpperCase())
                .join();
        return Padding(
          padding: const EdgeInsets.fromLTRB(20, 8, 20, 8),
          child: Row(
            children: [
              // Brand Logo Ninabumi
              Container(
                width: 36,
                height: 36,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  gradient: const LinearGradient(
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                    colors: [NbColors.primary, NbColors.tertiary],
                  ),
                  boxShadow: [
                    BoxShadow(
                      color: NbColors.primary.withValues(alpha: 0.25),
                      blurRadius: 12,
                    ),
                  ],
                ),
                child: const Icon(
                  Icons.nights_stay_rounded,
                  size: 20,
                  color: NbColors.onPrimary,
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Ninabumi',
                      style: NbTheme.heading(
                        fontSize: 17,
                        fontWeight: FontWeight.w700,
                        color: NbColors.onSurface,
                        height: 1.1,
                      ),
                    ),
                    Text(
                      sectionTitle,
                      style: const TextStyle(
                        fontSize: 11,
                        color: NbColors.onSurfaceVariant,
                      ),
                    ),
                  ],
                ),
              ),
              if (trailingAction != null) ...[
                trailingAction!,
                const SizedBox(width: 8),
              ],
              // Streak Pill 🔥
              Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 11, vertical: 6),
                decoration: BoxDecoration(
                  color: NbColors.secondaryContainer.withValues(alpha: 0.45),
                  borderRadius: BorderRadius.circular(999),
                  border: Border.all(color: NbColors.glassBorder),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Text('🔥', style: TextStyle(fontSize: 13)),
                    const SizedBox(width: 4),
                    Text(
                      '${c.profile.currentStreak} Hari',
                      style: NbTheme.heading(
                        fontSize: 11.5,
                        fontWeight: FontWeight.w600,
                        color: NbColors.warmCream,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              // Avatar
              InkWell(
                onTap: onAvatarTap,
                borderRadius: BorderRadius.circular(999),
                child: Container(
                  width: 35,
                  height: 35,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: NbColors.surfaceHighest,
                    border: Border.all(
                      color: NbColors.primary.withValues(alpha: 0.45),
                      width: 1.5,
                    ),
                  ),
                  child: Center(
                    child: Text(
                      initials,
                      style: NbTheme.heading(
                        fontSize: 12,
                        fontWeight: FontWeight.w700,
                        color: NbColors.primary,
                      ),
                    ),
                  ),
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}

/// Cincin Skor Tidur dengan gradien Lavender -> Soft Purple -> Mint sesuai DESIGN.md.
class ScoreRing extends StatelessWidget {
  final int score;
  final double size;
  final String? label;
  final String subtitle;

  const ScoreRing({
    super.key,
    required this.score,
    this.size = 132,
    this.label,
    this.subtitle = 'dari 100',
  });

  @override
  Widget build(BuildContext context) {
    final color = NbColors.score(score);
    return SizedBox(
      width: size,
      height: size,
      child: CustomPaint(
        painter: _GradientRingPainter(score / 100),
        child: Center(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                '$score',
                key: const Key('score_value'),
                style: NbTheme.heading(
                  fontSize: size * 0.31,
                  fontWeight: FontWeight.w800,
                  color: NbColors.onSurface,
                  height: 1.05,
                  letterSpacing: -1,
                ),
              ),
              if (size >= 72)
                Text(
                  label ?? subtitle,
                  style: TextStyle(
                    fontSize: math.max(9.5, size * 0.085),
                    color: label != null ? color : NbColors.onSurfaceVariant,
                    fontWeight:
                        label != null ? FontWeight.w600 : FontWeight.w500,
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

class _GradientRingPainter extends CustomPainter {
  final double value;
  _GradientRingPainter(this.value);

  @override
  void paint(Canvas canvas, Size size) {
    final stroke = math.max(4.5, size.width * 0.085);
    final rect = Rect.fromLTWH(
      stroke / 2,
      stroke / 2,
      size.width - stroke,
      size.height - stroke,
    );
    canvas.drawArc(
      rect,
      0,
      math.pi * 2,
      false,
      Paint()
        ..color = Colors.white.withValues(alpha: 0.07)
        ..style = PaintingStyle.stroke
        ..strokeWidth = stroke,
    );
    final sweep = math.pi * 2 * value.clamp(0.0, 1.0);
    if (sweep <= 0) return;

    final shader = const SweepGradient(
      startAngle: -math.pi / 2,
      endAngle: math.pi * 1.5,
      colors: [
        NbColors.primary,
        NbColors.softPurple,
        NbColors.tertiary,
        NbColors.primary,
      ],
    ).createShader(rect);

    canvas.drawArc(
      rect,
      -math.pi / 2,
      sweep,
      false,
      Paint()
        ..shader = shader
        ..style = PaintingStyle.stroke
        ..strokeCap = StrokeCap.round
        ..strokeWidth = stroke,
    );
  }

  @override
  bool shouldRepaint(covariant _GradientRingPainter old) => old.value != value;
}

/// Hipnogram tahapan tidur sepanjang malam.
class Hypnogram extends StatelessWidget {
  final SleepReport report;
  final double height;
  const Hypnogram({super.key, required this.report, this.height = 156});

  static const _order = [
    SleepStage.awake,
    SleepStage.rem,
    SleepStage.light,
    SleepStage.deep,
  ];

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
                    .map((s) => Text(
                          s.label,
                          style: const TextStyle(
                            fontSize: 10.5,
                            color: NbColors.onSurfaceVariant,
                          ),
                        ))
                    .toList(),
              ),
              const SizedBox(width: 10),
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
              Text(hhmm(report.start),
                  style: const TextStyle(
                      fontSize: 11, color: NbColors.onSurfaceVariant)),
              Text(hhmm(report.end),
                  style: const TextStyle(
                      fontSize: 11, color: NbColors.onSurfaceVariant)),
            ],
          ),
        ),
      ],
    );
  }
}

class _HypnoPainter extends CustomPainter {
  final SleepReport report;
  _HypnoPainter(this.report);

  @override
  void paint(Canvas canvas, Size size) {
    final total = report.stages.length;
    if (total == 0) return;
    final rowH = size.height / 4;
    // Garis bantu horizontal tipis
    final guidePaint = Paint()
      ..color = Colors.white.withValues(alpha: 0.05)
      ..strokeWidth = 1;
    for (var r = 0; r < 4; r++) {
      final y = r * rowH + rowH * 0.5;
      canvas.drawLine(Offset(0, y), Offset(size.width, y), guidePaint);
    }

    int row(SleepStage s) => Hypnogram._order.indexOf(s);
    for (final seg in report.segments) {
      final x0 = seg.startMinute / total * size.width;
      final x1 = seg.endMinute / total * size.width;
      final r = row(seg.stage);
      final rect = RRect.fromRectAndRadius(
        Rect.fromLTRB(
          x0,
          r * rowH + rowH * 0.2,
          math.max(x1, x0 + 1.5),
          r * rowH + rowH * 0.8,
        ),
        const Radius.circular(4),
      );
      canvas.drawRRect(rect, Paint()..color = NbColors.stage(seg.stage));
    }
  }

  @override
  bool shouldRepaint(covariant _HypnoPainter old) => old.report != report;
}

/// Kartu metrik ringkas.
class MetricTile extends StatelessWidget {
  final String title;
  final String value;
  final IconData icon;
  final Color? color;
  final String? valueKey;
  final String? subtitle;

  const MetricTile({
    super.key,
    required this.title,
    required this.value,
    required this.icon,
    this.color,
    this.valueKey,
    this.subtitle,
  });

  @override
  Widget build(BuildContext context) {
    final accent = color ?? NbColors.primary;
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: NbColors.surfaceContainer.withValues(alpha: 0.72),
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: NbColors.glassBorder),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  title,
                  style: const TextStyle(
                    fontSize: 11.5,
                    color: NbColors.onSurfaceVariant,
                  ),
                  overflow: TextOverflow.ellipsis,
                ),
              ),
              Icon(icon, size: 16, color: accent),
            ],
          ),
          const SizedBox(height: 8),
          Text(
            value,
            key: valueKey == null ? null : Key(valueKey!),
            style: NbTheme.heading(
              fontSize: 20,
              fontWeight: FontWeight.w700,
              color: NbColors.onSurface,
            ),
          ),
          if (subtitle != null) ...[
            const SizedBox(height: 3),
            Text(
              subtitle!,
              style: TextStyle(fontSize: 11, color: accent),
              overflow: TextOverflow.ellipsis,
            ),
          ],
        ],
      ),
    );
  }
}

/// Disclaimer Wellness & Non-Medis sesuai PRD Bagian 20 & Persyaratan Play Store.
class MedicalDisclaimerBanner extends StatelessWidget {
  const MedicalDisclaimerBanner({super.key});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: NbColors.surfaceLow.withValues(alpha: 0.6),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: NbColors.glassBorder),
      ),
      child: const Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(
            Icons.verified_user_outlined,
            size: 16,
            color: NbColors.onSurfaceVariant,
          ),
          SizedBox(width: 10),
          Expanded(
            child: Text(
              'Catatan Kepatuhan: Ninabumi adalah pendamping kebugaran & istirahat harian, bukan alat medis diagnostik. Skor dan insight bersifat indikator kebiasaan gaya hidup sehat.',
              style: TextStyle(
                fontSize: 11,
                color: NbColors.onSurfaceVariant,
                height: 1.4,
              ),
            ),
          ),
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

String formatDurationLong(int minutes) {
  final h = minutes ~/ 60;
  final m = minutes % 60;
  if (h == 0) return '$m Menit';
  return '$h Jam ${m.toString().padLeft(2, '0')} Menit';
}

String hhmm(DateTime t) =>
    '${t.hour.toString().padLeft(2, '0')}:${t.minute.toString().padLeft(2, '0')}';

String hhmmFromParts(int h, int m) =>
    '${h.toString().padLeft(2, '0')}:${m.toString().padLeft(2, '0')}';

const _hari = ['Senin', 'Selasa', 'Rabu', 'Kamis', 'Jumat', 'Sabtu', 'Minggu'];
const _hariPendek = ['Sen', 'Sel', 'Rab', 'Kam', 'Jum', 'Sab', 'Min'];
const _bulan = [
  'Jan', 'Feb', 'Mar', 'Apr', 'Mei', 'Jun',
  'Jul', 'Agu', 'Sep', 'Okt', 'Nov', 'Des',
];

String shortDayName(int weekday) => _hariPendek[(weekday - 1) % 7];

String formatDate(DateTime t) =>
    '${_hari[t.weekday - 1]}, ${t.day} ${_bulan[t.month - 1]} ${t.year}';

String formatShortDate(DateTime t) => '${t.day} ${_bulan[t.month - 1]}';

/// Dialog ajakan membuat/masuk akun saat Mode Tamu mencoba fitur terkunci.
Future<void> showGuestUpgradeDialog(
  BuildContext context, {
  required String featureName,
  required VoidCallback onOpenAuth,
}) async {
  await showDialog<void>(
    context: context,
    builder: (ctx) => AlertDialog(
      backgroundColor: NbColors.surfaceContainer,
      title: const Row(
        children: [
          Icon(Icons.lock_outline_rounded, color: NbColors.primary),
          SizedBox(width: 10),
          Expanded(child: Text('Fitur Akun Terverifikasi')),
        ],
      ),
      content: Text(
        'Anda sedang berada di Mode Tamu. Buat akun atau masuk dengan email (verifikasi Gmail) untuk membuka "$featureName" dan menyinkronkan data tidur ke cloud pribadi Anda.',
        style: const TextStyle(fontSize: 13, height: 1.45),
      ),
      actions: [
        Semantics(
          identifier: 'btn_guest_later',
          child: TextButton(
            key: const Key('btn_guest_later'),
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Nanti Saja'),
          ),
        ),
        Semantics(
          identifier: 'btn_guest_upgrade_auth',
          child: FilledButton(
            key: const Key('btn_guest_upgrade_auth'),
            onPressed: () {
              Navigator.pop(ctx);
              onOpenAuth();
            },
            child: const Text('Daftar / Masuk'),
          ),
        ),
      ],
    ),
  );
}
