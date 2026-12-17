import 'dart:async';
import 'dart:convert';
import 'dart:html' as html;
import 'dart:js_interop';
import 'dart:js_interop_unsafe';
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

JSObject? _activeSpeechRecognition;

JSFunction? _speechRecognitionConstructor() {
  if (globalContext.has('SpeechRecognition')) {
    final ctor = globalContext['SpeechRecognition'];
    if (ctor.isA<JSFunction>()) return ctor as JSFunction;
  }
  if (globalContext.has('webkitSpeechRecognition')) {
    final ctor = globalContext['webkitSpeechRecognition'];
    if (ctor.isA<JSFunction>()) return ctor as JSFunction;
  }
  return null;
}

bool isVoiceInputSupported() {
  try {
    return _speechRecognitionConstructor() != null;
  } catch (_) {
    return false;
  }
}

bool isVoiceOutputSupported() {
  try {
    final synth = html.window.speechSynthesis;
    synth?.getVoices();
    return synth != null;
  } catch (_) {
    return false;
  }
}

void startVoiceRecognition({
  required void Function(String transcript, bool isFinal) onResult,
  void Function(String error)? onError,
  VoidCallback? onEnd,
  String locale = 'en-IN',
}) {
  try {
    stopVoiceRecognition();
    final ctor = _speechRecognitionConstructor();
    if (ctor == null) {
      onError?.call(
        'Voice recognition is not supported in this browser. Please use Chrome or Edge.',
      );
      onEnd?.call();
      return;
    }

    final recognition = ctor.callAsConstructor<JSObject>();
    _activeSpeechRecognition = recognition;
    recognition['lang'] = locale.toJS;
    recognition['interimResults'] = true.toJS;
    recognition['continuous'] = false.toJS;
    recognition['maxAlternatives'] = 1.toJS;

    recognition['onresult'] = ((JSAny? eventAny) {
      try {
        if (eventAny == null || !eventAny.isA<JSObject>()) return;
        final event = eventAny as JSObject;
        final resultsAny = event['results'];
        if (resultsAny == null || !resultsAny.isA<JSObject>()) return;
        final results = resultsAny as JSObject;
        final lengthVal = results['length'];
        final length =
            lengthVal.isA<JSNumber>() ? (lengthVal as JSNumber).toDartInt : 0;
        if (length <= 0) return;

        final buffer = StringBuffer();
        var anyFinal = false;
        for (var i = 0; i < length; i++) {
          final resAny = results['$i'];
          if (resAny == null || !resAny.isA<JSObject>()) continue;
          final res = resAny as JSObject;
          final isFinalAny = res['isFinal'];
          final isFinal =
              isFinalAny.isA<JSBoolean>() && (isFinalAny as JSBoolean).toDart;
          if (isFinal) anyFinal = true;

          final alt0Any = res['0'];
          if (alt0Any != null && alt0Any.isA<JSObject>()) {
            final alt0 = alt0Any as JSObject;
            final trAny = alt0['transcript'];
            final transcript =
                trAny.isA<JSString>() ? (trAny as JSString).toDart : '';
            if (transcript.isNotEmpty) {
              if (buffer.isNotEmpty) buffer.write(' ');
              buffer.write(transcript.trim());
            }
          }
        }
        final combined = buffer.toString().trim();
        if (combined.isNotEmpty) {
          onResult(combined, anyFinal);
        }
      } catch (e) {
        onError?.call('Could not process speech result: $e');
      }
    }).toJS;

    recognition['onerror'] = ((JSAny? eventAny) {
      var code = 'microphone_error';
      if (eventAny != null && eventAny.isA<JSObject>()) {
        final errAny = (eventAny as JSObject)['error'];
        if (errAny.isA<JSString>()) {
          code = (errAny as JSString).toDart;
        }
      }
      if (code == 'language-not-supported' && locale == 'mr-IN') {
        startVoiceRecognition(
          onResult: onResult,
          onError: onError,
          onEnd: onEnd,
          locale: 'hi-IN',
        );
        return;
      }
      if (code == 'not-allowed' || code == 'service-not-allowed') {
        onError?.call(
          'Microphone permission denied. Allow mic access in your browser to ask by voice.',
        );
      } else if (code == 'no-speech') {
        onError?.call('No speech detected. Tap the mic and speak clearly.');
      } else if (code != 'aborted') {
        onError?.call('Voice input error: $code');
      }
    }).toJS;

    recognition['onend'] = ((JSAny? _) {
      if (identical(_activeSpeechRecognition, recognition)) {
        _activeSpeechRecognition = null;
      }
      onEnd?.call();
    }).toJS;

    recognition.callMethod<JSAny?>('start'.toJS);
  } catch (e) {
    _activeSpeechRecognition = null;
    onError?.call('Unable to start microphone: $e');
    onEnd?.call();
  }
}

