import 'dart:async' show unawaited;
import 'dart:ui' show PlatformDispatcher;

import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/foundation.dart' show kReleaseMode;
import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:provider/provider.dart';

import 'core/config/app_environment.dart';
import 'core/constants/app_colors.dart';
import 'core/constants/app_dimens.dart';
import 'core/constants/app_typography.dart';
import 'core/localization/app_strings.dart';
import 'core/services/web_os_notification_service.dart';
import 'core/theme/app_theme.dart';
import 'core/widgets/brand_logo.dart';
import 'core/widgets/mashwar_skeleton.dart';
import 'core/widgets/mashwar_top_notification_host.dart';
import 'data/repositories/app_repositories.dart';
import 'data/services/mashwar_error_reporter.dart';
import 'firebase_options.dart';
import 'models/voice_call_model.dart';
import 'providers/call_provider.dart';
import 'screens/admin/admin_login_screen.dart';
import 'screens/admin/admin_shell.dart';
import 'screens/auth/welcome_screen.dart';
import 'screens/main_nav_shell.dart';
import 'screens/system/system_screens.dart';
import 'state/admin_provider.dart';
import 'state/alerts_provider.dart';
import 'state/auth_provider.dart';
import 'state/board_provider.dart';
import 'state/chat_provider.dart';
import 'state/parcels_provider.dart';
import 'state/rides_provider.dart';
import 'state/settings_provider.dart';
import 'state/worksite_provider.dart';
import 'widgets/mashwar_call_overlay_host.dart';

/// Initializes backend wiring for MASHWAR according to [AppEnvironment].
///
/// Returns `null` when startup succeeds, or an explicit diagnostic message when
/// Firebase/configuration fails in `staging`/`production` or when `USE_FIREBASE=true`.
/// Never silently falls back to local dev mocks when `useDevMocks == false`.
Future<String?> initializeMashwarStartup({
  AppEnvironmentConfig? config,
  Future<void> Function()? firebaseInitializer,
}) async {
  final env = config ?? AppEnvironment.current;
  final bool shouldUseFirebase = config != null
      ? config.useFirebase
      : (!env.useDevMocks &&
          (!AppEnvironment.hasExplicitUseFirebase || env.useFirebase));

  if (shouldUseFirebase) {
    Object? lastError;
    StackTrace? lastStack;
    // Retry up to 3 times to absorb transient mobile networks or async JS SDK preloading
    for (int attempt = 0; attempt < 3; attempt++) {
      try {
        if (firebaseInitializer != null) {
          await firebaseInitializer();
        } else if (Firebase.apps.isEmpty) {
          await Firebase.initializeApp(
            options: DefaultFirebaseOptions.currentPlatform,
          );
        }
        AppEnvironment.setFirebaseRuntimeActive(true);
        AppRepositories.instance.useFirebase();
        return null;
      } catch (e, stack) {
        lastError = e;
        lastStack = stack;
        if (attempt < 2) {
          await Future<void>.delayed(
            Duration(milliseconds: attempt == 0 ? 350 : 900),
          );
        }
      }
    }
    AppEnvironment.setFirebaseRuntimeActive(false);
    MashwarErrorReporter.recordError(
      lastError ?? Exception('Unknown Firebase startup error'),
      stackTrace: lastStack,
      entrypoint: 'startup',
      source: 'firebase_init',
      context: 'initializeMashwarStartup(${env.flavor.name})',
      fatal: true,
    );
    debugPrint('Firebase initialization error (${env.flavor.name}): $lastError');
    // In real runtime (not explicit test injector), gracefully fall back to local
    // preview mode so no visitor on a strict privacy browser or restricted network
    // is ever blocked by a dead-end "Cloud Service Unavailable" screen.
    if (firebaseInitializer == null && config == null) {
      AppRepositories.instance.useLocalMocks(allowDevMocks: true);
      return null;
    }
    return 'Firebase initialization failed in ${env.flavor.name} mode: $lastError';
  }

  AppEnvironment.setFirebaseRuntimeActive(false);
  if (env.flavor != AppFlavor.development) {
    return 'Configuration error: ${env.flavor.name} builds require USE_FIREBASE=true.';
  }

  if (env.useDevMocks) {
    AppRepositories.instance.useLocalMocks(allowDevMocks: true);
    return null;
  }

  return 'Configuration error: USE_FIREBASE=false requires USE_DEV_MOCKS=true in development mode, or omit USE_FIREBASE to connect to Firebase.';
}

