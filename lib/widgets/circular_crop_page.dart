import 'dart:io';
import 'dart:math' as math;
import 'dart:ui' as ui;
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:path_provider/path_provider.dart';

class CircularCropPage extends StatefulWidget {
  final File imageFile;
  final String title;

  const CircularCropPage({
    super.key,
    required this.imageFile,
    this.title = "Crop Profile Photo",
  });

  @override
  State<CircularCropPage> createState() => _CircularCropPageState();
}

class _CircularCropPageState extends State<CircularCropPage> {
  final GlobalKey _cropKey = GlobalKey();
  final TransformationController _transformationController = TransformationController();
  
  double _currentScale = 1.0;
  int _quarterTurns = 0;
  bool _isProcessing = false;
  bool _isListeningController = false;

  @override
  void initState() {
    super.initState();
    _transformationController.addListener(_handleTransformChanged);
  }

  void _handleTransformChanged() {
    if (_isListeningController) return;
    final scale = _transformationController.value.getMaxScaleOnAxis();
    if ((scale - _currentScale).abs() > 0.02) {
      setState(() {
        _currentScale = scale.clamp(1.0, 5.0);
      });
    }
  }

  @override
  void dispose() {
    _transformationController.removeListener(_handleTransformChanged);
    _transformationController.dispose();
    super.dispose();
  }

  void _onSliderChanged(double newScale, double cropSize) {
    _isListeningController = true;
    setState(() => _currentScale = newScale);

    // Scale from center of crop viewport
    final double center = cropSize / 2;
    final Matrix4 matrix = Matrix4.identity()
      ..setEntry(0, 0, newScale)
      ..setEntry(1, 1, newScale)
      ..setEntry(0, 3, center * (1.0 - newScale))
      ..setEntry(1, 3, center * (1.0 - newScale));

    _transformationController.value = matrix;
    _isListeningController = false;
  }

  void _rotate90() {
    HapticFeedback.selectionClick();
    setState(() {
      _quarterTurns = (_quarterTurns + 1) % 4;
      _transformationController.value = Matrix4.identity();
      _currentScale = 1.0;
    });
  }

  void _reset() {
    HapticFeedback.selectionClick();
    setState(() {
      _quarterTurns = 0;
      _currentScale = 1.0;
      _transformationController.value = Matrix4.identity();
    });
  }

