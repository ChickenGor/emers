import 'dart:convert';
import 'dart:io';
import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:http/http.dart' as http;
import 'package:package_info_plus/package_info_plus.dart';
import 'package:ota_update/ota_update.dart';
import '../widgets/common_widgets.dart';

class AppUpdateService {
  static const String _githubRepo = 'ChickenGor/EMERS-Emergency_Medical_Response_Suite';
  static const String _releasesApiUrl = 'https://api.github.com/repos/$_githubRepo/releases/latest';

  /// Checks for updates against GitHub Releases.
  /// If [silent] is true, no dialog or snackbar is shown if the app is already up to date.
  static Future<void> checkForUpdates(BuildContext context, {bool silent = false}) async {
    if (!Platform.isAndroid) {
      if (!silent && context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Direct in-app APK updates are only supported on Android.')),
        );
      }
      return;
    }

    try {
      final response = await http.get(
        Uri.parse(_releasesApiUrl),
        headers: {'Accept': 'application/vnd.github.v3+json'},
      );

      if (response.statusCode == 404) {
        // No releases published yet
        if (!silent && context.mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text('You are using the latest version of EMERS.')),
          );
        }
        return;
      }

      if (response.statusCode != 200) {
        if (!silent && context.mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text('Could not check for updates (HTTP ${response.statusCode}).')),
          );
        }
        return;
      }

      final data = jsonDecode(response.body) as Map<String, dynamic>;
      final String rawTag = data['tag_name'] ?? '';
      final String remoteVersion = rawTag.replaceAll(RegExp(r'^v'), '').trim();
      final String releaseNotes = data['body'] ?? 'Performance improvements and bug fixes.';
      final List assets = data['assets'] ?? [];

      // Find the APK download URL from release assets
      String? apkDownloadUrl;
      for (final asset in assets) {
        final name = (asset['name'] as String?)?.toLowerCase() ?? '';
        if (name.endsWith('.apk')) {
          apkDownloadUrl = asset['browser_download_url'] as String?;
          break;
        }
      }

      final packageInfo = await PackageInfo.fromPlatform();
      final String currentVersion = packageInfo.version.trim();

      final bool hasUpdate = _isNewerVersion(remoteVersion, currentVersion);

      if (hasUpdate && apkDownloadUrl != null && context.mounted) {
        _showUpdateDialog(
          context: context,
          newVersion: rawTag.isNotEmpty ? rawTag : 'v$remoteVersion',
          currentVersion: 'v$currentVersion',
          releaseNotes: releaseNotes,
          apkUrl: apkDownloadUrl,
        );
      } else if (!silent && context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            backgroundColor: Colors.green.shade700,
            content: Text('EMERS is up to date ($currentVersion)!'),
          ),
        );
      }
    } catch (e) {
      debugPrint('AppUpdateService error: $e');
      if (!silent && context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Update check failed: $e')),
        );
      }
    }
  }

  /// Compares two semver strings (e.g., "1.0.1" vs "1.0.0").
  static bool _isNewerVersion(String remote, String current) {
    if (remote.isEmpty) return false;
    final rParts = remote.split('.').map((e) => int.tryParse(e) ?? 0).toList();
    final cParts = current.split('.').map((e) => int.tryParse(e) ?? 0).toList();

    for (int i = 0; i < 3; i++) {
      final r = i < rParts.length ? rParts[i] : 0;
      final c = i < cParts.length ? cParts[i] : 0;
      if (r > c) return true;
      if (r < c) return false;
    }
    return false;
  }

  static void _showUpdateDialog({
    required BuildContext context,
    required String newVersion,
    required String currentVersion,
    required String releaseNotes,
    required String apkUrl,
  }) {
    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (dialogCtx) {
        int downloadProgress = 0;
        bool isDownloading = false;
        String statusText = 'Ready to update';

        return StatefulBuilder(
          builder: (context, setModalState) {
            return Dialog(
              backgroundColor: Colors.transparent,
              insetPadding: const EdgeInsets.symmetric(horizontal: 24, vertical: 24),
              child: GlassCard(
                padding: const EdgeInsets.all(24),
                borderRadius: BorderRadius.circular(28),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    // Header
                    Row(
                      children: [
                        Container(
                          padding: const EdgeInsets.all(10),
                          decoration: BoxDecoration(
                            color: Colors.cyan.withValues(alpha: 0.15),
                            shape: BoxShape.circle,
                          ),
                          child: const Icon(
                            Icons.system_update_rounded,
                            color: Colors.cyanAccent,
                            size: 24,
                          ),
                        ),
                        const SizedBox(width: 14),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                'UPDATE AVAILABLE',
                                style: GoogleFonts.spaceGrotesk(
                                  fontWeight: FontWeight.w900,
                                  fontSize: 14,
                                  letterSpacing: 1.2,
                                  color: Colors.white,
                                ),
                              ),
                              const SizedBox(height: 2),
                              Text(
                                '$currentVersion → $newVersion',
                                style: GoogleFonts.spaceGrotesk(
                                  fontSize: 12,
                                  color: Colors.white70,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),

                    const SizedBox(height: 18),

                    // Changelog box
                    Text(
                      'WHAT\'S NEW:',
                      style: GoogleFonts.spaceGrotesk(
                        fontSize: 11,
                        fontWeight: FontWeight.bold,
                        letterSpacing: 1.0,
                        color: Colors.cyanAccent,
                      ),
                    ),
                    const SizedBox(height: 8),
                    Container(
                      constraints: const BoxConstraints(maxHeight: 140),
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        color: Colors.black26,
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(color: Colors.white12),
                      ),
                      child: SingleChildScrollView(
                        child: Text(
                          releaseNotes.trim(),
                          style: GoogleFonts.spaceGrotesk(
                            fontSize: 12,
                            color: Colors.white70,
                            height: 1.4,
                          ),
                        ),
                      ),
                    ),

                    const SizedBox(height: 20),

                    // Download progress if active
                    if (isDownloading) ...[
                      ClipRRect(
                        borderRadius: BorderRadius.circular(4),
                        child: LinearProgressIndicator(
                          value: downloadProgress > 0 ? downloadProgress / 100 : null,
                          backgroundColor: Colors.white12,
                          color: Colors.cyanAccent,
                          minHeight: 6,
                        ),
                      ),
                      const SizedBox(height: 10),
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Text(
                            statusText,
                            style: GoogleFonts.spaceGrotesk(fontSize: 11, color: Colors.white60),
                          ),
                          Text(
                            '$downloadProgress%',
                            style: GoogleFonts.spaceGrotesk(
                              fontSize: 12,
                              fontWeight: FontWeight.bold,
                              color: Colors.cyanAccent,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 12),
                    ],

                    // Action buttons
                    Row(
                      children: [
                        if (!isDownloading) ...[
                          Expanded(
                            child: OutlinedButton(
                              onPressed: () => Navigator.pop(dialogCtx),
                              style: OutlinedButton.styleFrom(
                                foregroundColor: Colors.white70,
                                side: const BorderSide(color: Colors.white24),
                                padding: const EdgeInsets.symmetric(vertical: 12),
                                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                              ),
                              child: Text(
                                'LATER',
                                style: GoogleFonts.spaceGrotesk(fontWeight: FontWeight.bold, letterSpacing: 1),
                              ),
                            ),
                          ),
                          const SizedBox(width: 12),
                        ],
                        Expanded(
                          flex: isDownloading ? 1 : 2,
                          child: ElevatedButton.icon(
                            onPressed: isDownloading
                                ? null
                                : () {
                                    setModalState(() {
                                      isDownloading = true;
                                      statusText = 'Downloading update...';
                                    });

                                    try {
                                      OtaUpdate()
                                          .execute(apkUrl, destinationFilename: 'EMERS_Update.apk')
                                          .listen(
                                        (OtaEvent event) {
                                          if (event.status == OtaStatus.DOWNLOADING) {
                                            setModalState(() {
                                              downloadProgress = int.tryParse(event.value ?? '0') ?? 0;
                                              statusText = 'Downloading update ($downloadProgress%)...';
                                            });
                                          } else if (event.status == OtaStatus.INSTALLING) {
                                            setModalState(() {
                                              statusText = 'Opening installer...';
                                            });
                                            if (dialogCtx.mounted) {
                                              Navigator.pop(dialogCtx);
                                            }
                                          } else if (event.status == OtaStatus.PERMISSION_NOT_GRANTED_ERROR) {
                                            setModalState(() {
                                              isDownloading = false;
                                              statusText = 'Permission required to install APK.';
                                            });
                                          } else if (event.status == OtaStatus.INTERNAL_ERROR) {
                                            setModalState(() {
                                              isDownloading = false;
                                              statusText = 'Download error. Please check network.';
                                            });
                                          }
                                        },
                                        onError: (err) {
                                          setModalState(() {
                                            isDownloading = false;
                                            statusText = 'Update error: $err';
                                          });
                                        },
                                      );
                                    } catch (err) {
                                      setModalState(() {
                                        isDownloading = false;
                                        statusText = 'Could not launch update: $err';
                                      });
                                    }
                                  },
                            icon: isDownloading
                                ? const SizedBox(
                                    width: 14,
                                    height: 14,
                                    child: CircularProgressIndicator(strokeWidth: 2, color: Colors.black),
                                  )
                                : const Icon(Icons.download_rounded, size: 18),
                            label: Text(
                              isDownloading ? 'DOWNLOADING...' : 'UPDATE NOW',
                              style: GoogleFonts.spaceGrotesk(
                                fontWeight: FontWeight.w900,
                                fontSize: 12,
                                letterSpacing: 1.0,
                              ),
                            ),
                            style: ElevatedButton.styleFrom(
                              backgroundColor: Colors.cyanAccent,
                              foregroundColor: Colors.black,
                              disabledBackgroundColor: Colors.cyanAccent.withValues(alpha: 0.5),
                              disabledForegroundColor: Colors.black54,
                              padding: const EdgeInsets.symmetric(vertical: 12),
                              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                              elevation: 0,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            );
          },
        );
      },
    );
  }
}
