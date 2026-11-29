/// Cross-platform persistence for user-supplied ("Connect a source") video
/// links, keyed by movie id. localStorage on web, a JSON file on mobile.
export 'cs_io.dart' if (dart.library.html) 'cs_web.dart';
