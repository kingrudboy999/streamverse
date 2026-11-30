import 'package:flutter/widgets.dart';

/// Global navigator key so notification taps (which happen outside the widget
/// tree) can push screens into the running app.
final GlobalKey<NavigatorState> appNavigatorKey = GlobalKey<NavigatorState>();
