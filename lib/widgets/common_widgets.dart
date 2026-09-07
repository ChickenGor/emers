import 'dart:ui';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:intl/intl.dart';
import 'package:voice_anim_kit/voice_anim_kit.dart';
import '../utils/app_design.dart';

// --- GLASS CARD ---

class GlassCard extends StatelessWidget {
  final Widget child;
  final double blur;
  final double opacity;
  final BorderRadius? borderRadius;
  final EdgeInsetsGeometry? padding;
  final Color? borderColor;
  final List<BoxShadow>? boxShadow;

  const GlassCard({
    super.key,
    required this.child,
    this.blur = 20,
    this.opacity = 0.7,
    this.borderRadius,
    this.padding,
    this.borderColor,
    this.boxShadow,
  });

  @override
  Widget build(BuildContext context) {
    final bool isDark = Theme.of(context).brightness == Brightness.dark;
    final Color baseColor = isDark ? AppColors.cardDark : AppColors.cardLight;

    return Container(
      decoration: BoxDecoration(
        boxShadow: boxShadow ?? (isDark ? AppStyles.cardShadowDark : AppStyles.cardShadowLight),
      ),
      child: ClipRRect(
        borderRadius: borderRadius ?? AppStyles.defaultRadius,
        child: BackdropFilter(
          filter: ImageFilter.blur(sigmaX: blur, sigmaY: blur),
          child: Container(
            padding: padding ?? const EdgeInsets.all(20),
            decoration: BoxDecoration(
              color: baseColor.withValues(alpha: isDark ? 0.9 : opacity),
              borderRadius: borderRadius ?? AppStyles.defaultRadius,
              border: isDark ? null : Border.all(
                color: borderColor ?? Colors.white70,
                width: 1.5,
              ),
            ),
            child: child,
          ),
        ),
      ),
    );
  }
}

// --- STANDARD TOP BAR ---

class StandardTopBar extends StatelessWidget {
  final Widget child;
  final double radius;
  final Color? backgroundColor;
  
  const StandardTopBar({
    super.key, 
    required this.child, 
    this.radius = 0.0,
    this.backgroundColor,
  });

  @override
  Widget build(BuildContext context) {
    final bool isDark = Theme.of(context).brightness == Brightness.dark;
    // Updated to match AppColors.backgroundLight for consistency
    final Color effectiveBg = backgroundColor ?? (isDark ? AppColors.backgroundDark : AppColors.backgroundLight);
    
    return AnnotatedRegion<SystemUiOverlayStyle>(
      // Since background is light gray/white, status bar icons should be dark
      value: SystemUiOverlayStyle.dark,
      child: Container(
        width: double.infinity,
        decoration: BoxDecoration(
          color: effectiveBg,
          borderRadius: BorderRadius.vertical(bottom: Radius.circular(radius)),
        ),
        child: SafeArea(
          bottom: false,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(24, 0, 24, 12),
            child: child,
          ),
        ),
      ),
    );
  }
}

// --- GLASS INPUT BAR ---

class GlassInputBar extends StatelessWidget {
  final TextEditingController controller;
  final VoidCallback onSend;
  final VoidCallback onVoice;
  final String hintText;
  final bool isListening;

  const GlassInputBar({
    super.key,
    required this.controller,
    required this.onSend,
    required this.onVoice,
    this.hintText = "Describe symptoms or emergency...",
    this.isListening = false,
  });

