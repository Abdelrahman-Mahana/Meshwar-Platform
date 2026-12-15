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
                ? 'رفيقك السعودية · قيادة العمليات'
                : 'RAFEEQAK KSA · Operations Command',
            debugShowCheckedModeBanner: false,
            themeMode: isDark ? ThemeMode.dark : ThemeMode.light,
            theme: baseTheme.copyWith(
              scaffoldBackgroundColor: const Color(0xFFF4F6FA),
              appBarTheme: const AppBarTheme(
                backgroundColor: AppColors.navy,
                elevation: 0,
                centerTitle: false,
                iconTheme: IconThemeData(color: Colors.white),
              ),
              cardTheme: CardThemeData(
                color: Colors.white,
                elevation: 0,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(14),
                  side: const BorderSide(color: Color(0xFFE2E8F0), width: 1.0),
                ),
              ),
              chipTheme: ChipThemeData(
                color: WidgetStateProperty.resolveWith<Color?>((states) {
                  if (states.contains(WidgetState.selected)) {
                    return const Color(0xFF0A2240);
                  }
                  return const Color(0xFFFFFFFF);
                }),
                backgroundColor: const Color(0xFFFFFFFF),
                selectedColor: const Color(0xFF0A2240),
                secondarySelectedColor: const Color(0xFF0A2240),
                disabledColor: const Color(0xFFE2E8F0),
                checkmarkColor: const Color(0xFFF5A524),
                showCheckmark: true,
                labelStyle: WidgetStateTextStyle.resolveWith((states) {
                  final selected = states.contains(WidgetState.selected);
                  return GoogleFonts.cairo(
                    color: selected
                        ? const Color(0xFFFFFFFF)
                        : const Color(0xFF0A2240),
                    fontWeight: selected ? FontWeight.w700 : FontWeight.w600,
                    fontSize: 13,
                  );
                }),
                secondaryLabelStyle: GoogleFonts.cairo(
                  color: const Color(0xFFFFFFFF),
                  fontWeight: FontWeight.w700,
                  fontSize: 13,
                ),
                side: WidgetStateBorderSide.resolveWith((states) {
                  if (states.contains(WidgetState.selected)) {
                    return const BorderSide(
                      color: Color(0xFF0A2240),
                      width: 1.2,
                    );
                  }
                  return const BorderSide(
                    color: Color(0xFFCBD5E1),
                    width: 1.0,
                  );
                }),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(10),
                ),
                padding:
                    const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
              ),
              tabBarTheme: TabBarThemeData(
                labelColor: const Color(0xFF0A2240),
                unselectedLabelColor: const Color(0xFF475569),
                indicatorColor: const Color(0xFF0A2240),
                dividerColor: const Color(0xFFE2E8F0),
                labelStyle: GoogleFonts.cairo(
                  fontWeight: FontWeight.w700,
                  fontSize: 13.5,
                ),
                unselectedLabelStyle: GoogleFonts.cairo(
                  fontWeight: FontWeight.w600,
                  fontSize: 13.5,
                ),
              ),
              elevatedButtonTheme: ElevatedButtonThemeData(
                style: ElevatedButton.styleFrom(
                  backgroundColor: const Color(0xFF0A2240),
                  foregroundColor: const Color(0xFFFFFFFF),
                  disabledBackgroundColor: const Color(0xFFCBD5E1),
                  disabledForegroundColor: const Color(0xFF475569),
                  elevation: 0,
                  textStyle: GoogleFonts.cairo(
                    fontWeight: FontWeight.w700,
                    fontSize: 13.5,
                  ),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(10),
                  ),
                ),
              ),
              filledButtonTheme: FilledButtonThemeData(
                style: FilledButton.styleFrom(
                  backgroundColor: const Color(0xFF0A2240),
                  foregroundColor: const Color(0xFFFFFFFF),
                  disabledBackgroundColor: const Color(0xFFCBD5E1),
                  disabledForegroundColor: const Color(0xFF475569),
                  textStyle: GoogleFonts.cairo(
                    fontWeight: FontWeight.w700,
                    fontSize: 13.5,
                  ),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(10),
                  ),
                ),
              ),
              outlinedButtonTheme: OutlinedButtonThemeData(
                style: OutlinedButton.styleFrom(
                  foregroundColor: const Color(0xFF0A2240),
                  disabledForegroundColor: const Color(0xFF64748B),
                  side: const BorderSide(
                    color: Color(0xFFCBD5E1),
                    width: 1.2,
                  ),
                  textStyle: GoogleFonts.cairo(
                    fontWeight: FontWeight.w700,
                    fontSize: 13.5,
                  ),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(10),
                  ),
                ),
              ),
              inputDecorationTheme: InputDecorationTheme(
                filled: true,
                fillColor: const Color(0xFFFFFFFF),
                labelStyle: GoogleFonts.cairo(
                  color: const Color(0xFF334155),
                  fontWeight: FontWeight.w600,
                  fontSize: 13.5,
                ),
                hintStyle: GoogleFonts.cairo(
                  color: const Color(0xFF64748B),
                  fontSize: 13,
                ),
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(10),
                  borderSide: const BorderSide(color: Color(0xFFCBD5E1)),
                ),
                enabledBorder: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(10),
                  borderSide: const BorderSide(color: Color(0xFFCBD5E1)),
                ),
                focusedBorder: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(10),
                  borderSide: const BorderSide(
                    color: Color(0xFF0A2240),
                    width: 1.6,
                  ),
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
                onPrimary: Color(0xFF0A2240),
                secondary: Color(0xFF2DD4BF),
                onSecondary: Color(0xFF0A1422),
                surface: Color(0xFF102033),
                onSurface: Color(0xFFF8FAFC),
                error: Color(0xFFF87171),
                onError: Color(0xFF0A1422),
              ),
              appBarTheme: const AppBarTheme(
                backgroundColor: Color(0xFF091320),
                elevation: 0,
                centerTitle: false,
                iconTheme: IconThemeData(color: Colors.white),
              ),
              cardTheme: CardThemeData(
                color: const Color(0xFF102033),
                elevation: 0,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(14),
                  side: const BorderSide(color: Color(0xFF24405F), width: 1.0),
                ),
              ),
              chipTheme: ChipThemeData(
                color: WidgetStateProperty.resolveWith<Color?>((states) {
                  if (states.contains(WidgetState.selected)) {
                    return const Color(0xFFF5A524);
                  }
                  return const Color(0xFF162B42);
                }),
                backgroundColor: const Color(0xFF162B42),
                selectedColor: const Color(0xFFF5A524),
                secondarySelectedColor: const Color(0xFFF5A524),
                disabledColor: const Color(0xFF1E293B),
                checkmarkColor: const Color(0xFF0A2240),
                showCheckmark: true,
                labelStyle: WidgetStateTextStyle.resolveWith((states) {
                  final selected = states.contains(WidgetState.selected);
                  return GoogleFonts.cairo(
                    color: selected
                        ? const Color(0xFF0A2240)
                        : const Color(0xFFF8FAFC),
                    fontWeight: selected ? FontWeight.w800 : FontWeight.w600,
                    fontSize: 13,
                  );
                }),
                secondaryLabelStyle: GoogleFonts.cairo(
                  color: const Color(0xFF0A2240),
                  fontWeight: FontWeight.w800,
                  fontSize: 13,
                ),
                side: WidgetStateBorderSide.resolveWith((states) {
                  if (states.contains(WidgetState.selected)) {
                    return const BorderSide(
                      color: Color(0xFFF5A524),
                      width: 1.2,
                    );
                  }
                  return const BorderSide(
                    color: Color(0xFF2C4A6E),
                    width: 1.0,
                  );
                }),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(10),
                ),
                padding:
                    const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
              ),
              tabBarTheme: TabBarThemeData(
                labelColor: const Color(0xFFF5A524),
                unselectedLabelColor: const Color(0xFFCBD5E1),
                indicatorColor: const Color(0xFFF5A524),
                dividerColor: const Color(0xFF24405F),
                labelStyle: GoogleFonts.cairo(
                  fontWeight: FontWeight.w700,
                  fontSize: 13.5,
                ),
                unselectedLabelStyle: GoogleFonts.cairo(
                  fontWeight: FontWeight.w600,
                  fontSize: 13.5,
                ),
              ),
              elevatedButtonTheme: ElevatedButtonThemeData(
                style: ElevatedButton.styleFrom(
                  backgroundColor: const Color(0xFFF5A524),
                  foregroundColor: const Color(0xFF0A2240),
                  disabledBackgroundColor: const Color(0xFF1E324B),
                  disabledForegroundColor: const Color(0xFF94A3B8),
                  elevation: 0,
                  textStyle: GoogleFonts.cairo(
                    fontWeight: FontWeight.w800,
                    fontSize: 13.5,
                  ),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(10),
                  ),
                ),
              ),
              filledButtonTheme: FilledButtonThemeData(
                style: FilledButton.styleFrom(
                  backgroundColor: const Color(0xFFF5A524),
                  foregroundColor: const Color(0xFF0A2240),
                  disabledBackgroundColor: const Color(0xFF1E324B),
                  disabledForegroundColor: const Color(0xFF94A3B8),
                  textStyle: GoogleFonts.cairo(
                    fontWeight: FontWeight.w800,
                    fontSize: 13.5,
                  ),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(10),
                  ),
                ),
              ),
              outlinedButtonTheme: OutlinedButtonThemeData(
                style: OutlinedButton.styleFrom(
                  foregroundColor: const Color(0xFFF8FAFC),
                  disabledForegroundColor: const Color(0xFF64748B),
                  side: const BorderSide(
                    color: Color(0xFF3A5C84),
                    width: 1.2,
                  ),
                  textStyle: GoogleFonts.cairo(
                    fontWeight: FontWeight.w700,
                    fontSize: 13.5,
                  ),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(10),
                  ),
                ),
              ),
              inputDecorationTheme: InputDecorationTheme(
                filled: true,
                fillColor: const Color(0xFF162B42),
                labelStyle: GoogleFonts.cairo(
                  color: const Color(0xFFE2E8F0),
                  fontWeight: FontWeight.w600,
                  fontSize: 13.5,
                ),
                hintStyle: GoogleFonts.cairo(
                  color: const Color(0xFF94A3B8),
                  fontSize: 13,
                ),
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(10),
                  borderSide: const BorderSide(color: Color(0xFF2C4A6E)),
                ),
                enabledBorder: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(10),
                  borderSide: const BorderSide(color: Color(0xFF2C4A6E)),
                ),
                focusedBorder: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(10),
                  borderSide: const BorderSide(
                    color: Color(0xFFF5A524),
                    width: 1.6,
                  ),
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
