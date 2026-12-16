import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' as ui;
import 'package:file_picker/file_picker.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:image/image.dart' as img;

const accent = Color(0xFFD6B477);
const panel = Color(0xFF191B20);
const canvasBg = Color(0xFF101216);
void main() => runApp(MaterialApp(
    debugShowCheckedModeBanner: false,
    theme: ThemeData(
        brightness: Brightness.dark,
        useMaterial3: true,
        colorSchemeSeed: accent,
        scaffoldBackgroundColor: canvasBg,
        sliderTheme: const SliderThemeData(
          activeTrackColor: accent, thumbColor: accent, overlayColor: Color(0x22D6B477),
          inactiveTrackColor: Color(0xFF3A3D44), trackHeight: 3,
        ),
        appBarTheme: const AppBarTheme(backgroundColor: canvasBg, elevation: 0),
        snackBarTheme: const SnackBarThemeData(behavior: SnackBarBehavior.floating)),
    home: const Editor()));

// Order must match the uniforms in shaders/adjust.frag
const _baseKeys = ['exp', 'con', 'hi', 'sh', 'tmp', 'tint', 'vib', 'sat', 'fade', 'bw', 'vig', 'wh', 'bl', 'cla', 'sha', 'dh'];
final _hslKeys = [for (var i = 0; i < 6; i++) ...['h$i', 's$i', 'l$i']];
final _curveKeys = [for (var i = 0; i < 5; i++) 'm$i', for (final ch in ['r', 'g', 'b']) for (var i = 0; i < 5; i++) 'c${ch}$i'];
final keys = [..._baseKeys, ..._hslKeys, ..._curveKeys];
const hslColors = ['Red', 'Orange', 'Yellow', 'Green', 'Aqua', 'Blue'];
const curveChannels = ['RGB', 'Red', 'Green', 'Blue'];
// key, label, min
const tools = [
  ('exp', 'Exposure', -100.0), ('con', 'Contrast', -100.0), ('hi', 'Highlights', -100.0),
  ('sh', 'Shadows', -100.0), ('tmp', 'Temp', -100.0), ('tint', 'Tint', -100.0),
  ('vib', 'Vibrance', -100.0), ('sat', 'Saturation', -100.0), ('bw', 'Mono', 0.0),
  ('fade', 'Fade', 0.0), ('vig', 'Vignette', -100.0),
  ('wh', 'Whites', -100.0), ('bl', 'Blacks', -100.0),
  ('cla', 'Clarity', -100.0), ('sha', 'Sharpness', 0.0), ('dh', 'Dehaze', 0.0),
];
const presets = <String, Map<String, double>>{
  'Original': {}, 'Warm': {'tmp': 30, 'sat': 10, 'con': 8}, 'Cool': {'tmp': -30, 'tint': 5, 'con': 6},
  'Vivid': {'vib': 50, 'sat': 20, 'con': 20}, 'Matte': {'fade': 50, 'con': -10, 'sat': -10},
  'B&W': {'bw': 100, 'con': 25}, 'Moody': {'exp': -15, 'con': 25, 'sat': -15, 'vig': 40, 'sh': 20},
  'Bright': {'exp': 25, 'sh': 30, 'vib': 20},
};
const rawExt = {'dng', 'cr2', 'cr3', 'nef', 'nrw', 'arw', 'orf', 'rw2', 'raf', 'pef', 'srw', '3fr', 'erf', 'kdc', 'mrw', 'raw'};
const allExt = ['jpg', 'jpeg', 'png', 'webp', ...rawExt];

Map<String, double> full(Map<String, double> m) => {for (final k in keys) k: m[k] ?? 0};

void drawShader(Canvas c, Size s, ui.Image i, ui.FragmentProgram prog, Map<String, double> p) {
  final sh = prog.fragmentShader()
    ..setFloat(0, s.width)
    ..setFloat(1, s.height);
  for (var n = 0; n < keys.length; n++) {
    sh.setFloat(2 + n, p[keys[n]]!);
  }
  sh.setImageSampler(0, i);
  c.drawRect(Offset.zero & s, Paint()..shader = sh);
}

// ---- RAW: find the largest JPEG preview embedded in the file ----
int jpgEnd(Uint8List b, int s) {
  var i = s + 2;
  while (i < b.length - 3) {
    if (b[i] != 0xFF) { i++; continue; }
    final m = b[i + 1];
    if (m == 0xD9) return i + 2;
    if (m == 0xFF) { i++; continue; }
    if (m == 0x01 || (m >= 0xD0 && m <= 0xD7)) { i += 2; continue; }
    final l = (b[i + 2] << 8) | b[i + 3];
    i += 2 + l;
    if (m == 0xDA) {
      while (i < b.length - 1 &&
          !(b[i] == 0xFF && b[i + 1] != 0 && b[i + 1] != 0xFF && !(b[i + 1] >= 0xD0 && b[i + 1] <= 0xD7))) { i++; }
    }
  }
  return -1;
}

Uint8List? rawJpeg(Uint8List b) {
  var bi = -1, be = -1;
  for (var i = 0; i < b.length - 3; i++) {
    if (b[i] == 0xFF && b[i + 1] == 0xD8 && b[i + 2] == 0xFF) {
      final e = jpgEnd(b, i);
      if (e > i) {
        if (be < 0 || e - i > be - bi) { bi = i; be = e; }
        i = e - 1;
      }
    }
  }
  return bi < 0 ? null : Uint8List.sublistView(b, bi, be);
}

