import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' as ui;
import 'package:file_picker/file_picker.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:image/image.dart' as img;

const accent = Color(0xFFF0B84A);
void main() => runApp(MaterialApp(
    debugShowCheckedModeBanner: false,
    theme: ThemeData(
        brightness: Brightness.dark,
        useMaterial3: true,
        colorSchemeSeed: accent,
        scaffoldBackgroundColor: const Color(0xFF0E0E10)),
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
  final im = img.Image.fromBytes(
      width: m['w'], height: m['h'], bytes: rgba.buffer, numChannels: 4);
  return m['png'] == true
      ? img.encodePng(im)
      : img.encodeJpg(im, quality: (m['q'] as int).clamp(1, 100).toInt());
}

class _P extends CustomPainter {
  final void Function(Canvas, Size) fn;
  _P(this.fn);
  @override
  void paint(Canvas c, Size s) => fn(c, s);
  @override
  bool shouldRepaint(_P o) => true;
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
  String cur = 'exp', mode = 'edit', preset = 'Original';
  bool before = false;
  String fmt = 'jpg';
  double q = 95;
  int size = 0;
  int hslIndex = 0, curveChannel = 0, curvePoint = 2;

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
        mode = 'edit';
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
      final m = math.max(im.width, im.height);
      final sc = (size > 0 && size < m) ? size / m : 1.0;
      final w = math.max(1, (im.width * sc).round());
      final h = math.max(1, (im.height * sc).round());
      final pixelCount = w * h;
      // Raw RGBA output alone needs 4 bytes per pixel; allow large files but
      // stop obviously unsafe allocations before the renderer crashes.
      const maxExportPixels = 60000000;
      if (pixelCount > maxExportPixels) {
        return toast('This export is too large for safe memory use. Choose a smaller long-edge size.');
      }

      toast('Rendering photo…');
      final recorder = ui.PictureRecorder();
      drawShader(Canvas(recorder), Size(w.toDouble(), h.toDouble()), im, prog!, p);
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
                    const Text('Format', style: TextStyle(color: Colors.white54, fontSize: 12)),
                    Row(children: [seg('JPG', fmt == 'jpg', () => fmt = 'jpg'), seg('PNG (lossless)', fmt == 'png', () => fmt = 'png')]),
                    if (fmt == 'jpg') ...[
                      Text('Quality  ${q.round()}%', style: const TextStyle(color: Colors.white54, fontSize: 12)),
                      Slider(min: 60, max: 100, value: q, onChanged: (v) => set(() => q = v)),
                    ],
                    const Text('Size (long edge)', style: TextStyle(color: Colors.white54, fontSize: 12)),
                    Row(children: [
                      for (final s in [0, 4000, 2000, 1080]) seg(s == 0 ? 'Original' : '$s', size == s, () => size = s)
                    ]),
                    Center(child: Padding(padding: const EdgeInsets.all(8), child: Text(
                        '${(image!.width * sc).round()} × ${(image!.height * sc).round()} px',
                        style: const TextStyle(color: Colors.white54, fontSize: 12)))),
                    SizedBox(width: double.infinity, child: FilledButton(
                        onPressed: () { Navigator.pop(ctx); save(); }, child: const Text('Save'))),
                  ]));
            }));
  }

  Widget chip(String k, String n) {
    final sel = k == cur, ch = p[k] != 0;
    return GestureDetector(
        onTap: () => setState(() => cur = k),
        child: Container(
            width: 78,
            margin: const EdgeInsets.only(right: 8),
            padding: const EdgeInsets.symmetric(vertical: 8),
            decoration: BoxDecoration(
                color: const Color(0xFF0E0E10),
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: sel ? accent : Colors.white12)),
            child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
              Text(n, style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: sel ? accent : null)),
              Text('${p[k]!.round()}', style: TextStyle(fontSize: 11, color: ch ? accent : Colors.white54)),
            ])));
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
                          child: CustomPaint(painter: _P((c, s) => drawShader(c, s, image!, prog!, full(presets[n]!)))))))),
              const SizedBox(height: 4),
              Text(n, style: const TextStyle(fontSize: 12, color: Colors.white54)),
            ])));
  }

  Widget valueSlider(String label, String key, {double min = -100, double max = 100}) {
    final v = p[key] ?? 0;
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 1),
      child: Row(children: [
        SizedBox(width: 76, child: Text(label, style: const TextStyle(color: Colors.white60, fontSize: 12))),
        Expanded(child: Slider(min: min, max: max, value: v.clamp(min, max).toDouble(), onChanged: (x) => setState(() { p[key] = x; preset = ''; }))),
        SizedBox(width: 38, child: GestureDetector(onTap: () => setState(() => p[key] = 0), child: Text(v.round().toString(), textAlign: TextAlign.right, style: const TextStyle(fontSize: 12)))),
      ]),
    );
  }

  Widget selectorChip(String label, bool selected, VoidCallback onTap) => Padding(
    padding: const EdgeInsets.only(right: 8),
    child: ChoiceChip(label: Text(label, style: const TextStyle(fontSize: 11)), selected: selected,
      selectedColor: accent.withOpacity(.18), labelStyle: TextStyle(color: selected ? accent : Colors.white70),
      side: BorderSide(color: selected ? accent : Colors.white12), onSelected: (_) => onTap()),
  );

  String curveKey(int channel, int point) => channel == 0 ? 'm$point' : 'c${['r','g','b'][channel - 1]}$point';

  @override
  Widget build(BuildContext context) {
    final ready = image != null && prog != null;
    final tool = tools.firstWhere((t) => t.$1 == cur);
    return Scaffold(
      body: SafeArea(
        child: Column(children: [
          SizedBox(height: 52, child: Row(children: [
            IconButton(icon: const Icon(Icons.folder_open), onPressed: open),
            const Expanded(child: Center(child: Text('Lumière', style: TextStyle(fontWeight: FontWeight.w600, letterSpacing: .4)))),
            Listener(
                onPointerDown: (_) => setState(() => before = true),
                onPointerUp: (_) => setState(() => before = false),
                onPointerCancel: (_) => setState(() => before = false),
                child: Padding(padding: const EdgeInsets.all(10), child: Icon(Icons.compare, color: before ? accent : null))),
            Padding(padding: const EdgeInsets.only(right: 10), child: FilledButton(onPressed: exportSheet, child: const Text('Save'))),
          ])),
          Expanded(
              child: Center(
                  child: ready
                      ? Listener(
                          onPointerDown: (_) => setState(() => before = true),
                          onPointerUp: (_) => setState(() => before = false),
                          onPointerCancel: (_) => setState(() => before = false),
                          child: Padding(padding: const EdgeInsets.fromLTRB(10, 4, 10, 10), child: AspectRatio(
                              aspectRatio: image!.width / image!.height,
                              child: CustomPaint(painter: _P((c, s) {
                                if (before) {
                                  c.drawImageRect(image!, Rect.fromLTWH(0, 0, image!.width.toDouble(), image!.height.toDouble()), Offset.zero & s, Paint());
                                } else {
                                  drawShader(c, s, image!, prog!, p);
                                }
                              })))))
                      : Column(mainAxisSize: MainAxisSize.min, children: [
                          const Text('◐', style: TextStyle(fontSize: 44, color: Colors.white54)),
                          const SizedBox(height: 8),
                          Text(
                            shaderLoading
                                ? 'Preparing photo engine…'
                                : (shaderError ?? 'Edit photos with pro tools.\nFree, private, on your phone.'),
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
              color: const Color(0xFF17171A),
              padding: const EdgeInsets.only(top: 6, bottom: 4),
              child: Column(mainAxisSize: MainAxisSize.min, children: [
                if (mode == 'edit')
                  Padding(padding: const EdgeInsets.symmetric(horizontal: 18), child: Row(children: [
                    SizedBox(width: 86, child: Text(tool.$2, style: const TextStyle(color: Colors.white54))),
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
                  SizedBox(height: 38, child: ListView(scrollDirection: Axis.horizontal, padding: const EdgeInsets.symmetric(horizontal: 14), children: [
                    for (var i = 0; i < 5; i++) selectorChip(['0%','25%','50%','75%','100%'][i], curvePoint == i, () => setState(() => curvePoint = i)),
                  ])),
                  valueSlider('Curve point', curveKey(curveChannel, curvePoint), min: -100, max: 100),
                  Padding(padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 2), child: Text('Adjust the selected point vertically. The five points are anchored at 0%, 25%, 50%, 75% and 100% input.', style: TextStyle(color: Colors.white38, fontSize: 10))),
                ],
                SizedBox(height: mode == 'edit' ? 54 : 96, child: ListView(
                    scrollDirection: Axis.horizontal,
                    padding: const EdgeInsets.symmetric(horizontal: 14),
                    children: mode == 'edit'
                        ? [for (final t in tools) chip(t.$1, t.$2)]
                        : (mode == 'presets' && ready ? [for (final n in presets.keys) thumb(n)] : []))),
                Row(mainAxisAlignment: MainAxisAlignment.center, children: [
                  TextButton(onPressed: () => setState(() => mode = 'edit'), child: Text('Edit', style: TextStyle(color: mode == 'edit' ? accent : Colors.white54))),
                  TextButton(onPressed: () => setState(() => mode = 'hsl'), child: Text('HSL', style: TextStyle(color: mode == 'hsl' ? accent : Colors.white54))),
                  TextButton(onPressed: () => setState(() => mode = 'curves'), child: Text('Curves', style: TextStyle(color: mode == 'curves' ? accent : Colors.white54))),
                  TextButton(onPressed: () => setState(() => mode = 'presets'), child: Text('Presets', style: TextStyle(color: mode == 'presets' ? accent : Colors.white54))),
                  TextButton(onPressed: () => setState(() { p = full({}); preset = 'Original'; }), child: const Text('Reset', style: TextStyle(color: Colors.white54))),
                ]),
              ])),
        ]),
      ),
    );
  }
}
