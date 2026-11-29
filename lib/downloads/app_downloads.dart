/// In-app download facade. Shared UI imports this only; the real implementation
/// (dart:io streaming + offline player) is selected for mobile/desktop, while
/// the web build gets a no-op stub (browser handles downloads there).
export 'dl_models.dart';
export 'dl_stub.dart' if (dart.library.io) 'dl_io.dart';
