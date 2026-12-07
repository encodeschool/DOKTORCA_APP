import 'package:flutter/material.dart';
import '../../core/api_client.dart';
import '../../core/session.dart';
import '../../localization/strings.dart';
import '../../widgets/async_view.dart';
import '../../widgets/glass_surface.dart';
import '../documents/documents_screen.dart';
import '../emergency/emergency_screen.dart';
import '../family/family_screen.dart';
import '../notifications/notifications_screen.dart';
import '../prescriptions/prescriptions_screen.dart';

class ProfileScreen extends StatefulWidget {
  const ProfileScreen({super.key, required this.onSignedOut});
  final VoidCallback onSignedOut;
  @override
  State<ProfileScreen> createState() => _ProfileScreenState();
}

class _ProfileScreenState extends State<ProfileScreen> {
  late Future<Map<String, dynamic>> _future = _load();
  Future<Map<String, dynamic>> _load() async =>
      await ApiClient.instance.get('/users/me') as Map<String, dynamic>;

  void _open(Widget screen) =>
      Navigator.push(context, MaterialPageRoute(builder: (_) => screen));

  /// Who accessed my medical data (audit log).
  Future<void> _showAccessLog() async {
    final entries = await ApiClient.instance.get('/audit/mine') as List;
    if (!mounted) return;
    showModalBottomSheet(
      context: context,
      builder: (_) => ListView(padding: const EdgeInsets.all(16), children: [
        Text(Strings.t('accessLog'),
            style: Theme.of(context).textTheme.titleLarge),
        if (entries.isEmpty)
          Padding(
              padding: const EdgeInsets.all(16),
              child: Text(Strings.t('noData'))),
        for (final e in entries)
          ListTile(
              title: Text('${e['actor']} · ${e['action']}'),
              subtitle: Text('${e['at']}')),
      ]),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: Text(Strings.t('profile'))),
      body: AsyncView<Map<String, dynamic>>(
        future: _future,
        onRetry: () {
          if (!mounted) return;
          setState(() {
            _future = _load();
          });
        },
        builder: (context, me) => ListView(
          padding: const EdgeInsets.all(16),
          children: [
            GlassSurface(
              child: ListTile(
                leading: CircleAvatar(
                  backgroundColor:
                      Theme.of(context).colorScheme.primaryContainer,
                  child: const Icon(Icons.person),
                ),
                title: Text(me['fullName']),
                subtitle: Text(me['email']),
              ),
            ),
            const SizedBox(height: 12),
            GlassSurface(
              child: Column(
                children: [
                  ListTile(
                      leading: const Icon(Icons.family_restroom),
                      title: Text(Strings.t('family')),
                      onTap: () => _open(const FamilyScreen())),
                  ListTile(
                      leading: const Icon(Icons.medication),
                      title: Text(Strings.t('prescriptions')),
                      onTap: () => _open(const PrescriptionsScreen())),
                  ListTile(
                      leading: const Icon(Icons.folder),
                      title: Text(Strings.t('documents')),
                      onTap: () => _open(const DocumentsScreen())),
                  ListTile(
                      leading: const Icon(Icons.notifications),
                      title: Text(Strings.t('notifications')),
                      onTap: () => _open(const NotificationsScreen())),
                  ListTile(
                      leading: const Icon(Icons.emergency),
                      title: Text(Strings.t('healthId')),
                      onTap: () => _open(const EmergencyScreen())),
                  ListTile(
                      leading: const Icon(Icons.visibility),
                      title: Text(Strings.t('accessLog')),
                      onTap: _showAccessLog),
                  ListTile(
                    leading: const Icon(Icons.language),
                    title: Text(Strings.t('language')),
                    trailing: ValueListenableBuilder<String>(
                      valueListenable: Strings.language,
                      builder: (_, lang, __) => DropdownButton<String>(
                        value: lang,
                        items: const [
                          DropdownMenuItem(value: 'en', child: Text('English')),
                          DropdownMenuItem(value: 'ru', child: Text('Русский')),
                          DropdownMenuItem(value: 'uz', child: Text("O'zbek")),
                        ],
                        onChanged: (v) => Strings.language.value = v!,
                      ),
                    ),
                  ),
                  ListTile(
                    leading: const Icon(Icons.logout),
                    title: Text(Strings.t('logout')),
                    onTap: () async {
                      await Session.clear();
                      widget.onSignedOut();
                    },
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
