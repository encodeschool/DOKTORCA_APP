import 'dart:io';
import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'api_client.dart';
import 'session.dart';
import '../localization/strings.dart';

class MobilePushNotifications {
  MobilePushNotifications._();
  static final MobilePushNotifications instance = MobilePushNotifications._();

  static const _channelId = 'salomat_messages';
  static const _channelName = 'Salomat messages';
  static const _channelDescription = 'Messages and care updates';
  static const _channel = AndroidNotificationChannel(
    _channelId,
    _channelName,
    description: _channelDescription,
    importance: Importance.max,
    playSound: true,
    enableVibration: true,
  );
  static const _apiKey = String.fromEnvironment('FIREBASE_API_KEY');
  static const _androidAppId =
      String.fromEnvironment('FIREBASE_ANDROID_APP_ID');
  static const _iosAppId = String.fromEnvironment('FIREBASE_IOS_APP_ID');
  static const _senderId =
      String.fromEnvironment('FIREBASE_MESSAGING_SENDER_ID');
  static const _projectId = String.fromEnvironment('FIREBASE_PROJECT_ID');
  static const _storageBucket =
      String.fromEnvironment('FIREBASE_STORAGE_BUCKET');
  static const _vapidKey = String.fromEnvironment('FIREBASE_VAPID_KEY');

  final FlutterLocalNotificationsPlugin _local =
      FlutterLocalNotificationsPlugin();
  final Set<String> _shown = <String>{};
  bool _firebaseReady = false;

  bool get configured => _firebaseReady;

  bool get _hasDartOptions =>
      _apiKey.isNotEmpty &&
      _androidAppId.isNotEmpty &&
      _iosAppId.isNotEmpty &&
      _senderId.isNotEmpty &&
      _projectId.isNotEmpty;

  Future<void> initialize() async {
    const settings = InitializationSettings(
      android: AndroidInitializationSettings('@mipmap/ic_launcher'),
      iOS: DarwinInitializationSettings(
        requestAlertPermission: false,
        requestBadgePermission: false,
        requestSoundPermission: false,
      ),
    );
    await _local.initialize(settings: settings);
    await _local
        .resolvePlatformSpecificImplementation<
            AndroidFlutterLocalNotificationsPlugin>()
        ?.createNotificationChannel(_channel);
    try {
      if (_hasDartOptions) {
        await Firebase.initializeApp(
          options: FirebaseOptions(
            apiKey: _apiKey,
            appId: Platform.isAndroid ? _androidAppId : _iosAppId,
            messagingSenderId: _senderId,
            projectId: _projectId,
            storageBucket: _storageBucket.isEmpty ? null : _storageBucket,
          ),
        );
      } else {
        // Use google-services.json on Android or GoogleService-Info.plist on iOS.
        await Firebase.initializeApp();
      }
    } on FirebaseException catch (error) {
      debugPrint('Firebase push is unavailable: ${error.message}');
      return;
    }
    _firebaseReady = true;
    FirebaseMessaging.onMessage.listen(_showRemoteMessage);
    // The backend sends to FCM registration tokens, not Firebase installation IDs.
    // ignore: deprecated_member_use
    FirebaseMessaging.instance.onTokenRefresh.listen((token) async {
      if (await Session.accessToken() == null) return;
      try {
        await ApiClient.instance.registerPushDevice(
          token,
          Platform.isAndroid ? 'ANDROID' : 'IOS',
        );
      } catch (error) {
        debugPrint('Could not update push registration: $error');
      }
    });
  }

  Future<void> enable({bool remoteConfigured = true}) async {
    try {
      if (!remoteConfigured || !_firebaseReady) {
        final android = await _local
            .resolvePlatformSpecificImplementation<
                AndroidFlutterLocalNotificationsPlugin>()
            ?.requestNotificationsPermission();
        final ios = await _local
            .resolvePlatformSpecificImplementation<
                IOSFlutterLocalNotificationsPlugin>()
            ?.requestPermissions(alert: true, badge: true, sound: true);
        final allowed = Platform.isAndroid
            ? android
            : Platform.isIOS
                ? ios
                : null;
        if (allowed == false) {
          throw ApiException(Strings.t('pushPermissionDenied'));
        }
        return;
      }
      final settings = await FirebaseMessaging.instance.requestPermission(
        alert: true,
        badge: true,
        sound: true,
      );
      if (settings.authorizationStatus != AuthorizationStatus.authorized &&
          settings.authorizationStatus != AuthorizationStatus.provisional) {
        throw ApiException(Strings.t('pushPermissionDenied'));
      }
      // ignore: deprecated_member_use
      final token = await FirebaseMessaging.instance.getToken(
        vapidKey: Platform.isAndroid || Platform.isIOS ? null : _vapidKey,
      );
      if (token == null || token.isEmpty) {
        throw ApiException(Strings.t('pushRegistrationFailed'));
      }
      await ApiClient.instance.registerPushDevice(
        token,
        Platform.isAndroid ? 'ANDROID' : 'IOS',
      );
    } on FirebaseException catch (error) {
      throw ApiException(error.message ?? Strings.t('pushRegistrationFailed'));
    } on PlatformException catch (error) {
      throw ApiException(error.message ?? Strings.t('pushRegistrationFailed'));
    }
  }

  Future<void> unregister() async {
    if (!_firebaseReady) return;
    try {
      // ignore: deprecated_member_use
      final token = await FirebaseMessaging.instance.getToken();
      if (token == null || token.isEmpty) return;
      await ApiClient.instance.removePushDevice(
        token,
        Platform.isAndroid ? 'ANDROID' : 'IOS',
      );
    } catch (error) {
      debugPrint('Could not remove push registration: $error');
    }
  }

  Future<void> show(
    String id,
    String title,
    String? body,
  ) async {
    if (!_shown.add(id)) return;
    if (_shown.length > 100) _shown.remove(_shown.first);
    await _local.show(
      id: id.hashCode & 0x7fffffff,
      title: title,
      body: body ?? '',
      notificationDetails: const NotificationDetails(
        android: AndroidNotificationDetails(
          _channelId,
          _channelName,
          channelDescription: _channelDescription,
          importance: Importance.max,
          priority: Priority.high,
          playSound: true,
          enableVibration: true,
        ),
        iOS: DarwinNotificationDetails(
          presentAlert: true,
          presentBadge: true,
          presentSound: true,
        ),
      ),
    );
  }

  Future<void> _showRemoteMessage(RemoteMessage message) async {
    final data = message.data;
    final id = data['notificationId']?.toString() ??
        message.messageId ??
        DateTime.now().microsecondsSinceEpoch.toString();
    try {
      await show(
        id,
        message.notification?.title ?? data['title']?.toString() ?? 'Salomat',
        message.notification?.body ?? data['body']?.toString(),
      );
    } on PlatformException catch (error) {
      debugPrint('Could not display notification: ${error.message}');
    }
  }
}
