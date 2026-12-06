import 'dart:convert';
import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:video_player/video_player.dart';

import '../../data/db/local_store.dart';
import '../../data/providers.dart';

/// Which realistic Vaani files are in assets/vaani/.
class VaaniAssets {
  const VaaniAssets({this.video = false, this.photo});

  static const idle = 'assets/vaani/idle.mp4';
  static const mouths = 'assets/vaani/mouth/mouths.json';
  static const _photos = ['assets/vaani/portrait.jpg', 'assets/vaani/portrait.png', 'assets/vaani/portrait.webp'];

  /// The calm clip and the mouth shapes are there.
  final bool video;
  final String? photo;

  bool get any => video || photo != null;

  static VaaniAssets from(Iterable<String> files) {
    final all = files.toSet();
    return VaaniAssets(
      video: all.contains(idle) && all.contains(mouths),
      photo: _photos.where(all.contains).firstOrNull,
    );
  }
}

final vaaniAssetsProvider = FutureProvider<VaaniAssets>((ref) async {
  try {
    final manifest = await AssetManifest.loadFromAssetBundle(rootBundle);
    return VaaniAssets.from(manifest.listAssets());
  } catch (_) {
    return const VaaniAssets();
  }
});

enum VaaniLook { realistic, illustrated }

/// The look chosen in More > Settings (remembered); illustrated by default.
class VaaniLookNotifier extends Notifier<VaaniLook> {
  @override
  VaaniLook build() =>
      ref.read(localStoreProvider).getSetting<String>(SettingKeys.vaaniLook) == VaaniLook.realistic.name
      ? VaaniLook.realistic
      : VaaniLook.illustrated;

  Future<void> set(VaaniLook look) async {
    state = look;
    await ref.read(localStoreProvider).setSetting(SettingKeys.vaaniLook, look.name);
  }
}

final vaaniLookProvider = NotifierProvider<VaaniLookNotifier, VaaniLook>(VaaniLookNotifier.new);

/// Mouth shapes cut from a talking clip and lined up with the calm clip
/// (made by tools/gen_vaani_mouths.py).
class MouthSet {
  const MouthSet({required this.fps, required this.size, required this.box, required this.levels, required this.idle});

  factory MouthSet.fromJson(Map<String, dynamic> j, {String dir = 'assets/vaani/mouth/'}) {
    final box = (j['box'] as List).map((v) => (v as num).toDouble()).toList();
    return MouthSet(
      fps: (j['fps'] as num).toDouble(),
      size: (j['size'] as num).toDouble(),
      box: Rect.fromLTWH(box[0], box[1], box[2], box[3]),
      levels: [
        for (final l in j['levels'] as List) [for (final f in (l as Map)['files'] as List) '$dir$f'],
      ],
      idle: [
        for (final m in j['idle'] as List) Float64List.fromList([for (final v in m as List) (v as num).toDouble()]),
      ],
    );
  }

  final double fps;

  /// Width and height of the clip in pixels.
  final double size;

  /// Where a shape goes on the calm clip's first frame, in clip pixels.
  final Rect box;

  /// Asset names of the shapes, closed to wide open, a few of each.
  final List<List<String>> levels;

  /// For each frame of the calm clip, how her head moved since its first
  /// frame: the affine [a, b, tx, c, d, ty].
  final List<Float64List> idle;

  /// The head movement at [frame] as a canvas matrix.
  Float64List matrixAt(int frame) {
    final m = idle[frame % idle.length];
    return Float64List.fromList([m[0], m[3], 0, 0, m[1], m[4], 0, 0, 0, 0, 1, 0, m[2], m[5], 0, 1]);
  }
}

/// Picks a mouth shape from her voice's loudness, frame by frame: louder
/// opens wider, a pause closes it. The loudest recent sound sets the scale,
/// so it works for quiet and loud voices alike.
class MouthDriver {
  MouthDriver(this.levels);

  final int levels;

  /// The shape to show; -1 shows her own closed mouth.
  int level = -1;

  /// Which of a level's shapes; changes as each syllable opens the mouth.
  int variant = 0;

  double _peak = 0;
  double _open = 0;
  double _hold = 0;

  void update(double loudness, double dt) {
    _peak = math.max(loudness, _peak * (1 - dt / 3));
    final target = math.min(1.0, loudness / math.max(_peak * 0.75, 0.005));
    _open += (target - _open) * math.min(1.0, dt / (target > _open ? 0.03 : 0.07));
    final want = _open < 0.12 ? -1 : math.min(levels - 1, ((_open - 0.12) / 0.88 * levels).floor());
    _hold -= dt;
    // Hold each shape a moment, as a real mouth cannot flicker.
    if (want != level && _hold <= 0) {
      if (want > level) variant++;
      level = want;
      _hold = 0.07;
    }
  }
}

/// Realistic Vaani: the calm clip loops (breathing, blinking) and, while she
/// speaks, real mouth shapes from her talking clip follow her voice's
/// [loudness] and her head's movement. The still photo shows while it loads.
/// Calls [onFailed] when there is nothing it can show.
class VaaniPortrait extends StatefulWidget {
  const VaaniPortrait({super.key, required this.assets, this.loudness = 0, this.animate = true, this.onFailed});

