import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:flutter_pcm_sound/flutter_pcm_sound.dart';
import 'package:permission_handler/permission_handler.dart';
import 'package:record/record.dart' hide IosAudioCategory;

import 'call_voice.dart';

/// Asks for the microphone. Throws [HearingException] when refused.
Future<void> ensureMicrophone() async {
  var perm = await Permission.microphone.status;
  if (!perm.isGranted) perm = await Permission.microphone.request();
  if (perm.isPermanentlyDenied || perm.isRestricted) {
    throw const HearingException(HearingProblem.permissionBlocked);
  }
  if (!perm.isGranted) throw const HearingException(HearingProblem.permissionDenied);
}

/// Loudness (root mean square, 0 to 1) of 16-bit little-endian PCM.
double pcmLevel(Uint8List pcm, [int start = 0, int? end]) {
  final bytes = ByteData.sublistView(pcm);
  final stop = math.min(end ?? pcm.length, pcm.length) & ~1;
  var sum = 0.0;
  var n = 0;
  for (var i = start & ~1; i + 1 < stop; i += 2) {
    final v = bytes.getInt16(i, Endian.little) / 32768.0;
    sum += v * v;
    n++;
  }
  return n == 0 ? 0 : math.sqrt(sum / n);
}

/// The microphone as a live stream (natural voice). Swappable for tests.
abstract interface class CallMic {
  /// Throws [HearingException].
  Future<void> prepare();

  /// 16-bit little-endian PCM, 16 kHz, mono, with the phone's echo
  /// cancellation, so Vaani's own voice is not heard as the person's.
  Future<Stream<Uint8List>> start();

  Future<void> stop();

  void release();
}

/// Plays Vaani's streamed voice. Swappable for tests.
abstract interface class CallSpeaker {
  Future<void> prepare();

  /// Queues 16-bit little-endian PCM, 24 kHz, mono.
  void play(Uint8List pcm);

  /// Stops at once and drops everything queued.
  Future<void> clear();

  /// Audio is still playing.
  bool get isPlaying;

  /// Loudness of the audio playing right now (0 to 1), for the lips.
  double get level;

  void release();
}

class DeviceCallMic implements CallMic {
  final _recorder = AudioRecorder();

  @override
  Future<void> prepare() => ensureMicrophone();

  @override
  Future<Stream<Uint8List>> start() => _recorder.startStream(
    const RecordConfig(
      encoder: AudioEncoder.pcm16bits,
      sampleRate: 16000,
      numChannels: 1,
      echoCancel: true,
      noiseSuppress: true,
      autoGain: true,
      androidConfig: AndroidRecordConfig(
        // The video-call microphone: echo cancellation on most phones.
        audioSource: AndroidAudioSource.voiceCommunication,
        audioManagerMode: AudioManagerMode.modeInCommunication,
        speakerphone: true,
      ),
    ),
  );

  @override
  Future<void> stop() async {
    try {
      await _recorder.stop();
    } catch (_) {}
  }

  @override
  void release() {
    _recorder.dispose();
  }
}

class DeviceCallSpeaker implements CallSpeaker {
  static const rate = 24000;

  /// Loudness timeline of the queued audio, in 40 ms steps.
  static const _step = 960; // samples per step at 24 kHz

  final _levels = <({int at, double level})>[];
  int _playsUntil = 0; // microseconds since epoch
  bool _ready = false;

  int get _now => DateTime.now().microsecondsSinceEpoch;

  @override
  Future<void> prepare() async {
    try {
      await FlutterPcmSound.setLogLevel(LogLevel.error);
      await FlutterPcmSound.setup(sampleRate: rate, channelCount: 1, iosAudioCategory: IosAudioCategory.playAndRecord);
      await FlutterPcmSound.setFeedThreshold(rate ~/ 10);
      _ready = true;
    } catch (e) {
      debugPrint('Speaker setup failed: $e');
    }
  }

  @override
  void play(Uint8List pcm) {
    if (!_ready || pcm.length < 2) return;
    final even = pcm.length.isEven ? pcm : Uint8List.sublistView(pcm, 0, pcm.length - 1);
    FlutterPcmSound.feed(PcmArrayInt16(bytes: ByteData.sublistView(even)));
    var t = math.max(_now, _playsUntil);
    for (var i = 0; i < even.length; i += _step * 2) {
      _levels.add((at: t, level: pcmLevel(even, i, i + _step * 2)));
      final samples = math.min(_step, (even.length - i) ~/ 2);
      t += samples * 1000000 ~/ rate;
    }
    _playsUntil = t;
  }

  @override
  Future<void> clear() async {
    _levels.clear();
    _playsUntil = 0;
    if (!_ready) return;
    try {
      // Setting up again drops the queued audio immediately.
      await FlutterPcmSound.setup(sampleRate: rate, channelCount: 1, iosAudioCategory: IosAudioCategory.playAndRecord);
    } catch (e) {
      debugPrint('Speaker clear failed: $e');
    }
  }

  @override
  bool get isPlaying => _playsUntil > _now;

  @override
  double get level {
    final now = _now;
    while (_levels.length > 1 && _levels[1].at <= now) {
      _levels.removeAt(0);
    }
    if (_levels.isEmpty || _levels.first.at > now || !isPlaying) return 0;
    return _levels.first.level;
  }

  @override
  void release() {
    _levels.clear();
    _playsUntil = 0;
    if (_ready) FlutterPcmSound.release();
    _ready = false;
  }
}