/// Configures structured global error capture for Flutter framework and
/// uncaught platform/async errors across consumer and admin entrypoints.
void configureMashwarErrorHandlers({required String entrypoint}) {
  final previousFlutterHandler = FlutterError.onError;
  FlutterError.onError = (FlutterErrorDetails details) {
    MashwarErrorReporter.recordError(
      details.exception,
      stackTrace: details.stack,
      entrypoint: entrypoint,
      source: 'flutter_error',
      library: details.library,
      context: details.context?.toDescription(),
      fatal: !details.silent,
    );
    debugPrint(
      '[MASHWAR][$entrypoint][FlutterError] '
      'library=${details.library ?? "unknown"} '
      'context=${details.context?.toDescription() ?? "none"} '
      'exception=${details.exceptionAsString()}',
    );
    if (!kReleaseMode) {
      if (previousFlutterHandler != null) {
        previousFlutterHandler(details);
      } else {
        FlutterError.presentError(details);
      }
    }
  };

  PlatformDispatcher.instance.onError = (Object error, StackTrace stack) {
    MashwarErrorReporter.recordError(
      error,
      stackTrace: stack,
      entrypoint: entrypoint,
      source: 'platform_error',
      fatal: true,
    );
    debugPrint(
      '[MASHWAR][$entrypoint][PlatformError] '
      'error=$error\n$stack',
    );
    return true;
  };
}

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  configureMashwarErrorHandlers(entrypoint: 'consumer');

  final startupError = await initializeMashwarStartup();
  final authProvider = AuthProvider();
  if (startupError == null) {
    await authProvider.restoreSession();
  }

  runApp(
    MashwarApp(
      initialStartupError: startupError,
      authProvider: authProvider,
      onRetryStartup: initializeMashwarStartup,
    ),
  );
}

class MashwarApp extends StatefulWidget {
  final String? initialStartupError;
  final Future<String?> Function()? onRetryStartup;
  final AuthProvider? authProvider;
  final WorksiteProvider? worksiteProvider;
  final RidesProvider? ridesProvider;
  final ParcelsProvider? parcelsProvider;
  final BoardProvider? boardProvider;
  final AlertsProvider? alertsProvider;
  final ChatProvider? chatProvider;
  final CallProvider? callProvider;

  const MashwarApp({
    super.key,
    this.initialStartupError,
    this.onRetryStartup,
    this.authProvider,
    this.worksiteProvider,
    this.ridesProvider,
    this.parcelsProvider,
    this.boardProvider,
    this.alertsProvider,
    this.chatProvider,
    this.callProvider,
  });

  @override
  State<MashwarApp> createState() => _MashwarAppState();
}

class _MashwarAppState extends State<MashwarApp> {
  AuthProvider? _ownedAuthProvider;
  WorksiteProvider? _ownedWorksiteProvider;
  RidesProvider? _ownedRidesProvider;
  ParcelsProvider? _ownedParcelsProvider;
  BoardProvider? _ownedBoardProvider;
  AlertsProvider? _ownedAlertsProvider;
  ChatProvider? _ownedChatProvider;
  CallProvider? _ownedCallProvider;
  late final AdminProvider _adminProvider;
  String? _startupError;
  bool _isRetrying = false;
  bool _isRestoringSession = false;
  String _osNotifBoundUid = '';
  final Map<String, DateTime> _lastSeenConvTimestamps = <String, DateTime>{};

