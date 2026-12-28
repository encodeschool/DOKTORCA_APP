import 'dart:async';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:home_widget/home_widget.dart';

import 'core/session.dart';
import 'core/mobile_push_notifications.dart';
import 'core/realtime_events.dart';
import 'core/theme.dart';
import 'features/appointments/appointments_screen.dart';
import 'features/auth/login_screen.dart';
import 'features/doctors/doctors_screen.dart';
import 'features/health/health_screen.dart';
import 'features/health/water_quick_add_widget.dart';
import 'features/home/home_screen.dart';
import 'features/profile/profile_screen.dart';
import 'localization/strings.dart';
import 'widgets/app_backdrop.dart';
import 'widgets/glass_bottom_bar.dart';
import 'widgets/loading_screen.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  if (Platform.isAndroid) {
    await HomeWidget.registerInteractivityCallback(
      waterQuickAddWidgetCallback,
    );
  }
  await MobilePushNotifications.instance.initialize();
  runApp(const SalomatApp());
}

class SalomatApp extends StatefulWidget {
  const SalomatApp({super.key});
  @override
  State<SalomatApp> createState() => _SalomatAppState();
}

class _SalomatAppState extends State<SalomatApp> {
  bool? _signedIn;

  @override
  void initState() {
    super.initState();
    _check();
  }

  Future<void> _check() async {
    final token = await Session.accessToken();
    setState(() => _signedIn = token != null);
  }

  @override
  Widget build(BuildContext context) {
    // Rebuild the whole app when the language changes (no restart needed).
    return ValueListenableBuilder<String>(
      valueListenable: Strings.language,
      builder: (_, __, ___) => MaterialApp(
        title: 'Salomat',
        debugShowCheckedModeBanner: false,
        theme: AppTheme.light,
        darkTheme: AppTheme.dark,
        builder: (context, child) => Stack(
          fit: StackFit.expand,
          children: [
            const AppBackdrop(),
            if (child != null) child,
          ],
        ),
        home: _signedIn == null
            ? const SalomatLoadingScreen()
            : RootShell(
                isSignedIn: _signedIn!,
                onSignedIn: () => setState(() => _signedIn = true),
                onSignedOut: () => setState(() => _signedIn = false),
              ),
      ),
    );
  }
}

/// Guests enter on the public map; personal areas prompt for sign-in.
class RootShell extends StatefulWidget {
  const RootShell({
    super.key,
    required this.isSignedIn,
    required this.onSignedIn,
    required this.onSignedOut,
  });
  final bool isSignedIn;
  final VoidCallback onSignedIn;
  final VoidCallback onSignedOut;
  @override
  State<RootShell> createState() => _RootShellState();
}

class _RootShellState extends State<RootShell> {
  late int _index;
  StreamSubscription<RealtimeEvent>? _eventSubscription;

  @override
  void initState() {
    super.initState();
    _index = widget.isSignedIn ? 0 : 1;
    if (widget.isSignedIn) _startRealtime();
  }

  @override
  void didUpdateWidget(covariant RootShell oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.isSignedIn && !widget.isSignedIn) _index = 1;
    if (!oldWidget.isSignedIn && widget.isSignedIn) _startRealtime();
    if (oldWidget.isSignedIn && !widget.isSignedIn) _stopRealtime();
  }

  @override
  void dispose() {
    _stopRealtime();
    super.dispose();
  }

  void _startRealtime() {
    RealtimeEvents.instance.start();
    _eventSubscription ??= RealtimeEvents.instance.stream.listen((event) {
      if (event.type != 'notification' || event.data is! Map) return;
      final notification = event.data as Map;
      final id = notification['id']?.toString();
      final title = notification['title']?.toString();
      if (id == null || title == null) return;
      unawaited(MobilePushNotifications.instance
          .show(id, title, notification['body']?.toString())
          .catchError((Object error) {
        debugPrint('Could not display notification: $error');
      }));
    });
  }

  void _stopRealtime() {
    final subscription = _eventSubscription;
    _eventSubscription = null;
    if (subscription != null) unawaited(subscription.cancel());
    unawaited(RealtimeEvents.instance.stop());
  }

  Future<bool> _requestSignIn() async {
    if (widget.isSignedIn) return true;
    final signedIn = await Navigator.of(context).push<bool>(
      MaterialPageRoute(
        builder: (loginContext) => LoginScreen(
          onClose: () => Navigator.of(loginContext).pop(false),
          onSignedIn: () => Navigator.of(loginContext).pop(true),
        ),
      ),
    );
    if (signedIn == true && mounted) widget.onSignedIn();
    return signedIn == true;
  }

  Future<void> _navigateTo(int index) async {
    if (index != 1 && !widget.isSignedIn && !await _requestSignIn()) return;
    if (mounted) setState(() => _index = index);
  }

  @override
  Widget build(BuildContext context) {
    final bottomBarSpace =
        _index == 1 ? 0.0 : GlassBottomBar.reservedHeight(context);
    final pages = <Widget>[
      if (widget.isSignedIn)
        HomeScreen(onOpenDoctors: () => _navigateTo(1))
      else
        const SizedBox.shrink(),
      DoctorsScreen(
        isSignedIn: widget.isSignedIn,
        onNavigate: _navigateTo,
        onRequestSignIn: _requestSignIn,
      ),
      if (widget.isSignedIn)
        const AppointmentsScreen()
      else
        const SizedBox.shrink(),
      if (widget.isSignedIn)
        HealthScreen(isVisible: _index == 3)
      else
        const SizedBox.shrink(),
      if (widget.isSignedIn)
        ProfileScreen(onSignedOut: widget.onSignedOut)
      else
        const SizedBox.shrink(),
    ];
    return Scaffold(
      extendBody: true,
      body: Padding(
        padding: EdgeInsets.only(bottom: bottomBarSpace),
        child: IndexedStack(index: _index, children: pages),
      ),
      bottomNavigationBar: _index == 1
          ? null
          : GlassBottomBar(
              selectedIndex: _index,
              onDestinationSelected: _navigateTo,
              destinations: [
                NavigationDestination(
                    icon: const Icon(Icons.home), label: Strings.t('home')),
                NavigationDestination(
                    icon: const Icon(Icons.medical_services),
                    label: Strings.t('doctors')),
                NavigationDestination(
                    icon: const Icon(Icons.calendar_month),
                    label: Strings.t('appointments')),
                NavigationDestination(
                    icon: const Icon(Icons.favorite),
                    label: Strings.t('health')),
                NavigationDestination(
                    icon: const Icon(Icons.person),
                    label: Strings.t('profile')),
              ],
            ),
    );
  }
}
