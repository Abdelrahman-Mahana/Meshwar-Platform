import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:provider/provider.dart';

import 'core/config/app_environment.dart';
import 'core/constants/app_colors.dart';
import 'core/localization/app_strings.dart';
import 'core/theme/app_theme.dart';
import 'data/services/mashwar_error_reporter.dart';
import 'main.dart'
    show
        ServiceUnavailableScreen,
        configureMashwarErrorHandlers,
        initializeMashwarStartup;
import 'screens/admin/admin_login_screen.dart';
import 'screens/admin/admin_shell.dart';
import 'state/admin_provider.dart';
import 'state/settings_provider.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  configureMashwarErrorHandlers(entrypoint: 'admin');

  final startupError = await initializeMashwarStartup();
  final adminProvider = AdminProvider();
  if (startupError == null && Firebase.apps.isNotEmpty) {
    await adminProvider.restoreStaffSession();
  }

  runApp(
    MashwarAdminWebApp(
      adminProvider: adminProvider,
      initialStartupError: startupError,
      onRetryStartup: initializeMashwarStartup,
    ),
  );
}

class MashwarAdminWebApp extends StatefulWidget {
  final AdminProvider? adminProvider;
  final SettingsProvider? settingsProvider;
  final String? initialStartupError;
  final Future<String?> Function()? onRetryStartup;

  const MashwarAdminWebApp({
    super.key,
    this.adminProvider,
    this.settingsProvider,
    this.initialStartupError,
    this.onRetryStartup,
  });

  @override
  State<MashwarAdminWebApp> createState() => _MashwarAdminWebAppState();
}

class _MashwarAdminWebAppState extends State<MashwarAdminWebApp> {
  AdminProvider? _ownedAdminProvider;
  String? _startupError;
  bool _isRetrying = false;

  AdminProvider get _effectiveAdmin =>
      widget.adminProvider ?? _ownedAdminProvider!;

  @override
  void initState() {
    super.initState();
    _startupError = widget.initialStartupError;
    if (widget.adminProvider == null) {
      _ownedAdminProvider = AdminProvider();
      if (_startupError == null &&
          AppEnvironment.isFirebaseRuntimeActive &&
          Firebase.apps.isNotEmpty) {
        Future.microtask(() async {
          if (mounted) {
            await _ownedAdminProvider!.restoreStaffSession();
          }
        });
      }
    }
  }

  @override
  void dispose() {
    _ownedAdminProvider?.dispose();
    super.dispose();
  }