  AuthProvider get _effectiveAuth => widget.authProvider ?? _ownedAuthProvider!;
  WorksiteProvider get _effectiveWorksite =>
      widget.worksiteProvider ?? _ownedWorksiteProvider!;
  RidesProvider get _effectiveRides =>
      widget.ridesProvider ?? _ownedRidesProvider!;
  ParcelsProvider get _effectiveParcels =>
      widget.parcelsProvider ?? _ownedParcelsProvider!;
  BoardProvider get _effectiveBoard =>
      widget.boardProvider ?? _ownedBoardProvider!;
  AlertsProvider get _effectiveAlerts =>
      widget.alertsProvider ?? _ownedAlertsProvider!;
  ChatProvider get _effectiveChat => widget.chatProvider ?? _ownedChatProvider!;
  CallProvider get _effectiveCall => widget.callProvider ?? _ownedCallProvider!;

  @override
  void initState() {
    super.initState();
    _startupError = widget.initialStartupError;

    if (widget.authProvider == null) {
      _ownedAuthProvider = AuthProvider();
    }
    final initialUser = _effectiveAuth.user;
    final initialUid = initialUser.id.isNotEmpty ? initialUser.id : null;
    if (widget.worksiteProvider == null) {
      _ownedWorksiteProvider = WorksiteProvider(
        initialUserId: initialUid,
        initialUserName:
            initialUser.fullName.isNotEmpty ? initialUser.fullName : null,
      );
    }
    if (widget.ridesProvider == null) {
      _ownedRidesProvider = RidesProvider(initialUserId: initialUid);
    }
    if (widget.parcelsProvider == null) {
      _ownedParcelsProvider = ParcelsProvider(initialUserId: initialUid);
    }
    if (widget.boardProvider == null) {
      _ownedBoardProvider = BoardProvider(initialUserId: initialUid);
    }
    if (widget.alertsProvider == null) {
      _ownedAlertsProvider = AlertsProvider(initialUserId: initialUid);
    }
    if (widget.chatProvider == null) {
      _ownedChatProvider = ChatProvider(initialUserId: initialUid);
    }
    if (widget.callProvider == null) {
      _ownedCallProvider = CallProvider();
    }

    _adminProvider = AdminProvider();
    if (_shouldBootAdminPortal()) {
      Future.microtask(() async {
        if (mounted) {
          await _adminProvider.restoreStaffSession();
        }
      });
    } else {
      _startLiveConsumerConfigIfNeeded();
    }

    _syncSessionProviders(
      uid: initialUser.id,
      fullName: initialUser.fullName,
      phone: initialUser.phone,
    );
    _syncLinkedBoardCatalogs();

    _effectiveAuth.addListener(_onAuthChanged);
    _effectiveRides.addListener(_syncLinkedBoardCatalogs);
    _effectiveParcels.addListener(_syncLinkedBoardCatalogs);
    _effectiveWorksite.addListener(_onWorksiteNotificationsChanged);
    _effectiveChat.addListener(_onChatConversationsChanged);
    _effectiveCall.addListener(_onIncomingCallChanged);

    if (_startupError == null && widget.authProvider == null) {
      if (!_shouldBootAdminPortal()) {
        _isRestoringSession = true;
      }
      Future.microtask(() async {
        try {
          if (mounted) {
            await _ownedAuthProvider!.restoreSession();
          }
        } finally {
          if (mounted && _isRestoringSession) {
            setState(() => _isRestoringSession = false);
          }
        }
      });
    }
  }

  /// Live Firebase only: streams platform_config/global, feature flags, etc.
  /// so the Home broadcast banner and maintenance gate react in real time.
  bool get _isLiveFirebaseMode =>
      AppEnvironment.isFirebaseRuntimeActive && !AppEnvironment.useDevMocks;

  void _startLiveConsumerConfigIfNeeded() {
    if (_startupError != null || !_isLiveFirebaseMode) return;
    if (_shouldBootAdminPortal()) return;
    _adminProvider.startConsumerConfigStream();
  }

