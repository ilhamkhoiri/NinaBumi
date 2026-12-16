import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:google_fonts/google_fonts.dart';

import '../services/app_controller.dart';
import '../services/sound_service.dart';
import '../theme/app_theme.dart';
import '../widgets/common.dart';

/// Layar Latihan Pernapasan Terpandu (4-7-8 Tidur Nyenyak & Box Breathing 4-4-4-4).
class BreathingScreen extends StatefulWidget {
  const BreathingScreen({super.key});

  @override
  State<BreathingScreen> createState() => _BreathingScreenState();
}

class _BreathingScreenState extends State<BreathingScreen> {
  bool _is478 = true;
  int _durationMinutes = 3; // 1, 3, 5 menit
  bool _running = true;
  bool _hapticEnabled = true;
  bool _ambientRain = false;

  int _cycle = 1;
  int _phaseIndex = 0; // 0: Tarik, 1: Tahan, 2: Hembuskan, (3: Tahan untuk box)
  int _secondsLeftInPhase = 4;
  int _elapsedSeconds = 0;
  Timer? _timer;

  List<(String, String, int)> get _phases => _is478
      ? const [
          ('Tarik Napas', 'Perlahan lewat hidung', 4),
          ('Tahan Napas', 'Biarkan oksigen menenangkan', 7),
          ('Hembuskan', 'Buang lembut lewat mulut', 8),
        ]
      : const [
          ('Tarik Napas', 'Perlahan lewat hidung', 4),
          ('Tahan Napas', 'Jaga ketenangan dada', 4),
          ('Hembuskan', 'Lepaskan ketegangan bahu', 4),
          ('Tahan Kosong', 'Rasakan keheningan bumi', 4),
        ];

  int get _totalTargetCycles {
    final cycleSec = _is478 ? 19 : 16;
    return math.max(1, (_durationMinutes * 60 / cycleSec).round());
  }

