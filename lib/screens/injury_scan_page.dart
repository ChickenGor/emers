import 'dart:io';
import 'package:flutter/material.dart';
import 'package:camera/camera.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:emers2/services/injury_classifier.dart';
import 'package:image/image.dart' as img;
import 'package:emers2/l10n/app_localizations.dart';
import '../widgets/common_widgets.dart';

class InjuryScanPage extends StatefulWidget {
  final List<CameraDescription> cameras;
  const InjuryScanPage({super.key, required this.cameras});

  @override
  State<InjuryScanPage> createState() => _InjuryScanPageState();
}

class _InjuryScanPageState extends State<InjuryScanPage> {
  late CameraController _controller;
  final InjuryClassifier _classifier = InjuryClassifier();
  bool _isProcessing = false;
  bool _hasScanned = false;
  List<Map<String, dynamic>> _predictions = [];
  String _statusMessage = "Align injury within target frame";
  bool _isFlashOn = false;

  @override
  void initState() {
    super.initState();
    _initCamera();
    _initClassifier();
  }

  Future<void> _initClassifier() async {
    await _classifier.loadModel();
    if (!mounted) return;
    if (_classifier.loadError != null) {
      setState(() {
        _statusMessage = "Model error: ${_classifier.loadError}";
      });
    }
  }

  Future<void> _initCamera() async {
    if (widget.cameras.isEmpty) {
      setState(() => _statusMessage = "No cameras detected on this device");
      return;
    }
    _controller = CameraController(
      widget.cameras[0],
      ResolutionPreset.high,
      enableAudio: false,
    );
    try {
      await _controller.initialize();
      if (!mounted) return;
      setState(() {});
    } catch (e) {
      setState(() => _statusMessage = "Camera initialization failed");
    }
  }

  Future<void> _toggleFlash() async {
    try {
      _isFlashOn = !_isFlashOn;
      await _controller.setFlashMode(
        _isFlashOn ? FlashMode.torch : FlashMode.off,
      );
      setState(() {});
    } catch (_) {}
  }