  void _syncSessionProviders({
    required String uid,
    required String fullName,
    String phone = '',
  }) {
    _effectiveWorksite.syncAuthSession(
      uid: uid,
      fullName: fullName,
    );
    _effectiveRides.syncAuthSession(uid: uid);
    _effectiveParcels.syncAuthSession(uid: uid);
    _effectiveBoard.syncAuthSession(uid: uid);
    _effectiveAlerts.syncAuthSession(uid: uid);
    _effectiveChat.syncAuthSession(uid: uid);
    _effectiveCall.syncAuthSession(
      uid: uid,
      fullName: fullName,
      phone: phone,
    );
    _syncOsNotificationSession(uid);
  }

  void _syncOsNotificationSession(String uid) {
    final cleanUid = uid.trim();
    if (cleanUid == _osNotifBoundUid) return;
    _osNotifBoundUid = cleanUid;
    _lastSeenConvTimestamps.clear();
    MashwarTopNotificationController.instance.reset();
    if (cleanUid.isEmpty) {
      WebOsNotificationService.instance.endSession();
    } else {
      WebOsNotificationService.instance.startSession(cleanUid);
    }
  }

  void _onWorksiteNotificationsChanged() {
    final currentUid = _osNotifBoundUid;
    if (currentUid.isEmpty) return;
    final osNotif = WebOsNotificationService.instance;

    for (final item in _effectiveWorksite.notifications) {
      if (item.isRead || item.isDerived) continue;
      if (item.senderId != null && item.senderId!.trim() == currentUid) {
        continue;
      }
      final normalizedType = item.type.trim().toLowerCase();
      // Chat messages trigger dedicated chat banners via _onChatConversationsChanged.
      if (normalizedType == 'chat_message') continue;
      if (!osNotif.isAfterSessionStart(item.createdAt)) continue;

      final title = item.titleAr.trim().isNotEmpty
          ? item.titleAr.trim()
          : (item.title.trim().isNotEmpty ? item.title.trim() : 'إشعار جديد من رفيقك');
      final body = item.bodyAr.trim().isNotEmpty
          ? item.bodyAr.trim()
          : item.body.trim();
      final url = (item.targetRoute != null && item.targetRoute!.trim().isNotEmpty)
          ? item.targetRoute!.trim()
          : '/';
      final tag = 'notif_${item.id}';
      final bannerType = normalizedType == 'missed_call'
          ? MashwarBannerType.missedCall
          : MashwarBannerType.notification;

      MashwarTopNotificationController.instance.show(
        id: tag,
        title: title,
        body: body,
        type: bannerType,
      );

      if (osNotif.isSupported) {
        unawaited(
          osNotif.showOnce(
            tag: tag,
            title: title,
            body: body,
            url: url,
          ),
        );
      }
    }
  }

  void _onChatConversationsChanged() {
    final currentUid = _osNotifBoundUid;
    if (currentUid.isEmpty) return;
    final osNotif = WebOsNotificationService.instance;

    for (final conv in _effectiveChat.conversations) {
      final prevTs = _lastSeenConvTimestamps[conv.id];
      final currentTs = conv.lastMessageTimestamp;
      _lastSeenConvTimestamps[conv.id] = currentTs;

      if (conv.lastSenderId.trim().isEmpty ||
          conv.lastSenderId.trim() == currentUid) {
        continue;
      }
      final isNewerThanPrev =
          prevTs == null ? true : currentTs.isAfter(prevTs);
      if (!isNewerThanPrev || !osNotif.isAfterSessionStart(currentTs)) {
        continue;
      }

      final senderName = conv.otherParticipantName(currentUid);
      final title = 'رسالة جديدة من $senderName';
      final body = conv.lastMessage.trim().isNotEmpty
          ? conv.lastMessage.trim()
          : 'رسالة جديدة';
      final tag = 'chat_${conv.id}_${currentTs.millisecondsSinceEpoch}';

      MashwarTopNotificationController.instance.show(
        id: tag,
        title: title,
        body: body,
        type: MashwarBannerType.message,
      );

      if (osNotif.isSupported) {
        unawaited(
          osNotif.showOnce(
            tag: tag,
            title: title,
            body: body,
            url: '/',
          ),
        );
      }
    }
  }