  @override
  void initState() {
    super.initState();
    _startTicker();
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  void _startTicker() {
    _timer?.cancel();
    _timer = Timer.periodic(const Duration(seconds: 1), (_) {
      if (!_running || !mounted) return;
      setState(() {
        _elapsedSeconds++;
        _secondsLeftInPhase--;
        if (_secondsLeftInPhase <= 0) {
          _phaseIndex = (_phaseIndex + 1) % _phases.length;
          if (_phaseIndex == 0) {
            _cycle++;
          }
          _secondsLeftInPhase = _phases[_phaseIndex].$3;
          if (_hapticEnabled) HapticFeedback.lightImpact();
        }
        if (_elapsedSeconds >= _durationMinutes * 60) {
          _completeSession();
        }
      });
    });
  }

  Future<void> _completeSession() async {
    _running = false;
    _timer?.cancel();
    final xp = await AppController.instance
        .completeMission('breathing_3m', xpReward: 15);
    if (!mounted) return;
    await showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: NbColors.surfaceContainer,
        title: const Text('Sesi Pernapasan Selesai ✨'),
        content: Text(
          xp > 0
              ? 'Detak jantung lebih tenang dan tubuh siap menuju tidur dalam. Kamu meraih +$xp XP!'
              : 'Sesi relaksasi selesai. Selamat beristirahat dengan tenang!',
        ),
        actions: [
          FilledButton(
            onPressed: () {
              Navigator.pop(ctx);
              Navigator.pop(context);
            },
            child: const Text('Kembali'),
          ),
        ],
      ),
    );
  }

  void _switchTechnique(bool use478) {
    setState(() {
      _is478 = use478;
      _cycle = 1;
      _phaseIndex = 0;
      _elapsedSeconds = 0;
      _secondsLeftInPhase = _phases[0].$3;
    });
  }

  @override
  Widget build(BuildContext context) {
    final phase = _phases[_phaseIndex];
    final phaseTotal = phase.$3;
    final phaseProgress = 1.0 - (_secondsLeftInPhase / phaseTotal);

    // Ukuran orb membesar saat Tarik, stabil saat Tahan, mengecil saat Hembus
    double orbScale;
    if (_phaseIndex == 0) {
      orbScale = 0.72 + 0.28 * phaseProgress;
    } else if (_phaseIndex == 1) {
      orbScale = 1.0;
    } else if (_phaseIndex == 2) {
      orbScale = 1.0 - 0.28 * phaseProgress;
    } else {
      orbScale = 0.72;
    }

    return Scaffold(
      body: NightSkyBackground(
        child: SafeArea(
          child: ListView(
            padding: const EdgeInsets.fromLTRB(20, 10, 20, 32),
            children: [
              // Header
              Row(
                children: [
                  IconButton.filledTonal(
                    onPressed: () => Navigator.pop(context),
                    icon: const Icon(Icons.close_rounded, size: 20),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Latihan Pernapasan',
                          style: GoogleFonts.plusJakartaSans(
                            fontSize: 18,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        Text(
                          _is478
                              ? '● Teknik Relaksasi 4–7–8'
                              : '● Teknik Box Breathing 4–4–4–4',
                          style: const TextStyle(
                            fontSize: 11.5,
                            color: NbColors.tertiary,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 16),

              // Mode Selector Pills
              Row(
                children: [
                  Expanded(
                    child: ChoiceChip(
                      label: const Center(child: Text('4-7-8 Tidur Nyenyak')),
                      selected: _is478,
                      onSelected: (_) => _switchTechnique(true),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: ChoiceChip(
                      label: const Center(child: Text('Box Breathing 4-4-4-4')),
                      selected: !_is478,
                      onSelected: (_) => _switchTechnique(false),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 28),

              // Concentric Breathing Orb + Circular Progress
              Center(
                child: SizedBox(
                  width: 256,
                  height: 256,
                  child: Stack(
                    alignment: Alignment.center,
                    children: [
                      // Outer Track & Arc
                      SizedBox(
                        width: 248,
                        height: 248,
                        child: CircularProgressIndicator(
                          value: (_elapsedSeconds / (_durationMinutes * 60))
                              .clamp(0.0, 1.0),
                          strokeWidth: 9,
                          strokeCap: StrokeCap.round,
                          backgroundColor: Colors.white.withValues(alpha: 0.06),
                          valueColor: const AlwaysStoppedAnimation(
                              NbColors.primaryLight),
                        ),
                      ),
                      // Pulsing Inner Orb
                      AnimatedContainer(
                        duration: const Duration(milliseconds: 850),
                        curve: Curves.easeInOut,
                        width: 196 * orbScale,
                        height: 196 * orbScale,
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          gradient: RadialGradient(
                            colors: [
                              NbColors.primary.withValues(alpha: 0.30),
                              NbColors.tertiary.withValues(alpha: 0.14),
                              NbColors.surfaceHigh.withValues(alpha: 0.8),
                            ],
                          ),
                          boxShadow: [
                            BoxShadow(
                              color: NbColors.primary.withValues(alpha: 0.22),
                              blurRadius: 36,
                              spreadRadius: 4,
                            ),
                          ],
                        ),
                      ),
                      // Text Readout
                      Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text(
                            'SIKLUS $_cycle DARI $_totalTargetCycles',
                            style: const TextStyle(
                              fontSize: 10.5,
                              letterSpacing: 0.8,
                              color: NbColors.onSurfaceVariant,
                            ),
                          ),
                          const SizedBox(height: 6),
                          Text(
                            phase.$1,
                            style: GoogleFonts.plusJakartaSans(
                              fontSize: 23,
                              fontWeight: FontWeight.w700,
                              color: NbColors.warmCream,
                            ),
                          ),
                          const SizedBox(height: 4),
                          Row(
                            mainAxisSize: MainAxisSize.min,
                            crossAxisAlignment: CrossAxisAlignment.baseline,
                            textBaseline: TextBaseline.alphabetic,
                            children: [
                              Text(
                                '$_secondsLeftInPhase',
                                style: GoogleFonts.plusJakartaSans(
                                  fontSize: 46,
                                  fontWeight: FontWeight.w800,
                                ),
                              ),
                              const SizedBox(width: 4),
                              const Text('dtk',
                                  style: TextStyle(
                                      color: NbColors.onSurfaceVariant)),
                            ],
                          ),
                          const SizedBox(height: 4),
                          Text(
                            phase.$2,
                            style: const TextStyle(
                              fontSize: 12,
                              color: NbColors.onSurfaceVariant,
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 18),
              Center(
                child: Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 14, vertical: 7),
                  decoration: BoxDecoration(
                    color: NbColors.surfaceHigh,
                    borderRadius: BorderRadius.circular(999),
                  ),
                  child: const Text(
                    '🌿 Lemaskan otot bahu & rahang Anda',
                    style: TextStyle(fontSize: 12, color: NbColors.tertiary),
                  ),
                ),
              ),
              const SizedBox(height: 20),

              // Target Durasi (1, 3, 5 Menit)
              GlassCard(
                child: Column(
                  children: [
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        const Row(
                          children: [
                            Icon(Icons.timer_outlined,
                                size: 18, color: NbColors.primary),
                            SizedBox(width: 8),
                            Text('Target Durasi',
                                style: TextStyle(fontWeight: FontWeight.w700)),
                          ],
                        ),
                        Container(
                          padding: const EdgeInsets.symmetric(
                              horizontal: 9, vertical: 4),
                          decoration: BoxDecoration(
                            color: NbColors.surfaceHighest,
                            borderRadius: BorderRadius.circular(999),
                          ),
                          child: const Text(
                            '★ +15 XP Misi Tidur',
                            style: TextStyle(
                                fontSize: 10.5, color: NbColors.tertiary),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 12),
                    Row(
                      children: [1, 3, 5].map((m) {
                        final sel = _durationMinutes == m;
                        return Expanded(
                          child: Padding(
                            padding: const EdgeInsets.symmetric(horizontal: 4),
                            child: ChoiceChip(
                              label: Center(child: Text('$m Menit')),
                              selected: sel,
                              onSelected: (_) => setState(() {
                                _durationMinutes = m;
                                _elapsedSeconds = 0;
                                _cycle = 1;
                              }),
                            ),
                          ),
                        );
                      }).toList(),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 14),

              // Sensory Options
              GlassCard(
                padding:
                    const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                child: Column(
                  children: [
                    CheckboxListTile(
                      contentPadding: EdgeInsets.zero,
                      secondary: const Icon(Icons.water_drop_outlined,
                          color: NbColors.primary),
                      title: const Text('Derai Hujan Lembut',
                          style: TextStyle(
                              fontSize: 13.5, fontWeight: FontWeight.w600)),
                      subtitle: const Text('Audio relaksasi frekuensi rendah',
                          style: TextStyle(
                              fontSize: 11.5,
                              color: NbColors.onSurfaceVariant)),
                      value: _ambientRain,
                      onChanged: (v) {
                        final val = v ?? false;
                        setState(() => _ambientRain = val);
                        if (val) {
                          SoundService.instance.toggle(EarthSound.rain);
                        } else if (SoundService.instance.playing ==
                            EarthSound.rain) {
                          SoundService.instance.stop();
                        }
                      },
                    ),
                    CheckboxListTile(
                      contentPadding: EdgeInsets.zero,
                      secondary: const Icon(Icons.vibration_rounded,
                          color: NbColors.tertiary),
                      title: const Text('Getaran Haptik Panduan',
                          style: TextStyle(
                              fontSize: 13.5, fontWeight: FontWeight.w600)),
                      subtitle: const Text(
                          'Panduan ritmik saat mata terpejam',
                          style: TextStyle(
                              fontSize: 11.5,
                              color: NbColors.onSurfaceVariant)),
                      value: _hapticEnabled,
                      onChanged: (v) =>
                          setState(() => _hapticEnabled = v ?? true),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 14),

              // Info Card
              GlassCard(
                padding: const EdgeInsets.all(14),
                child: const Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Icon(Icons.psychology_outlined,
                        color: NbColors.statusFair, size: 20),
                    SizedBox(width: 10),
                    Expanded(
                      child: Text(
                        'Latihan 4-7-8 mengaktifkan sistem saraf parasimpatis, menurunkan frekuensi denyut nadi, serta mempersiapkan tubuh secara alami menuju fase tidur dalam.',
                        style: TextStyle(
                            fontSize: 12, color: NbColors.onSurfaceVariant),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 18),

              // Bottom Action Buttons
              Row(
                children: [
                  OutlinedButton.icon(
                    onPressed: _completeSession,
                    icon: const Icon(Icons.stop_circle_outlined, size: 18),
                    label: const Text('Akhiri'),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: FilledButton.icon(
                      onPressed: () => setState(() => _running = !_running),
                      icon: Icon(_running
                          ? Icons.pause_rounded
                          : Icons.play_arrow_rounded),
                      label: Text(_running ? 'Jeda Sesi' : 'Lanjutkan Sesi'),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}