  Future<void> _cropAndSave() async {
    HapticFeedback.mediumImpact();
    setState(() => _isProcessing = true);

    try {
      final RenderRepaintBoundary? boundary =
          _cropKey.currentContext?.findRenderObject() as RenderRepaintBoundary?;
      if (boundary == null) {
        throw Exception("Render boundary not available");
      }

      final ui.Image image = await boundary.toImage(pixelRatio: 3.0);
      final ByteData? byteData =
          await image.toByteData(format: ui.ImageByteFormat.png);
      if (byteData == null) {
        throw Exception("Failed to convert image to bytes");
      }

      final Uint8List pngBytes = byteData.buffer.asUint8List();
      final tempDir = await getTemporaryDirectory();
      final String path =
          '${tempDir.path}/cropped_avatar_${DateTime.now().millisecondsSinceEpoch}.png';
      final File file = File(path);
      await file.writeAsBytes(pngBytes, flush: true);

      if (mounted) {
        Navigator.of(context).pop(file);
      }
    } catch (e) {
      debugPrint("Crop error: $e");
      if (mounted) {
        Navigator.of(context).pop(widget.imageFile);
      }
    } finally {
      if (mounted) {
        setState(() => _isProcessing = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final screenSize = MediaQuery.of(context).size;
    final double cropSize = math.min(screenSize.width - 48, 300);

    return Scaffold(
      backgroundColor: const Color(0xFF0F0F11),
      appBar: AppBar(
        backgroundColor: const Color(0xFF0F0F11),
        elevation: 0,
        leading: IconButton(
          icon: const Icon(Icons.close_rounded, color: Colors.white, size: 24),
          onPressed: () => Navigator.of(context).pop(null),
        ),
        title: Text(
          widget.title,
          style: const TextStyle(
            color: Colors.white,
            fontSize: 18,
            fontWeight: FontWeight.bold,
          ),
        ),
        centerTitle: true,
        actions: [
          Padding(
            padding: const EdgeInsets.only(right: 8),
            child: TextButton(
              onPressed: _isProcessing ? null : _cropAndSave,
              child: _isProcessing
                  ? const SizedBox(
                      width: 18,
                      height: 18,
                      child: CircularProgressIndicator(
                        strokeWidth: 2,
                        color: Color(0xFF30D158),
                      ),
                    )
                  : const Text(
                      "Done",
                      style: TextStyle(
                        color: Color(0xFF30D158),
                        fontWeight: FontWeight.w900,
                        fontSize: 16,
                      ),
                    ),
            ),
          ),
        ],
      ),
      body: SafeArea(
        child: Column(
          children: [
            const SizedBox(height: 16),
            Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(
                  Icons.pinch_rounded,
                  color: Colors.white.withValues(alpha: 0.6),
                  size: 18,
                ),
                const SizedBox(width: 8),
                Text(
                  "Pinch to zoom and drag to position",
                  style: TextStyle(
                    color: Colors.white.withValues(alpha: 0.65),
                    fontSize: 13,
                    fontWeight: FontWeight.w500,
                  ),
                ),
              ],
            ),
            const Spacer(),

            // Center Crop Viewport
            Center(
              child: SizedBox(
                width: cropSize,
                height: cropSize,
                child: Stack(
                  alignment: Alignment.center,
                  children: [
                    // The boundary to be captured
                    RepaintBoundary(
                      key: _cropKey,
                      child: SizedBox(
                        width: cropSize,
                        height: cropSize,
                        child: ClipRect(
                          child: InteractiveViewer(
                            transformationController: _transformationController,
                            minScale: 1.0,
                            maxScale: 5.0,
                            boundaryMargin: const EdgeInsets.all(400),
                            child: RotatedBox(
                              quarterTurns: _quarterTurns,
                              child: Image.file(
                                widget.imageFile,
                                fit: BoxFit.cover,
                                width: cropSize,
                                height: cropSize,
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),

                    // Stencil Guide Overlay (Dimmed outside circle, thin white ring)
                    IgnorePointer(
                      child: CustomPaint(
                        size: Size(cropSize, cropSize),
                        painter: CircleCropOverlayPainter(),
                      ),
                    ),
                  ],
                ),
              ),
            ),

            const Spacer(),

            // Controls Section (Zoom Slider, Rotate, Reset)
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 16),
              decoration: const BoxDecoration(
                color: Color(0xFF18181B),
                borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  // Zoom Slider Row
                  Row(
                    children: [
                      Icon(
                        Icons.zoom_out_rounded,
                        color: Colors.white.withValues(alpha: 0.6),
                        size: 20,
                      ),
                      Expanded(
                        child: SliderTheme(
                          data: SliderTheme.of(context).copyWith(
                            activeTrackColor: Colors.white,
                            inactiveTrackColor: Colors.white24,
                            thumbColor: Colors.white,
                            overlayColor: Colors.white.withValues(alpha: 0.12),
                            trackHeight: 3,
                          ),
                          child: Slider(
                            value: _currentScale,
                            min: 1.0,
                            max: 5.0,
                            onChanged: (val) => _onSliderChanged(val, cropSize),
                          ),
                        ),
                      ),
                      Icon(
                        Icons.zoom_in_rounded,
                        color: Colors.white.withValues(alpha: 0.6),
                        size: 20,
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),

                  // Rotate & Reset Action Buttons
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                    children: [
                      TextButton.icon(
                        onPressed: _rotate90,
                        icon: const Icon(Icons.rotate_right_rounded, color: Colors.white70, size: 20),
                        label: const Text(
                          "Rotate 90°",
                          style: TextStyle(color: Colors.white70, fontWeight: FontWeight.w600),
                        ),
                      ),
                      Container(width: 1, height: 20, color: Colors.white24),
                      TextButton.icon(
                        onPressed: _reset,
                        icon: const Icon(Icons.refresh_rounded, color: Colors.white70, size: 20),
                        label: const Text(
                          "Reset",
                          style: TextStyle(color: Colors.white70, fontWeight: FontWeight.w600),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class CircleCropOverlayPainter extends CustomPainter {
  final Color overlayColor;
  final Color borderColor;
  final double borderWidth;

  CircleCropOverlayPainter({
    this.overlayColor = const Color(0xB3000000), // 70% dark mask
    this.borderColor = Colors.white,
    this.borderWidth = 2.0,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final rect = Offset.zero & size;
    final center = Offset(size.width / 2, size.height / 2);
    final radius = size.width / 2;

    // 1. Dim the 4 corners outside the circular cutout
    final path = Path()
      ..addRect(rect)
      ..addOval(Rect.fromCircle(center: center, radius: radius))
      ..fillType = PathFillType.evenOdd;

    final overlayPaint = Paint()
      ..color = overlayColor
      ..style = PaintingStyle.fill;
    canvas.drawPath(path, overlayPaint);

    // 2. White circle guide boundary
    final borderPaint = Paint()
      ..color = borderColor
      ..style = PaintingStyle.stroke
      ..strokeWidth = borderWidth;
    canvas.drawCircle(center, radius, borderPaint);
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}
