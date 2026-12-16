import 'package:flutter/material.dart';

import '../core/smart_alarm_logic.dart';
import '../models/sleep_models.dart';
import '../services/app_controller.dart';
import '../services/notification_service.dart';
import '../services/storage.dart';
import '../theme/app_theme.dart';
import '../widgets/common.dart';

class AlarmScreen extends StatefulWidget {
  const AlarmScreen({super.key});

  @override
  State<AlarmScreen> createState() => _AlarmScreenState();
}

class _AlarmScreenState extends State<AlarmScreen> {
  final c = AppController.instance;
  bool? _exactOk;

  @override
  void initState() {
    super.initState();
    _checkExact();
  }

  Future<void> _checkExact() async {
    final ok = await NotificationService.canScheduleExact();
    if (mounted) setState(() => _exactOk = ok);
  }

  Future<void> _save(AlarmSettings s) async {
    await c.saveAlarm(s);
    if (!mounted) return;
    if (s.enabled && c.alarmState.nextTarget != null) {
      final d = c.alarmState.nextTarget!.difference(DateTime.now());
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(SnackBar(
          key: const Key('snack_alarm_set'),
          content: Text(
              'Alarm berbunyi dalam ${d.inHours} jam ${d.inMinutes % 60} menit'),
        ));
    }
  }

  Future<void> _pickTime() async {
    final a = c.alarm;
    final t = await showTimePicker(
      context: context,
      initialTime: TimeOfDay(hour: a.hour, minute: a.minute),
      helpText: 'Pilih jam bangun',
      builder: (ctx, child) => MediaQuery(
        data: MediaQuery.of(ctx).copyWith(alwaysUse24HourFormat: true),
        child: child!,
      ),
    );
    if (t == null) return;
    await _save(a.copyWith(hour: t.hour, minute: t.minute, enabled: true));
  }

