import 'package:flutter/foundation.dart';

/// True in the Windows app. GPS attendance and the fingerprint lock stay on the phone.
bool get isDesktopApp => defaultTargetPlatform == TargetPlatform.windows;