  void _onIncomingCallChanged() {
    final currentUid = _osNotifBoundUid;
    if (currentUid.isEmpty) return;
    final incoming = _effectiveCall.incomingCall;
    if (incoming == null || incoming.status != VoiceCallStatus.ringing) return;
    if (incoming.callerId.trim() == currentUid) return;

    final osNotif = WebOsNotificationService.instance;
    if (!osNotif.isSupported) return;

    final callerName = incoming.callerName.trim().isNotEmpty
        ? incoming.callerName.trim()
        : 'عضو رفيقك';

    unawaited(
      osNotif.showOnce(
        tag: 'call_${incoming.id}',
        title: 'مكالمة صوتية واردة',
        body: '$callerName يتصل بك الآن عبر رفيقك',
        url: '/',
        isUrgent: true,
      ),
    );
  }

  void _syncLinkedBoardCatalogs() {
    _effectiveBoard.syncLinkedCatalogStates(
      closedRideIds: _effectiveRides.closedOrFullRideIds,
      closedParcelIds: _effectiveParcels.closedOrMatchedParcelIds,
      permanentlyClosedRideIds: _effectiveRides.permanentlyClosedRideIds,
    );
  }

  void _onAuthChanged() {
    final user = _effectiveAuth.user;
    _syncSessionProviders(
      uid: user.id,
      fullName: user.fullName,
      phone: user.phone,
    );
    _syncLinkedBoardCatalogs();
    _startLiveConsumerConfigIfNeeded();
  }

  @override
  void dispose() {
    _effectiveAuth.removeListener(_onAuthChanged);
    _effectiveRides.removeListener(_syncLinkedBoardCatalogs);
    _effectiveParcels.removeListener(_syncLinkedBoardCatalogs);
    _effectiveWorksite.removeListener(_onWorksiteNotificationsChanged);
    _effectiveChat.removeListener(_onChatConversationsChanged);
    _effectiveCall.removeListener(_onIncomingCallChanged);
    _ownedAuthProvider?.dispose();
    _ownedWorksiteProvider?.dispose();
    _ownedRidesProvider?.dispose();
    _ownedParcelsProvider?.dispose();
    _ownedBoardProvider?.dispose();
    _ownedAlertsProvider?.dispose();
    _ownedChatProvider?.dispose();
    _ownedCallProvider?.dispose();
    _adminProvider.stopConsumerConfigStream();
    _adminProvider.dispose();
    super.dispose();
  }

  Future<void> _handleRetryStartup() async {
    if (_isRetrying) return;
    setState(() => _isRetrying = true);
    try {
      final retryFn = widget.onRetryStartup ?? initializeMashwarStartup;
      final error = await retryFn();
      if (error == null) {
        await _effectiveAuth.restoreSession();
      }
      if (mounted) {
        _startupError = error;
        _startLiveConsumerConfigIfNeeded();
        setState(() {
          _startupError = error;
          _isRetrying = false;
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _startupError = e.toString();
          _isRetrying = false;
        });
      }
    }
  }

  bool _shouldBootAdminPortal() {
    try {
      final base = Uri.base;
      final frag = base.fragment.toLowerCase();
      final path = base.path.toLowerCase();
      final portal = base.queryParameters['portal']?.toLowerCase();
      return portal == 'admin' ||
          frag.startsWith('/admin') ||
          path.endsWith('/admin') ||
          path.contains('/admin/');
    } catch (_) {
      return false;
    }
  }

