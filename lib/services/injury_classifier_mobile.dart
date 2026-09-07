import 'package:tflite_flutter/tflite_flutter.dart';
import 'package:flutter/services.dart';
import 'package:flutter/foundation.dart';

class InjuryClassifier {
  Interpreter? _interpreter;
  List<String> _labels = [];
  bool _isLoaded = false;
  String? _loadError;

  bool get isLoaded => _isLoaded;
  String? get loadError => _loadError;

  Future<void> loadModel() async {
    if (_isLoaded && _interpreter != null) return;
    try {
      _loadError = null;
      // Load model interpreter
      _interpreter = await Interpreter.fromAsset('assets/Models/injury_model.tflite');

      // Load labels
      final labelsData = await rootBundle.loadString('assets/Models/labels.txt');
      _labels = labelsData.split('\n').map((e) => e.trim()).where((e) => e.isNotEmpty).toList();

      _isLoaded = true;
      debugPrint("InjuryClassifier: loaded model successfully with ${_labels.length} classes.");
    } catch (e) {
      _loadError = e.toString();
      _isLoaded = false;
      debugPrint("Failed to load model or labels: $e");
    }
  }

  List<Map<String, dynamic>> getTopPredictions(Object input, {int count = 3}) {
    if (!_isLoaded || _interpreter == null) return [];

    // Output tensor shape: [1, 8]
    var output = List.filled(1 * _labels.length, 0.0).reshape([1, _labels.length]);

    // Run inference
    _interpreter!.run(input, output);

    List<double> probabilities = List<double>.from(output[0]);
    List<Map<String, dynamic>> results = [];

    for (int i = 0; i < probabilities.length; i++) {
      results.add({
        'label': _labels[i],
        'confidence': (probabilities[i] * 100).toInt(),
      });
    }

    // Sort by confidence descending
    results.sort((a, b) => b['confidence'].compareTo(a['confidence']));

    // Return top N
    return results.take(count).toList();
  }

  String classify(Object input) {
    final top = getTopPredictions(input, count: 1);
    if (top.isEmpty) return "Model not loaded";
    return "${top[0]['label']} (${top[0]['confidence']}%)";
  }

  void dispose() {
    _interpreter?.close();
    _interpreter = null;
    _isLoaded = false;
  }
}