  @override
  Widget build(BuildContext context) {
    final bool isDark = Theme.of(context).brightness == Brightness.dark;

    return GlassCard(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 8),
      borderRadius: BorderRadius.circular(40),
      opacity: 0.8,
      child: Row(
        children: [
          IconButton(
            onPressed: onVoice,
            icon: Icon(
              isListening ? Icons.mic : Icons.mic_none,
              color: isListening ? Colors.red : (isDark ? Colors.white70 : Colors.black54),
            ),
          ),
          Expanded(
            child: TextField(
              controller: controller,
              style: TextStyle(color: isDark ? Colors.white : Colors.black),
              decoration: InputDecoration(
                hintText: hintText,
                hintStyle: TextStyle(
                  color: isDark ? Colors.white38 : Colors.black38,
                  fontSize: 14,
                ),
                border: InputBorder.none,
                contentPadding: const EdgeInsets.symmetric(horizontal: 12),
              ),
              onSubmitted: (_) => onSend(),
            ),
          ),
          const SizedBox(width: 8),
          GestureDetector(
            onTap: onSend,
            child: Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: isDark ? Colors.white : Colors.black,
                shape: BoxShape.circle,
              ),
              child: Icon(
                Icons.send_rounded,
                color: isDark ? Colors.black : Colors.white,
                size: 20,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

// --- SYSTEM DIAGNOSTICS ITEM ---

class DiagItem extends StatelessWidget {
  final IconData icon;
  final String label;
  final String value;
  const DiagItem({
    super.key,
    required this.icon,
    required this.label,
    required this.value,
  });

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        Icon(icon, size: 18, color: Colors.orange),
        const SizedBox(height: 4),
        Text(label, style: const TextStyle(fontSize: 10, color: Colors.orange)),
        Text(
          value,
          style: const TextStyle(
            fontSize: 12,
            fontWeight: FontWeight.bold,
            color: Colors.orange,
          ),
        ),
      ],
    );
  }
}

// --- QUICK ACTION BUTTON ---

class QuickAction extends StatefulWidget {
  final Widget iconWidget;
  final String label;
  final Color color;
  final VoidCallback onTap;
  final double? height;
  final bool showCircle;
  final bool isGradient;
  final bool showBorder;

  const QuickAction({
    super.key,
    required this.iconWidget,
    required this.label,
    required this.color,
    required this.onTap,
    this.height,
    this.showCircle = true,
    this.isGradient = false,
    this.showBorder = true,
  });

  @override
  State<QuickAction> createState() => _QuickActionState();
}

class _QuickActionState extends State<QuickAction> with SingleTickerProviderStateMixin {
  late AnimationController _controller;
  late Animation<double> _scaleAnimation;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 100),
    );
    _scaleAnimation = Tween<double>(begin: 1.0, end: 0.95).animate(
      CurvedAnimation(parent: _controller, curve: Curves.easeInOut),
    );
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final bool isDark = Theme.of(context).brightness == Brightness.dark;
    