void stopVoiceRecognition() {
  final active = _activeSpeechRecognition;
  _activeSpeechRecognition = null;
  if (active == null) return;
  try {
    active.callMethod<JSAny?>('stop'.toJS);
  } catch (_) {}
}

({html.SpeechSynthesisVoice? voice, bool matchedGender}) _pickAssistantVoice(
  html.SpeechSynthesis synth,
  String locale,
  String voiceGender,
) {
  final voices = synth.getVoices();
  if (voices.isEmpty) {
    return (voice: null, matchedGender: false);
  }

  final wantMale = voiceGender.toLowerCase() == 'male';
  final targetLang = locale.toLowerCase();
  final langPrefix = targetLang.split('-').first;

  const femaleTokens = [
    'swara',
    'heera',
    'neerja',
    'kalpana',
    'kanya',
    'priya',
    'ananya',
    'female',
    'woman',
    'zira',
    'aria',
    'samantha',
    'victoria',
    'jenny',
    'susan',
    'catherine',
  ];
  const maleTokens = [
    'manohar',
    'prabhat',
    'ravi',
    'hemant',
    'madhur',
    'aarav',
    'male',
    'man',
    'david',
    'mark',
    'george',
    'daniel',
    'guy',
    'christopher',
    'ryan',
  ];

  html.SpeechSynthesisVoice? bestVoice;
  var bestScore = -999;
  var bestMatchedGender = false;

  for (final v in voices) {
    final vLang = (v.lang ?? '').toLowerCase();
    final vName = '${v.name ?? ''} ${v.voiceUri ?? ''}'.toLowerCase();
    var score = 0;

    if (vLang == targetLang) {
      score += 50;
    } else if (vLang.startsWith(langPrefix)) {
      score += 38;
    } else if (langPrefix == 'mr' && vLang.startsWith('hi')) {
      // Hindi Indian TTS handles Marathi Devanagari syllables far better than English TTS
      score += 24;
    } else if (vLang.endsWith('-in')) {
      score += 12;
    } else if (vLang.startsWith('en')) {
      score += 4;
    }

    final isFemaleName = femaleTokens.any(vName.contains);
    final isMaleName = maleTokens.any(vName.contains);
    var genderMatched = false;

    if (wantMale) {
      if (isMaleName && !isFemaleName) {
        score += 30;
        genderMatched = true;
      } else if (isFemaleName) {
        score -= 18;
      }
    } else {
      if (isFemaleName) {
        score += 30;
        genderMatched = true;
      } else if (isMaleName) {
        score -= 18;
      }
    }

    if (vName.contains('online') || vName.contains('natural') || vName.contains('google')) {
      score += 5;
    }

    if (score > bestScore) {
      bestScore = score;
      bestVoice = v;
      bestMatchedGender = genderMatched;
    }
  }

  return (voice: bestVoice, matchedGender: bestMatchedGender);
}

int _speechSessionId = 0;

Future<void> _ensureVoicesReady(html.SpeechSynthesis synth) async {
  if (synth.getVoices().isNotEmpty) return;
  for (var i = 0; i < 8; i++) {
    await Future<void>.delayed(const Duration(milliseconds: 50));
    if (synth.getVoices().isNotEmpty) return;
  }
}

