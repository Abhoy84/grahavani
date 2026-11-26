import 'package:speech_to_text/speech_to_text.dart';
import 'package:flutter/foundation.dart';
import 'package:permission_handler/permission_handler.dart';

class VoiceService {
  final SpeechToText _speechToText = SpeechToText();
  bool _isAvailable = false;
  String _lastError = '';
  String _status = '';

  String get lastError => _lastError;
  String get status => _status;
  bool get isAvailable => _isAvailable;
  bool get isListening => _speechToText.isListening;

  Future<bool> init() async {
    try {
      // Check for microphone permission explicitly
      var perm = await Permission.microphone.status;
      if (perm.isDenied) {
        perm = await Permission.microphone.request();
        if (perm.isDenied) return false;
      }

      _isAvailable = await _speechToText.initialize(
        onStatus: (status) {
          _status = status;
          debugPrint('Speech Status: $status');
        },
        onError: (error) {
          _lastError = error.errorMsg;
          debugPrint('Speech Error: $error');
        },
      );
      return _isAvailable;
    } catch (e) {
      debugPrint('Voice Init Error: $e');
      return false;
    }
  }

  Future<void> startListening(Function(String, bool) onResult) async {
    if (!_isAvailable) {
      bool available = await init();
      if (!available) return;
    }

    if (_speechToText.isListening) return;

    await _speechToText.listen(
      onResult: (result) {
        onResult(result.recognizedWords, result.finalResult);
      },
      listenFor: const Duration(seconds: 60),
      pauseFor: const Duration(seconds: 4),
      listenOptions: SpeechListenOptions(
        partialResults: true,
        cancelOnError: true,
        listenMode: ListenMode.dictation,
      ),
    );
  }

  Future<void> stopListening() async {
    await _speechToText.stop();
  }

  Future<void> cancelListening() async {
    await _speechToText.cancel();
  }
}
