import 'package:flutter/foundation.dart';

void playAlarmChime() {
  debugPrint('playAlarmChime (non-web)');
}

void openWebUrl(String url) {
  debugPrint('openWebUrl (non-web): $url');
}

void pickAndUploadWebFile({
  required String fieldType,
  required Function(String fileName, List<int> bytes) onFilePicked,
}) {
  debugPrint('pickAndUploadWebFile (non-web): $fieldType');
}

void downloadExcelFile(String content, String filename) {
  debugPrint('downloadExcelFile (non-web): $filename');
}

void openPrintableDocument(String htmlContent, String title) {
  debugPrint('openPrintableDocument (non-web): $title');
}

void openMediaBytes(List<int> bytes, String mimeType, String filename) {
  debugPrint('openMediaBytes (non-web): $filename ($mimeType)');
}

void downloadBytesFile(List<int> bytes, String filename) {
  debugPrint('downloadBytesFile (non-web): $filename');
}
