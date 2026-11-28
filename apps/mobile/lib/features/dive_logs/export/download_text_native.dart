// Native branch of the CSV download. The conditional import in
// `dive_export_service.dart` picks the web version on the web; here the file is
// written to disk and handed to the share sheet instead, so this is a no-op.
void downloadTextFile(String filename, String content, String mimeType) {}