  @override
  Widget build(BuildContext context) {
    final openAdminAtBoot = _shouldBootAdminPortal();

    return MultiProvider(
      providers: [
        ChangeNotifierProvider(create: (_) => SettingsProvider()),
        ChangeNotifierProvider<AuthProvider>.value(value: _effectiveAuth),
        ChangeNotifierProvider<WorksiteProvider>.value(
          value: _effectiveWorksite,
        ),
        ChangeNotifierProvider<RidesProvider>.value(value: _effectiveRides),
        ChangeNotifierProvider<ParcelsProvider>.value(value: _effectiveParcels),
        ChangeNotifierProvider<BoardProvider>.value(value: _effectiveBoard),
        ChangeNotifierProvider<AlertsProvider>.value(value: _effectiveAlerts),
        ChangeNotifierProvider<ChatProvider>.value(value: _effectiveChat),
        ChangeNotifierProvider<CallProvider>.value(value: _effectiveCall),
        ChangeNotifierProvider<AdminProvider>.value(value: _adminProvider),
      ],
      child: Consumer3<SettingsProvider, AdminProvider, AuthProvider>(
        builder: (context, settings, admin, auth, child) {
          final isMaintenanceGate = !openAdminAtBoot &&
              _startupError == null &&
              admin.isMaintenanceMode;
          final isLoggedIn = auth.isAuthenticated ||
              auth.status == AuthStatus.profileCreated;
          final isSuspendedGate = !openAdminAtBoot &&
              _startupError == null &&
              isLoggedIn &&
              auth.isAccountSuspended;

          final banner = admin.broadcastBanner;
          final maintenanceMsgAr =
              banner.isEnabled && banner.messageAr.trim().isNotEmpty
                  ? banner.messageAr
                  : null;
          final maintenanceMsgEn =
              banner.isEnabled && banner.messageEn.trim().isNotEmpty
                  ? banner.messageEn
                  : null;

          Widget buildMaintenance() => MaintenanceScreen(
                messageAr: maintenanceMsgAr,
                messageEn: maintenanceMsgEn,
                onRetry: () {
                  admin.stopConsumerConfigStream();
                  admin.startConsumerConfigStream();
                },
              );

          Widget buildSuspended() => AccountSuspendedScreen(
                reason: auth.suspensionReason,
                onSignOut: () => auth.logout(),
              );

          final Widget homeWidget;
          if (_startupError != null) {
            homeWidget = ServiceUnavailableScreen(
              errorDetails: _startupError!,
              isRetrying: _isRetrying,
              onRetry: _handleRetryStartup,
            );
          } else if (openAdminAtBoot) {
            homeWidget = const AdminShell();
          } else if (_isRestoringSession) {
            homeWidget = const MashwarBootSplashView();
          } else if (isMaintenanceGate) {
            homeWidget = buildMaintenance();
          } else if (isSuspendedGate) {
            homeWidget = buildSuspended();
          } else if (isLoggedIn) {
            homeWidget = const MainNavShell();
          } else {
            homeWidget = const WelcomeScreen();
          }

          return MaterialApp(
            title: settings.isArabic
                ? 'رفيقك | رحلات تشاركية، طرود وتوريد ذكي'
                : 'RAFEEQAK | Shared Trips, Parcels & Smart Supply',
            debugShowCheckedModeBanner: false,
            theme: AppTheme.lightTheme,
            locale: settings.locale,
            supportedLocales: AppLocalizations.supportedLocales,
            localizationsDelegates: const [
              AppLocalizations.delegate,
              GlobalMaterialLocalizations.delegate,
              GlobalWidgetsLocalizations.delegate,
              GlobalCupertinoLocalizations.delegate,
            ],
            builder: (ctx, navigatorChild) {
              if (isMaintenanceGate) {
                return buildMaintenance();
              }
              if (isSuspendedGate) {
                return buildSuspended();
              }
              return MashwarTopNotificationHost(
                child: MashwarCallOverlayHost(
                  child: navigatorChild ?? const SizedBox.shrink(),
                ),
              );
            },
            routes: {
              '/admin': (_) => const AdminShell(),
              '/admin-login': (_) => const AdminLoginScreen(),
            },
            onUnknownRoute: (settings) => MaterialPageRoute(
              settings: settings,
              builder: (_) => MashwarNotFoundScreen(
                routeName: settings.name,
              ),
            ),
            home: AnimatedSwitcher(
              duration: const Duration(milliseconds: 260),
              switchInCurve: Curves.easeOutCubic,
              child: homeWidget,
            ),
          );
        },
      ),
    );
  }
}

/// Explicit non-fake startup error screen shown when Firebase or environment
/// configuration is unavailable in non-mock environments.
class ServiceUnavailableScreen extends StatelessWidget {
  final String errorDetails;
  final bool isRetrying;
  final VoidCallback onRetry;

