import 'dart:async';
import 'dart:html' as html;

class WebPresenceHooks {
  Stream<void> get onVisibilityChange =>
      html.document.onVisibilityChange.map((_) {});
  Stream<void> get onFocus => html.window.onFocus.map((_) {});
  Stream<void> get onBlur => html.window.onBlur.map((_) {});

  bool get isVisible => html.document.visibilityState == 'visible';
  bool get hasFocus => true;
}
