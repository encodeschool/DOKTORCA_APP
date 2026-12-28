import 'dart:math' as math;

import 'package:flutter/material.dart';
import '../../core/api_client.dart';
import '../../localization/strings.dart';
import '../../widgets/async_view.dart';
import '../documents/documents_screen.dart';
import '../emergency/emergency_screen.dart';
import '../family/family_screen.dart';
import '../health/wellness_home_panel.dart';
import '../notifications/notifications_screen.dart';
import '../prescriptions/prescriptions_screen.dart';
import '../../widgets/glass_surface.dart';
import '../../widgets/uzbekistan_map.dart';

/// Home: greeting, search, upcoming appointment, family and quick actions (all from the API).
class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key, required this.onOpenDoctors});
  final VoidCallback onOpenDoctors;
  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  final _api = ApiClient.instance;
  late Future<Map<String, dynamic>> _future = _load();

  Future<Map<String, dynamic>> _load() async {
    final me = await _api.get('/users/me');
    final family = await _api.get('/family');
    final appointments = await _api.get('/appointments/mine') as List;
    final prescriptions = await _api.get('/prescriptions/mine') as List;
    final journey = await _api.get('/journey') as List;
    final upcoming = appointments
        .where((a) =>
            a['status'] == 'CONFIRMED' &&
            DateTime.parse(a['startsAt']).isAfter(DateTime.now()))
        .toList()
      ..sort((a, b) => a['startsAt'].compareTo(b['startsAt']));
    return {
      'me': me,
      'family': family,
      'prescriptions': prescriptions,
      'journey': journey,
      'next': upcoming.isEmpty ? null : upcoming.first,
      'appointments': appointments,
    };
  }

  void _open(Widget screen) =>
      Navigator.push(context, MaterialPageRoute(builder: (_) => screen));

  void _reload() {
    if (!mounted) return;
    setState(() {
      _future = _load();
    });
  }

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    const listPadding = EdgeInsets.fromLTRB(20, 20, 20, 0);
    return Scaffold(
      body: SafeArea(
        child: AsyncView<Map<String, dynamic>>(
          future: _future,
          onRetry: _reload,
          builder: (context, data) {
            final next = data['next'];
            final scheme = Theme.of(context).colorScheme;
            final selfMembers = (data['family'] as List)
                .cast<Map>()
                .where((member) => member['relation'] == 'SELF')
                .toList();
            final selfMember = selfMembers.isEmpty ? null : selfMembers.first;
            return RefreshIndicator(
              onRefresh: () async {
                _reload();
              },
              child: ListView(padding: listPadding, children: [
                Padding(
                  padding: const EdgeInsets.only(bottom: 16),
                  child: Row(children: [
                    ClipRRect(
                      borderRadius: BorderRadius.circular(12),
                      child:
                          Image.asset('assets/icon.png', width: 42, height: 42),
                    ),
                    const SizedBox(width: 11),
                    Text('Salomat',
                        style: text.titleLarge?.copyWith(
                          color: scheme.primary,
                          fontWeight: FontWeight.w800,
                          letterSpacing: -0.5,
                        )),
                  ]),
                ),
                GlassSurface(
                  padding: const EdgeInsets.fromLTRB(20, 18, 12, 18),
                  radius: 24,
                  tint: scheme.primary.withAlpha(232),
                  child: Row(children: [
                    Expanded(
                      child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(Strings.t('greeting'),
                                style: TextStyle(
                                    color: scheme.onPrimary.withAlpha(190))),
                            const SizedBox(height: 4),
                            Text(
                              (data['me']['fullName'] as String)
                                  .split(' ')
                                  .first,
                              style: text.headlineSmall?.copyWith(
                                  color: scheme.onPrimary,
                                  fontWeight: FontWeight.w700),
                            ),
                          ]),
                    ),
                    IconButton.filledTonal(
                      onPressed: () => _open(const NotificationsScreen()),
                      tooltip: Strings.t('notifications'),
                      icon: const Icon(Icons.notifications_none),
                    ),
                  ]),
                ),
                const SizedBox(height: 16),
                TextField(
                  readOnly: true,
                  onTap: widget.onOpenDoctors,
                  decoration: InputDecoration(
                      prefixIcon: const Icon(Icons.search),
                      hintText: Strings.t('search'),
                      border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(16))),
                ),
                const SizedBox(height: 20),
                // if (selfMember != null) ...[
                //   WellnessHomePanel(
                //     memberId: selfMember['id'] as String,
                //     syncAndroidWidgetData: true,
                //   ),
                //   const SizedBox(height: 20),
                // ],
                _HomeDashboard(
                  familyCount: (data['family'] as List).length,
                  appointments: data['appointments'] as List,
                  prescriptionsCount: (data['prescriptions'] as List).length,
                  journey: data['journey'] as List,
                ),
                const SizedBox(height: 20),
                GlassSurface(
                  child: ListTile(
                    leading: CircleAvatar(
                      backgroundColor: scheme.primaryContainer,
                      foregroundColor: scheme.onPrimaryContainer,
                      child: const Icon(Icons.event),
                    ),
                    title: Text(Strings.t('upcoming'),
                        style: const TextStyle(fontWeight: FontWeight.w700)),
                    subtitle: Padding(
                      padding: const EdgeInsets.only(top: 4),
                      child: Text(next == null
                          ? Strings.t('noData')
                          : '${next['doctorName']} · ${DateTime.parse(next['startsAt']).toLocal().toString().substring(0, 16)}'),
                    ),
                  ),
                ),
                const SizedBox(height: 12),
                Text(Strings.t('family'), style: text.titleLarge),
                SizedBox(
                  height: 96,
                  child: ListView(scrollDirection: Axis.horizontal, children: [
                    for (final m in data['family'] as List)
                      Padding(
                        padding: const EdgeInsets.only(right: 16, top: 8),
                        child: Column(children: [
                          CircleAvatar(
                              radius: 28,
                              child: Text((m['fullName'] as String)[0])),
                          const SizedBox(height: 4),
                          Text((m['fullName'] as String).split(' ').first),
                        ]),
                      ),
                    IconButton(
                        onPressed: () => _open(const FamilyScreen()),
                        icon: const Icon(Icons.add_circle_outline, size: 40)),
                  ]),
                ),
                const SizedBox(height: 8),
                Text(Strings.t('quickActions'), style: text.titleLarge),
                const SizedBox(height: 8),
                Wrap(spacing: 8, runSpacing: 8, children: [
                  ActionChip(
                      avatar: const Icon(Icons.medical_services),
                      label: Text(Strings.t('book')),
                      onPressed: widget.onOpenDoctors),
                  ActionChip(
                      avatar: const Icon(Icons.medication),
                      label: Text(Strings.t('prescriptions')),
                      onPressed: () => _open(const PrescriptionsScreen())),
                  ActionChip(
                      avatar: const Icon(Icons.folder),
                      label: Text(Strings.t('documents')),
                      onPressed: () => _open(const DocumentsScreen())),
                  ActionChip(
                      avatar: const Icon(Icons.emergency, color: Colors.red),
                      label: Text(Strings.t('emergency')),
                      onPressed: () => _open(const EmergencyScreen())),
                ]),
                const SizedBox(height: 20),
                const UzbekistanMap(),
              ]),
            );
          },
        ),
      ),
    );
  }
}

