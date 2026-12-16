import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_ringtone_player/flutter_ringtone_player.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:sensors_plus/sensors_plus.dart';

import '../models/sleep_models.dart';
import '../services/app_controller.dart';
import '../theme/app_theme.dart';
import '../widgets/common.dart';
import 'session_detail_screen.dart';

/// Layar Dering Alarm & Misi Bangun Pagi (Matematika / Pola Memori / 20 Langkah).
class AlarmRingScreen extends StatefulWidget {
  const AlarmRingScreen({super.key});

  @override
  State<AlarmRingScreen> createState() => _AlarmRingScreenState();
}

class _AlarmRingScreenState extends State<AlarmRingScreen> {
  final c = AppController.instance;
  final _rnd = math.Random();
  bool _finishing = false;

  // --- State Misi 1: Matematika Santai (3 Soal) ---
  int _mathRound = 1;
  static const int _mathTotalRounds = 3;
  int _mathA = 24;
  int _mathB = 19;
  String _mathInput = '';
  bool? _mathFeedbackOk;

  // --- State Misi 2: Pola Memori 3x3 (3 Ronde) ---
  int _memRound = 1;
  static const int _memTotalRounds = 3;
  List<int> _memSequence = [];
  int _memHighlightCell = -1;
  bool _memShowingPattern = false;
  int _memUserStep = 0;

  // --- State Misi 3: 20 Langkah Kaki (Accelerometer Step Detector) ---
  int _stepsTaken = 0;
  static const int _targetSteps = 20;
  StreamSubscription<AccelerometerEvent>? _accelSub;
  DateTime _lastStepAt = DateTime.fromMillisecondsSinceEpoch(0);
  double _prevMag = 9.8;
  bool _rising = false;

  @override
  void initState() {
    super.initState();
    _startAlarmTone();
    final mission = c.alarm.missionType;
    if (mission == WakeMissionType.math) {
      _nextMathQuestion();
    } else if (mission == WakeMissionType.memory) {
      WidgetsBinding.instance
          .addPostFrameCallback((_) => _startMemoryRound());
    } else if (mission == WakeMissionType.steps) {
      _startStepSensor();
    }
  }

  @override
  void dispose() {
    _stopAlarmTone();
    _accelSub?.cancel();
    super.dispose();
  }

  Future<void> _startAlarmTone() async {
    try {
      await FlutterRingtonePlayer().playAlarm(
        looping: true,
        volume: c.alarm.peakVolume,
        asAlarm: true,
      );
    } catch (_) {}
  }

  Future<void> _stopAlarmTone() async {
    try {
      await FlutterRingtonePlayer().stop();
    } catch (_) {}
  }

  Future<void> _completeAndDismiss({required bool missionCompleted}) async {
    if (_finishing) return;
    setState(() => _finishing = true);
    await _stopAlarmTone();
    final doneSession =
        await c.dismissAlarm(fromMission: missionCompleted);
    if (!mounted) return;
    if (doneSession != null) {
      Navigator.of(context).pushReplacement(
        MaterialPageRoute(
          builder: (_) =>
              SessionDetailScreen(session: doneSession, askJournal: true),
        ),
      );
    } else {
      Navigator.of(context).pop();
    }
  }

  Future<void> _handleSnooze() async {
    if (!c.canSnooze) return;
    await _stopAlarmTone();
    await c.snooze();
    if (mounted) Navigator.of(context).pop();
  }

  // ---------------- LOGIKA MATEMATIKA ----------------
  void _nextMathQuestion() {
    setState(() {
      _mathA = 12 + _rnd.nextInt(38);
      _mathB = 11 + _rnd.nextInt(29);
      _mathInput = '';
      _mathFeedbackOk = null;
    });
  }

  void _onKeypadTap(String key) {
    HapticFeedback.selectionClick();
    if (key == 'del') {
      if (_mathInput.isNotEmpty) {
        setState(() {
          _mathInput = _mathInput.substring(0, _mathInput.length - 1);
          _mathFeedbackOk = null;
        });
      }
      return;
    }
    if (key == 'ok') {
      _submitMathAnswer();
      return;
    }
    if (_mathInput.length < 3) {
      setState(() {
        _mathInput += key;
        _mathFeedbackOk =
            int.tryParse(_mathInput) == (_mathA + _mathB) ? true : null;
      });
    }
  }

