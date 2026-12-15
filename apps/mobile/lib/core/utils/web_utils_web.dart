import 'dart:convert';
import 'dart:html' as html;
import 'dart:math' as math;
import 'package:flutter/foundation.dart';

String _buildChimeWavDataUri() {
  const sampleRate = 8000;
  const totalMs = 700;
  final numSamples = (sampleRate * totalMs / 1000).round();
  final byteData = ByteData(44 + numSamples * 2);

  void writeString(int offset, String s) {
    for (int i = 0; i < s.length; i++) {
      byteData.setUint8(offset + i, s.codeUnitAt(i));
    }
  }

  writeString(0, 'RIFF');
  byteData.setUint32(4, 36 + numSamples * 2, Endian.little);
  writeString(8, 'WAVE');
  writeString(12, 'fmt ');
  byteData.setUint32(16, 16, Endian.little);
  byteData.setUint16(20, 1, Endian.little);
  byteData.setUint16(22, 1, Endian.little);
  byteData.setUint32(24, sampleRate, Endian.little);
  byteData.setUint32(28, sampleRate * 2, Endian.little);
  byteData.setUint16(32, 2, Endian.little);
  byteData.setUint16(34, 16, Endian.little);
  writeString(36, 'data');
  byteData.setUint32(40, numSamples * 2, Endian.little);

  for (int i = 0; i < numSamples; i++) {
    final t = i / sampleRate;
    double freq = 880.0;
    if (t > 0.22 && t <= 0.44) freq = 1174.66;
    if (t > 0.44) freq = 880.0;
    final segmentT = (t % 0.22) / 0.22;
    final env = segmentT < 0.1 ? (segmentT / 0.1) : (1.0 - segmentT);
    final sample = (math.sin(2 * math.pi * freq * t) * env * 12000).round().clamp(-32767, 32767);
    byteData.setInt16(44 + i * 2, sample, Endian.little);
  }

  final b64 = base64Encode(byteData.buffer.asUint8List());
  return 'data:audio/wav;base64,$b64';
}

void playAlarmChime() {
  try {
    final audio = html.AudioElement(_buildChimeWavDataUri());
    audio.play().catchError((_) {});
  } catch (e) {
    debugPrint('Alarm sound error: $e');
  }
}

void openWebUrl(String url) {
  try {
    html.window.open(url, '_blank');
  } catch (e) {
    debugPrint('Error opening web URL: $e');
  }
}

void pickAndUploadWebFile({
  required String fieldType,
  required Function(String fileName, List<int> bytes) onFilePicked,
}) {
  try {
    final uploadInput = html.FileUploadInputElement();
    if (fieldType == 'PHOTO' || fieldType == 'IMAGE' || fieldType == 'LOGO') {
      uploadInput.accept = 'image/png,image/jpeg,image/webp,image/gif,image/*';
    } else if (fieldType == 'VIDEO') {
      uploadInput.accept = 'video/mp4,video/webm,video/quicktime,video/*';
    } else if (fieldType == 'MEDIA') {
      uploadInput.accept = 'image/*,video/*';
    } else if (fieldType == 'PDF' || fieldType == 'SPEC_SHEET' || fieldType == 'USER_MANUAL' || fieldType == 'CERTIFICATE' || fieldType == 'INVOICE') {
      uploadInput.accept = '.pdf,application/pdf';
    } else if (fieldType == 'ARTWORK') {
      uploadInput.accept = '.pdf,.ai,.eps,.psd,.png,.jpg,application/pdf,image/*';
    } else if (fieldType == 'AUDIO') {
      uploadInput.accept = 'audio/*';
    } else if (fieldType == 'EXCEL') {
      uploadInput.accept = '.xlsx,.xls,.csv,application/vnd.openxmlformats-officedocument.spreadsheetml.sheet,application/vnd.ms-excel,text/csv';
    } else if (fieldType == 'TASK_DOC') {
      uploadInput.accept = '.pdf,.xls,.xlsx,.csv,.doc,.docx,.png,.jpg,.jpeg,.webp,.gif,application/pdf,image/*';
    } else {
      uploadInput.accept = '*/*'; // Accept ANY format
    }
    uploadInput.multiple = false;
    uploadInput.click();

    uploadInput.onChange.listen((e) {
      final files = uploadInput.files;
      if (files != null && files.isNotEmpty) {
        final file = files[0];
        final reader = html.FileReader();
        reader.readAsArrayBuffer(file);
        reader.onLoadEnd.listen((e) {
          final bytes = (reader.result as List<int>);
          onFilePicked(file.name, bytes);
        });
      }
    });
  } catch (e) {
    debugPrint('Error picking file: $e');
  }
}

void downloadExcelFile(String content, String filename) {
  try {
    final isXls = filename.toLowerCase().endsWith('.xls');
    final mimeType = isXls ? 'application/vnd.ms-excel;charset=utf-8;' : 'text/csv;charset=utf-8;';
    
    // For CSV, add BOM for Excel compatibility, for HTML (.xls) we already have meta charset
    final bytes = isXls ? [content] : ['\uFEFF', content];
    
    final blob = html.Blob(bytes, mimeType);
    final url = html.Url.createObjectUrlFromBlob(blob);
    final anchor = html.AnchorElement(href: url)
      ..setAttribute('download', filename)
      ..style.display = 'none';
    html.document.body?.children.add(anchor);
    anchor.click();
    html.document.body?.children.remove(anchor);
    html.Url.revokeObjectUrl(url);
  } catch (e) {
    debugPrint('Error downloading file: $e');
  }
}

void openPrintableDocument(String htmlContent, String title) {
  try {
    final blob = html.Blob([htmlContent], 'text/html;charset=utf-8');
    final url = html.Url.createObjectUrlFromBlob(blob);
    final win = html.window.open(url, '_blank');
    if (win == null) {
      // In case popups are blocked, download as HTML file
      final anchor = html.AnchorElement(href: url)
        ..setAttribute('download', '$title.html')
        ..style.display = 'none';
      html.document.body?.children.add(anchor);
      anchor.click();
      html.document.body?.children.remove(anchor);
    }
    Future.delayed(const Duration(seconds: 15), () {
      html.Url.revokeObjectUrl(url);
    });
  } catch (e) {
    debugPrint('Error opening printable document: $e');
  }
}

void openMediaBytes(List<int> bytes, String mimeType, String filename) {
  try {
    final blob = html.Blob([Uint8List.fromList(bytes)], mimeType);
    final url = html.Url.createObjectUrlFromBlob(blob);
    html.window.open(url, '_blank');
    Future.delayed(const Duration(seconds: 30), () {
      html.Url.revokeObjectUrl(url);
    });
  } catch (e) {
    debugPrint('Error opening media blob: $e');
  }
}

void downloadBytesFile(List<int> bytes, String filename) {
  try {
    final blob = html.Blob([Uint8List.fromList(bytes)]);
    final url = html.Url.createObjectUrlFromBlob(blob);
    final anchor = html.AnchorElement(href: url)
      ..setAttribute('download', filename)
      ..style.display = 'none';
    html.document.body?.children.add(anchor);
    anchor.click();
    html.document.body?.children.remove(anchor);
    Future.delayed(const Duration(seconds: 15), () {
      html.Url.revokeObjectUrl(url);
    });
  } catch (e) {
    debugPrint('Error downloading binary file: $e');
  }
}
