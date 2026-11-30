/// Entry point for the automated movie-notification system.
/// Native (Android/iOS) uses flutter_local_notifications + workmanager;
/// web is a no-op (web already has FCM push).
export 'notif_stub.dart' if (dart.library.io) 'notif_io.dart';
