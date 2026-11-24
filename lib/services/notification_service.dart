import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter_local_notifications/flutter_local_notifications.dart';

/// Manages local push notifications for payment reminders and overdue alerts.
class NotificationService {
  static final FlutterLocalNotificationsPlugin _plugin =
      FlutterLocalNotificationsPlugin();

  static bool _initialized = false;

  /// Initializes the notification plugin. Call once at app startup.
  static Future<void> initialize() async {
    if (kIsWeb) return;
    if (_initialized) return;

    const androidSettings = AndroidInitializationSettings('@mipmap/ic_launcher');
    const iosSettings = DarwinInitializationSettings(
      requestAlertPermission: true,
      requestBadgePermission: true,
      requestSoundPermission: true,
    );
    const settings = InitializationSettings(
      android: androidSettings,
      iOS: iosSettings,
    );

    await _plugin.initialize(settings);
    _initialized = true;
  }

  /// Shows a notification for an overdue invoice.
  static Future<void> showOverdueNotification({
    required String invoiceId,
    required String customerName,
    required double amount,
    required int daysOverdue,
  }) async {
    await _plugin.show(
      invoiceId.hashCode,
      'Overdue Invoice Alert',
      '$customerName owes \$${amount.toStringAsFixed(2)} — $daysOverdue days overdue',
      const NotificationDetails(
        android: AndroidNotificationDetails(
          'overdue_invoices',
          'Overdue Invoices',
          channelDescription: 'Notifications for overdue invoices',
          importance: Importance.high,
          priority: Priority.high,
        ),
        iOS: DarwinNotificationDetails(),
      ),
    );
  }

  /// Shows a notification for a payment reminder.
  static Future<void> showPaymentReminder({
    required String customerName,
    required double amount,
    required String dueDate,
  }) async {
    await _plugin.show(
      customerName.hashCode,
      'Payment Reminder',
      '$customerName has an outstanding balance of \$${amount.toStringAsFixed(2)} due $dueDate',
      const NotificationDetails(
        android: AndroidNotificationDetails(
          'payment_reminders',
          'Payment Reminders',
          channelDescription: 'Payment reminder notifications',
          importance: Importance.defaultImportance,
          priority: Priority.defaultPriority,
        ),
        iOS: DarwinNotificationDetails(),
      ),
    );
  }

  /// Shows a generic notification.
  static Future<void> showNotification({
    required String title,
    required String body,
    int id = 0,
  }) async {
    await _plugin.show(
      id,
      title,
      body,
      const NotificationDetails(
        android: AndroidNotificationDetails(
          'general',
          'General',
          channelDescription: 'General notifications',
          importance: Importance.defaultImportance,
          priority: Priority.defaultPriority,
        ),
        iOS: DarwinNotificationDetails(),
      ),
    );
  }

  /// Cancels all notifications.
  static Future<void> cancelAll() async {
    await _plugin.cancelAll();
  }
}