import 'package:firebase_core/firebase_core.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:emers2/main.dart';
import 'package:camera/camera.dart';
import 'package:emers2/firebase_options.dart';

void main() {
  setupFirebaseMocks();

  testWidgets('Emergency App smoke test', (WidgetTester tester) async {
    await Firebase.initializeApp(options: DefaultFirebaseOptions.currentPlatform);
    
    // Mock a list of cameras for testing
    const cameras = <CameraDescription>[];
    
    // Build our app and trigger a frame.
    await tester.pumpWidget(const EmergencyApp(cameras: cameras));

    // Verify that the app starts.
    expect(find.byType(EmergencyApp), findsOneWidget);
    
    // We don't pump the full duration to avoid timer issues in tests
    await tester.pump();
  });
}

void setupFirebaseMocks() {
  TestWidgetsFlutterBinding.ensureInitialized();
}