Uint8List _encode(Map<String, dynamic> m) {
  // Make a zero-offset, exact-length view before passing the ByteBuffer to
  // package:image. This avoids accidentally exposing unrelated bytes from a
  // larger backing buffer.
  final rgba = Uint8List.fromList(m['b'] as Uint8List);
  final expectedLength = (m['w'] as int) * (m['h'] as int) * 4;
  if (rgba.length != expectedLength) {
    throw ArgumentError('Unexpected RGBA buffer length');
  }
  var im = img.Image.fromBytes(
      width: m['w'], height: m['h'], bytes: rgba.buffer, numChannels: 4);
  final ratio = m['cropRatio'] as double?;
  if (ratio != null && ratio > 0) {
    final current = im.width / im.height;
    if (current > ratio) {
      final cropW = math.max(1, (im.height * ratio).round());
      im = img.copyCrop(im, x: (im.width - cropW) ~/ 2, y: 0, width: cropW, height: im.height);
    } else if (current < ratio) {
      final cropH = math.max(1, (im.width / ratio).round());
      im = img.copyCrop(im, x: 0, y: (im.height - cropH) ~/ 2, width: im.width, height: cropH);
    }
  }
  final outW = m['outW'] as int? ?? 0;
  final outH = m['outH'] as int? ?? 0;
  if (outW > 0 && outH > 0) {
    im = img.copyResize(im, width: outW, height: outH, interpolation: img.Interpolation.average);
  }
  return m['png'] == true
      ? img.encodePng(im)
      : img.encodeJpg(im, quality: (m['q'] as int).clamp(1, 100).toInt());
}

class _P extends CustomPainter {
  final void Function(Canvas, Size) fn;
  final Object repaintKey;
  _P(this.fn, {required this.repaintKey});
  @override
  void paint(Canvas c, Size s) => fn(c, s);
  // Avoid rerunning the fragment shader when the preview inputs have not changed.
  @override
  bool shouldRepaint(_P oldDelegate) => repaintKey != oldDelegate.repaintKey;
}


class _CurveGraphPainter extends CustomPainter {
  final List<double> values;
  final int selected;
  final Color lineColor;
  _CurveGraphPainter({required this.values, required this.selected, required this.lineColor});

  @override
  void paint(Canvas canvas, Size size) {
    const pad = 14.0;
    final rect = Rect.fromLTWH(pad, pad, size.width - pad * 2, size.height - pad * 2);
    final grid = Paint()..color = const Color(0xFF3A3D44)..strokeWidth = 0.8;
    for (var i = 0; i <= 4; i++) {
      final x = rect.left + rect.width * i / 4;
      final y = rect.top + rect.height * i / 4;
      canvas.drawLine(Offset(x, rect.top), Offset(x, rect.bottom), grid);
      canvas.drawLine(Offset(rect.left, y), Offset(rect.right, y), grid);
    }
    final diagonal = Paint()..color = Colors.white24..strokeWidth = 1.2;
    canvas.drawLine(Offset(rect.left, rect.bottom), Offset(rect.right, rect.top), diagonal);

    final pts = List<Offset>.generate(5, (i) => Offset(
      rect.left + rect.width * i / 4,
      rect.bottom - values[i].clamp(0.0, 1.0) * rect.height,
    ));
    final path = Path()..moveTo(pts.first.dx, pts.first.dy);
    // Smooth Catmull-Rom style interpolation for a polished curve display.
    for (var i = 0; i < 4; i++) {
      final p0 = pts[i == 0 ? 0 : i - 1];
      final p1 = pts[i];
      final p2 = pts[i + 1];
      final p3 = pts[i + 2 < pts.length ? i + 2 : pts.length - 1];
      final c1 = Offset(p1.dx + (p2.dx - p0.dx) / 6, p1.dy + (p2.dy - p0.dy) / 6);
      final c2 = Offset(p2.dx - (p3.dx - p1.dx) / 6, p2.dy - (p3.dy - p1.dy) / 6);
      path.cubicTo(c1.dx, c1.dy, c2.dx, c2.dy, p2.dx, p2.dy);
    }
    canvas.drawPath(path, Paint()..color = lineColor..strokeWidth = 2.8..style = PaintingStyle.stroke..strokeCap = StrokeCap.round);
    for (var i = 0; i < pts.length; i++) {
      canvas.drawCircle(pts[i], i == selected ? 8 : 6, Paint()..color = i == selected ? lineColor : const Color(0xFF17191E));
      canvas.drawCircle(pts[i], i == selected ? 8 : 6, Paint()..color = lineColor..style = PaintingStyle.stroke..strokeWidth = 1.8);
    }
    final labels = ['0', '25', '50', '75', '100'];
    final tp = TextPainter(textDirection: TextDirection.ltr);
    for (var i = 0; i < 5; i++) {
      tp.text = TextSpan(text: labels[i], style: const TextStyle(color: Colors.white38, fontSize: 9));
      tp.layout();
      tp.paint(canvas, Offset(pts[i].dx - tp.width / 2, rect.bottom + 3));
    }
  }

  @override
  bool shouldRepaint(covariant _CurveGraphPainter old) =>
      old.values != values || old.selected != selected || old.lineColor != lineColor;
}

class Editor extends StatefulWidget {
  const Editor({super.key});
  @override
  State<Editor> createState() => _EditorState();
}

class _EditorState extends State<Editor> {
  ui.FragmentProgram? prog;
  String? shaderError;
  bool shaderLoading = true;
  ui.Image? image;
  Map<String, double> p = full({});
  String cur = 'exp', mode = 'light', preset = 'Original';
  bool before = false;
  String fmt = 'jpg';
  double q = 95;
  int size = 0;
  int hslIndex = 0, curveChannel = 0, curvePoint = 2;
  int rotationTurns = 0;
  String cropPreset = 'Free';
  int socialW = 0, socialH = 0;
  String socialName = '';
  final TransformationController _viewTransform = TransformationController();