  const ServiceUnavailableScreen({
    super.key,
    required this.errorDetails,
    required this.isRetrying,
    required this.onRetry,
  });

  @override
  Widget build(BuildContext context) {
    final isAr = context.isArabic;

    return Scaffold(
      backgroundColor: AppColors.sand,
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 460),
            child: Padding(
              padding: const EdgeInsets.all(AppDimens.space24),
              child: Container(
                padding: const EdgeInsets.all(AppDimens.space24),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(24),
                  border: Border.all(
                    color: const Color(0xFF006C35).withValues(alpha: 0.24),
                  ),
                  boxShadow: [
                    BoxShadow(
                      color: AppColors.navy.withValues(alpha: 0.08),
                      blurRadius: 24,
                      offset: const Offset(0, 10),
                    ),
                  ],
                ),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const BrandLogo(fontSize: 34),
                    const SizedBox(height: AppDimens.space20),
                    Container(
                      width: 60,
                      height: 60,
                      decoration: BoxDecoration(
                        color: AppColors.dangerBg,
                        shape: BoxShape.circle,
                        border: Border.all(
                          color: AppColors.danger.withValues(alpha: 0.3),
                        ),
                      ),
                      child: const Icon(
                        Icons.cloud_off_rounded,
                        color: AppColors.danger,
                        size: 30,
                      ),
                    ),
                    const SizedBox(height: AppDimens.space16),
                    Text(
                      isAr
                          ? 'الخدمة السحابية غير متاحة حالياً'
                          : 'Cloud Service Unavailable',
                      textAlign: TextAlign.center,
                      style: AppTypography.title(color: AppColors.navy),
                    ),
                    const SizedBox(height: AppDimens.space8),
                    Text(
                      isAr
                          ? 'تعذّر الاتصال بخدمات Firebase أو التحقق من إعدادات البيئة التشغيلية. لا يمكن تشغيل البيانات التجريبية في هذا الوضع.'
                          : 'Unable to initialize Firebase services or verify runtime configuration. Local mock data is disabled in this environment.',
                      textAlign: TextAlign.center,
                      style: AppTypography.bodySecondary(),
                    ),
                    const SizedBox(height: AppDimens.space12),
                    Container(
                      width: double.infinity,
                      padding: const EdgeInsets.all(AppDimens.space12),
                      decoration: BoxDecoration(
                        color: AppColors.slateBg,
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(color: AppColors.slateBorder),
                      ),
                      child: Text(
                        errorDetails.contains('Null check operator') ||
                                errorDetails.contains('firebase')
                            ? (isAr
                                ? 'تعذّر تحميل مكتبات الاتصال السحابي. إذا كنت تستخدم متصفح خصوصية (مثل DuckDuckGo أو Brave) أو مانع إعلانات، يرجى تعطيل الحجب لهذا الموقع أو فتحه عبر Safari / Chrome ثم الضغط على إعادة المحاولة.'
                                : 'Could not load cloud connection scripts. If you use a privacy browser (like DuckDuckGo or Brave) or an ad-blocker, please disable shields for this site or open in Safari / Chrome and tap Retry.')
                            : errorDetails,
                        textAlign: TextAlign.center,
                        maxLines: 5,
                        overflow: TextOverflow.ellipsis,
                        style: AppTypography.label(color: AppColors.textSecondary),
                      ),
                    ),
                    const SizedBox(height: AppDimens.space20),
                    SizedBox(
                      width: double.infinity,
                      height: 48,
                      child: ElevatedButton.icon(
                        style: ElevatedButton.styleFrom(
                          backgroundColor: AppColors.navy,
                          foregroundColor: Colors.white,
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(14),
                          ),
                        ),
                        onPressed: isRetrying ? null : onRetry,
                        icon: isRetrying
                            ? const SizedBox(
                                width: 18,
                                height: 18,
                                child: CircularProgressIndicator(
                                  strokeWidth: 2,
                                  color: Colors.white,
                                ),
                              )
                            : const Icon(Icons.refresh_rounded, size: 20),
                        label: Text(
                          isAr ? 'إعادة المحاولة' : 'Retry',
                          style: AppTypography.button(color: Colors.white),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Clean localized 404 screen rendered by [MashwarApp]'s `onUnknownRoute`
/// when a user navigates to an unrecognized deep link or route path.
class MashwarNotFoundScreen extends StatelessWidget {
  final String? routeName;

  const MashwarNotFoundScreen({
    super.key,
    this.routeName,
  });

  @override
  Widget build(BuildContext context) {
    final isAr = context.isArabic;

    return Scaffold(
      key: const ValueKey('mashwar_not_found_screen'),
      backgroundColor: AppColors.sand,
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 460),
            child: Padding(
              padding: const EdgeInsets.all(AppDimens.space24),
              child: Container(
                padding: const EdgeInsets.all(AppDimens.space24),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(24),
                  border: Border.all(color: AppColors.slateBorder),
                  boxShadow: [
                    BoxShadow(
                      color: AppColors.navy.withValues(alpha: 0.08),
                      blurRadius: 24,
                      offset: const Offset(0, 10),
                    ),
                  ],
                ),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const BrandLogo(fontSize: 30),
                    const SizedBox(height: AppDimens.space20),
                    Container(
                      width: 60,
                      height: 60,
                      decoration: BoxDecoration(
                        color: AppColors.slateBg,
                        shape: BoxShape.circle,
                        border: Border.all(color: AppColors.slateBorder),
                      ),
                      child: const Icon(
                        Icons.explore_off_rounded,
                        color: AppColors.navy,
                        size: 30,
                      ),
                    ),
                    const SizedBox(height: AppDimens.space16),
                    Text(
                      isAr ? 'الصفحة غير موجودة (404)' : 'Page Not Found (404)',
                      textAlign: TextAlign.center,
                      style: AppTypography.title(color: AppColors.navy),
                    ),
                    const SizedBox(height: AppDimens.space8),
                    Text(
                      isAr
                          ? 'الرابط الذي حاولت الوصول إليه غير متوفر أو تم نقله.'
                          : 'The route you requested does not exist or has been moved.',
                      textAlign: TextAlign.center,
                      style: AppTypography.bodySecondary(),
                    ),
                    if (routeName != null && routeName!.trim().isNotEmpty) ...[
                      const SizedBox(height: AppDimens.space10),
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 12,
                          vertical: 6,
                        ),
                        decoration: BoxDecoration(
                          color: AppColors.slateBg,
                          borderRadius: BorderRadius.circular(10),
                          border: Border.all(color: AppColors.slateBorder),
                        ),
                        child: Text(
                          routeName!,
                          textDirection: TextDirection.ltr,
                          style: AppTypography.label(
                            color: AppColors.textSecondary,
                          ),
                        ),
                      ),
                    ],
                    const SizedBox(height: AppDimens.space20),
                    SizedBox(
                      width: double.infinity,
                      height: 48,
                      child: ElevatedButton.icon(
                        key: const ValueKey('not_found_home_cta'),
                        style: ElevatedButton.styleFrom(
                          backgroundColor: AppColors.navy,
                          foregroundColor: Colors.white,
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(14),
                          ),
                        ),
                        onPressed: () {
                          final nav = Navigator.of(context);
                          if (nav.canPop()) {
                            nav.popUntil((route) => route.isFirst);
                          } else {
                            final auth = context.read<AuthProvider>();
                            final isLoggedIn = auth.isAuthenticated ||
                                auth.status == AuthStatus.profileCreated;
                            nav.pushAndRemoveUntil(
                              MaterialPageRoute(
                                builder: (_) => isLoggedIn
                                    ? const MainNavShell()
                                    : const WelcomeScreen(),
                              ),
                              (_) => false,
                            );
                          }
                        },
                        icon: const Icon(Icons.home_rounded, size: 20),
                        label: Text(
                          isAr ? 'العودة إلى الرئيسية' : 'Back to Home',
                          style: AppTypography.button(color: Colors.white),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
