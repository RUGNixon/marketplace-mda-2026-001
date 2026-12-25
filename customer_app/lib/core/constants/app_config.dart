import 'package:material_ui/material_ui.dart';
import 'package:flutter_dotenv/flutter_dotenv.dart';

class AppConfig {
  static const String _defaultSupabaseUrl =
      'https://lcmikxifeoqppstfzuvl.supabase.co';
  static const String _defaultSupabaseKey =
      'sb_publishable_YJKbf5_pnBucCYMZjfI6sw_S316xXzK';

  static String? _readEnv(String key) {
    if (!dotenv.isInitialized) return null;
    return dotenv.maybeGet(key);
  }

  static String get supabaseUrl {
    const defined = String.fromEnvironment('SUPABASE_URL');
    if (defined.isNotEmpty) return defined;
    final fromEnv =
        _readEnv('SUPABASE_URL') ?? _readEnv('NEXT_PUBLIC_SUPABASE_URL');
    if (fromEnv != null && fromEnv.isNotEmpty) return fromEnv;
    return _defaultSupabaseUrl;
  }

  static String get supabasePublishableKey {
    const defined = String.fromEnvironment('SUPABASE_PUBLISHABLE_KEY');
    if (defined.isNotEmpty) return defined;
    final fromEnv = _readEnv('SUPABASE_PUBLISHABLE_KEY') ??
        _readEnv('NEXT_PUBLIC_SUPABASE_PUBLISHABLE_KEY');
    if (fromEnv != null && fromEnv.isNotEmpty) return fromEnv;
    return _defaultSupabaseKey;
  }

  /// Optional Express backend base URL (e.g. http://10.0.2.2:5000/api).
  /// When empty, the app communicates directly with the hosted Supabase backend.
  static String get apiBaseUrl {
    const defined = String.fromEnvironment('API_BASE_URL');
    if (defined.isNotEmpty) return defined;
    return _readEnv('API_BASE_URL') ?? '';
  }

  static const String oauthCallbackScheme = 'com.marketplace.customer';
  static const String oauthRedirectUrl = '$oauthCallbackScheme://login-callback';

  static bool get useExpressBackend => apiBaseUrl.trim().isNotEmpty;
}

class AppTheme {
  // Warm culinary food-delivery palette
  static const Color primary = Color(0xFFF26B21); // Vibrant culinary orange
  static const Color primaryDark = Color(0xFFD45512); // Deep burnt orange
  static const Color secondary = Color(0xFFD97706); // Warm honey amber
  static const Color ink = Color(0xFF231811); // Warm dark espresso
  static const Color muted = Color(0xFF786658); // Warm cocoa taupe
  static const Color canvas = Color(0xFFFAF6F0); // Screen background (#FAF6F0)
  static const Color surface = Color(0xFFFFFDFB); // Widget background (#FFFDFB)
  static const Color cream = Color(0xFFF3EBE0); // Light cream accent surface
  static const Color peachTint = Color(0xFFFFEFE5); // Soft warm orange wash
  static const Color border = Color(0xFFE9DED0); // Warm sand hairline border
  static const Color herbGreen = Color(0xFF2E7D32); // Fresh herb accent
  static const Color momoGold = Color(0xFFFFCC00);
  static const Color airtelRed = Color(0xFFE11D48);

  static ThemeData light() {
    final colorScheme = ColorScheme.fromSeed(
      seedColor: primary,
      primary: primary,
      onPrimary: Colors.white,
      secondary: secondary,
      onSecondary: Colors.white,
      surface: surface,
      onSurface: ink,
      brightness: Brightness.light,
    );

    return ThemeData(
      useMaterial3: true,
      colorScheme: colorScheme,
      scaffoldBackgroundColor: canvas,
      canvasColor: canvas,
      dividerColor: border,
      appBarTheme: const AppBarTheme(
        backgroundColor: canvas,
        foregroundColor: ink,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        scrolledUnderElevation: 1,
        centerTitle: false,
        titleTextStyle: TextStyle(
          color: ink,
          fontSize: 19,
          fontWeight: FontWeight.w800,
          letterSpacing: -0.2,
        ),
      ),
      cardTheme: CardThemeData(
        color: surface,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        margin: EdgeInsets.zero,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(16),
          side: const BorderSide(color: border),
        ),
      ),
      dialogTheme: DialogThemeData(
        backgroundColor: surface,
        surfaceTintColor: Colors.transparent,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(22),
          side: const BorderSide(color: border),
        ),
      ),
      bottomSheetTheme: const BottomSheetThemeData(
        backgroundColor: surface,
        surfaceTintColor: Colors.transparent,
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: surface,
        contentPadding:
            const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: const BorderSide(color: border),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: const BorderSide(color: border),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: const BorderSide(color: primary, width: 1.6),
        ),
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          backgroundColor: primary,
          foregroundColor: Colors.white,
          iconColor: Colors.white,
          minimumSize: const Size(0, 48),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(14),
          ),
          textStyle: const TextStyle(
            fontSize: 15,
            fontWeight: FontWeight.w700,
          ),
        ),
      ),
      elevatedButtonTheme: ElevatedButtonThemeData(
        style: ElevatedButton.styleFrom(
          backgroundColor: primary,
          foregroundColor: Colors.white,
          iconColor: Colors.white,
          minimumSize: const Size(0, 48),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(14),
          ),
          textStyle: const TextStyle(
            fontSize: 15,
            fontWeight: FontWeight.w700,
          ),
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          backgroundColor: surface,
          foregroundColor: ink,
          minimumSize: const Size(0, 46),
          side: const BorderSide(color: border),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(14),
          ),
          textStyle: const TextStyle(
            fontSize: 14,
            fontWeight: FontWeight.w700,
          ),
        ),
      ),
      floatingActionButtonTheme: const FloatingActionButtonThemeData(
        backgroundColor: primary,
        foregroundColor: Colors.white,
      ),
      chipTheme: ChipThemeData(
        backgroundColor: surface,
        selectedColor: primary,
        secondarySelectedColor: primary,
        checkmarkColor: Colors.white,
        side: const BorderSide(color: border),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(12),
        ),
        labelStyle: const TextStyle(
          color: ink,
          fontWeight: FontWeight.w600,
        ),
        secondaryLabelStyle: const TextStyle(
          color: Colors.white,
          fontWeight: FontWeight.w700,
        ),
      ),
      navigationBarTheme: NavigationBarThemeData(
        backgroundColor: surface,
        indicatorColor: primary.withValues(alpha: 0.16),
        labelTextStyle: WidgetStateProperty.resolveWith((states) {
          final selected = states.contains(WidgetState.selected);
          return TextStyle(
            fontSize: 12,
            fontWeight: selected ? FontWeight.w800 : FontWeight.w600,
            color: selected ? primaryDark : muted,
          );
        }),
      ),
    );
  }
}
