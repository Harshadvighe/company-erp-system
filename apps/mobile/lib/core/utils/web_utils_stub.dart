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

bool isVoiceInputSupported() => false;

bool isVoiceOutputSupported() => false;

void startVoiceRecognition({
  required void Function(String transcript, bool isFinal) onResult,
  void Function(String error)? onError,
  VoidCallback? onEnd,
  String locale = 'en-IN',
}) {
  onError?.call('Voice input is only available in supported web browsers.');
  onEnd?.call();
}

void stopVoiceRecognition() {}

void speakAssistantText(
  String text, {
  String locale = 'en-IN',
  String voiceGender = 'female',
  double speechRate = 1.0,
  VoidCallback? onDone,
}) {
  onDone?.call();
}

void stopAssistantSpeech() {}

String describeAssistantVoice({
  String locale = 'en-IN',
  String voiceGender = 'female',
}) {
  final isMr = locale.toLowerCase().startsWith('mr');
  final isMale = voiceGender.toLowerCase() == 'male';
  if (isMr) {
    return isMale ? 'मराठी • पुरुष आवाज' : 'मराठी • महिला आवाज';
  }
  return isMale ? 'English • Gents Voice' : 'English • Ladies Voice';
}
