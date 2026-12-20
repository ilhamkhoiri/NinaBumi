import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_foreground_task/flutter_foreground_task.dart';

import '../core/smart_alarm_logic.dart';
import '../models/sleep_models.dart';
import '../services/app_controller.dart';
import '../services/notification_service.dart';
import '../services/sound_service.dart';
import '../services/storage.dart';
import '../theme/app_theme.dart';
import '../widgets/common.dart';

/// Halaman Alarm Pintar & Wake-Up Mission (sesuai desain alarm_pintar_wake_up_mission).
class AlarmScreen extends StatefulWidget {
  const AlarmScreen({super.key});

  @override
  State<AlarmScreen> createState() => _AlarmScreenState();
}

class _AlarmScreenState extends State<AlarmScreen> {
  final c = AppController.instance;
  bool _batteryOptimized = false;
  bool _dismissedBatteryBanner = false;
  bool? _exactOk;

  @override
  void initState() {
    super.initState();
    _checkSystemPermissions();
  }

  Future<void> _checkSystemPermissions() async {
    final exact = await NotificationService.canScheduleExact();
    bool ignoringBattery = true;
    if (Platform.isAndroid) {
      ignoringBattery =
          await FlutterForegroundTask.isIgnoringBatteryOptimizations;
    }
    if (mounted) {
      setState(() {
        _exactOk = exact;
        _batteryOptimized = !ignoringBattery;
      });
    }
  }

  Future<void> _save(AlarmSettings s) async {
    await c.saveAlarm(s);
    if (!mounted) return;
    if (s.enabled && c.alarmState.nextTarget != null) {
      final d = c.alarmState.nextTarget!.difference(DateTime.now());
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(
          SnackBar(
            key: const Key('snack_alarm_set'),
            content: Text(
              'Alarm berbunyi dalam ${d.inHours} jam ${d.inMinutes % 60} menit',
            ),
          ),
        );
    }
  }

  Future<void> _pickTime() async {
    final a = c.alarm;
    final t = await showTimePicker(
      context: context,
      initialTime: TimeOfDay(hour: a.hour, minute: a.minute),
      helpText: 'Pilih jam bangun sirkadian',
      builder: (ctx, child) => MediaQuery(
        data: MediaQuery.of(ctx).copyWith(alwaysUse24HourFormat: true),
        child: child!,
      ),
    );
    if (t == null) return;
    await _save(a.copyWith(hour: t.hour, minute: t.minute, enabled: true));
  }