  Future<void> _handleRetryStartup() async {
    if (_isRetrying) return;
    setState(() => _isRetrying = true);
    try {
      final retryFn = widget.onRetryStartup ?? initializeMashwarStartup;
      final error = await retryFn();
      if (error == null && Firebase.apps.isNotEmpty) {
        await _effectiveAdmin.restoreStaffSession();
      }
      if (mounted) {
        setState(() {
          _startupError = error;
          _isRetrying = false;
        });
      }
    } catch (e, stack) {
      MashwarErrorReporter.recordError(
        e,
        stackTrace: stack,
        entrypoint: 'admin',
        source: 'admin_startup_retry',
        context: 'MashwarAdminWebApp._handleRetryStartup',
      );
      if (mounted) {
        setState(() {
          _startupError = e.toString();
          _isRetrying = false;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return MultiProvider(
      providers: [
        if (widget.settingsProvider != null)
          ChangeNotifierProvider<SettingsProvider>.value(
            value: widget.settingsProvider!,
          )
        else
          ChangeNotifierProvider(create: (_) => SettingsProvider()),
        ChangeNotifierProvider<AdminProvider>.value(value: _effectiveAdmin),
      ],
      child: Consumer2<SettingsProvider, AdminProvider>(
        builder: (context, settings, admin, _) {
          final isDark = admin.isDarkMode;
          final baseTheme = AppTheme.lightTheme;
          final baseDarkTheme = ThemeData.dark(useMaterial3: true);

          final Widget homeWidget;
          if (_startupError != null) {
            homeWidget = ServiceUnavailableScreen(
              errorDetails: _startupError!,
              isRetrying: _isRetrying,
              onRetry: _handleRetryStartup,
            );
          } else {
            homeWidget =
                admin.isLoggedIn ? const AdminShell() : const AdminLoginScreen();
          }

          return MaterialApp(
            title: settings.isArabic
                ? 'مشوار السعودية · قيادة العمليات'
                : 'MASHWAR KSA · Operations Command',
            debugShowCheckedModeBanner: false,
            themeMode: isDark ? ThemeMode.dark : ThemeMode.light,
            theme: baseTheme.copyWith(
              scaffoldBackgroundColor: const Color(0xFFF4F7FB),
              appBarTheme: const AppBarTheme(
                backgroundColor: Color(0xFF0A2240),
                elevation: 0,
                centerTitle: false,
                iconTheme: IconThemeData(color: Colors.white),
              ),
              chipTheme: ChipThemeData(
                backgroundColor: Colors.white,
                selectedColor: const Color(0xFF0A2240),
                secondarySelectedColor: const Color(0xFF0A2240),
                disabledColor: const Color(0xFFE2E8F0),
                checkmarkColor: const Color(0xFFF5A524),
                side: const BorderSide(color: Color(0xFFCBD5E1), width: 1.0),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(10),
                ),
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                labelStyle: WidgetStateTextStyle.resolveWith((states) {
                  final selected = states.contains(WidgetState.selected);
                  return TextStyle(
                    color: selected ? Colors.white : const Color(0xFF0A2240),
                    fontSize: 12.5,
                    fontWeight: FontWeight.w700,
                    fontFamily: 'Cairo',
                  );
                }),
                secondaryLabelStyle: const TextStyle(
                  color: Colors.white,
                  fontSize: 12.5,
                  fontWeight: FontWeight.w700,
                  fontFamily: 'Cairo',
                ),
              ),
              tabBarTheme: const TabBarThemeData(
                labelColor: Color(0xFF0A2240),
                unselectedLabelColor: Color(0xFF64748B),
                indicatorColor: Color(0xFF0A2240),
                labelStyle: TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w800,
                  fontFamily: 'Cairo',
                ),
                unselectedLabelStyle: TextStyle(
                  fontSize: 12.5,
                  fontWeight: FontWeight.w600,
                  fontFamily: 'Cairo',
                ),
              ),
              cardTheme: CardThemeData(
                color: Colors.white,
                elevation: 0,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(16),
                  side: const BorderSide(color: Color(0xFFDCE4EE), width: 1.0),
                ),
              ),
            ),
            darkTheme: baseDarkTheme.copyWith(
              textTheme: GoogleFonts.cairoTextTheme(baseDarkTheme.textTheme),
              primaryTextTheme:
                  GoogleFonts.cairoTextTheme(baseDarkTheme.primaryTextTheme),
              scaffoldBackgroundColor: const Color(0xFF0A1422),
              colorScheme: const ColorScheme.dark(
                primary: AppColors.gold,
                secondary: Color(0xFF2DD4BF),
                surface: Color(0xFF102033),
                error: Color(0xFFF87171),
              ),
              appBarTheme: const AppBarTheme(
                backgroundColor: Color(0xFF091320),
                elevation: 0,
                centerTitle: false,
                iconTheme: IconThemeData(color: Colors.white),
              ),
              chipTheme: ChipThemeData(
                backgroundColor: const Color(0xFF162B42),
                selectedColor: const Color(0xFFF5A524),
                secondarySelectedColor: const Color(0xFFF5A524),
                disabledColor: const Color(0xFF1E293B),
                checkmarkColor: const Color(0xFF0A2240),
                side: const BorderSide(color: Color(0xFF2B4666), width: 1.0),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(10),
                ),
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                labelStyle: WidgetStateTextStyle.resolveWith((states) {
                  final selected = states.contains(WidgetState.selected);
                  return TextStyle(
                    color: selected ? const Color(0xFF0A2240) : const Color(0xFFF1F5F9),
                    fontSize: 12.5,
                    fontWeight: FontWeight.w700,
                    fontFamily: 'Cairo',
                  );
                }),
                secondaryLabelStyle: const TextStyle(
                  color: Color(0xFF0A2240),
                  fontSize: 12.5,
                  fontWeight: FontWeight.w700,
                  fontFamily: 'Cairo',
                ),
              ),
              tabBarTheme: const TabBarThemeData(
                labelColor: Color(0xFFF5A524),
                unselectedLabelColor: Color(0xFF94A3B8),
                indicatorColor: Color(0xFFF5A524),
                labelStyle: TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w800,
                  fontFamily: 'Cairo',
                ),
                unselectedLabelStyle: TextStyle(
                  fontSize: 12.5,
                  fontWeight: FontWeight.w600,
                  fontFamily: 'Cairo',
                ),
              ),
              cardTheme: CardThemeData(
                color: const Color(0xFF102033),
                elevation: 0,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(16),
                  side: const BorderSide(color: Color(0xFF24405F), width: 1.0),
                ),
              ),
            ),
            locale: settings.locale,
            supportedLocales: AppLocalizations.supportedLocales,
            localizationsDelegates: const [
              AppLocalizations.delegate,
              GlobalMaterialLocalizations.delegate,
              GlobalWidgetsLocalizations.delegate,
              GlobalCupertinoLocalizations.delegate,
            ],
            routes: {
              '/admin': (_) => const AdminShell(),
              '/admin-login': (_) => const AdminLoginScreen(),
            },
            home: homeWidget,
          );
        },
      ),
    );
  }
}