  void _submitMathAnswer() {
    final ans = int.tryParse(_mathInput);
    if (ans == _mathA + _mathB) {
      HapticFeedback.mediumImpact();
      if (_mathRound >= _mathTotalRounds) {
        _completeAndDismiss(missionCompleted: true);
      } else {
        setState(() => _mathRound++);
        _nextMathQuestion();
      }
    } else {
      HapticFeedback.heavyImpact();
      setState(() {
        _mathFeedbackOk = false;
        _mathInput = '';
      });
    }
  }

  // ---------------- LOGIKA POLA MEMORI ----------------
  Future<void> _startMemoryRound() async {
    final seqLen = 3 + _memRound; // Ronde 1: 4, Ronde 2: 5, Ronde 3: 6
    final seq = List.generate(seqLen, (_) => _rnd.nextInt(9));
    setState(() {
      _memSequence = seq;
      _memUserStep = 0;
      _memShowingPattern = true;
      _memHighlightCell = -1;
    });
    await Future<void>.delayed(const Duration(milliseconds: 500));
    for (final cell in seq) {
      if (!mounted) return;
      setState(() => _memHighlightCell = cell);
      await Future<void>.delayed(const Duration(milliseconds: 520));
      if (!mounted) return;
      setState(() => _memHighlightCell = -1);
      await Future<void>.delayed(const Duration(milliseconds: 200));
    }
    if (mounted) {
      setState(() => _memShowingPattern = false);
    }
  }

  Future<void> _onMemoryCellTap(int cell) async {
    if (_memShowingPattern || _memSequence.isEmpty) return;
    HapticFeedback.selectionClick();
    setState(() => _memHighlightCell = cell);
    Future<void>.delayed(const Duration(milliseconds: 220), () {
      if (mounted && !_memShowingPattern) {
        setState(() => _memHighlightCell = -1);
      }
    });

    if (cell == _memSequence[_memUserStep]) {
      final nextStep = _memUserStep + 1;
      if (nextStep >= _memSequence.length) {
        if (_memRound >= _memTotalRounds) {
          await _completeAndDismiss(missionCompleted: true);
        } else {
          setState(() => _memRound++);
          await _startMemoryRound();
        }
      } else {
        setState(() => _memUserStep = nextStep);
      }
    } else {
      HapticFeedback.heavyImpact();
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(
          const SnackBar(
            content: Text('Urutan belum tepat, perhatikan pola sekali lagi!'),
            duration: Duration(seconds: 1),
          ),
        );
      await _startMemoryRound();
    }
  }

  // ---------------- LOGIKA 20 LANGKAH KAKI ----------------
  void _startStepSensor() {
    _accelSub = accelerometerEventStream(
            samplingPeriod: SensorInterval.gameInterval)
        .listen((e) {
      final mag = math.sqrt(e.x * e.x + e.y * e.y + e.z * e.z);
      // Deteksi puncak langkah berirama (anti-kocok sederhana: jeda minimal 330ms - 1500ms)
      if (mag > 11.6 && _prevMag <= 11.6) {
        _rising = true;
      } else if (_rising && mag < 10.2) {
        _rising = false;
        final now = DateTime.now();
        final gap = now.difference(_lastStepAt).inMilliseconds;
        if (gap >= 330) {
          _lastStepAt = now;
          _incrementStep();
        }
      }
      _prevMag = mag;
    }, onError: (_) {});
  }

  void _incrementStep() {
    if (!mounted) return;
    HapticFeedback.lightImpact();
    setState(() => _stepsTaken++);
    if (_stepsTaken >= _targetSteps) {
      _completeAndDismiss(missionCompleted: true);
    }
  }

  @override
  Widget build(BuildContext context) {
    final mission = c.alarm.missionType;
    return PopScope(
      canPop: false,
      child: Scaffold(
        body: NightSkyBackground(
          child: SafeArea(
            child: switch (mission) {
              WakeMissionType.math => _buildMathMission(),
              WakeMissionType.memory => _buildMemoryMission(),
              WakeMissionType.steps => _buildStepsMission(),
              WakeMissionType.none => _buildGentleWake(),
            },
          ),
        ),
      ),
    );
  }

