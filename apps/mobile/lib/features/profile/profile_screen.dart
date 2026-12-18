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
  bool _changingPassword = false;
  Future<Map<String, dynamic>> _load() async =>
      await ApiClient.instance.get('/users/me') as Map<String, dynamic>;

  void _open(Widget screen) =>
      Navigator.push(context, MaterialPageRoute(builder: (_) => screen));

  Future<void> _editProfile(Map<String, dynamic> profile) async {
    final controller =
        TextEditingController(text: profile['fullName'] as String? ?? '');
    final fullName = await showDialog<String>(
      context: context,
      builder: (dialogContext) => StatefulBuilder(
        builder: (dialogContext, setDialogState) => AlertDialog(
          title: Text(Strings.t('editProfile')),
          content: TextField(
            controller: controller,
            autofocus: true,
            maxLength: 150,
            textCapitalization: TextCapitalization.words,
            textInputAction: TextInputAction.done,
            decoration: InputDecoration(labelText: Strings.t('fullName')),
            onChanged: (_) => setDialogState(() {}),
            onSubmitted: (value) {
              if (value.trim().isNotEmpty) {
                Navigator.pop(dialogContext, value.trim());
              }
            },
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialogContext),
              child: Text(Strings.t('cancel')),
            ),
            FilledButton(
              onPressed: controller.text.trim().isEmpty
                  ? null
                  : () => Navigator.pop(dialogContext, controller.text.trim()),
              child: Text(Strings.t('saveChanges')),
            ),
          ],
        ),
      ),
    );
    if (fullName == null || !mounted) {
      controller.dispose();
      return;
    }

    try {
      final updated = await ApiClient.instance.put(
        '/users/me',
        body: {'fullName': fullName},
      ) as Map<String, dynamic>;
      if (!mounted) return;
      setState(() {
        _future = Future.value(updated);
      });
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(Strings.t('changesSaved'))),
      );
    } on ApiException catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(error.message)),
      );
    } finally {
      controller.dispose();
    }
  }

  Future<void> _changePassword() async {
    final currentPasswordController = TextEditingController();
    final newPasswordController = TextEditingController();
    final confirmPasswordController = TextEditingController();
    final formKey = GlobalKey<FormState>();
    final passwords = await showDialog<List<String>>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        scrollable: true,
        title: Text(Strings.t('changePassword')),
        content: SizedBox(
          width: 360,
          child: Form(
            key: formKey,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Align(
                  alignment: Alignment.centerLeft,
                  child: Padding(
                    padding: const EdgeInsets.only(bottom: 12),
                    child: Text(Strings.t('passwordChangeIntro')),
                  ),
                ),
                TextFormField(
                  controller: currentPasswordController,
                  autofocus: true,
                  obscureText: true,
                  maxLength: 72,
                  textInputAction: TextInputAction.next,
                  decoration:
                      InputDecoration(labelText: Strings.t('currentPassword')),
                  validator: (value) => value == null || value.isEmpty
                      ? Strings.t('passwordRequired')
                      : null,
                ),
                TextFormField(
                  controller: newPasswordController,
                  obscureText: true,
                  maxLength: 72,
                  textInputAction: TextInputAction.next,
                  decoration:
                      InputDecoration(labelText: Strings.t('newPassword')),
                  validator: (value) {
                    if (value == null || value.isEmpty) {
                      return Strings.t('passwordRequired');
                    }
                    if (value.length < 8) {
                      return Strings.t('passwordTooShort');
                    }
                    if (value.length > 72) {
                      return Strings.t('passwordTooLong');
                    }
                    return null;
                  },
                ),
                TextFormField(
                  controller: confirmPasswordController,
                  obscureText: true,
                  maxLength: 72,
                  textInputAction: TextInputAction.done,
                  decoration: InputDecoration(
                      labelText: Strings.t('confirmNewPassword')),
                  validator: (value) {
                    if (value == null || value.isEmpty) {
                      return Strings.t('passwordRequired');
                    }
                    if (value != newPasswordController.text) {
                      return Strings.t('passwordsDoNotMatch');
                    }
                    return null;
                  },
                ),
                Align(
                  alignment: Alignment.centerLeft,
                  child: Text(
                    Strings.t('passwordLengthHint'),
                    style: Theme.of(context).textTheme.bodySmall,
                  ),
                ),
              ],
            ),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext),
            child: Text(Strings.t('cancel')),
          ),
          FilledButton(
            onPressed: () {
              if (formKey.currentState?.validate() ?? false) {
                Navigator.pop(dialogContext, [
                  currentPasswordController.text,
                  newPasswordController.text,
                ]);
              }
            },
            child: Text(Strings.t('changePassword')),
          ),
        ],
      ),
    );
    if (passwords == null || !mounted) {
      currentPasswordController.dispose();
      newPasswordController.dispose();
      confirmPasswordController.dispose();
      return;
    }

    setState(() => _changingPassword = true);
    try {
      await ApiClient.instance.put(
        '/users/me/password',
        body: {
          'currentPassword': passwords[0],
          'newPassword': passwords[1],
        },
      );
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(Strings.t('passwordChanged'))),
      );
    } on ApiException catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
            content: Text(error.message.isNotEmpty
                ? error.message
                : Strings.t('passwordChangeFailed'))),
      );
    } finally {
      currentPasswordController.dispose();
      newPasswordController.dispose();
      confirmPasswordController.dispose();
      if (mounted) setState(() => _changingPassword = false);
    }
  }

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
                title:
                    Text(me['fullName'] as String? ?? Strings.t('notProvided')),
                subtitle: Text([
                  me['email'] as String? ?? Strings.t('notProvided'),
                  if ((me['phoneNumber'] as String?)?.isNotEmpty ?? false)
                    me['phoneNumber'] as String,
                ].join('\n')),
                isThreeLine:
                    (me['phoneNumber'] as String?)?.isNotEmpty ?? false,
                trailing: IconButton(
                  tooltip: Strings.t('editProfile'),
                  icon: const Icon(Icons.edit_outlined),
                  onPressed: () => _editProfile(me),
                ),
              ),
            ),
            const SizedBox(height: 8),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 8),
              child: Text(
                Strings.t('profileReadOnlyNote'),
                style: Theme.of(context).textTheme.bodySmall,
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
                      leading: const Icon(Icons.password),
                      title: Text(Strings.t(_changingPassword
                          ? 'changingPassword'
                          : 'changePassword')),
                      onTap: _changingPassword ? null : _changePassword,
                      trailing: _changingPassword
                          ? const SizedBox(
                              width: 20,
                              height: 20,
                              child: CircularProgressIndicator(strokeWidth: 2),
                            )
                          : null),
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