class _HomeDashboard extends StatelessWidget {
  const _HomeDashboard({
    required this.familyCount,
    required this.appointments,
    required this.prescriptionsCount,
    required this.journey,
  });

  final int familyCount;
  final List appointments;
  final int prescriptionsCount;
  final List journey;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final scheme = Theme.of(context).colorScheme;
    final completed =
        appointments.where((item) => item['status'] == 'COMPLETED').length;
    final confirmed =
        appointments.where((item) => item['status'] == 'CONFIRMED').length;
    final cancelled =
        appointments.where((item) => item['status'] == 'CANCELLED').length;
    final done = journey.where((item) => item['state'] == 'DONE').length;
    final current = journey.where((item) => item['state'] == 'CURRENT').length;
    final progress =
        journey.isEmpty ? 0 : (done / journey.length * 100).round();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(Strings.t('dashboard'), style: text.titleLarge),
        const SizedBox(height: 4),
        Text(
          Strings.t('dashboardIntro'),
          style: text.bodySmall?.copyWith(color: scheme.onSurfaceVariant),
        ),
        const SizedBox(height: 12),
        Row(
          children: [
            Expanded(
              child: _DashboardStat(
                icon: Icons.family_restroom,
                value: '$familyCount',
                label: Strings.t('familyMembers'),
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: _DashboardStat(
                icon: Icons.event_available,
                value: '${appointments.length}',
                label: Strings.t('appointments'),
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: _DashboardStat(
                icon: Icons.medication,
                value: '$prescriptionsCount',
                label: Strings.t('prescriptions'),
              ),
            ),
          ],
        ),
        const SizedBox(height: 12),
        GlassSurface(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(Strings.t('appointmentStatus'), style: text.titleMedium),
              const SizedBox(height: 4),
              Text(
                Strings.t('appointmentStatusIntro'),
                style: text.bodySmall?.copyWith(
                  color: scheme.onSurfaceVariant,
                ),
              ),
              const SizedBox(height: 14),
              _AppointmentBarChart(
                completed: completed,
                confirmed: confirmed,
                cancelled: cancelled,
              ),
              const SizedBox(height: 18),
              Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(Strings.t('careProgress'),
                            style: text.titleMedium),
                        const SizedBox(height: 4),
                        Text(
                          Strings.t('careProgressIntro'),
                          style: text.bodySmall?.copyWith(
                            color: scheme.onSurfaceVariant,
                          ),
                        ),
                        const SizedBox(height: 10),
                        Text(
                          '$done ${Strings.t('completed')} · $current ${Strings.t('journeyCurrent')}',
                          style: text.labelMedium,
                        ),
                      ],
                    ),
                  ),
                  SizedBox(
                    width: 82,
                    height: 82,
                    child: CustomPaint(
                      painter: _CareProgressPainter(
                        doneRatio: journey.isEmpty ? 0 : done / journey.length,
                        currentRatio:
                            journey.isEmpty ? 0 : current / journey.length,
                        doneColor: scheme.primary,
                        currentColor: scheme.secondary,
                        todoColor: scheme.outlineVariant,
                      ),
                      child: Center(
                        child: Text(
                          '$progress%',
                          style: text.titleMedium?.copyWith(
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class _DashboardStat extends StatelessWidget {
  const _DashboardStat({
    required this.icon,
    required this.value,
    required this.label,
  });

  final IconData icon;
  final String value;
  final String label;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final text = Theme.of(context).textTheme;
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: scheme.surface,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: scheme.outlineVariant),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, size: 20, color: scheme.primary),
          const SizedBox(height: 8),
          Text(value,
              style: text.titleLarge?.copyWith(fontWeight: FontWeight.w800)),
          Text(
            label,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: text.labelSmall?.copyWith(
              color: scheme.onSurfaceVariant,
            ),
          ),
        ],
      ),
    );
  }
}