  Future<void> _scheduleOneMinuteTest() async {
    final target = DateTime.now().add(const Duration(minutes: 1));
    final settings = c.alarm.copyWith(enabled: true);
    c.alarm = settings;
    await Storage.saveAlarm(settings);
    c.alarmState = AlarmState(nextTarget: target, isSnooze: true);
    await Storage.saveAlarmState(c.alarmState);
    await NotificationService.scheduleAlarm(target);
    await c.refresh();
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text('Alarm uji dijadwalkan pukul ${hhmm(target)} WIB')),
    );
  }

  @override
  Widget build(BuildContext context) {
    final canPop = Navigator.of(context).canPop();
    return Scaffold(
      body: NightSkyBackground(
        child: SafeArea(
          child: ListenableBuilder(
            listenable: c,
            builder: (context, _) {
              final a = c.alarm;
              final target = c.alarmState.nextTarget;
              final wake = SmartAlarmLogic.nextAlarmTime(
                  DateTime.now(), a.hour, a.minute);
              final ws =
                  SmartAlarmLogic.windowStart(wake, a.smartWindowMinutes);
              final until = (target ?? wake).difference(DateTime.now());
              final beds = SmartAlarmLogic.suggestedBedtimes(wake);

              return Column(
                children: [
                  if (canPop)
                    Padding(
                      padding: const EdgeInsets.fromLTRB(12, 6, 16, 0),
                      child: Row(
                        children: [
                          IconButton(
                            onPressed: () => Navigator.pop(context),
                            icon: const Icon(Icons.arrow_back_rounded),
                          ),
                          Text(
                            'Alarm Pintar',
                            style: NbTheme.heading(
                              fontSize: 18,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                          const Spacer(),
                          Switch(
                            key: const Key('switch_alarm'),
                            value: a.enabled,
                            onChanged: (v) => _save(a.copyWith(enabled: v)),
                          ),
                        ],
                      ),
                    )
                  else
                    NinabumiTopBar(sectionTitle: 'Alarm Pintar'),
                  Expanded(
                    child: ListView(
                      padding: const EdgeInsets.fromLTRB(20, 10, 20, 40),
                      children: [
                        if (!canPop) ...[
                          Row(
                            children: [
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      'Alarm Pintar',
                                      style: NbTheme.heading(
                                        fontSize: 25,
                                        fontWeight: FontWeight.w800,
                                      ),
                                    ),
                                    const Text(
                                      'Bangun Segar Sesuai Siklus Tidur',
                                      style: TextStyle(
                                          color: NbColors.onSurfaceVariant,
                                          fontSize: 13),
                                    ),
                                  ],
                                ),
                              ),
                              Switch(
                                key: const Key('switch_alarm'),
                                value: a.enabled,
                                onChanged: (v) => _save(a.copyWith(enabled: v)),
                              ),
                            ],
                          ),
                          const SizedBox(height: 14),
                        ],

                        // 1. Izin Latar Belakang & Baterai Banner (Background Persistence)
                        if ((_batteryOptimized || _exactOk == false) &&
                            !_dismissedBatteryBanner) ...[
                          GlassCard(
                            borderColor:
                                NbColors.statusFair.withValues(alpha: 0.45),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Row(
                                  children: [
                                    Container(
                                      width: 36,
                                      height: 36,
                                      decoration: BoxDecoration(
                                        borderRadius: BorderRadius.circular(10),
                                        color: NbColors.statusFair
                                            .withValues(alpha: 0.16),
                                      ),
                                      child: const Icon(
                                        Icons.battery_saver_rounded,
                                        color: NbColors.statusFair,
                                        size: 20,
                                      ),
                                    ),
                                    const SizedBox(width: 12),
                                    Expanded(
                                      child: Column(
                                        crossAxisAlignment:
                                            CrossAxisAlignment.start,
                                        children: [
                                          const Text(
                                            'Izin Latar Belakang & Baterai',
                                            style: TextStyle(
                                              fontWeight: FontWeight.w700,
                                              fontSize: 13.5,
                                            ),
                                          ),
                                          Container(
                                            margin:
                                                const EdgeInsets.only(top: 3),
                                            padding: const EdgeInsets.symmetric(
                                                horizontal: 7, vertical: 2),
                                            decoration: BoxDecoration(
                                              color: NbColors.statusFair
                                                  .withValues(alpha: 0.2),
                                              borderRadius:
                                                  BorderRadius.circular(5),
                                            ),
                                            child: const Text(
                                              'Penting',
                                              style: TextStyle(
                                                fontSize: 10,
                                                fontWeight: FontWeight.w700,
                                                color: NbColors.statusFair,
                                              ),
                                            ),
                                          ),
                                        ],
                                      ),
                                    ),
                                    IconButton(
                                      visualDensity: VisualDensity.compact,
                                      onPressed: () => setState(() =>
                                          _dismissedBatteryBanner = true),
                                      icon: const Icon(Icons.close, size: 18),
                                    ),
                                  ],
                                ),
                                const SizedBox(height: 10),
                                const Text(
                                  'Nonaktifkan optimasi baterai & izinkan exact alarm agar perekaman siklus tidur dan alarm pintar berbunyi tepat waktu saat layar terkunci.',
                                  style: TextStyle(
                                    fontSize: 12,
                                    color: NbColors.onSurfaceVariant,
                                  ),
                                ),
                                const SizedBox(height: 12),
                                Row(
                                  children: [
                                    FilledButton.icon(
                                      style: FilledButton.styleFrom(
                                        backgroundColor: NbColors.statusFair,
                                        foregroundColor: NbColors.onPrimary,
                                        minimumSize: const Size(0, 38),
                                        padding: const EdgeInsets.symmetric(
                                            horizontal: 14, vertical: 8),
                                      ),
                                      onPressed: () async {
                                        await NotificationService
                                            .requestPermissions();
                                        if (Platform.isAndroid) {
                                          await FlutterForegroundTask
                                              .requestIgnoreBatteryOptimization();
                                        }
                                        await _checkSystemPermissions();
                                      },
                                      icon: const Icon(
                                          Icons.check_circle_outline,
                                          size: 16),
                                      label: const Text('Izinkan Sekarang',
                                          style: TextStyle(fontSize: 12)),
                                    ),
                                    const SizedBox(width: 10),
                                    TextButton(
                                      onPressed: () => setState(
                                          () => _dismissedBatteryBanner = true),
                                      child: const Text('Abaikan',
                                          style: TextStyle(fontSize: 12)),
                                    ),
                                  ],
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(height: 16),
                        ],

                        // 2. Hero Alarm Time Card + Day Selector + Smart Window
                        GlassCard(
                          elevatedGlow: true,
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(
                                mainAxisAlignment:
                                    MainAxisAlignment.spaceBetween,
                                children: [
                                  Flexible(
                                    child: Container(
                                      padding: const EdgeInsets.symmetric(
                                          horizontal: 10, vertical: 5),
                                      decoration: BoxDecoration(
                                        color: NbColors.surfaceHighest,
                                        borderRadius: BorderRadius.circular(999),
                                      ),
                                      child: Row(
                                        mainAxisSize: MainAxisSize.min,
                                        children: [
                                          const Icon(Icons.schedule_rounded,
                                              size: 13, color: NbColors.primary),
                                          const SizedBox(width: 5),
                                          Flexible(
                                            child: Text(
                                              a.enabled
                                                  ? 'Berbunyi dalam ${until.inHours} jam ${until.inMinutes % 60} mnt'
                                                  : 'Alarm dijeda',
                                              overflow: TextOverflow.ellipsis,
                                              style: const TextStyle(
                                                  fontSize: 11,
                                                  fontWeight: FontWeight.w600),
                                            ),
                                          ),
                                        ],
                                      ),
                                    ),
                                  ),
                                  Row(
                                    children: [
                                      Container(
                                        width: 7,
                                        height: 7,
                                        decoration: BoxDecoration(
                                          shape: BoxShape.circle,
                                          color: a.enabled
                                              ? NbColors.tertiary
                                              : NbColors.outline,
                                        ),
                                      ),
                                      const SizedBox(width: 5),
                                      Text(
                                        a.enabled ? 'Aktif' : 'Nonaktif',
                                        style: TextStyle(
                                          fontSize: 11.5,
                                          color: a.enabled
                                              ? NbColors.tertiary
                                              : NbColors.onSurfaceVariant,
                                          fontWeight: FontWeight.w700,
                                        ),
                                      ),
                                    ],
                                  ),
                                ],
                              ),
                              const SizedBox(height: 12),
                              InkWell(
                                key: const Key('btn_pick_time'),
                                onTap: _pickTime,
                                borderRadius: BorderRadius.circular(16),
                                child: Row(
                                  crossAxisAlignment:
                                      CrossAxisAlignment.baseline,
                                  textBaseline: TextBaseline.alphabetic,
                                  children: [
                                    Flexible(
                                      child: FittedBox(
                                        fit: BoxFit.scaleDown,
                                        alignment: Alignment.centerLeft,
                                        child: Text(
                                          hhmmFromParts(a.hour, a.minute),
                                          key: const Key('txt_alarm_time'),
                                          style: NbTheme.heading(
                                            fontSize: 54,
                                            fontWeight: FontWeight.w800,
                                            color: a.enabled
                                                ? NbColors.warmCream
                                                : NbColors.onSurfaceVariant,
                                            letterSpacing: -1.5,
                                          ),
                                        ),
                                      ),
                                    ),
                                    const SizedBox(width: 10),
                                    const Text(
                                      'WIB',
                                      style: TextStyle(
                                        fontSize: 17,
                                        color: NbColors.onSurfaceVariant,
                                      ),
                                    ),
                                    const Spacer(),
                                    const Icon(Icons.edit_outlined,
                                        size: 18, color: NbColors.primary),
                                  ],
                                ),
                              ),
                              const Text(
                                'Bangun Pagi Optimal Sirkadian',
                                style: TextStyle(
                                  fontSize: 13,
                                  color: NbColors.onSurfaceVariant,
                                ),
                              ),
                              const SizedBox(height: 14),

                              // Repeat Days Pills (Sen..Min)
                              Row(
                                mainAxisAlignment:
                                    MainAxisAlignment.spaceBetween,
                                children: List.generate(7, (i) {
                                  final day = i + 1;
                                  final active = a.repeatDays.contains(day);
                                  return GestureDetector(
                                    onTap: () {
                                      final next = List<int>.from(a.repeatDays);
                                      if (active && next.length > 1) {
                                        next.remove(day);
                                      } else if (!active) {
                                        next.add(day);
                                      }
                                      _save(a.copyWith(repeatDays: next));
                                    },
                                    child: Container(
                                      width: 39,
                                      height: 36,
                                      decoration: BoxDecoration(
                                        shape: BoxShape.circle,
                                        color: active
                                            ? NbColors.primary
                                            : NbColors.surfaceLow,
                                        border: Border.all(
                                            color: NbColors.glassBorder),
                                      ),
                                      child: Center(
                                        child: Text(
                                          shortDayName(day),
                                          style: TextStyle(
                                            fontSize: 11,
                                            fontWeight: FontWeight.w700,
                                            color: active
                                                ? NbColors.onPrimary
                                                : NbColors.onSurfaceVariant,
                                          ),
                                        ),
                                      ),
                                    ),
                                  );
                                }),
                              ),
                              const SizedBox(height: 16),

                              // Jendela Bangun Pintar Box
                              Container(
                                padding: const EdgeInsets.all(14),
                                decoration: BoxDecoration(
                                  color: NbColors.surfaceLow,
                                  borderRadius: BorderRadius.circular(16),
                                  border:
                                      Border.all(color: NbColors.glassBorder),
                                ),
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Row(
                                      children: [
                                        const Icon(Icons.waves_rounded,
                                            size: 17, color: NbColors.tertiary),
                                        const SizedBox(width: 8),
                                        Expanded(
                                          child: Text(
                                            a.smartWindowMinutes > 0
                                                ? 'Jendela Bangun Pintar (${a.smartWindowMinutes} Menit)'
                                                : 'Jendela Bangun Pintar (Mati)',
                                            style: const TextStyle(
                                              fontSize: 13,
                                              fontWeight: FontWeight.w700,
                                            ),
                                          ),
                                        ),
                                        Container(
                                          padding: const EdgeInsets.symmetric(
                                              horizontal: 8, vertical: 3),
                                          decoration: BoxDecoration(
                                            color: NbColors.tertiary
                                                .withValues(alpha: 0.16),
                                            borderRadius:
                                                BorderRadius.circular(8),
                                          ),
                                          child: const Text(
                                            'Fase Tidur Ringan',
                                            style: TextStyle(
                                              fontSize: 10,
                                              fontWeight: FontWeight.w700,
                                              color: NbColors.tertiary,
                                            ),
                                          ),
                                        ),
                                      ],
                                    ),
                                    const SizedBox(height: 8),
                                    Text(
                                      a.smartWindowMinutes > 0
                                          ? 'Membangunkan di fase tidur ringan antara ${hhmm(ws)} – ${hhmm(wake)} WIB agar tubuh terasa bugar tanpa sindrom groggy.'
                                          : 'Berbunyi tepat pukul ${hhmm(wake)} WIB.',
                                      key: const Key('txt_alarm_window'),
                                      style: const TextStyle(
                                        fontSize: 12,
                                        color: NbColors.onSurfaceVariant,
                                      ),
                                    ),
                                    const SizedBox(height: 10),
                                    Wrap(
                                      spacing: 6,
                                      children: [0, 10, 20, 30, 45].map((m) {
                                        return ChoiceChip(
                                          key: Key('chip_window_$m'),
                                          label: Text(
                                              m == 0 ? 'Mati' : '$m mnt',
                                              style: const TextStyle(
                                                  fontSize: 11)),
                                          selected: a.smartWindowMinutes == m,
                                          onSelected: (_) => _save(a.copyWith(
                                              smartWindowMinutes: m)),
                                        );
                                      }).toList(),
                                    ),
                                  ],
                                ),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(height: 16),

                        // 3. Suara & Getaran Bangun
                        GlassCard(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(
                                mainAxisAlignment:
                                    MainAxisAlignment.spaceBetween,
                                children: [
                                  Expanded(
                                    child: Row(
                                      children: [
                                        const Icon(Icons.graphic_eq_rounded,
                                            color: NbColors.primary, size: 20),
                                        const SizedBox(width: 8),
                                        Expanded(
                                          child: Text(
                                            'Suara & Getaran Bangun',
                                            overflow: TextOverflow.ellipsis,
                                            style: NbTheme.heading(
                                              fontSize: 15.5,
                                              fontWeight: FontWeight.w700,
                                            ),
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                  Container(
                                    padding: const EdgeInsets.symmetric(
                                        horizontal: 8, vertical: 4),
                                    decoration: BoxDecoration(
                                      color: NbColors.surfaceHighest,
                                      borderRadius: BorderRadius.circular(8),
                                    ),
                                    child: const Text(
                                      'Gradual Rise',
                                      style: TextStyle(
                                          fontSize: 10.5,
                                          color: NbColors.onSurfaceVariant),
                                    ),
                                  ),
                                ],
                              ),
                              const SizedBox(height: 12),
                              Container(
                                padding: const EdgeInsets.all(12),
                                decoration: BoxDecoration(
                                  color: NbColors.surfaceLow,
                                  borderRadius: BorderRadius.circular(14),
                                ),
                                child: Row(
                                  children: [
                                    IconButton.filled(
                                      onPressed: () => SoundService.instance
                                          .toggle(EarthSound.lullaby),
                                      icon: const Icon(Icons.play_arrow_rounded),
                                    ),
                                    const SizedBox(width: 10),
                                    Expanded(
                                      child: Column(
                                        crossAxisAlignment:
                                            CrossAxisAlignment.start,
                                        children: [
                                          Text(
                                            a.alarmSoundTitle,
                                            style: const TextStyle(
                                              fontWeight: FontWeight.w700,
                                              fontSize: 13.5,
                                            ),
                                          ),
                                          const Text(
                                            'Melodi Bertahap (Senandung Bumi)',
                                            style: TextStyle(
                                              fontSize: 11.5,
                                              color: NbColors.onSurfaceVariant,
                                            ),
                                          ),
                                        ],
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                              const SizedBox(height: 10),
                              Row(
                                mainAxisAlignment:
                                    MainAxisAlignment.spaceBetween,
                                children: [
                                  const Flexible(
                                    child: Text('🔉 Awal: Tenang (20%)',
                                        overflow: TextOverflow.ellipsis,
                                        style: TextStyle(
                                            fontSize: 11,
                                            color: NbColors.onSurfaceVariant)),
                                  ),
                                  const SizedBox(width: 8),
                                  Flexible(
                                    child: Text(
                                      '🔊 Puncak: ${(a.peakVolume * 100).round()}%',
                                      overflow: TextOverflow.ellipsis,
                                      style: const TextStyle(
                                          fontSize: 11,
                                          color: NbColors.onSurfaceVariant),
                                    ),
                                  ),
                                ],
                              ),
                              Slider(
                                value: a.peakVolume,
                                min: 0.3,
                                max: 1.0,
                                onChanged: (v) =>
                                    _save(a.copyWith(peakVolume: v)),
                              ),
                              SwitchListTile(
                                contentPadding: EdgeInsets.zero,
                                secondary: const Icon(Icons.vibration_rounded,
                                    color: NbColors.primary, size: 20),
                                title: const Text('Getaran Ritmis Sirkadian',
                                    style: TextStyle(
                                        fontSize: 13.5,
                                        fontWeight: FontWeight.w600)),
                                subtitle: const Text(
                                    'Denyut lembut yang semakin teratur',
                                    style: TextStyle(
                                        fontSize: 11.5,
                                        color: NbColors.onSurfaceVariant)),
                                value: a.vibration,
                                onChanged: (v) =>
                                    _save(a.copyWith(vibration: v)),
                              ),
                              const Divider(color: NbColors.glassBorder),
                              Row(
                                children: [
                                  const Icon(Icons.snooze_rounded,
                                      size: 20, color: NbColors.tertiary),
                                  const SizedBox(width: 10),
                                  Expanded(
                                    child: Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: [
                                        const Text('Batas Snooze Cerdas',
                                            style: TextStyle(
                                                fontSize: 13.5,
                                                fontWeight: FontWeight.w600)),
                                        Text(
                                            '${a.snoozeMinutes} Menit • Maks. ${a.maxSnoozeCount}x (Cegah Inersia Tidur)',
                                            style: const TextStyle(
                                                fontSize: 11.5,
                                                color:
                                                    NbColors.onSurfaceVariant)),
                                      ],
                                    ),
                                  ),
                                ],
                              ),
                              const SizedBox(height: 8),
                              Wrap(
                                spacing: 8,
                                children: [5, 10, 15].map((m) {
                                  return ChoiceChip(
                                    key: Key('chip_snooze_$m'),
                                    label: Text('$m mnt'),
                                    selected: a.snoozeMinutes == m,
                                    onSelected: (_) =>
                                        _save(a.copyWith(snoozeMinutes: m)),
                                  );
                                }).toList(),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(height: 18),

                        // 4. Misi Bangun Pagi (Matematika / Pola Memori / 20 Langkah)
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Expanded(
                              child: Text(
                                'Misi Bangun Pagi',
                                overflow: TextOverflow.ellipsis,
                                style: NbTheme.heading(
                                  fontSize: 17,
                                  fontWeight: FontWeight.w800,
                                ),
                              ),
                            ),
                            const SizedBox(width: 8),
                            Container(
                              padding: const EdgeInsets.symmetric(
                                  horizontal: 10, vertical: 4),
                              decoration: BoxDecoration(
                                color: NbColors.surfaceHigh,
                                borderRadius: BorderRadius.circular(999),
                              ),
                              child: Text(
                                '+25 XP • Streak ${c.profile.currentStreak + 1} 🔥',
                                style: const TextStyle(
                                  fontSize: 11,
                                  fontWeight: FontWeight.w700,
                                  color: NbColors.primary,
                                ),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 4),
                        const Text(
                          'Matikan dering alarm dengan menuntaskan tantangan kognitif atau fisik ringan untuk menghalau kantuk instan.',
                          style: TextStyle(
                            fontSize: 12,
                            color: NbColors.onSurfaceVariant,
                          ),
                        ),
                        const SizedBox(height: 12),
                        Row(
                          children: [
                            WakeMissionType.math,
                            WakeMissionType.memory,
                            WakeMissionType.steps,
                          ].map((m) {
                            final sel = a.missionType == m;
                            final icon = switch (m) {
                              WakeMissionType.math => Icons.calculate_outlined,
                              WakeMissionType.memory => Icons.grid_view_rounded,
                              WakeMissionType.steps =>
                                Icons.directions_walk_rounded,
                              WakeMissionType.none => Icons.alarm_off,
                            };
                            return Expanded(
                              child: Padding(
                                padding:
                                    const EdgeInsets.symmetric(horizontal: 4),
                                child: GlassCard(
                                  key: Key('mission_card_${m.name}'),
                                  backgroundColor: sel
                                      ? NbColors.primary.withValues(alpha: 0.18)
                                      : null,
                                  borderColor: sel
                                      ? NbColors.primary.withValues(alpha: 0.65)
                                      : null,
                                  onTap: () => _save(a.copyWith(
                                      missionType: sel
                                          ? WakeMissionType.none
                                          : m)),
                                  padding: const EdgeInsets.symmetric(
                                      vertical: 14, horizontal: 8),
                                  child: Column(
                                    children: [
                                      Container(
                                        width: 36,
                                        height: 36,
                                        decoration: const BoxDecoration(
                                          shape: BoxShape.circle,
                                          color: NbColors.surfaceHighest,
                                        ),
                                        child: Icon(icon,
                                            size: 18, color: NbColors.primary),
                                      ),
                                      const SizedBox(height: 8),
                                      Text(
                                        m.title,
                                        textAlign: TextAlign.center,
                                        style: const TextStyle(
                                          fontSize: 12,
                                          fontWeight: FontWeight.w700,
                                        ),
                                      ),
                                      const SizedBox(height: 2),
                                      Text(
                                        m.subtitle,
                                        textAlign: TextAlign.center,
                                        style: const TextStyle(
                                          fontSize: 10,
                                          color: NbColors.onSurfaceVariant,
                                        ),
                                      ),
                                      if (sel) ...[
                                        const SizedBox(height: 6),
                                        Container(
                                          padding: const EdgeInsets.symmetric(
                                              horizontal: 7, vertical: 2),
                                          decoration: BoxDecoration(
                                            color: NbColors.primary,
                                            borderRadius:
                                                BorderRadius.circular(5),
                                          ),
                                          child: const Text(
                                            'DIPILIH',
                                            style: TextStyle(
                                              fontSize: 9,
                                              fontWeight: FontWeight.w800,
                                              color: NbColors.onPrimary,
                                            ),
                                          ),
                                        ),
                                      ],
                                    ],
                                  ),
                                ),
                              ),
                            );
                          }).toList(),
                        ),
                        const SizedBox(height: 16),

                        // 5. Sinkronisasi Waktu Tidur
                        GlassCard(
                          child: Row(
                            children: [
                              Container(
                                width: 42,
                                height: 42,
                                decoration: BoxDecoration(
                                  borderRadius: BorderRadius.circular(12),
                                  color: NbColors.surfaceHighest,
                                ),
                                child: const Icon(Icons.bedtime_outlined,
                                    color: NbColors.tertiary),
                              ),
                              const SizedBox(width: 12),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    const Text(
                                      'Sinkronisasi Waktu Tidur (5–6 Siklus)',
                                      style: TextStyle(
                                        fontWeight: FontWeight.w700,
                                        fontSize: 13.5,
                                      ),
                                    ),
                                    const SizedBox(height: 3),
                                    Text(
                                      'Tidur ideal pukul ${hhmm(beds[0])} atau ${hhmm(beds[1])} WIB untuk menyelesaikan siklus 90 menit penuh.',
                                      style: const TextStyle(
                                        fontSize: 12,
                                        color: NbColors.onSurfaceVariant,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(height: 18),

                        // 6. Tombol Uji Suara & Coba Misi Bangun + Jadwal 1 Menit
                        FilledButton.icon(
                          key: const Key('btn_try_wake_mission'),
                          onPressed: () => c.triggerTestMissionNow(),
                          icon: const Icon(Icons.play_circle_outline_rounded),
                          label: Text(
                              'Uji Suara & Coba Misi (${a.missionType.title})'),
                        ),
                        const SizedBox(height: 10),
                        OutlinedButton.icon(
                          key: const Key('btn_test_alarm'),
                          onPressed: _scheduleOneMinuteTest,
                          icon: const Icon(Icons.science_outlined, size: 18),
                          label: const Text(
                              'Jadwalkan Alarm Uji Sistem (1 Menit Lagi)'),
                        ),
                      ],
                    ),
                  ),
                ],
              );
            },
          ),
        ),
      ),
    );
  }
}