  final VaaniAssets assets;
  final double loudness;
  final bool animate;
  final VoidCallback? onFailed;

  @override
  State<VaaniPortrait> createState() => _VaaniPortraitState();
}

class _VaaniPortraitState extends State<VaaniPortrait> {
  VideoPlayerController? _idle;
  MouthSet? _set;
  final _shapes = <List<ui.Image>>[];
  MouthDriver? _driver;
  bool _ready = false;

  final _clock = Stopwatch()..start();
  Duration _lastUpdate = Duration.zero;

  // Where the clip is: asked from the player now and then, counted between.
  Duration _pos = Duration.zero;
  Duration _posAt = Duration.zero;
  bool _asking = false;

  @override
  void initState() {
    super.initState();
    if (widget.assets.video) {
      _load();
    } else if (widget.assets.photo == null) {
      _fail();
    }
  }

  Future<void> _load() async {
    final idle = _idle = VideoPlayerController.asset(
      VaaniAssets.idle,
      // Never take the audio session from the call's microphone and speaker.
      videoPlayerOptions: VideoPlayerOptions(mixWithOthers: true),
    );
    try {
      await (idle.initialize(), _loadMouths()).wait;
      await idle.setVolume(0);
      await idle.setLooping(true);
      if (!mounted) return;
      setState(() => _ready = true);
      _sync();
    } catch (e) {
      debugPrint('Vaani clip failed: $e');
      if (widget.assets.photo == null) _fail();
    }
  }

  Future<void> _loadMouths() async {
    final set = MouthSet.fromJson(jsonDecode(await rootBundle.loadString(VaaniAssets.mouths)) as Map<String, dynamic>);
    for (final level in set.levels) {
      final images = <ui.Image>[];
      _shapes.add(images);
      for (final asset in level) {
        final data = await rootBundle.load(asset);
        final codec = await ui.instantiateImageCodec(data.buffer.asUint8List(data.offsetInBytes, data.lengthInBytes));
        images.add((await codec.getNextFrame()).image);
      }
    }
    _set = set;
    _driver = MouthDriver(set.levels.length);
  }

  void _fail() => WidgetsBinding.instance.addPostFrameCallback((_) {
    if (mounted) widget.onFailed?.call();
  });

  @override
  void didUpdateWidget(VaaniPortrait old) {
    super.didUpdateWidget(old);
    if (old.animate != widget.animate) _sync();
    final now = _clock.elapsed;
    final dt = ((now - _lastUpdate).inMicroseconds / 1e6).clamp(0.0, 0.1);
    _lastUpdate = now;
    _driver?.update(widget.animate ? widget.loudness : 0, dt);
  }

  void _sync() {
    final idle = _idle;
    if (!_ready || idle == null) return;
    widget.animate ? idle.play() : idle.pause();
  }

  /// The calm clip's frame on screen now.
  int _frame(VideoPlayerController idle, MouthSet set) {
    final now = _clock.elapsed;
    if (!_asking && now - _posAt > const Duration(milliseconds: 300)) {
      _asking = true;
      idle.position.then((p) {
        if (p != null) {
          _pos = p;
          _posAt = _clock.elapsed;
        }
        _asking = false;
      }, onError: (_) => _asking = false);
    }
    final at = idle.value.isPlaying ? _pos + (now - _posAt) : _pos;
    final length = idle.value.duration.inMicroseconds;
    final us = length > 0 ? at.inMicroseconds % length : at.inMicroseconds;
    return (us * set.fps / 1e6).floor();
  }

  @override
  void dispose() {
    _idle?.dispose();
    for (final level in _shapes) {
      for (final image in level) {
        image.dispose();
      }
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final photo = widget.assets.photo;
    final idle = _idle, set = _set, driver = _driver;
    final showMouth = _ready && idle != null && set != null && driver != null && driver.level >= 0;
    return Stack(
      fit: StackFit.expand,
      children: [
        const ColoredBox(color: Color(0xFF120C22)),
        if (photo != null) Image.asset(photo, fit: BoxFit.cover),
        if (_ready && idle != null)
          FittedBox(
            fit: BoxFit.cover,
            clipBehavior: Clip.hardEdge,
            child: SizedBox(width: idle.value.size.width, height: idle.value.size.height, child: VideoPlayer(idle)),
          ),
        if (showMouth)
          CustomPaint(
            painter: _MouthPainter(
              set: set,
              shape: _shapes[driver.level][driver.variant % _shapes[driver.level].length],
              frame: _frame(idle, set),
            ),
          ),
      ],
    );
  }
}

class _MouthPainter extends CustomPainter {
  _MouthPainter({required this.set, required this.shape, required this.frame});

  final MouthSet set;
  final ui.Image shape;
  final int frame;

  @override
  void paint(Canvas canvas, Size size) {
    // The same cover fit as the clip.
    final k = math.max(size.width / set.size, size.height / set.size);
    canvas.translate((size.width - set.size * k) / 2, (size.height - set.size * k) / 2);
    canvas.scale(k);
    canvas.transform(set.matrixAt(frame));
    canvas.drawImage(shape, set.box.topLeft, Paint()..filterQuality = FilterQuality.medium);
  }

  @override
  bool shouldRepaint(_MouthPainter old) => old.shape != shape || old.frame != frame;
}