class _AppointmentBarChart extends StatelessWidget {
  const _AppointmentBarChart({
    required this.completed,
    required this.confirmed,
    required this.cancelled,
  });

  final int completed;
  final int confirmed;
  final int cancelled;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final text = Theme.of(context).textTheme;
    final values = [
      (Strings.t('completed'), completed, scheme.primary),
      (Strings.t('confirmed'), confirmed, scheme.secondary),
      (Strings.t('cancelled'), cancelled, scheme.error),
    ];
    final maxValue =
        values.fold<int>(1, (max, item) => item.$2 > max ? item.$2 : max);

    return SizedBox(
      height: 120,
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.end,
        children: [
          for (final item in values)
            Expanded(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.end,
                children: [
                  Text('${item.$2}', style: text.labelSmall),
                  const SizedBox(height: 5),
                  Container(
                    width: 34,
                    height: 70 * item.$2 / maxValue,
                    decoration: BoxDecoration(
                      color: item.$3,
                      borderRadius: BorderRadius.circular(10),
                    ),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    item.$1,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: text.labelSmall?.copyWith(
                      color: scheme.onSurfaceVariant,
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

class _CareProgressPainter extends CustomPainter {
  const _CareProgressPainter({
    required this.doneRatio,
    required this.currentRatio,
    required this.doneColor,
    required this.currentColor,
    required this.todoColor,
  });

  final double doneRatio;
  final double currentRatio;
  final Color doneColor;
  final Color currentColor;
  final Color todoColor;

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height / 2);
    final radius = size.width / 2 - 7;
    final rect = Rect.fromCircle(center: center, radius: radius);
    const start = -math.pi / 2;
    final doneSweep = math.pi * 2 * doneRatio;
    final currentSweep = math.pi * 2 * currentRatio;
    final todoSweep = math.pi * 2 * (1 - doneRatio - currentRatio);
    canvas.drawArc(
      rect,
      start,
      doneSweep,
      false,
      Paint()
        ..color = doneColor
        ..style = PaintingStyle.stroke
        ..strokeWidth = 9
        ..strokeCap = StrokeCap.round,
    );
    canvas.drawArc(
      rect,
      start + doneSweep,
      currentSweep,
      false,
      Paint()
        ..color = currentColor
        ..style = PaintingStyle.stroke
        ..strokeWidth = 9
        ..strokeCap = StrokeCap.round,
    );
    canvas.drawArc(
      rect,
      start + doneSweep + currentSweep,
      todoSweep,
      false,
      Paint()
        ..color = todoColor
        ..style = PaintingStyle.stroke
        ..strokeWidth = 9
        ..strokeCap = StrokeCap.round,
    );
  }

  @override
  bool shouldRepaint(covariant _CareProgressPainter oldDelegate) =>
      oldDelegate.doneRatio != doneRatio ||
      oldDelegate.currentRatio != currentRatio ||
      oldDelegate.doneColor != doneColor ||
      oldDelegate.currentColor != currentColor ||
      oldDelegate.todoColor != todoColor;
}
