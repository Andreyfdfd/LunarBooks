import 'dart:convert';
import 'dart:io';
import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:file_picker/file_picker.dart';

const gold = Color(0xffffdf00),
    deep = Color(0xff0c0c0f),
    surface = Color(0xff19191d),
    bg = Color(0xff111114),
    muted = Color(0xffb8b8c0);
String tr(BuildContext c, String ru, String en) =>
    Localizations.localeOf(c).languageCode == 'ru' ? ru : en;
Future<bool?> ask(BuildContext context, String message) => showDialog<bool>(
  context: context,
  builder: (c) => AlertDialog(
    content: Text(message),
    actions: [
      TextButton(
        onPressed: () => Navigator.pop(c, false),
        child: Text(tr(c, 'Отмена', 'Cancel')),
      ),
      TextButton(
        onPressed: () => Navigator.pop(c, true),
        child: Text(tr(c, 'Подтвердить', 'Confirm')),
      ),
    ],
  ),
);
Future<void> saveJson(String name, String data) async {
  final bytes = utf8.encode(data);
  final path = await FilePicker.platform.saveFile(fileName: name, bytes: bytes);
  if (path != null && Platform.isWindows) {
    await File(path).writeAsBytes(bytes, flush: true);
  }
}

class MoonHeader extends StatefulWidget {
  final bool active;
  const MoonHeader({super.key, required this.active});
  @override
  State<MoonHeader> createState() => _MoonHeaderState();
}

class _MoonHeaderState extends State<MoonHeader>
    with SingleTickerProviderStateMixin, WidgetsBindingObserver {
  late final clock = AnimationController(
    vsync: this,
    duration: const Duration(seconds: 60),
  );
  final pulses = <({double x, double time})>[];
  bool visible = true;
  void sync() {
    if (visible && widget.active && !MediaQuery.disableAnimationsOf(context)) {
      if (!clock.isAnimating) clock.repeat();
    } else {
      clock.stop();
      pulses.clear();
    }
  }

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    sync();
  }

  @override
  void didUpdateWidget(MoonHeader oldWidget) {
    super.didUpdateWidget(oldWidget);
    sync();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    visible = state == AppLifecycleState.resumed;
    sync();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    clock.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (c, box) {
      final big = box.maxWidth > 680;
      return ClipRRect(
        borderRadius: BorderRadius.circular(22),
        child: ColoredBox(
          color: bg,
          child: GestureDetector(
            onTapDown: (e) {
              if (!clock.isAnimating) return;
              if (pulses.length >= 3) pulses.removeAt(0);
              pulses.add((x: e.localPosition.dx, time: clock.value));
            },
            child: SizedBox(
              height: big ? 286 : 212,
              child: Stack(
                fit: StackFit.expand,
                children: [
                  RepaintBoundary(
                    child: CustomPaint(painter: _Waves(clock, pulses)),
                  ),
                  Positioned(
                    right: 16,
                    top: 16,
                    child: Image.asset(
                      'assets/local_music_moon.png',
                      width: math.min(box.maxWidth * .36, big ? 220 : 128),
                      excludeFromSemantics: true,
                    ),
                  ),
                  Align(
                    alignment: Alignment.centerLeft,
                    child: Padding(
                      padding: const EdgeInsets.only(left: 24),
                      child: SizedBox(
                        width: box.maxWidth * .49,
                        child: FittedBox(
                          fit: BoxFit.scaleDown,
                          alignment: Alignment.centerLeft,
                          child: Text(
                            'Lunar\nBooks',
                            style: TextStyle(
                              height: 1.04,
                              fontSize: big ? 60 : 46,
                              fontWeight: FontWeight.w700,
                              letterSpacing: -1.6,
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      );
    },
  );
}

class _Waves extends CustomPainter {
  final AnimationController clock;
  final List<({double x, double time})> pulses;
  _Waves(this.clock, this.pulses) : super(repaint: clock);
  @override
  void paint(Canvas canvas, Size size) {
    final brush = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = .85
      ..color = const Color(0x75ad831d);
    final phase = clock.value * math.pi * 10;
    for (int i = 0; i < 19; i++) {
      final path = Path();
      for (double x = 0; x < size.width + 9; x += 9) {
        double y =
            size.height * .83 +
            math.sin(x / 90 + phase + i * .11) * (13 + i * .65) +
            i * 1.35;
        for (final pulse in pulses) {
          final age = ((clock.value - pulse.time) % 1) * 60000 / 880;
          if (age < 1) {
            y +=
                math.cos((x - pulse.x) / 21 - age * 7) *
                24 *
                (1 - age) *
                math.exp(-((x - pulse.x).abs() / 96));
          }
        }
        if (x == 0) {
          path.moveTo(x, y);
        } else {
          path.lineTo(x, y);
        }
      }
      canvas.drawPath(path, brush);
    }
  }

  @override
  bool shouldRepaint(_Waves oldDelegate) => true;
}
