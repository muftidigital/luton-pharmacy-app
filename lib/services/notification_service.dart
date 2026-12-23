import 'package:flutter/foundation.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:timezone/data/latest_all.dart' as tz;
import 'package:timezone/timezone.dart' as tz;

/// Local notification service for Android/iOS notification bar reminders
/// (such as reminding customers to complete an unpaid / cancelled M-Pesa order).
class LutonNotificationService {
  LutonNotificationService._();

  static final LutonNotificationService instance = LutonNotificationService._();

  static const String _channelId = 'luton_order_reminders';
  static const String _channelName = 'Order & Payment Reminders';
  static const String _channelDesc =
      'Notifications for pending or incomplete Luton Hospital Pharmacy orders.';

  final FlutterLocalNotificationsPlugin _plugin =
      FlutterLocalNotificationsPlugin();
  bool _initialized = false;

  Future<void> ensureInitialized() async {
    if (_initialized || kIsWeb) return;
    try {
      tz.initializeTimeZones();
      const androidSettings = AndroidInitializationSettings(
        '@mipmap/ic_launcher',
      );
      const darwinSettings = DarwinInitializationSettings(
        requestAlertPermission: true,
        requestBadgePermission: true,
        requestSoundPermission: true,
      );
      const settings = InitializationSettings(
        android: androidSettings,
        iOS: darwinSettings,
      );
      await _plugin.initialize(settings);
      _initialized = true;
    } catch (e) {
      debugPrint('[LutonNotifications] Init skipped: $e');
    }
  }

  Future<void> requestPermissionIfNeeded() async {
    if (kIsWeb) return;
    try {
      await ensureInitialized();
      final android = _plugin.resolvePlatformSpecificImplementation<
          AndroidFlutterLocalNotificationsPlugin>();
      await android?.requestNotificationsPermission();
    } catch (e) {
      debugPrint('[LutonNotifications] Permission request skipped: $e');
    }
  }

  int _idForOrder(String orderNumber) =>
      (orderNumber.hashCode & 0x7FFFFFFF) % 100000 + 1000;

  NotificationDetails _details() {
    const androidDetails = AndroidNotificationDetails(
      _channelId,
      _channelName,
      channelDescription: _channelDesc,
      importance: Importance.high,
      priority: Priority.high,
      icon: '@mipmap/ic_launcher',
      styleInformation: BigTextStyleInformation(''),
    );
    const darwinDetails = DarwinNotificationDetails(
      presentAlert: true,
      presentBadge: true,
      presentSound: true,
    );
    return const NotificationDetails(
      android: androidDetails,
      iOS: darwinDetails,
    );
  }

  /// Schedules a reminder in the phone's notification bar after [delay]
  /// (default: 2 minutes) so customers who cancelled or missed their M-Pesa
  /// PIN prompt can return and complete their order.
  Future<void> scheduleIncompleteOrderReminder({
    required String orderNumber,
    required String amountLabel,
    Duration delay = const Duration(minutes: 2),
  }) async {
    if (kIsWeb) return;
    try {
      await requestPermissionIfNeeded();
      if (!_initialized) return;

      final id = _idForOrder(orderNumber);
      final scheduledAt = tz.TZDateTime.now(tz.local).add(delay);

      await _plugin.zonedSchedule(
        id,
        'Complete Your Luton Pharmacy Order',
        'Order $orderNumber ($amountLabel) was not completed. Tap to finish M-Pesa payment and arrange dispatch.',
        scheduledAt,
        _details(),
        androidScheduleMode: AndroidScheduleMode.inexactAllowWhileIdle,
        payload: '/checkout',
      );
    } catch (e) {
      debugPrint('[LutonNotifications] Schedule reminder failed: $e');
    }
  }

  /// Shows an immediate notification when an M-Pesa payment is confirmed.
  Future<void> showPaymentConfirmed({
    required String orderNumber,
    required String amountLabel,
    String? receipt,
  }) async {
    if (kIsWeb) return;
    try {
      await ensureInitialized();
      if (!_initialized) return;

      await cancelOrderReminder(orderNumber);
      final receiptText =
          (receipt != null && receipt.isNotEmpty) ? ' • Ref: $receipt' : '';
      await _plugin.show(
        _idForOrder(orderNumber) + 1,
        'M-Pesa Payment Confirmed',
        'Order $orderNumber ($amountLabel)$receiptText received by Luton Hospital Pharmacy.',
        _details(),
        payload: '/orders',
      );
    } catch (e) {
      debugPrint('[LutonNotifications] Show confirmed failed: $e');
    }
  }

  Future<void> cancelOrderReminder(String orderNumber) async {
    if (kIsWeb) return;
    try {
      await ensureInitialized();
      if (!_initialized) return;
      await _plugin.cancel(_idForOrder(orderNumber));
    } catch (_) {
      // Non-critical.
    }
  }
}