  /// Uji cepat: jadwalkan alarm 1 menit dari sekarang (untuk pengujian).
  Future<void> _testAlarm() async {
    final target = DateTime.now().add(const Duration(minutes: 1));
    final settings = c.alarm.copyWith(enabled: true);
    c.alarm = settings;
    await Storage.saveAlarm(settings);
    c.alarmState = AlarmState(nextTarget: target, isSnooze: true);
    await Storage.saveAlarmState(c.alarmState);
    await NotificationService.scheduleAlarm(target);
    await c.refresh();
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(
        content: Text('Alarm uji dijadwalkan pukul ${hhmm(target)}')));
  }

  @override
  Widget build(BuildContext context) {
    return NightSkyBackground(
      showHills: false,
      child: SafeArea(
        child: ListenableBuilder(
          listenable: c,
          builder: (context, _) {
            final a = c.alarm;
            final target = c.alarmState.nextTarget;
            final wake =
                SmartAlarmLogic.nextAlarmTime(DateTime.now(), a.hour, a.minute);
            final ws = SmartAlarmLogic.windowStart(wake, a.smartWindowMinutes);
            return ListView(
              padding: const EdgeInsets.fromLTRB(20, 16, 20, 40),
              children: [
                const Text('Alarm Pintar',
                    style:
                        TextStyle(fontSize: 26, fontWeight: FontWeight.w700)),
                const Text(
                    'Dibangunkan lembut saat tidurmu paling ringan, seperti matahari terbit perlahan.',
                    style: TextStyle(color: NbColors.textDim)),
                const SizedBox(height: 22),
                Card(
                  child: Padding(
                    padding: const EdgeInsets.all(20),
                    child: Column(
                      children: [
                        Row(
                          children: [
                            const Text('Aktifkan alarm',
                                style: TextStyle(fontSize: 16)),
                            const Spacer(),
                            Switch(
                              key: const Key('switch_alarm'),
                              value: a.enabled,
                              onChanged: (v) => _save(a.copyWith(enabled: v)),
                            ),
                          ],
                        ),
                        InkWell(
                          key: const Key('btn_pick_time'),
                          onTap: _pickTime,
                          borderRadius: BorderRadius.circular(16),
                          child: Padding(
                            padding: const EdgeInsets.symmetric(vertical: 8),
                            child: Text(
                              '${a.hour.toString().padLeft(2, '0')}:${a.minute.toString().padLeft(2, '0')}',
                              key: const Key('txt_alarm_time'),
                              style: TextStyle(
                                fontSize: 72,
                                fontWeight: FontWeight.w300,
                                color: a.enabled
                                    ? NbColors.moon
                                    : NbColors.textDim,
                              ),
                            ),
                          ),
                        ),
                        Text(
                          a.enabled && target != null
                              ? (c.alarmState.isSnooze
                                  ? 'Ditunda hingga ${hhmm(target)}'
                                  : a.smartWindowMinutes > 0
                                      ? 'Jendela bangun: ${hhmm(ws)} – ${hhmm(wake)}'
                                      : 'Berbunyi tepat ${hhmm(wake)}')
                              : 'Ketuk jam untuk mengubah',
                          key: const Key('txt_alarm_window'),
                          style: const TextStyle(color: NbColors.textDim),
                        ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 14),
                _section(
                  icon: Icons.spa,
                  title: 'Jendela bangun pintar',
                  subtitle:
                      'Selama perekaman tidur, alarm berbunyi lebih awal di dalam jendela ini ketika kamu terdeteksi sedang tidur ringan.',
                  child: Wrap(
                    spacing: 8,
                    children: [0, 10, 20, 30, 45].map((m) {
                      return ChoiceChip(
                        key: Key('chip_window_$m'),
                        label: Text(m == 0 ? 'Mati' : '$m mnt'),
                        selected: a.smartWindowMinutes == m,
                        onSelected: (_) =>
                            _save(a.copyWith(smartWindowMinutes: m)),
                      );
                    }).toList(),
                  ),
                ),
                const SizedBox(height: 14),
                _section(
                  icon: Icons.calculate_outlined,
                  title: 'Misi bangun',
                  subtitle:
                      'Selesaikan soal hitungan ringan untuk mematikan alarm agar benar-benar terjaga.',
                  trailing: Switch(
                    key: const Key('switch_math'),
                    value: a.mathMission,
                    onChanged: (v) => _save(a.copyWith(mathMission: v)),
                  ),
                ),
                const SizedBox(height: 14),
                _section(
                  icon: Icons.snooze,
                  title: 'Durasi tunda',
                  child: Wrap(
                    spacing: 8,
                    children: [5, 10, 15].map((m) {
                      return ChoiceChip(
                        key: Key('chip_snooze_$m'),
                        label: Text('$m mnt'),
                        selected: a.snoozeMinutes == m,
                        onSelected: (_) => _save(a.copyWith(snoozeMinutes: m)),
                      );
                    }).toList(),
                  ),
                ),
                if (_exactOk == false) ...[
                  const SizedBox(height: 14),
                  Card(
                    color: NbColors.clay.withValues(alpha: 0.25),
                    child: ListTile(
                      leading: const Icon(Icons.warning_amber,
                          color: NbColors.moon),
                      title: const Text('Izin alarm tepat waktu belum aktif'),
                      subtitle: const Text(
                          'Tanpa izin ini alarm bisa terlambat. Ketuk untuk mengizinkan.'),
                      onTap: () async {
                        await NotificationService.requestPermissions();
                        _checkExact();
                      },
                    ),
                  ),
                ],
                const SizedBox(height: 20),
                OutlinedButton.icon(
                  key: const Key('btn_test_alarm'),
                  onPressed: _testAlarm,
                  icon: const Icon(Icons.science_outlined),
                  label: const Text('Uji alarm (1 menit lagi)'),
                  style: OutlinedButton.styleFrom(
                    foregroundColor: NbColors.forest,
                    padding: const EdgeInsets.symmetric(vertical: 14),
                    side: const BorderSide(color: NbColors.forestDeep),
                    shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(18)),
                  ),
                ),
              ],
            );
          },
        ),
      ),
    );
  }

  Widget _section({
    required IconData icon,
    required String title,
    String? subtitle,
    Widget? child,
    Widget? trailing,
  }) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(18),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(icon, color: NbColors.forest, size: 20),
                const SizedBox(width: 10),
                Expanded(
                    child: Text(title,
                        style: const TextStyle(
                            fontSize: 16, fontWeight: FontWeight.w600))),
                if (trailing != null) trailing,
              ],
            ),
            if (subtitle != null) ...[
              const SizedBox(height: 6),
              Text(subtitle,
                  style:
                      const TextStyle(color: NbColors.textDim, fontSize: 13)),
            ],
            if (child != null) ...[const SizedBox(height: 12), child],
          ],
        ),
      ),
    );
  }
}
