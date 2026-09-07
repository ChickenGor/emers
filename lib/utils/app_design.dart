import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:google_fonts/google_fonts.dart';

// --- APP COLORS (Dream Design Inspired) ---

class AppColors {
  // Primary Brand Colors
  static const Color medicalBlue = Color(0xFF2196F3);
  static const Color neonLime = Color(0xFFD8FC00); 
  static const Color accentOrange = Color(0xFFFF5722); 
  
  // AI Brand Colors
  static const Color aiPink = Color(0xFFFBA2B1);
  static const Color aiBubble = Color(0xFFF2F2F2);
  static const Color aiGradientStart = Color(0xFFFBA2B1);
  static const Color aiGradientEnd = Color(0xFFD4C1EC);

  // Profile-Style Highlights (Restored for compatibility)
  static const Color highlightDark = Color(0xFFD7FF00);
  static const Color highlightLight = Color(0xFFC8EA9F);
  
  // Neutral Colors (Light Theme)
  static const Color backgroundLight = Color(0xFFF5F6F7);
  static const Color cardLight = Colors.white;
  static const Color textMainLight = Color(0xFF000000);
  static const Color textSubLight = Color(0xFF7D7D7D);
  
  // Neutral Colors (Dark Theme)
  static const Color backgroundDark = Color(0xFF121212);
  static const Color cardDark = Color(0xFF1E1E1E);
  static const Color textMainDark = Colors.white;
  static const Color textSubDark = Color(0xFFB0B0B0);
  
  // Specialized Colors
  static const Color danger = Color(0xFFF44336);
  static const Color success = Color(0xFF4CAF50);
  static const Color warning = Color(0xFFFF9800);
}

// --- APP STYLES ---

class AppStyles {
  static const double cardRadius = 32.0;
  static const double buttonRadius = 24.0;
  
  static BorderRadius get defaultRadius => BorderRadius.circular(cardRadius);
  
  static List<BoxShadow> get softShadow => [
    BoxShadow(
      color: Colors.black.withValues(alpha: 0.04),
      blurRadius: 20,
      offset: const Offset(0, 10),
    ),
  ];

  static List<BoxShadow> get deepShadow => [
    BoxShadow(
      color: Colors.black.withValues(alpha: 0.1),
      blurRadius: 30,
      offset: const Offset(0, 15),
    ),
  ];

  // Restored for backward compatibility
  static List<BoxShadow> get cardShadowLight => softShadow;
  static List<BoxShadow> get cardShadowDark => deepShadow;
}

// --- APP THEME ENGINE ---

class AppTheme {
  static ThemeData get light => ThemeData(
    useMaterial3: true,
    fontFamily: GoogleFonts.spaceGrotesk().fontFamily,
    brightness: Brightness.light,
    colorSchemeSeed: AppColors.neonLime,
    scaffoldBackgroundColor: AppColors.backgroundLight,
    
    textTheme: GoogleFonts.spaceGroteskTextTheme(ThemeData.light().textTheme).copyWith(
      displayLarge: const TextStyle(fontWeight: FontWeight.w900, color: AppColors.textMainLight),
      headlineMedium: const TextStyle(fontWeight: FontWeight.bold, color: AppColors.textMainLight),
      bodyMedium: const TextStyle(color: AppColors.textMainLight),
    ),
    
    cardTheme: CardThemeData(
      elevation: 0,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(AppStyles.cardRadius),
      ),
      color: AppColors.cardLight,
    ),
    
    appBarTheme: const AppBarTheme(
      backgroundColor: Colors.transparent,
      elevation: 0,
      centerTitle: false,
      systemOverlayStyle: SystemUiOverlayStyle.dark,
    ),
  );

  static ThemeData get dark => ThemeData(
    useMaterial3: true,
    fontFamily: GoogleFonts.spaceGrotesk().fontFamily,
    brightness: Brightness.dark,
    colorSchemeSeed: AppColors.neonLime,
    scaffoldBackgroundColor: AppColors.backgroundDark,
    
    textTheme: GoogleFonts.spaceGroteskTextTheme(ThemeData.dark().textTheme),
    
    cardTheme: CardThemeData(
      elevation: 0,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(AppStyles.cardRadius),
      ),
      color: AppColors.cardDark,
    ),
  );
}
