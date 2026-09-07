import 'dart:async';
import 'package:flutter/material.dart';
import 'package:health/health.dart';
import 'package:flutter_blue_plus/flutter_blue_plus.dart';
import 'package:permission_handler/permission_handler.dart';
import '../models/health_models.dart';
import 'firestore_service.dart';

class HealthService {
  final Health _health = Health();
  
  static final List<HealthDataType> types = [
    HealthDataType.HEART_RATE,
    HealthDataType.STEPS,
    HealthDataType.BLOOD_OXYGEN,
    HealthDataType.BLOOD_PRESSURE_SYSTOLIC,
    HealthDataType.BLOOD_PRESSURE_DIASTOLIC,
    HealthDataType.BODY_TEMPERATURE,
  ];

  static final List<HealthDataAccess> permissions = [
    HealthDataAccess.READ,
    HealthDataAccess.READ,
    HealthDataAccess.READ,
    HealthDataAccess.READ,
    HealthDataAccess.READ,
    HealthDataAccess.READ,
  ];

  Future<HealthPermissionState> checkPermissions() async {
    try {
      bool? hasPermissions = await _health.hasPermissions(types, permissions: permissions);
      if (hasPermissions == true) return HealthPermissionState.granted;
      return HealthPermissionState.undetermined;
    } catch (e) {
      debugPrint("HealthService: Error checking permissions: $e");
      return HealthPermissionState.undetermined;
    }
  }

  Future<bool> requestPermissions() async {
    try {
      return await _health.requestAuthorization(types, permissions: permissions);
    } catch (e) {
      debugPrint("HealthService: Error requesting permissions: $e");
      return false;
    }
  }

  Future<HealthMetricsData?> fetchLatestMetrics() async {
    try {
      final now = DateTime.now();
      final startOfDay = DateTime(now.year, now.month, now.day);
      final searchStart = now.subtract(const Duration(days: 30));

      // Get steps specifically via aggregate for better accuracy
      int? steps = await _health.getTotalStepsInInterval(startOfDay, now);

      // Fetch recent data points
      List<HealthDataPoint> data = await _health.getHealthDataFromTypes(
        types: types,
        startTime: searchStart,
        endTime: now,
      );

      if (data.isEmpty && (steps == null || steps == 0)) {
        return null;
      }

      // Sort to get the absolute latest reading across all types
      data.sort((a, b) => b.dateTo.compareTo(a.dateTo));

      int? hr;
      DateTime? hrTime;
      double? spo2;
      double? bpSystolic;
      double? bpDiastolic;
      double? temp;
      String? sourcePackage;
      String? sourceName;

      for (var p in data) {
        if (p.type == HealthDataType.HEART_RATE && hr == null) {
          if (p.value is NumericHealthValue) {
            hr = (p.value as NumericHealthValue).numericValue.toInt();
            hrTime = p.dateTo;
            sourcePackage = p.sourceId;
            sourceName = p.sourceName;
          }
        } else if (p.type == HealthDataType.BLOOD_OXYGEN && spo2 == null) {
          if (p.value is NumericHealthValue) {
            double val = (p.value as NumericHealthValue).numericValue.toDouble();
            spo2 = val < 1.0 ? val * 100 : val;
          }
        } else if (p.type == HealthDataType.BLOOD_PRESSURE_SYSTOLIC && bpSystolic == null) {
          if (p.value is NumericHealthValue) {
            bpSystolic = (p.value as NumericHealthValue).numericValue.toDouble();
          }
        } else if (p.type == HealthDataType.BLOOD_PRESSURE_DIASTOLIC && bpDiastolic == null) {
          if (p.value is NumericHealthValue) {
            bpDiastolic = (p.value as NumericHealthValue).numericValue.toDouble();
          }
        } else if (p.type == HealthDataType.BODY_TEMPERATURE && temp == null) {
          if (p.value is NumericHealthValue) {
            temp = (p.value as NumericHealthValue).numericValue.toDouble();
          }
        }
      }

      final sourceInfo = _identifySource(sourcePackage, sourceName, hrTime);

      return HealthMetricsData(
        heartRate: hr,
        steps: steps,
        bloodOxygen: spo2,
        bodyTemperature: temp,
        bloodPressureSystolic: bpSystolic,
        bloodPressureDiastolic: bpDiastolic,
        readingTime: hrTime,
        source: sourceInfo,
      );
    } catch (e) {
      debugPrint("HealthService: Error fetching health data: $e");
      rethrow;
    }
  }

  HealthSourceInfo _identifySource(String? package, String? name, DateTime? timestamp) {
    final pkg = package?.toLowerCase() ?? '';
    final srcName = name?.toLowerCase() ?? '';

    if (pkg.contains('samsung') || pkg.contains('shealth') || srcName.contains('samsung')) {
      return HealthSourceInfo(
        name: 'Samsung Health',
        package: 'com.sec.android.app.shealth',
        lastSynced: timestamp,
        color: Colors.blue,
        icon: Icons.verified_user_rounded,
        isVerified: true,
      );
    } else if (pkg.contains('com.mi.health') || pkg.contains('xiaomi') || srcName.contains('mi fitness')) {
      return HealthSourceInfo(
        name: 'Mi Fitness',
        package: 'com.mi.health',
        lastSynced: timestamp,
        color: Colors.teal,
        icon: Icons.directions_run_rounded,
      );
    } else if (pkg.contains('google.android.apps.fitness') || srcName.contains('google fit')) {
      return HealthSourceInfo(
        name: 'Google Fit',
        package: 'com.google.android.apps.fitness',
        lastSynced: timestamp,
        color: Colors.orange,
        icon: Icons.fitbit_rounded,
      );
    }

    return HealthSourceInfo(
      name: name ?? 'Other Provider',
      package: package,
      lastSynced: timestamp,
    );
  }

  Future<List<Map<String, dynamic>>> fetchHeartRateHistory() async {
    final FirestoreService firestore = FirestoreService();
    return await firestore.getHealthHistory();
  }

  Future<void> saveSnapshot(HealthMetricsData metrics) async {
    final FirestoreService firestore = FirestoreService();
    await firestore.saveHealthSnapshot({
      'heartRate': metrics.heartRate,
      'steps': metrics.steps,
      'bloodOxygen': metrics.bloodOxygen,
      'bodyTemperature': metrics.bodyTemperature,
      'bloodPressureSystolic': metrics.bloodPressureSystolic,
      'bloodPressureDiastolic': metrics.bloodPressureDiastolic,
      'deviceName': metrics.source.name,
    });
  }

  Future<BluetoothDevice?> findConnectedWearable() async {
    try {
      if (!await Permission.bluetoothConnect.isGranted) {
        await Permission.bluetoothConnect.request();
      }

      List<BluetoothDevice> connected = await FlutterBluePlus.systemDevices([]);
      List<BluetoothDevice> bonded = await FlutterBluePlus.bondedDevices;
      List<BluetoothDevice> all = [...connected, ...bonded];

      for (var d in all) {
        final name = (d.platformName.isNotEmpty ? d.platformName : d.advName).toLowerCase();
        if (name.contains("watch") || name.contains("band") || name.contains("galaxy") || name.contains("pixel")) {
          return d;
        }
      }
    } catch (e) {
      debugPrint("HealthService: Error scanning for wearables: $e");
    }
    return null;
  }
}
