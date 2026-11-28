import 'dart:ui' as ui;
import 'dart:convert';
import 'package:flutter/material.dart';

class TouchSignaturePad extends StatefulWidget {
  final Function(List<Offset?> points) onPointsChanged;

  const TouchSignaturePad({super.key, required this.onPointsChanged});

  @override
  State<TouchSignaturePad> createState() => TouchSignaturePadState();
}

class TouchSignaturePadState extends State<TouchSignaturePad> {
  final List<Offset?> _points = [];

  void clear() {
    setState(() {
      _points.clear();
      widget.onPointsChanged(_points);
    });
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      height: 140,
      width: double.infinity,
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: Colors.grey.shade400, width: 1.2),
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(8),
        child: GestureDetector(
          onPanUpdate: (details) {
            final RenderBox? box = context.findRenderObject() as RenderBox?;
            if (box == null) return;
            final point = box.globalToLocal(details.globalPosition);
            if (point.dx >= 0 && point.dx <= box.size.width && point.dy >= 0 && point.dy <= box.size.height) {
              setState(() {
                _points.add(point);
                widget.onPointsChanged(_points);
              });
            }
          },
          onPanEnd: (_) {
            setState(() {
              _points.add(null);
              widget.onPointsChanged(_points);
            });
          },
          child: CustomPaint(
            painter: _SignaturePainter(points: _points),
            size: Size.infinite,
          ),
        ),
      ),
    );
  }
}

class _SignaturePainter extends CustomPainter {
  final List<Offset?> points;

  _SignaturePainter({required this.points});

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = const Color(0xFF059669) // Emerald Green signature ink
      ..strokeCap = StrokeCap.round
      ..strokeWidth = 3.0;

    for (int i = 0; i < points.length - 1; i++) {
      if (points[i] != null && points[i + 1] != null) {
        canvas.drawLine(points[i]!, points[i + 1]!, paint);
      }
    }
  }

  @override
  bool shouldRepaint(covariant _SignaturePainter oldDelegate) => true;
}

Future<String> pointsToBase64Png(List<Offset?> points, {double width = 300, double height = 140}) async {
  if (points.isEmpty) return "";
  final recorder = ui.PictureRecorder();
  final canvas = Canvas(recorder, Rect.fromPoints(Offset.zero, Offset(width, height)));

  final bgPaint = Paint()..color = Colors.white;
  canvas.drawRect(Rect.fromLTWH(0, 0, width, height), bgPaint);

  final paint = Paint()
    ..color = const Color(0xFF059669)
    ..strokeCap = StrokeCap.round
    ..strokeWidth = 3.0;

  for (int i = 0; i < points.length - 1; i++) {
    if (points[i] != null && points[i + 1] != null) {
      canvas.drawLine(points[i]!, points[i + 1]!, paint);
    }
  }

  final picture = recorder.endRecording();
  final img = await picture.toImage(width.toInt(), height.toInt());
  final byteData = await img.toByteData(format: ui.ImageByteFormat.png);
  if (byteData == null) return "";
  final bytes = byteData.buffer.asUint8List();
  return base64Encode(bytes);
}
