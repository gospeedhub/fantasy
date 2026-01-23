/// Stub for dart:html on non-web platforms
/// This file is used on non-web platforms where dart:html is not available

class HtmlDocument {
  /// Matches dart:html Document.hidden (nullable on web)
  bool? get hidden => false;

  void addEventListener(String type, Function(dynamic) listener) {}
}

/// Stub document for non-web platforms
final document = HtmlDocument();
