// Web branch of the CSV download. Selected by the conditional import in
// `dive_export_service.dart`; never compiled for iOS/Android.
// ignore_for_file: deprecated_member_use
import 'dart:html' as html;

/// Hands [content] to the browser as a file download.
///
/// On the web there is no temp directory and `share_plus` falls through to the
/// Web Share API, which desktop browsers do not have — that is why the export
/// button used to do nothing.
void downloadTextFile(String filename, String content, String mimeType) {
  final blob = html.Blob([content], mimeType);
  final url = html.Url.createObjectUrlFromBlob(blob);
  final anchor = html.AnchorElement(href: url)
    ..download = filename
    ..style.display = 'none';
  html.document.body?.children.add(anchor);
  anchor.click();
  anchor.remove();
  html.Url.revokeObjectUrl(url);
}