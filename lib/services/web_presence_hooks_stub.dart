import 'dart:async';

class WebPresenceHooks {
  Stream<void> get onVisibilityChange => const Stream<void>.empty();
  Stream<void> get onFocus => const Stream<void>.empty();
  Stream<void> get onBlur => const Stream<void>.empty();

  bool get isVisible => true;
  bool get hasFocus => true;
}
