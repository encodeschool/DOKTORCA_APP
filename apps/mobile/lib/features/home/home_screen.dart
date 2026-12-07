import 'package:flutter/material.dart';
import '../../core/api_client.dart';
import '../../localization/strings.dart';
import '../../widgets/async_view.dart';
import '../documents/documents_screen.dart';
import '../emergency/emergency_screen.dart';
import '../family/family_screen.dart';
import '../notifications/notifications_screen.dart';
import '../prescriptions/prescriptions_screen.dart';
import '../../widgets/glass_surface.dart';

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
    final upcoming = appointments
        .where((a) =>
            a['status'] == 'CONFIRMED' &&
            DateTime.parse(a['startsAt']).isAfter(DateTime.now()))
        .toList()
      ..sort((a, b) => a['startsAt'].compareTo(b['startsAt']));
    return {
      'me': me,
      'family': family,
      'next': upcoming.isEmpty ? null : upcoming.first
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
    return Scaffold(
      body: SafeArea(
        child: AsyncView<Map<String, dynamic>>(
          future: _future,
          onRetry: _reload,
          builder: (context, data) {
            final next = data['next'];
            final scheme = Theme.of(context).colorScheme;
            return RefreshIndicator(
              onRefresh: () async {
                _reload();
              },
              child: ListView(padding: const EdgeInsets.all(20), children: [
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
              ]),
            );
          },
        ),
      ),
    );
  }
}