  @override
  void initState() {
    super.initState();
    _loadShader();
  }

  Future<void> _loadShader() async {
    if (mounted) {
      setState(() {
        shaderLoading = true;
        shaderError = null;
      });
    }
    try {
      final loaded = await ui.FragmentProgram.fromAsset('shaders/adjust.frag');
      if (!mounted) return;
      setState(() {
        prog = loaded;
        shaderLoading = false;
        shaderError = null;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        shaderLoading = false;
        shaderError = 'Photo effects could not be initialized. Please restart the app or reinstall the latest build.';
      });
    }
  }

  @override
  void dispose() {
    image?.dispose();
    _viewTransform.dispose();
    super.dispose();
  }

  void toast(String t) {
    if (!mounted) return;
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(t), duration: const Duration(seconds: 2)));
  }

  Future<void> open() async {
    try {
      final r = await FilePicker.platform.pickFiles(
          type: FileType.any, withData: true);
      if (r == null || r.files.isEmpty) return;
      final f = r.files.single;
      final bytesFromPicker = f.bytes;
      if (bytesFromPicker == null || bytesFromPicker.isEmpty) {
        return toast('Could not read the selected file');
      }
      final ext = (f.extension ?? '').toLowerCase();
      if (!allExt.contains(ext)) return toast('Unsupported file type: .$ext');

      var bytes = bytesFromPicker;
      var note = '';
      if (rawExt.contains(ext)) {
        final j = rawJpeg(bytes);
        if (j == null) return toast('No embedded JPEG preview found in this RAW file');
        bytes = j;
        note = 'RAW embedded JPEG preview loaded — sensor RAW development is not available yet';
      }

      final codec = await ui.instantiateImageCodec(bytes);
      ui.Image decoded;
      try {
        final frame = await codec.getNextFrame();
        decoded = frame.image;
      } finally {
        codec.dispose();
      }

      if (!mounted) {
        decoded.dispose();
        return;
      }
      final previous = image;
      setState(() {
        image = decoded;
        p = full({});
        preset = 'Original';
        before = false;
        mode = 'light';
        rotationTurns = 0;
        cropPreset = 'Free';
        socialW = 0; socialH = 0;
        socialName = '';
        _viewTransform.value = Matrix4.identity();
      });
      previous?.dispose();
      if (note.isNotEmpty) toast(note);
    } catch (e, st) {
      debugPrint('Lumière image-open error: $e\n$st');
      toast('Could not open that photo. Try a supported JPG or PNG file.');
    }
  }

  Future<void> save() async {
    if (image == null || prog == null) {
      return toast('Open a photo and wait for the editor to finish loading');
    }

    ui.Picture? picture;
    ui.Image? rendered;
    try {
      final im = image!;
      final sourceLongEdge = math.max(im.width, im.height);
      final sc = (size > 0 && size < sourceLongEdge) ? size / sourceLongEdge : 1.0;
      final sourceW = math.max(1, (im.width * sc).round());
      final sourceH = math.max(1, (im.height * sc).round());
      final w = rotationTurns.isOdd ? sourceH : sourceW;
      final h = rotationTurns.isOdd ? sourceW : sourceH;
      final pixelCount = w * h;
      // Raw RGBA output alone needs 4 bytes per pixel; allow large files but
      // stop obviously unsafe allocations before the renderer crashes.
      const maxExportPixels = 60000000;
      if (pixelCount > maxExportPixels) {
        return toast('This export is too large for safe memory use. Choose a smaller long-edge size.');
      }

      toast('Rendering photo…');
      final recorder = ui.PictureRecorder();
      final exportCanvas = Canvas(recorder);
      if (rotationTurns != 0) {
        exportCanvas.translate(w / 2.0, h / 2.0);
        exportCanvas.rotate(rotationTurns * math.pi / 2.0);
        exportCanvas.translate(-sourceW / 2.0, -sourceH / 2.0);
      }
      drawShader(exportCanvas, Size(sourceW.toDouble(), sourceH.toDouble()), im, prog!, p);
      picture = recorder.endRecording();
      rendered = await picture.toImage(w, h);

      final bd = await rendered.toByteData(format: ui.ImageByteFormat.rawRgba);
      if (bd == null) throw StateError('Could not read rendered image pixels');
      final pixelBytes = bd.buffer.asUint8List(bd.offsetInBytes, bd.lengthInBytes);
      final expectedBytes = pixelCount * 4;
      if (pixelBytes.lengthInBytes != expectedBytes) {
        throw StateError('Rendered pixel buffer size did not match the image dimensions');
      }
      toast('Encoding photo…');
      final bytes = await compute(_encode, {
        'w': w,
        'h': h,
        'b': pixelBytes,
        'png': fmt == 'png',
        'q': q.round(),
        'cropRatio': _selectedCropRatio(),
        'outW': socialW,
        'outH': socialH,
      });

      final path = await FilePicker.platform.saveFile(
          dialogTitle: 'Save photo',
          fileName: 'edit.$fmt',
          bytes: bytes);
      if (!mounted) return;
      toast(path == null
          ? 'Export cancelled'
          : 'Saved · ${(bytes.length / 1048576).toStringAsFixed(1)} MB');
    } catch (e, st) {
      debugPrint('Lumière export error: $e\n$st');
      toast('Export failed. Try a smaller output size or JPG format.');
    } finally {
      rendered?.dispose();
      picture?.dispose();
    }
  }

  double? _selectedCropRatio() {
    if (socialW > 0 && socialH > 0) return socialW / socialH;
    const ratios = <String, double>{'1:1': 1, '4:5': .8, '5:4': 1.25, '3:2': 1.5, '2:3': 2 / 3, '16:9': 16 / 9, '9:16': 9 / 16, '4:3': 4 / 3};
    return ratios[cropPreset];
  }

  void cropSheet() {
    if (image == null) return toast('Open a photo first');
    const options = ['Free', '1:1', '4:5', '5:4', '3:2', '2:3', '16:9', '9:16', '4:3'];
    showModalBottomSheet<void>(context: context, showDragHandle: true, builder: (ctx) => StatefulBuilder(builder: (ctx, localSet) => Padding(
      padding: const EdgeInsets.fromLTRB(18, 0, 18, 24),
      child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
        const Text('Crop & Aspect Ratio', style: TextStyle(fontSize: 18, fontWeight: FontWeight.w700)),
        const SizedBox(height: 6),
        const Text('Applies a centered crop on export. Original photo remains unchanged.', style: TextStyle(color: Colors.white54, fontSize: 12)),
        const SizedBox(height: 14),
        Wrap(spacing: 8, runSpacing: 8, children: [for (final v in options) ChoiceChip(label: Text(v), selected: cropPreset == v, onSelected: (_) => localSet(() { cropPreset = v; socialW = 0; socialH = 0; socialName = '';  }))]),
        const SizedBox(height: 14),
        SizedBox(width: double.infinity, child: FilledButton(onPressed: () { Navigator.pop(ctx); setState(() {}); toast('Crop ratio set to $cropPreset'); }, child: const Text('Apply crop ratio'))),
      ]),
    )));
  }

  int _recommendedSocialQuality(int w, int h) {
    // High-quality web delivery without unnecessarily large JPEG files.
    if (w >= 1200 || h >= 1500) return 92;
    return 90;
  }

  void selectSocialSize(String name, int w, int h, StateSetter localSet) {
    localSet(() {
      socialName = name;
      socialW = w;
      socialH = h;
      cropPreset = _ratioLabel(w, h);
      size = 0;
      if (fmt == 'jpg') q = _recommendedSocialQuality(w, h).toDouble();
    });
  }

  String _ratioLabel(int w, int h) {
    final g = _gcd(w, h);
    final a = w ~/ g, b = h ~/ g;
    final ratio = a / b;
    if ((ratio - 1).abs() < .001) return '1:1';
    if ((ratio - .8).abs() < .01) return '4:5';
    if ((ratio - (9 / 16)).abs() < .01) return '9:16';
    if ((ratio - (16 / 9)).abs() < .01) return '16:9';
    if ((ratio - (3 / 2)).abs() < .01) return '3:2';
    if ((ratio - (2 / 3)).abs() < .01) return '2:3';
    return 'Free';
  }

  int _gcd(int a, int b) => b == 0 ? a : _gcd(b, a % b);

  void rotateLeft() => setState(() => rotationTurns = (rotationTurns + 3) % 4);
  void rotateRight() => setState(() => rotationTurns = (rotationTurns + 1) % 4);
  void resetView() {
    _viewTransform.value = Matrix4.identity();
    setState(() => rotationTurns = 0);
  }

  void exportSheet() {
    if (image == null || prog == null) return toast('Open a photo first and wait for the editor to finish loading');
    showModalBottomSheet<void>(
        context: context,
        showDragHandle: true,
        builder: (ctx) => StatefulBuilder(builder: (ctx, set) {
              final m = math.max(image!.width, image!.height);
              final sc = (size > 0 && size < m) ? size / m : 1.0;
              Widget seg(String t, bool on, VoidCallback f) => Expanded(
                  child: Padding(
                      padding: const EdgeInsets.all(3),
                      child: OutlinedButton(
                          style: OutlinedButton.styleFrom(
                              foregroundColor: on ? accent : null,
                              side: BorderSide(color: on ? accent : Colors.white24)),
                          onPressed: () => set(f),
                          child: Text(t, style: const TextStyle(fontSize: 12)))));
              return Padding(
                  padding: const EdgeInsets.fromLTRB(18, 0, 18, 18),
                  child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
                    const Text('Export', style: TextStyle(fontSize: 16, fontWeight: FontWeight.w600)),
                    const SizedBox(height: 10),
                    const Text('Social media size', style: TextStyle(color: Colors.white54, fontSize: 12)),
                    Wrap(spacing: 6, runSpacing: 4, children: [
                      for (final item in [
                        ('Instagram square', 1080, 1080), ('Instagram portrait', 1080, 1350),
                        ('Story / Reel', 1080, 1920), ('Facebook landscape', 1200, 630),
                        ('YouTube thumbnail', 1280, 720), ('Pinterest pin', 1000, 1500),
                      ])
                        ChoiceChip(label: Text(item.$1, style: const TextStyle(fontSize: 11)), selected: socialW == item.$2 && socialH == item.$3, onSelected: (_) => selectSocialSize(item.$1, item.$2, item.$3, set)),
                    ]),
                    if (socialW > 0) ...[
                      const SizedBox(height: 8),
                      Container(
                        width: double.infinity,
                        padding: const EdgeInsets.all(11),
                        decoration: BoxDecoration(
                          color: accent.withOpacity(.10),
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(color: accent.withOpacity(.35)),
                        ),
                        child: Row(children: [
                          const Icon(Icons.auto_awesome, color: accent, size: 17),
                          const SizedBox(width: 8),
                          Expanded(child: Text(
                            'Recommended for $socialName\n$socialW × $socialH px · JPG quality ${_recommendedSocialQuality(socialW, socialH)}%',
                            style: const TextStyle(fontSize: 12, height: 1.4),
                          )),
                          TextButton(onPressed: () => set(() {
                            fmt = 'jpg';
                            q = _recommendedSocialQuality(socialW, socialH).toDouble();
                          }), child: const Text('Apply'))
                        ]),
                      ),
                    ],
                    const SizedBox(height: 8),
                    const Text('Format', style: TextStyle(color: Colors.white54, fontSize: 12)),
                    Row(children: [seg('JPG', fmt == 'jpg', () => fmt = 'jpg'), seg('PNG (lossless)', fmt == 'png', () => fmt = 'png')]),
                    if (fmt == 'jpg') ...[
                      Row(children: [
                        const Expanded(child: Text('JPEG quality', style: TextStyle(color: Colors.white54, fontSize: 12))),
                        TextButton(onPressed: () => set(() {
                          q = socialW > 0 ? _recommendedSocialQuality(socialW, socialH).toDouble() : 92;
                        }), child: const Text('Recommended')) ,
                        Text('${q.round()}%', style: const TextStyle(fontSize: 12, color: accent)),
                      ]),
                      Text('Quality  ${q.round()}%', style: const TextStyle(color: Colors.white54, fontSize: 12)),
                      Slider(min: 60, max: 100, value: q, onChanged: (v) => set(() => q = v)),
                    ],
                    const Text('Size (long edge)', style: TextStyle(color: Colors.white54, fontSize: 12)),
                    Row(children: [
                      for (final s in [0, 4000, 2000, 1080]) seg(s == 0 ? 'Original' : '$s', size == s, () => size = s)
                    ]),
                    Center(child: Padding(padding: const EdgeInsets.all(8), child: Text(
                        socialW > 0 ? '$socialW × $socialH px · $socialName · JPG ${q.round()}%' : '${(image!.width * sc).round()} × ${(image!.height * sc).round()} px',
                        style: const TextStyle(color: Colors.white54, fontSize: 12)))),
                    SizedBox(width: double.infinity, child: FilledButton(
                        onPressed: () { Navigator.pop(ctx); save(); }, child: const Text('Save'))),
                  ]));
            }));
  }

  Widget chip(String k, String n) {
    final selected = k == cur;
    final changed = p[k] != 0;
    return Semantics(
      button: true,
      selected: selected,
      label: '$n adjustment, value ${p[k]!.round()}',
      child: GestureDetector(
        onTap: () => setState(() => cur = k),
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 160),
          curve: Curves.easeOut,
          width: 88,
          margin: const EdgeInsets.only(right: 9),
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 9),
          decoration: BoxDecoration(
            color: selected ? accent.withOpacity(.13) : const Color(0xFF22252B),
            borderRadius: BorderRadius.circular(13),
            border: Border.all(
              color: selected ? accent.withOpacity(.85) : const Color(0xFF363A43),
              width: selected ? 1.3 : 1,
            ),
            boxShadow: selected ? [BoxShadow(color: accent.withOpacity(.07), blurRadius: 12)] : null,
          ),
          child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
            Text(n, maxLines: 1, overflow: TextOverflow.ellipsis,
              style: TextStyle(fontSize: 11, letterSpacing: .1, fontWeight: FontWeight.w600, color: selected ? accent : Colors.white70)),
            const SizedBox(height: 4),
            Text('${p[k]!.round()}', style: TextStyle(fontSize: 11, fontFeatures: const [], fontWeight: FontWeight.w700, color: changed ? accent : Colors.white38)),
          ]),
        ),
      ),
    );
  }

  Widget thumb(String n) {
    final ar = image!.width / image!.height, sel = n == preset;
    return GestureDetector(
        onTap: () => setState(() { p = full(presets[n]!); preset = n; }),
        child: Padding(
            padding: const EdgeInsets.only(right: 10),
            child: Column(children: [
              Container(
                  decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(10),
                      border: Border.all(color: sel ? accent : Colors.transparent, width: 2)),
                  child: ClipRRect(
                      borderRadius: BorderRadius.circular(8),
                      child: SizedBox(height: 64, child: AspectRatio(
                          aspectRatio: ar,
                          child: CustomPaint(painter: _P((c, s) => drawShader(c, s, image!, prog!, full(presets[n]!)), repaintKey: Object.hash(image!.width, image!.height, prog.hashCode, n))))))),
              const SizedBox(height: 4),
              Text(n, style: const TextStyle(fontSize: 12, color: Colors.white54)),
            ])));
  }

  Widget valueSlider(String label, String key, {double min = -100, double max = 100}) {
    final value = p[key] ?? 0;
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 2),
      child: Row(children: [
        SizedBox(width: 82, child: Text(label, style: const TextStyle(color: Colors.white70, fontSize: 12, fontWeight: FontWeight.w500))),
        Expanded(child: Slider(
          min: min, max: max, value: value.clamp(min, max).toDouble(),
          onChanged: (next) => setState(() { p[key] = next; preset = ''; }),
        )),
        SizedBox(width: 44, child: TextButton(
          style: TextButton.styleFrom(minimumSize: const Size(40, 34), padding: EdgeInsets.zero, foregroundColor: value == 0 ? Colors.white54 : accent),
          onPressed: () => setState(() { p[key] = 0; preset = ''; }),
          child: Text(value.round().toString(), textAlign: TextAlign.right, style: const TextStyle(fontSize: 12, fontFeatures: [])),
        )),
      ]),
    );
  }

  Widget selectorChip(String label, bool selected, VoidCallback onTap) => Padding(
    padding: const EdgeInsets.only(right: 8),
    child: ChoiceChip(label: Text(label, style: const TextStyle(fontSize: 11)), selected: selected,
      selectedColor: accent.withOpacity(.18), labelStyle: TextStyle(color: selected ? accent : Colors.white70),
      side: BorderSide(color: selected ? accent : Colors.white12), onSelected: (_) => onTap()),
  );

  static const Map<String, List<String>> _toolGroups = {
    'light': ['exp', 'con', 'hi', 'sh', 'wh', 'bl'],
    'color': ['tmp', 'tint', 'vib', 'sat', 'bw'],
    'detail': ['cla', 'sha'],
    'effects': ['dh', 'fade', 'vig'],
  };

  List<(String, String, double)> _visibleTools() {
    final allowed = _toolGroups[mode];
    if (allowed == null) return const [];
    return tools.where((tool) => allowed.contains(tool.$1)).toList();
  }

  void _selectWorkspace(String value) {
    setState(() {
      mode = value;
      final available = _visibleTools();
      if (available.isNotEmpty && !available.any((tool) => tool.$1 == cur)) {
        cur = available.first.$1;
      }
    });
  }

  Widget _modeButton(String value, String label, IconData icon) {
    final selected = mode == value;
    return Semantics(
      button: true,
      selected: selected,
      child: InkWell(
        borderRadius: BorderRadius.circular(13),
        onTap: () => _selectWorkspace(value),
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 160),
          padding: const EdgeInsets.symmetric(vertical: 9, horizontal: 3),
          decoration: BoxDecoration(
            color: selected ? accent.withOpacity(.13) : Colors.transparent,
            borderRadius: BorderRadius.circular(13),
            border: Border.all(color: selected ? accent.withOpacity(.48) : Colors.transparent),
          ),
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            Icon(icon, size: 19, color: selected ? accent : Colors.white54),
            const SizedBox(height: 4),
            Text(label, style: TextStyle(fontSize: 10, letterSpacing: .15, fontWeight: selected ? FontWeight.w700 : FontWeight.w500, color: selected ? accent : Colors.white54)),
          ]),
        ),
      ),
    );
  }

  String curveKey(int channel, int point) => channel == 0 ? 'm$point' : 'c${['r','g','b'][channel - 1]}$point';

  List<double> _curveValues() => List<double>.generate(5, (i) {
    final anchor = i / 4.0;
    return (anchor + (p[curveKey(curveChannel, i)] ?? 0) / 400.0).clamp(0.0, 1.0);
  });

  void _moveCurvePoint(Offset local, Size size) {
    const pad = 14.0;
    final w = size.width - pad * 2;
    final h = size.height - pad * 2;
    if (w <= 0 || h <= 0) return;
    final x = ((local.dx - pad) / w).clamp(0.0, 1.0);
    final index = (x * 4).round().clamp(0, 4);
    final y = (1.0 - ((local.dy - pad) / h).clamp(0.0, 1.0));
    final anchor = index / 4.0;
    setState(() {
      curvePoint = index;
      p[curveKey(curveChannel, index)] = ((y - anchor) * 400).clamp(-100.0, 100.0);
      preset = '';
    });
  }

  Widget _curveEditor() {
    final values = _curveValues();
    final colors = [accent, const Color(0xFFFF6B68), const Color(0xFF65D58A), const Color(0xFF68A9FF)];
    final color = colors[curveChannel];
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 4, 16, 8),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          const Expanded(child: Text('TONE CURVE', style: TextStyle(fontSize: 10, letterSpacing: 1.5, color: Colors.white54, fontWeight: FontWeight.w700))),
          Text('Point ${curvePoint + 1} · ${[0,25,50,75,100][curvePoint]}%', style: const TextStyle(fontSize: 10, color: Colors.white54)),
          IconButton(tooltip: 'Reset selected curve', visualDensity: VisualDensity.compact, iconSize: 18, onPressed: () => setState(() { for (var i=0;i<5;i++) { p[curveKey(curveChannel,i)] = 0; } curvePoint=2; }), icon: const Icon(Icons.restart_alt_rounded, color: Colors.white70)),
        ]),
        SizedBox(height: 174, child: LayoutBuilder(builder: (context, constraints) {
          final graphSize = Size(constraints.maxWidth, 174);
          return GestureDetector(
            behavior: HitTestBehavior.opaque,
            onPanDown: (d) => _moveCurvePoint(d.localPosition, graphSize),
            onPanUpdate: (d) => _moveCurvePoint(d.localPosition, graphSize),
            child: DecoratedBox(
              decoration: BoxDecoration(color: const Color(0xFF101216), borderRadius: BorderRadius.circular(14), border: Border.all(color: const Color(0xFF343841))),
              child: CustomPaint(size: graphSize, painter: _CurveGraphPainter(values: values, selected: curvePoint, lineColor: color)),
            ),
          );
        })),
        const SizedBox(height: 7),
        Row(children: [
          const Icon(Icons.touch_app_outlined, size: 14, color: Colors.white38),
          const SizedBox(width: 6),
          const Expanded(child: Text('Drag a control point vertically to reshape the curve.', style: TextStyle(fontSize: 10, color: Colors.white54))),
          Text('${(p[curveKey(curveChannel,curvePoint)] ?? 0).round()}', style: TextStyle(fontSize: 11, color: color, fontWeight: FontWeight.w700)),
        ]),
      ]),
    );
  }

  @override
  Widget build(BuildContext context) {
    final ready = image != null && prog != null;
    final visibleTools = _visibleTools();
    final tool = tools.firstWhere((t) => t.$1 == cur, orElse: () => visibleTools.isNotEmpty ? visibleTools.first : tools.first);
    return Scaffold(
      body: SafeArea(
        child: Column(children: [
          Container(
            height: 66,
            padding: const EdgeInsets.symmetric(horizontal: 17),
            decoration: const BoxDecoration(border: Border(bottom: BorderSide(color: Color(0xFF292C33)))),
            child: Row(children: [
              Container(width: 34, height: 34, decoration: BoxDecoration(color: accent.withOpacity(.14), borderRadius: BorderRadius.circular(11)), child: const Icon(Icons.camera_alt_rounded, color: accent, size: 19)),
              const SizedBox(width: 11),
              const Expanded(child: Column(mainAxisAlignment: MainAxisAlignment.center, crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text('LUMIÈRE', style: TextStyle(fontSize: 14, fontWeight: FontWeight.w800, letterSpacing: 2.1)),
                Text('PRO PHOTO WORKSPACE', style: TextStyle(fontSize: 8, color: Colors.white38, letterSpacing: 1.45)),
              ])),
              IconButton(tooltip: 'Open photo', visualDensity: VisualDensity.compact, icon: const Icon(Icons.add_photo_alternate_outlined), onPressed: open),
              const SizedBox(width: 4),
              const SizedBox(width: 6),
              FilledButton.icon(onPressed: exportSheet, icon: const Icon(Icons.file_download_outlined, size: 17), label: const Text('Export'), style: FilledButton.styleFrom(padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 11), backgroundColor: accent, foregroundColor: const Color(0xFF171717))),
            ]),
          ),
          Expanded(
              child: Center(
                  child: ready
                      ? Padding(
                          padding: const EdgeInsets.fromLTRB(14, 12, 14, 12),
                          child: DecoratedBox(
                            decoration: BoxDecoration(
                              color: const Color(0xFF08090B),
                              borderRadius: BorderRadius.circular(20),
                              border: Border.all(color: const Color(0xFF30333A)),
                            ),
                            child: Stack(
                              children: [
                                Positioned.fill(
                                  child: InteractiveViewer(
                                    transformationController: _viewTransform,
                                    minScale: 1,
                                    maxScale: 5,
                                    panEnabled: true,
                                    scaleEnabled: true,
                                    boundaryMargin: const EdgeInsets.all(80),
                                    child: Center(
                                      child: GestureDetector(
                                        onLongPressStart: (_) => setState(() => before = true),
                                        onLongPressEnd: (_) => setState(() => before = false),
                                        child: RotatedBox(
                                          quarterTurns: rotationTurns,
                                          child: AspectRatio(
                                            aspectRatio: image!.width / image!.height,
                                            child: CustomPaint(
                                              painter: _P((c, s) {
                                                if (before) {
                                                  c.drawImageRect(
                                                    image!,
                                                    Rect.fromLTWH(0, 0, image!.width.toDouble(), image!.height.toDouble()),
                                                    Offset.zero & s,
                                                    Paint(),
                                                  );
                                                } else {
                                                  drawShader(c, s, image!, prog!, p);
                                                }
                                              }, repaintKey: Object.hash(
                                                image!.hashCode, prog.hashCode, before, rotationTurns,
                                                Object.hashAll(p.entries.map((e) => Object.hash(e.key, e.value))),
                                              )),
                                            ),
                                          ),
                                        ),
                                      ),
                                    ),
                                  ),
                                ),
                                Positioned(
                                  top: 10, right: 10,
                                  child: DecoratedBox(
                                    decoration: BoxDecoration(color: const Color(0xCC191B20), borderRadius: BorderRadius.circular(14), border: Border.all(color: Colors.white12)),
                                    child: Row(mainAxisSize: MainAxisSize.min, children: [
                                      IconButton(tooltip: 'Crop & aspect ratio', onPressed: cropSheet, icon: const Icon(Icons.crop_rounded, color: accent)),
                                      IconButton(tooltip: 'Rotate left', onPressed: rotateLeft, icon: const Icon(Icons.rotate_left_rounded, color: accent)),
                                      IconButton(tooltip: 'Rotate right', onPressed: rotateRight, icon: const Icon(Icons.rotate_right_rounded, color: accent)),
                                      IconButton(tooltip: 'Reset view and rotation', onPressed: resetView, icon: const Icon(Icons.fit_screen_rounded, color: Colors.white70)),
                                    ]),
                                  ),
                                ),
                                Positioned(
                                  bottom: 10, left: 10,
                                  child: Container(
                                    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                                    decoration: BoxDecoration(color: const Color(0xCC191B20), borderRadius: BorderRadius.circular(20)),
                                    child: ValueListenableBuilder<Matrix4>(
                                      valueListenable: _viewTransform,
                                      builder: (context, matrix, child) => Text(
                                        '${(matrix.getMaxScaleOnAxis() * 100).round()}%  ·  Hold to compare',
                                        style: const TextStyle(fontSize: 10, color: Colors.white70),
                                      ),
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        )
                      : Column(mainAxisSize: MainAxisSize.min, children: [
                          const Text('◐', style: TextStyle(fontSize: 44, color: Colors.white54)),
                          const SizedBox(height: 8),
                          Text(
                            shaderLoading
                                ? 'Preparing photo engine…'
                                : (shaderError ?? 'A considered workspace for your photography.\nPrivate editing, crafted with precision.'),
                            textAlign: TextAlign.center,
                            style: const TextStyle(color: Colors.white54),
                          ),
                          const SizedBox(height: 14),
                          if (!shaderLoading && shaderError == null)
                            FilledButton(onPressed: open, child: const Text('Open a photo')),
                          if (shaderError != null)
                            OutlinedButton(onPressed: _loadShader, child: const Text('Retry photo engine')),
                        ]))),
          Container(
              decoration: const BoxDecoration(color: Color(0xFF181A1F), border: Border(top: BorderSide(color: Color(0xFF343840))), borderRadius: BorderRadius.vertical(top: Radius.circular(24))),
              padding: const EdgeInsets.only(top: 13, bottom: 9),
              child: Column(mainAxisSize: MainAxisSize.min, children: [
                if (mode == 'crop')
                  Padding(padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 8), child: Row(children: [
                    Expanded(child: Text('Crop ratio: $cropPreset', style: const TextStyle(color: Colors.white70, fontSize: 12))),
                    OutlinedButton.icon(onPressed: cropSheet, icon: const Icon(Icons.crop, size: 16), label: const Text('Choose ratio')),
                  ])),
                if (ready && mode != 'presets')
                  Padding(
                    padding: const EdgeInsets.fromLTRB(18, 0, 18, 7),
                    child: Row(children: [
                      Expanded(child: Text(
                        {'light': 'LIGHT', 'color': 'COLOR', 'detail': 'DETAIL', 'effects': 'EFFECTS', 'hsl': 'COLOR MIXER', 'curves': 'TONE CURVES', 'crop': 'COMPOSITION', 'presets': 'LOOKS'}[mode] ?? 'EDITING',
                        style: const TextStyle(fontSize: 10, letterSpacing: 1.35, color: Colors.white54, fontWeight: FontWeight.w700),
                      )),
                      if (_toolGroups.containsKey(mode)) Text('ADJUSTMENTS', style: TextStyle(fontSize: 9, letterSpacing: 1.1, color: accent.withOpacity(.75), fontWeight: FontWeight.w700)),
                    ]),
                  ),
                if (_toolGroups.containsKey(mode))
                  Padding(padding: const EdgeInsets.symmetric(horizontal: 18), child: Row(children: [
                    SizedBox(width: 86, child: Text(tool.$2, style: const TextStyle(color: Colors.white70, fontSize: 12, fontWeight: FontWeight.w600))),
                    Expanded(child: Slider(min: tool.$3, max: 100, value: p[cur]!, onChanged: (v) => setState(() { p[cur] = v; preset = ''; }))),
                    GestureDetector(onTap: () => setState(() => p[cur] = 0), child: SizedBox(width: 40, child: Text('${p[cur]!.round()}', textAlign: TextAlign.right))),
                  ])),
                if (mode == 'hsl') ...[
                  SizedBox(height: 42, child: ListView(scrollDirection: Axis.horizontal, padding: const EdgeInsets.symmetric(horizontal: 14), children: [
                    for (var i = 0; i < hslColors.length; i++) selectorChip(hslColors[i], hslIndex == i, () => setState(() => hslIndex = i)),
                  ])),
                  valueSlider('Hue', 'h$hslIndex'),
                  valueSlider('Saturation', 's$hslIndex'),
                  valueSlider('Luminance', 'l$hslIndex'),
                ],
                if (mode == 'curves') ...[
                  SizedBox(height: 42, child: ListView(scrollDirection: Axis.horizontal, padding: const EdgeInsets.symmetric(horizontal: 14), children: [
                    for (var i = 0; i < curveChannels.length; i++) selectorChip(curveChannels[i], curveChannel == i, () => setState(() { curveChannel = i; curvePoint = 2; })),
                  ])),
                  _curveEditor(),
                ],
                SizedBox(height: _toolGroups.containsKey(mode) ? 54 : (mode == 'crop' ? 44 : 96), child: ListView(
                    scrollDirection: Axis.horizontal,
                    padding: const EdgeInsets.symmetric(horizontal: 14),
                    children: _toolGroups.containsKey(mode)
                        ? [for (final t in visibleTools) chip(t.$1, t.$2)]
                        : (mode == 'presets' && ready ? [for (final n in presets.keys) thumb(n)] : []))),
                Padding(
                  padding: const EdgeInsets.fromLTRB(10, 4, 10, 2),
                  child: Row(children: [
                    Expanded(
                      child: SizedBox(
                        height: 58,
                        child: ListView(
                          scrollDirection: Axis.horizontal,
                          children: [
                            for (final entry in [
                              ('light', 'Light', Icons.wb_sunny_outlined),
                              ('color', 'Color', Icons.palette_outlined),
                              ('detail', 'Detail', Icons.center_focus_strong_outlined),
                              ('effects', 'Effects', Icons.auto_awesome_outlined),
                              ('hsl', 'HSL', Icons.tune_rounded),
                              ('curves', 'Curves', Icons.show_chart_rounded),
                              ('presets', 'Looks', Icons.collections_outlined),
                              ('crop', 'Crop', Icons.crop_rounded),
                            ])
                              SizedBox(width: 76, child: Padding(
                                padding: const EdgeInsets.symmetric(horizontal: 2),
                                child: _modeButton(entry.$1, entry.$2, entry.$3),
                              )),
                          ],
                        ),
                      ),
                    ),
                    IconButton(
                      tooltip: 'Reset all adjustments',
                      onPressed: () => setState(() { p = full({}); preset = 'Original'; }),
                      icon: const Icon(Icons.restart_alt_rounded, color: Colors.white54),
                    ),
                  ]),
                ),
              ])),
        ]),
      ),
    );
  }
}
