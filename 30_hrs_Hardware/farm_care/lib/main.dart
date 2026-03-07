import 'package:flutter/material.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:flutter_dotenv/flutter_dotenv.dart';
import 'firebase_options.dart';
import 'screens/login.dart';
import 'screens/layout.dart';
import 'theme/app_colors.dart';
import 'services/translation_service.dart';

@pragma('vm:entry-point')
Future<void> _firebaseMessagingBackgroundHandler(RemoteMessage message) async {
  await Firebase.initializeApp(options: DefaultFirebaseOptions.currentPlatform);
  await TranslationService.init();
  debugPrint("Handling a background message: ${message.messageId}");
}

const AndroidNotificationChannel standardChannel = AndroidNotificationChannel(
  'high_importance_channel',
  'Standard Notifications',
  importance: Importance.high,
);

const AndroidNotificationChannel alertChannel = AndroidNotificationChannel(
  'alert_channel',
  'Emergency Alerts',
  description: 'High-priority flash notifications for system alerts',
  importance: Importance.max,
  playSound: true,
  enableVibration: true,
);

final FlutterLocalNotificationsPlugin flutterLocalNotificationsPlugin =
    FlutterLocalNotificationsPlugin();

void main() async {
  WidgetsFlutterBinding.ensureInitialized();

  // Load environment variables
  await dotenv.load(fileName: ".env");

  await Firebase.initializeApp(options: DefaultFirebaseOptions.currentPlatform);
  await TranslationService.init();

  FirebaseMessaging.onBackgroundMessage(_firebaseMessagingBackgroundHandler);

  await flutterLocalNotificationsPlugin
      .resolvePlatformSpecificImplementation<
        AndroidFlutterLocalNotificationsPlugin
      >()
      ?.createNotificationChannel(standardChannel);

  await flutterLocalNotificationsPlugin
      .resolvePlatformSpecificImplementation<
        AndroidFlutterLocalNotificationsPlugin
      >()
      ?.createNotificationChannel(alertChannel);

  const AndroidInitializationSettings initializationSettingsAndroid =
      AndroidInitializationSettings('@mipmap/ic_launcher');

  const InitializationSettings initializationSettings = InitializationSettings(
    android: initializationSettingsAndroid,
  );

  await flutterLocalNotificationsPlugin.initialize(
    settings: initializationSettings,
  );

  // Request permission for iOS/Android 13+
  await FirebaseMessaging.instance.requestPermission(
    alert: true,
    badge: true,
    sound: true,
  );

  // Subscribe to 'alerts' topic for push notifications
  await FirebaseMessaging.instance.subscribeToTopic('alerts');

  FirebaseMessaging.onMessage.listen((RemoteMessage message) {
    RemoteNotification? notification = message.notification;
    AndroidNotification? android = message.notification?.android;

    if (notification != null && android != null) {
      final isAlert =
          notification.title?.toLowerCase().contains('alert') ?? false;

      flutterLocalNotificationsPlugin.show(
        id: notification.hashCode,
        title: TranslationService.translate(notification.title ?? ''),
        body: TranslationService.translate(notification.body ?? ''),
        notificationDetails: NotificationDetails(
          android: AndroidNotificationDetails(
            isAlert ? alertChannel.id : standardChannel.id,
            isAlert ? alertChannel.name : standardChannel.name,
            channelDescription: isAlert
                ? alertChannel.description
                : standardChannel.description,
            importance: isAlert
                ? alertChannel.importance
                : standardChannel.importance,
            priority: Priority.max,
            icon: '@mipmap/ic_launcher',
            color: isAlert ? Colors.red : AppColors.primaryBase,
            styleInformation: isAlert
                ? const BigTextStyleInformation('')
                : null,
            fullScreenIntent:
                isAlert, // Required for 'flash' over-app popup drawing
            category: AndroidNotificationCategory.alarm,
          ),
        ),
      );
    }
  });

  runApp(const FarmCareApp());
}

class FarmCareApp extends StatelessWidget {
  const FarmCareApp({Key? key}) : super(key: key);

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'FarmCare',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        fontFamily: 'Inter',
        colorScheme: ColorScheme.fromSeed(
          seedColor: AppColors.primaryBase,
          background: AppColors.bgLight,
        ),
        scaffoldBackgroundColor: AppColors.bgLight,
      ),
      home: StreamBuilder<User?>(
        stream: FirebaseAuth.instance.authStateChanges(),
        builder: (context, snapshot) {
          if (snapshot.connectionState == ConnectionState.waiting) {
            return const Scaffold(
              body: Center(child: CircularProgressIndicator()),
            );
          }
          if (snapshot.hasData) {
            return const AppLayout();
          }
          return const LoginScreen();
        },
      ),
    );
  }
}