  // ---------------- UI 0: ALARM LEMBUT TANPA MISI ----------------
  Widget _buildGentleWake() {
    final now = DateTime.now();
    final smart = c.alarmState.smart;
    return Padding(
      padding: const EdgeInsets.all(24),
      child: Column(
        children: [
          const Spacer(),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
            decoration: BoxDecoration(
              color: NbColors.tertiary.withValues(alpha: 0.16),
              borderRadius: BorderRadius.circular(999),
            ),
            child: Text(
              smart
                  ? '🌿 FASE TIDUR RINGAN TERDETEKSI'
                  : '🌅 SELAMAT PAGI • NINABUMI',
              style: const TextStyle(
                fontSize: 11,
                fontWeight: FontWeight.w700,
                color: NbColors.tertiary,
              ),
            ),
          ),
          const SizedBox(height: 18),
          Text(
            hhmm(now),
            style: GoogleFonts.plusJakartaSans(
              fontSize: 78,
              fontWeight: FontWeight.w800,
              color: NbColors.warmCream,
            ),
          ),
          const SizedBox(height: 8),
          Text(
            formatDate(now),
            style: const TextStyle(color: NbColors.onSurfaceVariant),
          ),
          const Spacer(),
          SizedBox(
            width: double.infinity,
            child: FilledButton.icon(
              key: const Key('btn_dismiss_gentle_alarm'),
              onPressed: () => _completeAndDismiss(missionCompleted: false),
              icon: const Icon(Icons.wb_sunny_rounded),
              label: const Text('Matikan Alarm & Bangun'),
            ),
          ),
          if (c.canSnooze) ...[
            const SizedBox(height: 12),
            _snoozeButton(),
          ],
        ],
      ),
    );
  }

  // ---------------- UI 1: MISI MATEMATIKA SANTAI ----------------
  Widget _buildMathMission() {
    final pct = ((_mathRound - 1) / _mathTotalRounds * 100).round();
    return ListView(
      padding: const EdgeInsets.fromLTRB(20, 12, 20, 28),
      children: [
        _missionHeader(
          title: 'Misi Bangun:\nMatematika',
          subtitle:
              'Pagi Tenang • ${hhmmFromParts(c.alarm.hour, c.alarm.minute)} WIB',
        ),
        const SizedBox(height: 14),
        GlassCard(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 11),
          child: Column(
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text('Soal $_mathRound dari $_mathTotalRounds',
                      style: const TextStyle(
                          fontSize: 12, fontWeight: FontWeight.w600)),
                  Text('$pct% Selesai',
                      style: const TextStyle(
                          fontSize: 12, color: NbColors.onSurfaceVariant)),
                ],
              ),
              const SizedBox(height: 8),
              ClipRRect(
                borderRadius: BorderRadius.circular(99),
                child: LinearProgressIndicator(
                  value: (_mathRound - 0.3) / _mathTotalRounds,
                  minHeight: 6,
                  backgroundColor: NbColors.surfaceLow,
                  valueColor: const AlwaysStoppedAnimation(NbColors.primary),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 14),

        // Problem Display Card
        GlassCard(
          elevatedGlow: true,
          padding: const EdgeInsets.all(20),
          child: Column(
            children: [
              Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 12, vertical: 5),
                decoration: BoxDecoration(
                  color: NbColors.surfaceHighest,
                  borderRadius: BorderRadius.circular(999),
                ),
                child: const Text(
                  '🧠 Aktivasi Kognitif Pagi',
                  style: TextStyle(fontSize: 11, color: NbColors.onSurface),
                ),
              ),
              const SizedBox(height: 12),
              const Text(
                'Selesaikan perhitungan untuk mematikan alarm dan menyegarkan lobus frontal otakmu!',
                textAlign: TextAlign.center,
                style:
                    TextStyle(fontSize: 12.5, color: NbColors.onSurfaceVariant),
              ),
              const SizedBox(height: 18),
              Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Text(
                    '$_mathA + $_mathB = ',
                    style: GoogleFonts.plusJakartaSans(
                      fontSize: 34,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                  Container(
                    constraints: const BoxConstraints(minWidth: 78),
                    padding: const EdgeInsets.symmetric(
                        horizontal: 16, vertical: 8),
                    decoration: BoxDecoration(
                      color: NbColors.surfaceLowest,
                      borderRadius: BorderRadius.circular(14),
                      border: Border.all(
                        color: _mathFeedbackOk == false
                            ? NbColors.statusAttention
                            : NbColors.primary,
                        width: 1.5,
                      ),
                    ),
                    child: Text(
                      _mathInput.isEmpty ? '?' : _mathInput,
                      textAlign: TextAlign.center,
                      style: GoogleFonts.plusJakartaSans(
                        fontSize: 34,
                        fontWeight: FontWeight.w800,
                        color: NbColors.primaryLight,
                      ),
                    ),
                  ),
                ],
              ),
              if (_mathFeedbackOk != null) ...[
                const SizedBox(height: 12),
                Text(
                  _mathFeedbackOk!
                      ? '✓ Jawaban tepat! Sentuh Kirim Jawaban untuk lanjut.'
                      : '✕ Jawaban belum tepat, coba hitung kembali.',
                  style: TextStyle(
                    fontSize: 12,
                    color: _mathFeedbackOk!
                        ? NbColors.tertiary
                        : NbColors.statusAttention,
                  ),
                ),
              ],
            ],
          ),
        ),
        const SizedBox(height: 14),

        // Numeric Keypad
        GlassCard(
          padding: const EdgeInsets.all(14),
          child: Column(
            children: [
              for (final row in const [
                ['1', '2', '3'],
                ['4', '5', '6'],
                ['7', '8', '9'],
                ['del', '0', 'ok'],
              ])
                Padding(
                  padding: const EdgeInsets.only(bottom: 8),
                  child: Row(
                    children: row.map((k) {
                      final isOk = k == 'ok';
                      return Expanded(
                        child: Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 4),
                          child: SizedBox(
                            height: 50,
                            child: ElevatedButton(
                              style: ElevatedButton.styleFrom(
                                backgroundColor: isOk
                                    ? NbColors.primaryLight
                                    : NbColors.surfaceHigh,
                                foregroundColor: isOk
                                    ? NbColors.onPrimary
                                    : NbColors.onSurface,
                                elevation: 0,
                                shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(13),
                                ),
                              ),
                              onPressed: () => _onKeypadTap(k),
                              child: k == 'del'
                                  ? const Icon(Icons.backspace_outlined,
                                      size: 20)
                                  : isOk
                                      ? const Icon(Icons.check_rounded,
                                          size: 24)
                                      : Text(
                                          k,
                                          style: GoogleFonts.plusJakartaSans(
                                            fontSize: 20,
                                            fontWeight: FontWeight.w700,
                                          ),
                                        ),
                            ),
                          ),
                        ),
                      );
                    }).toList(),
                  ),
                ),
              const SizedBox(height: 4),
              SizedBox(
                width: double.infinity,
                child: FilledButton.icon(
                  key: const Key('btn_submit_math'),
                  onPressed: _submitMathAnswer,
                  icon: const Icon(Icons.arrow_forward_rounded, size: 18),
                  iconAlignment: IconAlignment.end,
                  label: const Text('Kirim Jawaban'),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 14),
        if (c.canSnooze) _snoozeButton(),
      ],
    );
  }

  // ---------------- UI 2: MISI POLA MEMORI 3x3 ----------------
  Widget _buildMemoryMission() {
    return ListView(
      padding: const EdgeInsets.fromLTRB(20, 12, 20, 28),
      children: [
        _missionHeader(
          title: 'Pola Memori\nBangun Pagi',
          subtitle:
              'ALARM AKTIF • ${hhmmFromParts(c.alarm.hour, c.alarm.minute)} WIB',
        ),
        const SizedBox(height: 14),
        GlassCard(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 11),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text('Ronde $_memRound dari $_memTotalRounds',
                  style: const TextStyle(
                      fontSize: 12.5, fontWeight: FontWeight.w700)),
              Text(
                'Target: ${_memSequence.length} Langkah Berurutan',
                style: const TextStyle(
                    fontSize: 12, color: NbColors.onSurfaceVariant),
              ),
            ],
          ),
        ),
        const SizedBox(height: 14),
        GlassCard(
          elevatedGlow: true,
          padding: const EdgeInsets.all(20),
          child: Column(
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Container(
                    width: 8,
                    height: 8,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: _memShowingPattern
                          ? NbColors.statusFair
                          : NbColors.tertiary,
                    ),
                  ),
                  const SizedBox(width: 8),
                  Text(
                    _memShowingPattern
                        ? 'Perhatikan urutan cahaya bumi...'
                        : 'Giliran Anda: Ketuk sesuai urutan!',
                    style: GoogleFonts.plusJakartaSans(
                      fontSize: 14.5,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 18),
              GridView.builder(
                shrinkWrap: true,
                physics: const NeverScrollableScrollPhysics(),
                itemCount: 9,
                gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                  crossAxisCount: 3,
                  mainAxisSpacing: 12,
                  crossAxisSpacing: 12,
                ),
                itemBuilder: (context, idx) {
                  final lit = _memHighlightCell == idx;
                  return GestureDetector(
                    onTap: () => _onMemoryCellTap(idx),
                    child: AnimatedContainer(
                      duration: const Duration(milliseconds: 180),
                      decoration: BoxDecoration(
                        color: lit ? NbColors.tertiary : NbColors.surfaceLow,
                        borderRadius: BorderRadius.circular(18),
                        border: Border.all(
                          color:
                              lit ? NbColors.warmCream : NbColors.glassBorder,
                          width: lit ? 2 : 1,
                        ),
                        boxShadow: lit
                            ? [
                                BoxShadow(
                                  color:
                                      NbColors.tertiary.withValues(alpha: 0.45),
                                  blurRadius: 20,
                                )
                              ]
                            : null,
                      ),
                      child: Center(
                        child: Icon(
                          lit ? Icons.spa_rounded : Icons.circle,
                          color: lit
                              ? NbColors.onTertiary
                              : NbColors.surfaceHighest,
                          size: lit ? 30 : 22,
                        ),
                      ),
                    ),
                  );
                },
              ),
              const SizedBox(height: 18),
              Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: List.generate(_memSequence.length, (i) {
                  final done = i < _memUserStep;
                  return Container(
                    width: 24,
                    height: 24,
                    margin: const EdgeInsets.symmetric(horizontal: 4),
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: done ? NbColors.tertiary : NbColors.surfaceHigh,
                    ),
                    child: Icon(
                      done ? Icons.check : Icons.circle,
                      size: done ? 14 : 6,
                      color: done ? NbColors.onTertiary : NbColors.primary,
                    ),
                  );
                }),
              ),
              const SizedBox(height: 6),
              Text(
                '$_memUserStep dari ${_memSequence.length} urutan diselesaikan',
                style: const TextStyle(
                    fontSize: 11.5, color: NbColors.onSurfaceVariant),
              ),
            ],
          ),
        ),
        const SizedBox(height: 12),
        OutlinedButton.icon(
          onPressed: _memShowingPattern ? null : _startMemoryRound,
          icon: const Icon(Icons.refresh_rounded, size: 18),
          label: const Text('Ulangi Pola'),
        ),
        const SizedBox(height: 14),
        if (c.canSnooze) _snoozeButton(),
      ],
    );
  }

  // ---------------- UI 3: MISI 20 LANGKAH KAKI ----------------
  Widget _buildStepsMission() {
    final pct = ((_stepsTaken / _targetSteps) * 100).round().clamp(0, 100);
    final remaining = math.max(0, _targetSteps - _stepsTaken);

    return ListView(
      padding: const EdgeInsets.fromLTRB(20, 12, 20, 28),
      children: [
        _missionHeader(
          title: 'Misi 20 Langkah',
          subtitle:
              'Langkahkan kaki meninggalkan kasur untuk mematikan alarm pagi ini.',
        ),
        const SizedBox(height: 16),
        GlassCard(
          elevatedGlow: true,
          padding: const EdgeInsets.all(22),
          child: Column(
            children: [
              SizedBox(
                width: 210,
                height: 210,
                child: Stack(
                  alignment: Alignment.center,
                  children: [
                    SizedBox(
                      width: 200,
                      height: 200,
                      child: CircularProgressIndicator(
                        value: (_stepsTaken / _targetSteps).clamp(0.0, 1.0),
                        strokeWidth: 14,
                        strokeCap: StrokeCap.round,
                        backgroundColor: Colors.white.withValues(alpha: 0.08),
                        valueColor:
                            const AlwaysStoppedAnimation(NbColors.tertiary),
                      ),
                    ),
                    Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Container(
                          width: 36,
                          height: 36,
                          decoration: const BoxDecoration(
                            shape: BoxShape.circle,
                            color: NbColors.surfaceHighest,
                          ),
                          child: const Icon(Icons.directions_walk_rounded,
                              color: NbColors.tertiary, size: 20),
                        ),
                        const SizedBox(height: 8),
                        RichText(
                          text: TextSpan(
                            children: [
                              TextSpan(
                                text: '$_stepsTaken',
                                style: GoogleFonts.plusJakartaSans(
                                  fontSize: 44,
                                  fontWeight: FontWeight.w800,
                                  color: NbColors.onSurface,
                                ),
                              ),
                              TextSpan(
                                text: ' / $_targetSteps',
                                style: GoogleFonts.plusJakartaSans(
                                  fontSize: 20,
                                  color: NbColors.onSurfaceVariant,
                                ),
                              ),
                            ],
                          ),
                        ),
                        const Text(
                          'LANGKAH KAKI',
                          style: TextStyle(
                            fontSize: 10.5,
                            letterSpacing: 0.7,
                            color: NbColors.onSurfaceVariant,
                          ),
                        ),
                        const SizedBox(height: 6),
                        Container(
                          padding: const EdgeInsets.symmetric(
                              horizontal: 10, vertical: 3),
                          decoration: BoxDecoration(
                            color: NbColors.surfaceHighest,
                            borderRadius: BorderRadius.circular(999),
                          ),
                          child: Text(
                            '$pct% Selesai',
                            style: const TextStyle(
                                fontSize: 11, color: NbColors.tertiary),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 16),
              Align(
                alignment: Alignment.centerRight,
                child: TextButton.icon(
                  key: const Key('btn_simulate_step'),
                  onPressed: _incrementStep,
                  icon: const Icon(Icons.add_circle_outline_rounded, size: 16),
                  label: const Text('Simulasi Langkah (+1)',
                      style: TextStyle(fontSize: 12)),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 14),
        GlassCard(
          child: const Row(
            children: [
              Icon(Icons.sensors_rounded, color: NbColors.tertiary),
              SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Sensor Gerak Akselerometer Aktif',
                      style:
                          TextStyle(fontWeight: FontWeight.w700, fontSize: 13.5),
                    ),
                    SizedBox(height: 2),
                    Text(
                      'Algoritma mendeteksi langkah fisik berirama (Anti-Kocok). Berjalanlah menuju jendela atau dapur.',
                      style: TextStyle(
                          fontSize: 11.5, color: NbColors.onSurfaceVariant),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 16),
        FilledButton.icon(
          onPressed: remaining == 0
              ? () => _completeAndDismiss(missionCompleted: true)
              : null,
          icon: const Icon(Icons.alarm_off_rounded),
          label: Text(remaining == 0
              ? 'Matikan Alarm Sekarang'
              : 'Langkahkan $remaining Kaki Lagi'),
        ),
        if (c.canSnooze) ...[
          const SizedBox(height: 12),
          _snoozeButton(),
        ],
      ],
    );
  }

  Widget _missionHeader({required String title, required String subtitle}) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Container(
          width: 42,
          height: 42,
          decoration: const BoxDecoration(
            shape: BoxShape.circle,
            color: NbColors.surfaceHighest,
          ),
          child: const Icon(Icons.alarm_on_rounded, color: NbColors.primary),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                title,
                style: GoogleFonts.plusJakartaSans(
                  fontSize: 20,
                  fontWeight: FontWeight.w800,
                  height: 1.2,
                ),
              ),
              const SizedBox(height: 2),
              Text(
                subtitle,
                style: const TextStyle(
                  fontSize: 11.5,
                  color: NbColors.onSurfaceVariant,
                ),
              ),
            ],
          ),
        ),
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
          decoration: BoxDecoration(
            color: NbColors.surfaceHigh,
            borderRadius: BorderRadius.circular(999),
          ),
          child: const Text(
            '+25 XP 🔥 +1',
            style: TextStyle(
              fontSize: 11,
              fontWeight: FontWeight.w700,
              color: NbColors.warmCream,
            ),
          ),
        ),
      ],
    );
  }

  Widget _snoozeButton() {
    final left = c.alarm.maxSnoozeCount - c.alarmState.snoozeCount;
    return Column(
      children: [
        OutlinedButton.icon(
          key: const Key('btn_snooze_alarm'),
          onPressed: _handleSnooze,
          icon: const Icon(Icons.snooze_rounded,
              size: 17, color: NbColors.statusFair),
          label: Text(
              'Tunda Darurat (${c.alarm.snoozeMinutes} Menit - Sisa ${left}x)'),
        ),
        const SizedBox(height: 6),
        const Text(
          '⚠ Menunda akan membatalkan bonus streak pagi ini',
          textAlign: TextAlign.center,
          style: TextStyle(fontSize: 11, color: NbColors.statusAttention),
        ),
      ],
    );
  }
}
