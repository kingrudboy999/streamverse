/// Web / unsupported-platform no-op. Web already uses FCM push (web/push.js).
class NotificationService {
  static final NotificationService instance = NotificationService._();
  NotificationService._();
  factory NotificationService() => instance;

  Future<void> bootstrap() async {}
  Future<void> handleLaunch() async {}
  Future<void> triggerTestMovieNotification() async {}
  Future<void> showDownloadComplete(String title) async {}
}