List<String> _splitSpeechChunks(String text, {int maxLen = 175}) {
  final normalized = text.replaceAll(RegExp(r'\s+'), ' ').trim();
  if (normalized.isEmpty) return const [];
  if (normalized.length <= maxLen) return [normalized];

  final chunks = <String>[];
  var remaining = normalized;
  while (remaining.isNotEmpty) {
    if (remaining.length <= maxLen) {
      chunks.add(remaining);
      break;
    }
    final slice = remaining.substring(0, maxLen);
    var splitIdx = -1;
    for (final sep in ['।', '. ', '! ', '? ', '; ', ', ', ' ']) {
      final idx = slice.lastIndexOf(sep);
      if (idx > (maxLen * 0.45)) {
        splitIdx = idx + (sep == ' ' ? 0 : 1);
        break;
      }
    }
    if (splitIdx <= 0) splitIdx = maxLen;
    final part = remaining.substring(0, splitIdx).trim();
    if (part.isNotEmpty) chunks.add(part);
    remaining = remaining.substring(splitIdx).trim();
  }
  return chunks;
}

String describeAssistantVoice({
  String locale = 'en-IN',
  String voiceGender = 'female',
}) {
  try {
    final synth = html.window.speechSynthesis;
    final isMr = locale.toLowerCase().startsWith('mr');
    final wantMale = voiceGender.toLowerCase() == 'male';
    if (synth == null) {
      return isMr
          ? (wantMale ? 'मराठी • पुरुष' : 'मराठी • महिला')
          : (wantMale ? 'English • Gents' : 'English • Ladies');
    }
    final picked = _pickAssistantVoice(synth, locale, voiceGender);
    final vName = (picked.voice?.name ?? '').trim();
    if (vName.isNotEmpty) {
      final short = vName
          .replaceAll('Microsoft ', '')
          .replaceAll(' Online (Natural)', '')
          .replaceAll(' - Marathi (India)', '')
          .replaceAll(' - English (India)', '');
      return picked.matchedGender
          ? short
          : '$short (${wantMale ? 'Gents Tone' : 'Ladies Tone'})';
    }
    return isMr
        ? (wantMale ? 'मराठी • पुरुष आवाज' : 'मराठी • महिला आवाज')
        : (wantMale ? 'English • Gents Tone' : 'English • Ladies Tone');
  } catch (_) {
    return voiceGender == 'male' ? 'Gents Voice' : 'Ladies Voice';
  }
}

void speakAssistantText(
  String text, {
  String locale = 'en-IN',
  String voiceGender = 'female',
  double speechRate = 1.0,
  VoidCallback? onDone,
}) {
  () async {
    final sessionId = ++_speechSessionId;
    var finished = false;
    void finish() {
      if (finished) return;
      finished = true;
      onDone?.call();
    }

    try {
      final synth = html.window.speechSynthesis;
      final clean = text.trim();
      if (synth == null || clean.isEmpty) {
        finish();
        return;
      }

      synth.cancel();
      await _ensureVoicesReady(synth);
      if (sessionId != _speechSessionId) {
        finish();
        return;
      }

      final wantMale = voiceGender.toLowerCase() == 'male';
      final picked = _pickAssistantVoice(synth, locale, voiceGender);
      final pitch = picked.matchedGender
          ? (wantMale ? 0.94 : 1.04)
          : (wantMale ? 0.78 : 1.14);
      final chunks = _splitSpeechChunks(clean);
      if (chunks.isEmpty) {
        finish();
        return;
      }

      final baseRate = wantMale ? 0.96 : 1.0;
      final clampedRate = (baseRate * speechRate).clamp(0.7, 1.5);
      for (final chunk in chunks) {
        if (sessionId != _speechSessionId) break;
        final c = Completer<void>();
        final utterance = html.SpeechSynthesisUtterance(chunk)
          ..lang = picked.voice?.lang ?? locale
          ..rate = clampedRate
          ..pitch = pitch;
        if (picked.voice != null) {
          utterance.voice = picked.voice;
        }

        late final StreamSubscription<html.Event> endSub;
        late final StreamSubscription<html.Event> errSub;
        Timer? guard;

        void stepDone() {
          guard?.cancel();
          endSub.cancel();
          errSub.cancel();
          if (!c.isCompleted) c.complete();
        }

        endSub = utterance.onEnd.listen((_) => stepDone());
        errSub = utterance.onError.listen((_) => stepDone());
        guard = Timer(const Duration(seconds: 22), stepDone);
        synth.speak(utterance);
        await c.future;
      }
      finish();
    } catch (e) {
      debugPrint('Error speaking assistant text: $e');
      finish();
    }
  }();
}

void stopAssistantSpeech() {
  _speechSessionId++;
  try {
    html.window.speechSynthesis?.cancel();
  } catch (_) {}
}
