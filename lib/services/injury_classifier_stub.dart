class InjuryClassifier {
  bool get isLoaded => false;
  String? get loadError => null;

  Future<void> loadModel() async {
    // No-op for platforms that don't support TFLite (like Web currently)
  }

  List<Map<String, dynamic>> getTopPredictions(Object input, {int count = 3}) {
    return [];
  }

  String classify(Object input) {
    return "Scan not available on this platform";
  }

  void dispose() {
    // No-op
  }
}
