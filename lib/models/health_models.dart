import 'package:flutter/material.dart';

enum WearableConnectionState { disconnected, scanning, connected }

enum HealthPermissionState { undetermined, granted, denied, restricted }

enum HealthDataState { loading, available, empty, permissionRequired, error }

class HealthSourceInfo {
  final String name;
  final String? package;
  final DateTime? lastSynced;
  final Color color;
  final IconData icon;
  final bool isVerified;

  HealthSourceInfo({
    required this.name,
    this.package,
    this.lastSynced,
    this.color = Colors.grey,
    this.icon = Icons.sensors_rounded,
    this.isVerified = false,
  });

  factory HealthSourceInfo.unknown() => HealthSourceInfo(name: 'Unknown Source');
}

class HealthMetricsData {
  final int? heartRate;
  final int? steps;
  final double? bloodOxygen;
  final double? bodyTemperature;
  final double? bloodPressureSystolic;
  final double? bloodPressureDiastolic;
  final DateTime? readingTime;
  final HealthSourceInfo source;

  HealthMetricsData({
    this.heartRate,
    this.steps,
    this.bloodOxygen,
    this.bodyTemperature,
    this.bloodPressureSystolic,
    this.bloodPressureDiastolic,
    this.readingTime,
    required this.source,
  });
}