  Future<void> _captureAndAnalyze() async {
    if (_isProcessing) return;
    setState(() {
      _isProcessing = true;
      _predictions = [];
      _statusMessage = "Analyzing injury metrics...";
    });

    try {
      final image = await _controller.takePicture();
      final bytes = await File(image.path).readAsBytes();
      img.Image? decodedImage = img.decodeImage(bytes);

      if (decodedImage != null) {
        // Normalize camera sensor orientation upright
        decodedImage = img.bakeOrientation(decodedImage);

        if (!_classifier.isLoaded) {
          await _classifier.loadModel();
        }

        if (!_classifier.isLoaded) {
          throw Exception(_classifier.loadError ?? "Classifier failed to load");
        }

        // Center-crop to square matching the target reticle
        final cropSize = decodedImage.width < decodedImage.height ? decodedImage.width : decodedImage.height;
        final offsetX = (decodedImage.width - cropSize) ~/ 2;
        final offsetY = (decodedImage.height - cropSize) ~/ 2;
        final cropped = img.copyCrop(
          decodedImage,
          x: offsetX,
          y: offsetY,
          width: cropSize,
          height: cropSize,
        );

        // Resize image to 224x224
        final resized = img.copyResize(cropped, width: 224, height: 224);

        // Build 4D List structure [1][224][224][3]
        var input = List.generate(
          1,
          (batch) => List.generate(
            224,
            (y) => List.generate(
              224,
              (x) {
                final pixel = resized.getPixel(x, y);
                return [pixel.r.toInt(), pixel.g.toInt(), pixel.b.toInt()];
              },
            ),
          ),
        );

        // Pass structured list to classifier
        final topPredictions = _classifier.getTopPredictions(input, count: 3);

        // 8 classes: baseline random is 12.5%. Keep predictions with confidence >= 20%.
        final meaningfulPredictions = topPredictions.where((p) => (p['confidence'] as int) >= 20).toList();

        setState(() {
          _hasScanned = true;
          _predictions = meaningfulPredictions;
          if (meaningfulPredictions.isEmpty) {
            _statusMessage = "No clear injury detected";
          } else {
            _statusMessage = "Analysis complete";
          }
        });
      }
    } catch (e) {
      setState(() {
        _hasScanned = true;
        _statusMessage = "Scan Error: ${e.toString().replaceAll(RegExp(r'\s+'), ' ')}";
      });
    } finally {
      setState(() {
        _isProcessing = false;
      });
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    _classifier.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (widget.cameras.isEmpty) {
      return Scaffold(
        backgroundColor: Colors.black,
        appBar: AppBar(backgroundColor: Colors.transparent, elevation: 0),
        body: Center(
          child: Text(
            "Camera unavailable",
            style: GoogleFonts.spaceGrotesk(color: Colors.white, fontSize: 18),
          ),
        ),
      );
    }
    if (!_controller.value.isInitialized) {
      return const Scaffold(
        backgroundColor: Colors.black,
        body: Center(
          child: CircularProgressIndicator(color: Colors.redAccent),
        ),
      );
    }

    return Scaffold(
      body: Column(
        children: [
          StandardTopBar(
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                _buildCircularButton(
                  icon: Icons.close,
                  color: Colors.black, // Dark icon for light gray bar
                  onTap: () => Navigator.pop(context),
                ),
                Text(
                  AppLocalizations.of(context)!.injuryScan.toUpperCase(),
                  style: GoogleFonts.spaceGrotesk(
                    color: Colors.black, // Dark text for light gray bar
                    fontSize: 14,
                    fontWeight: FontWeight.w900,
                    letterSpacing: 2,
                  ),
                ),
                _buildCircularButton(
                  icon: _isFlashOn ? Icons.flash_on : Icons.flash_off,
                  color: _isFlashOn ? Colors.amber : Colors.black, // Dark icon for light gray bar
                  onTap: _toggleFlash,
                ),
              ],
            ),
          ),
          Expanded(
            child: Stack(
              fit: StackFit.expand,
              children: [
                // Camera Preview
                Center(
                  child: CameraPreview(_controller),
                ),

                // Technical Overlay
                Container(
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      begin: Alignment.topCenter,
                      end: Alignment.bottomCenter,
                      colors: [
                        Colors.black.withValues(alpha: 0.5),
                        Colors.transparent,
                        Colors.transparent,
                        Colors.black.withValues(alpha: 0.8),
                      ],
                      stops: const [0.0, 0.2, 0.6, 1.0],
                    ),
                  ),
                ),

                // Center Scanning Reticle
                Center(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      SizedBox(
                        width: 240,
                        height: 240,
                        child: Stack(
                          children: [
                            ..._buildTargetCorners(),
                            if (_isProcessing)
                              Center(
                                child: Container(
                                  height: 2,
                                  width: 200,
                                  decoration: BoxDecoration(
                                    boxShadow: [
                                      BoxShadow(
                                        color: Colors.redAccent.withValues(alpha: 0.5),
                                        blurRadius: 10,
                                        spreadRadius: 2,
                                      )
                                    ],
                                    color: Colors.redAccent,
                                  ),
                                )
                                    .animate(onPlay: (c) => c.repeat(reverse: true))
                                    .slideY(
                                  begin: -30.0,
                                  end: 30.0,
                                  duration: 800.ms,
                                  curve: Curves.easeInOut,
                                ),
                              ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 20),
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
                        decoration: BoxDecoration(
                          color: Colors.black54,
                          borderRadius: BorderRadius.circular(20),
                          border: Border.all(
                            color: _isProcessing
                                ? Colors.redAccent.withValues(alpha: 0.6)
                                : Colors.white24,
                          ),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            if (_isProcessing) ...[
                              const SizedBox(
                                width: 10,
                                height: 10,
                                child: CircularProgressIndicator(
                                  strokeWidth: 2,
                                  color: Colors.redAccent,
                                ),
                              ),
                              const SizedBox(width: 8),
                            ],
                            Text(
                              _statusMessage.toUpperCase(),
                              style: GoogleFonts.spaceGrotesk(
                                color: Colors.white,
                                fontSize: 10,
                                fontWeight: FontWeight.bold,
                                letterSpacing: 1.2,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),

                // Bottom Results Sheet
                Positioned(
                  bottom: 40,
                  left: 24,
                  right: 24,
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      if (_predictions.isNotEmpty)
                        Padding(
                          padding: const EdgeInsets.only(bottom: 24),
                          child: GlassCard(
                            padding: const EdgeInsets.all(20),
                            borderRadius: BorderRadius.circular(28),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Row(
                                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                                  children: [
                                    Row(
                                      children: [
                                        const Icon(Icons.analytics_outlined, color: Colors.blue, size: 20),
                                        const SizedBox(width: 10),
                                        Text(
                                          AppLocalizations.of(context)!.analysisResults,
                                          style: GoogleFonts.spaceGrotesk(
                                            fontSize: 12,
                                            fontWeight: FontWeight.w900,
                                            letterSpacing: 1.0,
                                          ),
                                        ),
                                      ],
                                    ),
                                    if ((_predictions.first['confidence'] as int) < 40)
                                      Container(
                                        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                                        decoration: BoxDecoration(
                                          color: Colors.amber.withValues(alpha: 0.15),
                                          borderRadius: BorderRadius.circular(6),
                                          border: Border.all(color: Colors.amber.withValues(alpha: 0.3)),
                                        ),
                                        child: Text(
                                          "LOW CONFIDENCE",
                                          style: GoogleFonts.spaceGrotesk(
                                            color: Colors.amber,
                                            fontSize: 9,
                                            fontWeight: FontWeight.bold,
                                          ),
                                        ),
                                      ),
                                  ],
                                ),
                                const SizedBox(height: 16),
                                ...List.generate(_predictions.length, (index) {
                                  final pred = _predictions[index];
                                  final bool isTop = index == 0;
                                  return _buildPredictionRow(
                                    label: pred['label'],
                                    confidence: pred['confidence'],
                                    isMostLikely: isTop,
                                  );
                                }),
                                const SizedBox(height: 12),
                                SizedBox(
                                  width: double.infinity,
                                  child: ElevatedButton.icon(
                                    onPressed: () {
                                      Navigator.pop(context, _predictions.first);
                                    },
                                    icon: const Icon(Icons.chat_bubble_outline_rounded, size: 18),
                                    label: const Text(
                                      "SEND TO CHAT",
                                      style: TextStyle(fontWeight: FontWeight.w900, fontSize: 13, letterSpacing: 1),
                                    ),
                                    style: ElevatedButton.styleFrom(
                                      backgroundColor: Colors.blue.shade700,
                                      foregroundColor: Colors.white,
                                      padding: const EdgeInsets.symmetric(vertical: 12),
                                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
                                      elevation: 0,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ).animate().slideY(begin: 0.2, end: 0).fadeIn()
                      else if (_hasScanned && !_isProcessing)
                        Padding(
                          padding: const EdgeInsets.only(bottom: 24),
                          child: GlassCard(
                            padding: const EdgeInsets.all(20),
                            borderRadius: BorderRadius.circular(28),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Row(
                                  children: [
                                    const Icon(Icons.info_outline, color: Colors.amber, size: 20),
                                    const SizedBox(width: 10),
                                    Text(
                                      "NO CLEAR INJURY IDENTIFIED",
                                      style: GoogleFonts.spaceGrotesk(
                                        fontSize: 12,
                                        fontWeight: FontWeight.w900,
                                        letterSpacing: 1.0,
                                        color: Colors.white,
                                      ),
                                    ),
                                  ],
                                ),
                                const SizedBox(height: 10),
                                Text(
                                  "Position the injury closer within the center square and ensure bright lighting before scanning again.",
                                  style: GoogleFonts.spaceGrotesk(
                                    fontSize: 12,
                                    color: Colors.white70,
                                    height: 1.4,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ).animate().slideY(begin: 0.2, end: 0).fadeIn(),

                      // Capture Trigger
                      GestureDetector(
                        onTap: _isProcessing ? null : _captureAndAnalyze,
                        child: Container(
                          width: 84,
                          height: 84,
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            border: Border.all(color: Colors.white, width: 4),
                          ),
                          padding: const EdgeInsets.all(6),
                          child: Container(
                            decoration: const BoxDecoration(
                              color: Colors.white,
                              shape: BoxShape.circle,
                            ),
                            child: _isProcessing
                                ? const Center(
                              child: SizedBox(
                                width: 24,
                                height: 24,
                                child: CircularProgressIndicator(
                                  strokeWidth: 3,
                                  color: Colors.black,
                                ),
                              ),
                            )
                                : const Icon(Icons.camera_alt, color: Colors.black, size: 32),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildCircularButton({
    required IconData icon,
    required VoidCallback onTap,
    Color color = Colors.white,
  }) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: Colors.black.withValues(alpha: 0.05),
          shape: BoxShape.circle,
          border: Border.all(color: Colors.black.withValues(alpha: 0.05)),
        ),
        child: Icon(icon, color: color, size: 20),
      ),
    );
  }

  Widget _buildPredictionRow({
    required String label,
    required int confidence,
    bool isMostLikely = false,
  }) {
    final cleanLabel = label.replaceAll('_', ' ');
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Text(
                      cleanLabel,
                      style: TextStyle(
                        fontWeight: isMostLikely ? FontWeight.w900 : FontWeight.bold,
                        fontSize: isMostLikely ? 16 : 14,
                        color: isMostLikely ? Colors.white : Colors.white70,
                      ),
                    ),
                    if (isMostLikely) ...[
                      const SizedBox(width: 8),
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                        decoration: BoxDecoration(
                          color: Colors.blue.withValues(alpha: 0.2),
                          borderRadius: BorderRadius.circular(4),
                          border: Border.all(color: Colors.blue.withValues(alpha: 0.3)),
                        ),
                        child: Text(
                          AppLocalizations.of(context)!.mostLikely,
                          style: GoogleFonts.spaceGrotesk(
                            color: Colors.blue,
                            fontSize: 8,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      ),
                    ],
                  ],
                ),
                const SizedBox(height: 4),
                ClipRRect(
                  borderRadius: BorderRadius.circular(2),
                  child: LinearProgressIndicator(
                    value: confidence / 100,
                    backgroundColor: Colors.white10,
                    color: isMostLikely ? Colors.blue : Colors.white38,
                    minHeight: 3,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 16),
          Text(
            "$confidence%",
            style: GoogleFonts.spaceGrotesk(
              fontWeight: FontWeight.bold,
              color: isMostLikely ? Colors.blue : Colors.white38,
              fontSize: 14,
            ),
          ),
        ],
      ),
    );
  }

  // Helper widget to draw technical target corners
  // Helper widget to draw technical target corners
  List<Widget> _buildTargetCorners() {
    const double length = 24.0;
    const double thickness = 3.0;
    const Color color = Colors.white70;

    return [
      // Top-Left
      Positioned(top: 0, left: 0, child: Container(width: length, height: thickness, color: color)),
      Positioned(top: 0, left: 0, child: Container(width: thickness, height: length, color: color)),
      // Top-Right
      Positioned(top: 0, right: 0, child: Container(width: length, height: thickness, color: color)),
      Positioned(top: 0, right: 0, child: Container(width: thickness, height: length, color: color)),
      // Bottom-Left
      Positioned(bottom: 0, left: 0, child: Container(width: length, height: thickness, color: color)),
      Positioned(bottom: 0, left: 0, child: Container(width: thickness, height: length, color: color)),
      // Bottom-Right
      Positioned(bottom: 0, right: 0, child: Container(width: length, height: thickness, color: color)),
      Positioned(bottom: 0, right: 0, child: Container(width: thickness, height: length, color: color)),
    ];
  }
}