    return GestureDetector(
      onTapDown: (_) => _controller.forward(),
      onTapUp: (_) => _controller.reverse(),
      onTapCancel: () => _controller.reverse(),
      onTap: widget.onTap,
      child: ScaleTransition(
        scale: _scaleAnimation,
        child: Container(
          decoration: widget.isGradient ? BoxDecoration(
            borderRadius: BorderRadius.circular(24),
            gradient: const LinearGradient(
              colors: [Colors.blue, Colors.purple, Colors.red],
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
            ),
          ) : null,
          padding: (widget.isGradient && widget.showBorder)
              ? const EdgeInsets.all(1.5)
              : EdgeInsets.zero,
          child: GlassCard(
            padding: const EdgeInsets.all(16),
            opacity: 0.6,
            borderRadius: BorderRadius.circular(24),
            borderColor: !widget.showBorder
                ? Colors.transparent
                : (widget.isGradient ? Colors.transparent : widget.color.withValues(alpha: 0.3)),
            child: SizedBox(
              height: widget.height,
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  if (widget.showCircle)
                    Container(
                      padding: const EdgeInsets.all(8),
                      decoration: BoxDecoration(
                        color: widget.color.withValues(alpha: 0.1),
                        shape: BoxShape.circle,
                      ),
                      child: SizedBox(
                        width: 24,
                        height: 24,
                        child: widget.iconWidget,
                      ),
                    )
                  else
                    SizedBox(
                      width: 32,
                      height: 32,
                      child: widget.isGradient 
                        ? ShaderMask(
                            shaderCallback: (bounds) => const LinearGradient(
                              colors: [Colors.blue, Colors.purple, Colors.red],
                            ).createShader(bounds),
                            child: widget.iconWidget,
                          )
                        : widget.iconWidget,
                    ),
                  const SizedBox(height: 10),
                  Text(
                    widget.label,
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w900,
                      color: isDark ? Colors.white : Colors.black87,
                      height: 1.1,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

// --- CHAT BUBBLE ---

class ChatBubble extends StatelessWidget {
  final String message;
  final bool isMe;
  final DateTime time;
  final bool isDark;
  final Widget? attachment;

  const ChatBubble({
    super.key,
    required this.message,
    required this.isMe,
    required this.time,
    required this.isDark,
    this.attachment,
  });

  @override
  Widget build(BuildContext context) {
    return Align(
      alignment: isMe ? Alignment.centerRight : Alignment.centerLeft,
      child: Column(
        crossAxisAlignment: isMe ? CrossAxisAlignment.end : CrossAxisAlignment.start,
        children: [
          GlassCard(
            padding: const EdgeInsets.all(16),
            opacity: isMe ? 0.9 : 0.6,
            borderRadius: BorderRadius.only(
              topLeft: const Radius.circular(24),
              topRight: const Radius.circular(24),
              bottomLeft: Radius.circular(isMe ? 24 : 0),
              bottomRight: Radius.circular(isMe ? 0 : 24),
            ),
            borderColor: isMe 
                ? (isDark ? Colors.white24 : Colors.black12)
                : (isDark ? Colors.white12 : Colors.white70),
            child: Container(
              constraints: BoxConstraints(
                maxWidth: MediaQuery.of(context).size.width * 0.7,
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  if (attachment != null) ...[
                    attachment!,
                    const SizedBox(height: 12),
                  ],
                  Text(
                    message,
                    style: TextStyle(
                      color: isDark ? Colors.white : Colors.black,
                      height: 1.5,
                      fontSize: 15,
                      fontWeight: isMe ? FontWeight.w500 : FontWeight.normal,
                    ),
                  ),
                ],
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.only(top: 6, bottom: 16, left: 4, right: 4),
            child: Text(
              DateFormat('hh:mm a').format(time),
              style: const TextStyle(
                fontSize: 10,
                color: Colors.grey,
                fontWeight: FontWeight.bold,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

// --- SOS STATISTIC ITEM ---

class SOSStat extends StatelessWidget {
  final String label;
  final String value;
  const SOSStat({super.key, required this.label, required this.value});

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        Text(
          label,
          style: const TextStyle(
            fontSize: 10,
            color: Colors.grey,
            fontWeight: FontWeight.bold,
          ),
        ),
        Text(
          value,
          style: const TextStyle(fontSize: 14, fontWeight: FontWeight.bold),
        ),
      ],
    );
  }
}

// --- REPORT DETAIL ROW ---

class ReportDetailRow extends StatelessWidget {
  final String label;
  final String value;
  const ReportDetailRow({super.key, required this.label, required this.value});

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label.toUpperCase(),
          style: const TextStyle(
            fontSize: 10,
            fontWeight: FontWeight.bold,
            color: Colors.grey,
            letterSpacing: 1.1,
          ),
        ),
        const SizedBox(height: 2),
        Text(
          value.isEmpty ? "N/A" : value,
          style: const TextStyle(fontSize: 13, fontWeight: FontWeight.bold),
        ),
      ],
    );
  }
}

// --- ACTION PILL ---

class ActionPill extends StatelessWidget {
  final String label;
  final IconData icon;
  final Color color;
  final VoidCallback onTap;

  const ActionPill({
    super.key,
    required this.label,
    required this.icon,
    required this.color,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final bool isDark = Theme.of(context).brightness == Brightness.dark;

    return GestureDetector(
      onTap: onTap,
      child: GlassCard(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
        borderRadius: BorderRadius.circular(30),
        opacity: 0.5,
        borderColor: color.withValues(alpha: 0.2),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 16, color: color),
            const SizedBox(width: 8),
            Text(
              label,
              style: TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.bold,
                color: isDark ? Colors.white : Colors.black87,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

// --- EMERA ORB / VOICE VISUALIZER ---

class EmeraOrb extends StatelessWidget {
  final bool isListening;
  final double amplitude;
  final String style;
  final double size;

  const EmeraOrb({
    super.key, 
    required this.isListening,
    this.amplitude = 0.5,
    this.style = "AI Gaze",
    this.size = 120,
  });

  @override
  Widget build(BuildContext context) {
    final bool isDark = Theme.of(context).brightness == Brightness.dark;
    // Set accent color to adaptive AI Pink for the chatbot
    final Color color = isDark ? AppColors.aiPink : const Color(0xFFD81B60);

    Widget visualizer;
    switch (style) {
      case "Wave":
        visualizer = WaveVisualizer(isRecording: isListening, amplitude: amplitude, color: color);
        break;
      case "Bar":
        visualizer = FittedBox(
          fit: BoxFit.scaleDown,
          child: SizedBox(
            width: 200,
            height: 100,
            child: BarVisualizer(isRecording: isListening, amplitude: amplitude, color: color),
          ),
        );
        break;
      case "Circle":
        visualizer = Transform.scale(
          scale: 0.8,
          child: CircleVisualizer(isRecording: isListening, amplitude: amplitude, color: color),
        );
        break;
      case "Blob":
        visualizer = Transform.scale(
          scale: 0.8,
          child: BlobVisualizer(isRecording: isListening, amplitude: amplitude, color: color),
        );
        break;
      case "Line":
        visualizer = LineVisualizer(isRecording: isListening, amplitude: amplitude, color: color);
        break;
      case "Particle":
        visualizer = ParticleVisualizer(isRecording: isListening, amplitude: amplitude, color: color);
        break;
      case "Ripple":
        visualizer = Transform.scale(
          scale: 0.5,
          child: RippleVisualizer(isRecording: isListening, amplitude: amplitude, color: color),
        );
        break;
      case "AI Gaze":
        visualizer = Transform.scale(
          scale: 0.6, // Reduced scale to prevent clipping of the glow
          child: AIGazeVisualizer(isRecording: isListening, amplitude: amplitude, color: color),
        );
        break;
      default:
        visualizer = BarVisualizer(isRecording: isListening, amplitude: amplitude, color: color);
    }

    return SizedBox(
      key: ValueKey(style),
      height: size,
      width: size, // Constrain width to prevent horizontal bleed
      child: Center(
        child: ClipRect(child: visualizer), // Re-enable ClipRect for horizontal safety
      ),
    );
  }
}

// --- DESIGN SYNCHRONIZATION WIDGETS ---

class MainCard extends StatelessWidget {
  final Widget child;
  final EdgeInsets? padding;
  final EdgeInsets? margin;

  const MainCard({
    super.key,
    required this.child,
    this.padding,
    this.margin,
  });

  @override
  Widget build(BuildContext context) {
    final bool isDark = Theme.of(context).brightness == Brightness.dark;
    return Container(
      width: double.infinity,
      margin: margin,
      decoration: BoxDecoration(
        color: isDark ? const Color(0xFF1E1E1E) : Colors.white,
        borderRadius: BorderRadius.circular(24),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: isDark ? 0.3 : 0.05),
            blurRadius: 10,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Padding(
        padding: padding ?? const EdgeInsets.all(24.0),
        child: child,
      ),
    );
  }
}

class HighlightCard extends StatelessWidget {
  final Widget child;
  final EdgeInsets? padding;
  final EdgeInsets? margin;

  const HighlightCard({
    super.key,
    required this.child,
    this.padding,
    this.margin,
  });

  @override
  Widget build(BuildContext context) {
    final bool isDark = Theme.of(context).brightness == Brightness.dark;
    return Container(
      width: double.infinity,
      margin: margin ?? const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
      padding: padding ?? const EdgeInsets.all(24),
      decoration: BoxDecoration(
        color: isDark ? AppColors.highlightDark : AppColors.highlightLight,
        borderRadius: BorderRadius.circular(20),
      ),
      child: child,
    );
  }
}

class SectionHeader extends StatelessWidget {
  final String title;
  final EdgeInsets? padding;

  const SectionHeader({
    super.key,
    required this.title,
    this.padding,
  });

  @override
  Widget build(BuildContext context) {
    final bool isDark = Theme.of(context).brightness == Brightness.dark;
    return Padding(
      padding: padding ?? const EdgeInsets.only(top: 24, bottom: 12),
      child: Text(
        title.toUpperCase(),
        style: TextStyle(
          fontSize: 12,
          fontWeight: FontWeight.w900,
          color: isDark ? Colors.white60 : Colors.grey,
          letterSpacing: 1.2,
        ),
      ),
    );
  }
}

// --- SPARKLINE PAINTER ---

class SparklinePainter extends CustomPainter {
  final List<double> data;
  final Color color;

  SparklinePainter(this.data, this.color);

  @override
  void paint(Canvas canvas, Size size) {
    if (data.length < 2) return;

    final paint = Paint()
      ..color = color
      ..strokeWidth = 2.5
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round;

    final path = Path();
    final double stepX = size.width / (data.length - 1);
    final double min = data.reduce((a, b) => a < b ? a : b);
    final double max = data.reduce((a, b) => a > b ? a : b);
    final double range = (max - min) == 0 ? 1 : (max - min);

    for (int i = 0; i < data.length; i++) {
      final double x = i * stepX;
      final double y = size.height - ((data[i] - min) / range * size.height);
      if (i == 0) {
        path.moveTo(x, y);
      } else {
        path.lineTo(x, y);
      }
    }

    canvas.drawPath(path, paint);

    // Draw gradient area
    final fillPath = Path.from(path)
      ..lineTo(size.width, size.height)
      ..lineTo(0, size.height)
      ..close();

    final fillPaint = Paint()
      ..shader = LinearGradient(
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
        colors: [color.withValues(alpha: 0.2), color.withValues(alpha: 0.0)],
      ).createShader(Rect.fromLTWH(0, 0, size.width, size.height));

    canvas.drawPath(fillPath, fillPaint);
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => true;
}

class Sparkline extends StatelessWidget {
  final List<double> data;
  final Color color;
  final double height;

  const Sparkline({super.key, required this.data, required this.color, this.height = 40});

  @override
  Widget build(BuildContext context) {
    return CustomPaint(
      size: Size(double.infinity, height),
      painter: SparklinePainter(data, color),
    );
  }
}
