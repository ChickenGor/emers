import 'dart:io';
import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart';
import '../utils/app_design.dart';
import '../utils/map_style.dart';

// --- DASHBOARD HEADER ---

class DashboardHeader extends StatelessWidget {
  final String name;
  final String? photoUrl;
  final VoidCallback onProfileTap;
  final VoidCallback? onNotificationTap;
  final bool hasUnread;

  const DashboardHeader({
    super.key,
    required this.name,
    this.photoUrl,
    required this.onProfileTap,
    this.onNotificationTap,
    this.hasUnread = true,
  });

  ImageProvider? _getAvatarImage(String? url) {
    if (url == null || url.isEmpty) return null;
    if (url.startsWith('http')) return NetworkImage(url);
    final file = File(url);
    if (file.existsSync()) return FileImage(file);
    return null;
  }

  @override
  Widget build(BuildContext context) {
    final bool isDark = Theme.of(context).brightness == Brightness.dark;
    final ImageProvider? avatarProvider = _getAvatarImage(photoUrl);

    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: isDark ? SystemUiOverlayStyle.light : SystemUiOverlayStyle.dark,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(20, 10, 20, 14),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.center,
          children: [
            // 1. User Avatar on the Left
            GestureDetector(
              onTap: onProfileTap,
              child: Container(
                padding: const EdgeInsets.all(2),
                decoration: BoxDecoration(
                  color: isDark ? Colors.white12 : Colors.white,
                  shape: BoxShape.circle,
                  boxShadow: [
                    BoxShadow(
                      color: Colors.black.withValues(alpha: 0.06),
                      blurRadius: 10,
                      offset: const Offset(0, 4),
                    ),
                  ],
                ),
                child: CircleAvatar(
                  radius: 25,
                  backgroundColor: isDark ? Colors.grey[800] : Colors.grey[200],
                  backgroundImage: avatarProvider,
                  child: avatarProvider == null
                      ? Icon(
                          Icons.person,
                          color: isDark ? Colors.white70 : Colors.black87,
                          size: 26,
                        )
                      : null,
                ),
              ),
            ),
            const SizedBox(width: 14),

            // 2. Greeting & Subtitle
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    "Hello, $name",
                    style: TextStyle(
                      fontSize: 18,
                      fontWeight: FontWeight.w900,
                      color: isDark ? Colors.white : const Color(0xFF181A1F),
                      letterSpacing: -0.3,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    "Emergency help, when you need it.",
                    style: TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w500,
                      color: isDark ? Colors.white60 : const Color(0xFF8E929B),
                    ),
                  ),
                ],
              ),
            ),

            // 3. Notification Button with Red Dot Badge on the Right
            GestureDetector(
              onTap: onNotificationTap ??
                  () {
                    ScaffoldMessenger.of(context).showSnackBar(
                      const SnackBar(
                        content: Text("No new emergency alerts at this time."),
                        duration: Duration(seconds: 2),
                      ),
                    );
                  },
              child: Container(
                width: 44,
                height: 44,
                decoration: BoxDecoration(
                  color: isDark ? const Color(0xFF222428) : Colors.white,
                  shape: BoxShape.circle,
                  boxShadow: [
                    BoxShadow(
                      color: Colors.black.withValues(alpha: isDark ? 0.2 : 0.05),
                      blurRadius: 10,
                      offset: const Offset(0, 4),
                    ),
                  ],
                  border: Border.all(
                    color: isDark
                        ? Colors.white10
                        : Colors.black.withValues(alpha: 0.04),
                    width: 1,
                  ),
                ),
                child: Stack(
                  alignment: Alignment.center,
                  children: [
                    Icon(
                      Icons.notifications_none_rounded,
                      color: isDark ? Colors.white : Colors.black87,
                      size: 22,
                    ),
                    if (hasUnread)
                      Positioned(
                        top: 10,
                        right: 11,
                        child: Container(
                          width: 8,
                          height: 8,
                          decoration: BoxDecoration(
                            color: const Color(0xFFFF3B30),
                            shape: BoxShape.circle,
                            border: Border.all(
                              color: isDark
                                  ? const Color(0xFF222428)
                                  : Colors.white,
                              width: 1.5,
                            ),
                          ),
                        ),
                      ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

// --- EMERGENCY SOS HERO (HOLD TO SEND SOS) ---

class EmergencySOSHero extends StatefulWidget {
  final VoidCallback onTrigger;
  final Function(bool)? onHoldingChanged;

  const EmergencySOSHero({
    super.key,
    required this.onTrigger,
    this.onHoldingChanged,
  });

  @override
  State<EmergencySOSHero> createState() => _EmergencySOSHeroState();
}

class _EmergencySOSHeroState extends State<EmergencySOSHero>
    with SingleTickerProviderStateMixin {
  late AnimationController _controller;
  bool _isHolding = false;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(seconds: 2),
    )
      ..addListener(() {
        if (mounted) setState(() {});
      })
      ..addStatusListener((status) {
        if (status == AnimationStatus.completed) {
          _isHolding = false;
          widget.onHoldingChanged?.call(false);
          HapticFeedback.heavyImpact();
          widget.onTrigger();
          _controller.reset();
        }
      });
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _onTapDown(TapDownDetails details) {
    setState(() => _isHolding = true);
    widget.onHoldingChanged?.call(true);
    _controller.forward();
    HapticFeedback.mediumImpact();
  }

  void _onTapUp(TapUpDetails details) {
    setState(() => _isHolding = false);
    widget.onHoldingChanged?.call(false);
    if (_controller.status != AnimationStatus.completed) {
      _controller.reset();
    }
  }

  void _onTapCancel() {
    setState(() => _isHolding = false);
    widget.onHoldingChanged?.call(false);
    _controller.reset();
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      margin: const EdgeInsets.symmetric(horizontal: 20),
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [
            Color(0xFFFF3B30),
            Color(0xFFFF483D),
          ],
        ),
        borderRadius: BorderRadius.circular(28),
        boxShadow: [
          BoxShadow(
            color: const Color(0xFFFF3B30).withValues(alpha: 0.38),
            blurRadius: 22,
            spreadRadius: 0,
            offset: const Offset(0, 10),
          ),
        ],
      ),
      child: Material(
        color: Colors.transparent,
        child: GestureDetector(
          onTapDown: _onTapDown,
          onTapUp: _onTapUp,
          onTapCancel: _onTapCancel,
          behavior: HitTestBehavior.opaque,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 22),
            child: Row(
              children: [
                // 1. Text Info
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        "EMERGENCY SOS",
                        style: TextStyle(
                          color: Colors.white.withValues(alpha: 0.9),
                          fontWeight: FontWeight.w800,
                          fontSize: 12,
                          letterSpacing: 1.0,
                        ),
                      ),
                      const SizedBox(height: 6),
                      const Text(
                        "HOLD TO SEND SOS",
                        style: TextStyle(
                          color: Colors.white,
                          fontWeight: FontWeight.w900,
                          fontSize: 21,
                          letterSpacing: -0.3,
                          height: 1.15,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 16),

                // 2. Target / Bullseye Interactive Trigger Button
                AnimatedScale(
                  scale: _isHolding ? 1.06 : 1.0,
                  duration: const Duration(milliseconds: 150),
                  child: SizedBox(
                    width: 76,
                    height: 76,
                    child: Stack(
                      alignment: Alignment.center,
                      children: [
                        // Outer translucent circle
                        Container(
                          width: 76,
                          height: 76,
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            color: Colors.white.withValues(alpha: 0.22),
                          ),
                        ),

                        // Animated hold progress ring
                        if (_isHolding)
                          CustomPaint(
                            size: const Size(76, 76),
                            painter: _ArcProgressPainter(
                              progress: _controller.value,
                              color: Colors.white,
                              strokeWidth: 4.0,
                            ),
                          ),

                        // Inner solid white circle
                        Container(
                          width: 44,
                          height: 44,
                          decoration: const BoxDecoration(
                            shape: BoxShape.circle,
                            color: Colors.white,
                            boxShadow: [
                              BoxShadow(
                                color: Colors.black12,
                                blurRadius: 6,
                                offset: Offset(0, 2),
                              ),
                            ],
                          ),
                          child: Center(
                            // Red bullseye dot
                            child: Container(
                              width: 10,
                              height: 10,
                              decoration: const BoxDecoration(
                                shape: BoxShape.circle,
                                color: Color(0xFFFF3B30),
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

// Progress arc painter for the SOS hold button
class _ArcProgressPainter extends CustomPainter {
  final double progress;
  final Color color;
  final double strokeWidth;

  _ArcProgressPainter({
    required this.progress,
    required this.color,
    required this.strokeWidth,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final Paint paint = Paint()
      ..color = color
      ..strokeWidth = strokeWidth
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round;

    final double radius = (size.width - strokeWidth) / 2;
    final Offset center = Offset(size.width / 2, size.height / 2);
    const double startAngle = -math.pi / 2;
    final double sweepAngle = 2 * math.pi * progress;

    canvas.drawArc(
      Rect.fromCircle(center: center, radius: radius),
      startAngle,
      sweepAngle,
      false,
      paint,
    );
  }

  @override
  bool shouldRepaint(covariant _ArcProgressPainter oldDelegate) =>
      oldDelegate.progress != progress;
}

// --- PULSE ICON (ECG WAVEFORM SHAPE) ---

class PulseIcon extends StatelessWidget {
  final Color color;
  final double size;
  final double strokeWidth;

  const PulseIcon({
    super.key,
    required this.color,
    this.size = 24,
    this.strokeWidth = 2.5,
  });

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: size,
      height: size,
      child: CustomPaint(
        painter: _PulsePainter(color: color, strokeWidth: strokeWidth),
      ),
    );
  }
}

class _PulsePainter extends CustomPainter {
  final Color color;
  final double strokeWidth;

  _PulsePainter({required this.color, required this.strokeWidth});

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = color
      ..strokeWidth = strokeWidth
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;

    final path = Path();
    final w = size.width;
    final h = size.height;
    final midY = h * 0.52;

    path.moveTo(w * 0.12, midY);
    path.lineTo(w * 0.35, midY);
    path.lineTo(w * 0.35, midY - h * 0.35);
    path.lineTo(w * 0.50, midY - h * 0.35);
    path.lineTo(w * 0.50, midY + h * 0.32);
    path.lineTo(w * 0.65, midY + h * 0.32);
    path.lineTo(w * 0.65, midY);
    path.lineTo(w * 0.88, midY);

    canvas.drawPath(path, paint);
  }

  @override
  bool shouldRepaint(covariant _PulsePainter oldDelegate) =>
      oldDelegate.color != color || oldDelegate.strokeWidth != strokeWidth;
}

// --- QUICK ACTION ITEM (SQUIRCLE ACTION) ---

class QuickActionItem extends StatelessWidget {
  final Widget icon;
  final String label;
  final VoidCallback onTap;
  final bool isAi;

  const QuickActionItem({
    super.key,
    required this.icon,
    required this.label,
    required this.onTap,
    this.isAi = false,
  });

  @override
  Widget build(BuildContext context) {
    final bool isDark = Theme.of(context).brightness == Brightness.dark;

    return GestureDetector(
      onTap: () {
        HapticFeedback.lightImpact();
        onTap();
      },
      behavior: HitTestBehavior.opaque,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 72,
            height: 72,
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(22),
              gradient: isAi
                  ? const LinearGradient(
                      begin: Alignment.topLeft,
                      end: Alignment.bottomRight,
                      colors: [
                        Color(0xFFFFA085),
                        Color(0xFFFF6259),
                      ],
                    )
                  : null,
              color: isAi
                  ? null
                  : (isDark ? const Color(0xFF1E2024) : const Color(0xFFF7F9FC)),
              boxShadow: isAi
                  ? [
                      BoxShadow(
                        color: const Color(0xFFFF6259).withValues(alpha: 0.35),
                        blurRadius: 14,
                        offset: const Offset(0, 5),
                      ),
                    ]
                  : [
                      BoxShadow(
                        color: Colors.black.withValues(alpha: isDark ? 0.2 : 0.04),
                        blurRadius: 10,
                        offset: const Offset(0, 4),
                      ),
                    ],
              border: isAi
                  ? null
                  : Border.all(
                      color: isDark
                          ? Colors.white10
                          : Colors.black.withValues(alpha: 0.03),
                      width: 1,
                    ),
            ),
            child: Center(child: icon),
          ),
          const SizedBox(height: 8),
          SizedBox(
            width: 78,
            child: Text(
              label,
              textAlign: TextAlign.center,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w700,
                color: isDark ? Colors.white70 : const Color(0xFF1E2022),
                letterSpacing: -0.2,
                height: 1.15,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

// QuickCircleAction alias maintained for backwards compatibility
class QuickCircleAction extends StatelessWidget {
  final IconData icon;
  final String label;
  final VoidCallback onTap;
  final bool isSelected;
  final bool isAi;

  const QuickCircleAction({
    super.key,
    required this.icon,
    required this.label,
    required this.onTap,
    this.isSelected = false,
    this.isAi = false,
  });

  @override
  Widget build(BuildContext context) {
    return QuickActionItem(
      icon: Icon(
        icon,
        color: isAi ? Colors.white : Colors.black87,
        size: 26,
      ),
      label: label,
      onTap: onTap,
      isAi: isAi,
    );
  }
}

// --- LOCATION OFF NOTIFICATION BANNER ---

class LocationOffBanner extends StatelessWidget {
  final VoidCallback onEnable;

  const LocationOffBanner({
    super.key,
    required this.onEnable,
  });

  @override
  Widget build(BuildContext context) {
    final bool isDark = Theme.of(context).brightness == Brightness.dark;

    return Container(
      margin: const EdgeInsets.fromLTRB(20, 0, 20, 14),
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
      decoration: BoxDecoration(
        color: isDark ? const Color(0xFF2E1C12) : const Color(0xFFFFF7ED),
        borderRadius: BorderRadius.circular(18),
        border: Border.all(
          color: const Color(0xFFFF9500).withValues(alpha: 0.5),
          width: 1.2,
        ),
        boxShadow: [
          BoxShadow(
            color: const Color(0xFFFF9500).withValues(alpha: 0.12),
            blurRadius: 10,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Row(
        children: [
          Container(
            padding: const EdgeInsets.all(8),
            decoration: BoxDecoration(
              color: const Color(0xFFFF9500).withValues(alpha: 0.15),
              shape: BoxShape.circle,
            ),
            child: const Icon(
              Icons.location_off_rounded,
              color: Color(0xFFFF9500),
              size: 20,
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  "Location is turned off",
                  style: TextStyle(
                    fontWeight: FontWeight.w800,
                    fontSize: 13,
                    color: isDark ? Colors.white : const Color(0xFF431407),
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  "Turn on location to view real map & send accurate SOS.",
                  style: TextStyle(
                    fontSize: 11,
                    color: isDark ? Colors.white70 : const Color(0xFF7C2D12),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 8),
          ElevatedButton(
            onPressed: () {
              HapticFeedback.mediumImpact();
              onEnable();
            },
            style: ElevatedButton.styleFrom(
              backgroundColor: const Color(0xFFFF9500),
              foregroundColor: Colors.white,
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(12),
              ),
              elevation: 0,
            ),
            child: const Text(
              "Turn On",
              style: TextStyle(fontWeight: FontWeight.w800, fontSize: 12),
            ),
          ),
        ],
      ),
    );
  }
}

// --- HOME LOCATION CARD (REAL GOOGLE MAP PREVIEW) ---

class HomeLocationCard extends StatefulWidget {
  final String locality;
  final String status;
  final double? lat;
  final double? lng;
  final String? lastUpdate;
  final bool isLocationOff;
  final bool isRefreshing;
  final VoidCallback onViewMap;
  final VoidCallback onShare;
  final VoidCallback? onRefresh;
  final VoidCallback? onEnableLocation;

  const HomeLocationCard({
    super.key,
    required this.locality,
    required this.status,
    this.lat,
    this.lng,
    this.lastUpdate,
    this.isLocationOff = false,
    this.isRefreshing = false,
    required this.onViewMap,
    required this.onShare,
    this.onRefresh,
    this.onEnableLocation,
  });

  @override
  State<HomeLocationCard> createState() => _HomeLocationCardState();
}

class _HomeLocationCardState extends State<HomeLocationCard> {
  GoogleMapController? _mapController;

  @override
  void didUpdateWidget(covariant HomeLocationCard oldWidget) {
    super.didUpdateWidget(oldWidget);
    if ((oldWidget.lat != widget.lat || oldWidget.lng != widget.lng) &&
        widget.lat != null &&
        widget.lng != null) {
      _mapController?.animateCamera(
        CameraUpdate.newLatLng(
          LatLng(widget.lat!, widget.lng!),
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {

    final String displayAddress = widget.isLocationOff
        ? "Location services are turned off. Tap above to enable GPS."
        : (widget.locality.isNotEmpty
            ? widget.locality
            : "Pangsapuri Sutera, Taman Bandar Baru,\n31900 Kampar, Perak, Malaysia");

    final double displayLat = widget.lat ?? 4.3299;
    final double displayLng = widget.lng ?? 101.1457;

    return Container(
      width: double.infinity,
      height: 220,
      margin: const EdgeInsets.symmetric(horizontal: 20),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(28),
        border: Border.all(
          color: Colors.white.withValues(alpha: 0.12),
          width: 1,
        ),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.25),
            blurRadius: 18,
            offset: const Offset(0, 8),
          ),
        ],
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(28),
        child: Stack(
          fit: StackFit.expand,
          children: [
            // 1. Live Embedded GoogleMap
            GoogleMap(
              key: const ValueKey('home_dashboard_embedded_google_map'),
              initialCameraPosition: CameraPosition(
                target: LatLng(displayLat, displayLng),
                zoom: 16.5,
              ),
              onMapCreated: (controller) => _mapController = controller,
              myLocationEnabled: !widget.isLocationOff,
              myLocationButtonEnabled: false,
              zoomControlsEnabled: false,
              mapToolbarEnabled: false,
              compassEnabled: false,
              rotateGesturesEnabled: false,
              scrollGesturesEnabled: false,
              zoomGesturesEnabled: false,
              tiltGesturesEnabled: false,
              style: uberEmergencyDarkStyle,
              onTap: (_) => widget.onViewMap(),
            ),

            // 2. Gradient overlay at the bottom for crisp text readability
            Positioned(
              left: 0,
              right: 0,
              bottom: 0,
              height: 140,
              child: IgnorePointer(
                child: Container(
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      begin: Alignment.topCenter,
                      end: Alignment.bottomCenter,
                      colors: [
                        Colors.transparent,
                        const Color(0xFF161F1A).withValues(alpha: 0.70),
                        const Color(0xFF161F1A).withValues(alpha: 0.96),
                      ],
                    ),
                  ),
                ),
              ),
            ),

            // 3. Small Box Badge: Refresh / Last Update (Top Left)
            Positioned(
              top: 14,
              left: 16,
              child: GestureDetector(
                onTap: () {
                  HapticFeedback.lightImpact();
                  widget.onRefresh?.call();
                },
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                  decoration: BoxDecoration(
                    color: const Color(0xFF1B231D).withValues(alpha: 0.94),
                    borderRadius: BorderRadius.circular(20),
                    boxShadow: [
                      BoxShadow(
                        color: Colors.black.withValues(alpha: 0.35),
                        blurRadius: 8,
                        offset: const Offset(0, 2),
                      ),
                    ],
                    border: Border.all(
                      color: widget.isLocationOff
                          ? const Color(0xFFFF9500).withValues(alpha: 0.6)
                          : const Color(0xFF30D158).withValues(alpha: 0.4),
                      width: 1,
                    ),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Container(
                        width: 7,
                        height: 7,
                        decoration: BoxDecoration(
                          color: widget.isLocationOff
                              ? const Color(0xFFFF9500)
                              : const Color(0xFF30D158),
                          shape: BoxShape.circle,
                        ),
                      ),
                      const SizedBox(width: 6),
                      Text(
                        widget.isLocationOff
                            ? "Location off"
                            : (widget.isRefreshing
                                ? "Updating..."
                                : (widget.lastUpdate != null
                                    ? "Last update ${widget.lastUpdate}"
                                    : "Locating...")),
                        style: const TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.w700,
                          color: Colors.white,
                        ),
                      ),
                      if (widget.isRefreshing) ...[
                        const SizedBox(width: 5),
                        const SizedBox(
                          width: 9,
                          height: 9,
                          child: CircularProgressIndicator(
                            strokeWidth: 1.5,
                            color: Colors.white70,
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
              ),
            ),

            // 4. Address & Coordinates Overlay (Bottom Left)
            Positioned(
              left: 20,
              bottom: 18,
              right: 80,
              child: GestureDetector(
                onTap: widget.onViewMap,
                behavior: HitTestBehavior.opaque,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      widget.isLocationOff
                          ? "LOCATION TURNED OFF"
                          : "MY CURRENT LOCATION",
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w900,
                        color: widget.isLocationOff
                            ? const Color(0xFFFF9500)
                            : const Color(0xFF81C784),
                        letterSpacing: 0.6,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      displayAddress,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w800,
                        height: 1.25,
                        color: Colors.white,
                      ),
                    ),
                    const SizedBox(height: 6),
                    Row(
                      children: [
                        Transform.rotate(
                          angle: -0.6,
                          child: Icon(
                            Icons.navigation,
                            size: 13,
                            color: widget.isLocationOff
                                ? const Color(0xFFFF9500)
                                : const Color(0xFF81C784),
                          ),
                        ),
                        const SizedBox(width: 4),
                        Text(
                          "Lat: ${displayLat.toStringAsFixed(4)}, Lng: ${displayLng.toStringAsFixed(4)}",
                          style: TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w700,
                            color: widget.isLocationOff
                                ? const Color(0xFFFF9500)
                                : const Color(0xFF81C784),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ),

            // 5. Floating Share Button (Bottom Right)
            Positioned(
              right: 18,
              bottom: 18,
              child: GestureDetector(
                onTap: () {
                  HapticFeedback.lightImpact();
                  widget.onShare();
                },
                child: Container(
                  width: 50,
                  height: 50,
                  decoration: BoxDecoration(
                    color: const Color(0xFF222824),
                    borderRadius: BorderRadius.circular(16),
                    boxShadow: [
                      BoxShadow(
                        color: Colors.black.withValues(alpha: 0.3),
                        blurRadius: 10,
                        offset: const Offset(0, 4),
                      ),
                    ],
                    border: Border.all(
                      color: Colors.white10,
                      width: 1,
                    ),
                  ),
                  child: const Icon(
                    Icons.file_upload_outlined,
                    color: Colors.white,
                    size: 24,
                  ),
                ),
              ),
            ),

            // 6. Circular Chevron (<) Navigation Button (Right Edge)
            Positioned(
              right: -10,
              top: 75,
              child: GestureDetector(
                onTap: () {
                  HapticFeedback.lightImpact();
                  widget.onViewMap();
                },
                child: Container(
                  width: 42,
                  height: 42,
                  decoration: BoxDecoration(
                    color: const Color(0xFF222824),
                    shape: BoxShape.circle,
                    boxShadow: [
                      BoxShadow(
                        color: Colors.black.withValues(alpha: 0.3),
                        blurRadius: 8,
                        offset: const Offset(0, 2),
                      ),
                    ],
                  ),
                  child: const Center(
                    child: Padding(
                      padding: EdgeInsets.only(right: 8),
                      child: Icon(
                        Icons.chevron_left_rounded,
                        color: Colors.white70,
                        size: 24,
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

// --- HOME FLOATING NAV BAR (4 PILL TABS) ---

class HomeFloatingNavBar extends StatelessWidget {
  final int selectedIndex;
  final Function(int) onTabSelected;
  final bool? isDark;

  const HomeFloatingNavBar({
    super.key,
    required this.selectedIndex,
    required this.onTabSelected,
    this.isDark,
  });

  @override
  Widget build(BuildContext context) {
    final bool effectiveDark = isDark ?? (Theme.of(context).brightness == Brightness.dark);

    return SafeArea(
      bottom: true,
      child: Container(
        height: 68,
        margin: const EdgeInsets.fromLTRB(20, 0, 20, 16),
        decoration: BoxDecoration(
          color: effectiveDark ? const Color(0xFF131417) : Colors.white,
          borderRadius: BorderRadius.circular(34),
          border: Border.all(
            color: effectiveDark 
                ? Colors.white.withValues(alpha: 0.08) 
                : Colors.black.withValues(alpha: 0.08),
            width: 1,
          ),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withValues(alpha: effectiveDark ? 0.35 : 0.08),
              blurRadius: 20,
              offset: const Offset(0, 6),
            ),
          ],
        ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.spaceEvenly,
          children: [
            _buildNavItem(
              index: 0,
              icon: const Icon(Icons.home_rounded, size: 24),
              label: "Home",
              isDark: effectiveDark,
            ),
            _buildNavItem(
              index: 1,
              icon: PulseIcon(
                color: selectedIndex == 1
                    ? (effectiveDark ? Colors.white : Colors.black)
                    : (effectiveDark ? const Color(0xFF7E828B) : const Color(0xFF8E8E93)),
                size: 22,
                strokeWidth: 2.2,
              ),
              label: "AED",
              isDark: effectiveDark,
            ),
            _buildNavItem(
              index: 2,
              icon: const Icon(Icons.article_outlined, size: 22),
              label: "Analyzer",
              isDark: effectiveDark,
            ),
            _buildNavItem(
              index: 3,
              icon: const Icon(Icons.person_rounded, size: 24),
              label: "Profile",
              isDark: effectiveDark,
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildNavItem({
    required int index,
    required Widget icon,
    required String label,
    required bool isDark,
  }) {
    final bool isSelected = selectedIndex == index;
    final Color itemColor = isSelected 
        ? (isDark ? Colors.white : Colors.black) 
        : (isDark ? const Color(0xFF7E828B) : const Color(0xFF8E8E93));

    return Expanded(
      child: GestureDetector(
        onTap: () {
          HapticFeedback.selectionClick();
          onTabSelected(index);
        },
        behavior: HitTestBehavior.opaque,
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            IconTheme(
              data: IconThemeData(color: itemColor, size: 22),
              child: icon,
            ),
            const SizedBox(height: 4),
            Text(
              label,
              style: TextStyle(
                fontSize: 11,
                fontWeight: isSelected ? FontWeight.w800 : FontWeight.w600,
                color: itemColor,
                letterSpacing: -0.2,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

// --- HOME HEALTH MONITORING CARD ---

class HomeHealthMonitoringCard extends StatelessWidget {
  final String deviceName;
  final bool isConnected;
  final int? batteryLevel;
  final int? heartRate;
  final String latestReading;
  final VoidCallback onTap;

  const HomeHealthMonitoringCard({
    super.key,
    required this.deviceName,
    required this.isConnected,
    this.batteryLevel,
    this.heartRate,
    required this.latestReading,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final bool isDark = Theme.of(context).brightness == Brightness.dark;

    return Container(
      width: double.infinity,
      margin: const EdgeInsets.symmetric(horizontal: 24),
      padding: const EdgeInsets.all(24),
      decoration: BoxDecoration(
        color: isDark ? const Color(0xFF1D2633) : const Color(0xFFD3E6F3), // soft baby blue
        borderRadius: BorderRadius.circular(28),
        border: Border.all(color: isDark ? Colors.white10 : Colors.black.withValues(alpha: 0.03)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            "HEALTH MONITORING",
            style: TextStyle(
              fontSize: 11, 
              fontWeight: FontWeight.w900, 
              color: isDark ? Colors.white60 : const Color(0xFF1565C0), 
              letterSpacing: 1.2
            ),
          ),
          const SizedBox(height: 20),
          Row(
            children: [
              const Icon(Icons.watch_rounded, color: AppColors.medicalBlue, size: 22),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      deviceName,
                      style: TextStyle(
                        fontWeight: FontWeight.w900, 
                        fontSize: 16,
                        color: isDark ? Colors.white : Colors.black87,
                      ),
                    ),
                    Row(
                      children: [
                        Text(
                          isConnected ? "🟢 Connected" : "🔴 Disconnected",
                          style: TextStyle(
                            color: isConnected ? Colors.green : Colors.red,
                            fontSize: 11,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                        if (batteryLevel != null) ...[
                          const Text(" · ", style: TextStyle(color: Colors.grey)),
                          Icon(Icons.battery_4_bar_rounded, size: 12, color: Colors.grey[600]),
                          Text(
                            " $batteryLevel%",
                            style: const TextStyle(color: Colors.grey, fontSize: 11, fontWeight: FontWeight.bold),
                          ),
                        ],
                      ],
                    ),
                  ],
                ),
              ),
            ],
          ),
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 16),
            child: Divider(height: 1, color: isDark ? Colors.white10 : Colors.black12),
          ),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    heartRate != null ? "$heartRate BPM" : "-- BPM",
                    style: TextStyle(
                      fontSize: 24, 
                      fontWeight: FontWeight.w900,
                      color: isDark ? Colors.white : Colors.black87,
                    ),
                  ),
                  Text(
                    latestReading,
                    style: TextStyle(
                      color: isDark ? Colors.white60 : Colors.grey[600], 
                      fontSize: 11, 
                      fontWeight: FontWeight.bold
                    ),
                  ),
                ],
              ),
              TextButton(
                onPressed: onTap,
                child: Row(
                  children: [
                    Text(
                      "View Health", 
                      style: TextStyle(
                        color: isDark ? Colors.blue.shade300 : const Color(0xFF1565C0), 
                        fontWeight: FontWeight.w900
                      )
                    ),
                    const SizedBox(width: 4),
                    Icon(
                      Icons.arrow_forward_rounded, 
                      size: 16, 
                      color: isDark ? Colors.blue.shade300 : const Color(0xFF1565C0)
                    ),
                  ],
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
