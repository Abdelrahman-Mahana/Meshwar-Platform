import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart' hide FirebaseException;
import 'package:firebase_auth/firebase_auth.dart' as fb_auth;
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/foundation.dart';

import '../../../models/user_model.dart';
import '../../../services/firebase_firestore_service.dart';
import '../../contracts/i_auth_repository.dart';

/// Persistence abstraction used by [FirebaseAuthRepository] so Cloud Firestore
/// reads/writes can be unit-tested cleanly without subclassing sealed SDK types.
abstract interface class FirebaseAuthUserStore {
  Future<Map<String, dynamic>?> getUserDoc(String uid);

  Future<void> setUserDoc(
    String uid,
    Map<String, dynamic> data, {
    bool merge = true,
  });

  Future<void> setProviderVerificationDoc(
    String uid,
    Map<String, dynamic> data, {
    bool merge = true,
  });
}

/// Optional real-time snapshot gateway implemented by live [_FirestoreAuthUserStore]
/// without breaking existing [FirebaseAuthUserStore] unit test mocks.
abstract interface class FirebaseLiveAuthUserStore {
  Stream<Map<String, dynamic>?> streamUserDoc(String uid);

  Future<Map<String, dynamic>?> getProviderVerificationDoc(String uid);
}

class _FirestoreAuthUserStore
    implements FirebaseAuthUserStore, FirebaseLiveAuthUserStore {
  final FirebaseFirestore? _injectedFirestore;

  _FirestoreAuthUserStore([this._injectedFirestore]);

  FirebaseFirestore get _firestore =>
      _injectedFirestore ?? FirebaseFirestore.instance;

  @override
  Stream<Map<String, dynamic>?> streamUserDoc(String uid) {
    final cleanUid = uid.trim();
    if (cleanUid.isEmpty) return Stream<Map<String, dynamic>?>.value(null);
    if (_injectedFirestore == null) {
      try {
        if (Firebase.apps.isEmpty) {
          return const Stream<Map<String, dynamic>?>.empty();
        }
      } catch (_) {
        return const Stream<Map<String, dynamic>?>.empty();
      }
    }
    return _firestore
        .collection(FirestoreCollections.users)
        .doc(cleanUid)
        .snapshots()
        .map((snap) {
      if (!snap.exists || snap.data() == null) return null;
      return normalizeFirestoreDocument(snap.data()!, fallbackId: snap.id);
    });
  }

  @override
  Future<Map<String, dynamic>?> getUserDoc(String uid) async {
    final doc =
        await _firestore.collection(FirestoreCollections.users).doc(uid).get();
    if (!doc.exists) return null;
    return doc.data();
  }

  @override
  Future<void> setUserDoc(
    String uid,
    Map<String, dynamic> data, {
    bool merge = true,
  }) async {
    await _firestore
        .collection(FirestoreCollections.users)
        .doc(uid)
        .set(data, SetOptions(merge: merge));
  }

  @override
  Future<Map<String, dynamic>?> getProviderVerificationDoc(String uid) async {
    final doc = await _firestore
        .collection(FirebaseAuthRepository.providerVerificationsCollection)
        .doc(uid)
        .get();
    if (!doc.exists) return null;
    return doc.data();
  }

  @override
  Future<void> setProviderVerificationDoc(
    String uid,
    Map<String, dynamic> data, {
    bool merge = true,
  }) async {
    await _firestore
        .collection(FirebaseAuthRepository.providerVerificationsCollection)
        .doc(uid)
        .set(data, SetOptions(merge: merge));
  }
}

typedef PhoneCredentialFactory = fb_auth.PhoneAuthCredential Function({
  required String verificationId,
  required String smsCode,
});

class FirebaseAuthRepository implements IAuthRepository {
  static const String providerVerificationsCollection =
      'provider_verifications';
  static final RegExp qatarQidRegex = RegExp(r'^[0-9]{10,11}$');
  static final RegExp qatarLocalPhoneRegex = RegExp(r'^(?:5[0-9]{8}|[3567][0-9]{7})$');
  static final RegExp _otpSixDigitsRegex = RegExp(r'^[0-9]{6}$');

  final fb_auth.FirebaseAuth? _injectedAuth;
  final FirebaseAuthUserStore _userStore;
  final FirebaseFunctionsCallableClient? _injectedCallableClient;
  final bool _isWeb;
  final PhoneCredentialFactory _credentialFactory;

  fb_auth.ConfirmationResult? _webConfirmationResult;
  String? _pendingVerificationId;
  int? _resendToken;
  String? _pendingPhoneE164;
  fb_auth.UserCredential? _autoVerifiedCredential;
  bool _phoneAuthUnsupportedByStub = false;
  String _lastAccountStatus = 'active';
  String? _lastSuspensionReason;

  String get lastAccountStatus => _lastAccountStatus;
  String? get lastSuspensionReason => _lastSuspensionReason;

  /// Streams live changes to `users/{uid}` (e.g. Admin QID approval `isVerified` /
  /// `idVerificationStatus` and `accountStatus` / `suspensionReason`).
  Stream<Map<String, dynamic>?> streamUserDoc(String uid) {
    final cleanUid = uid.trim();
    if (cleanUid.isEmpty) return const Stream<Map<String, dynamic>?>.empty();
    final store = _userStore;
    if (store is FirebaseLiveAuthUserStore) {
      return (store as FirebaseLiveAuthUserStore).streamUserDoc(cleanUid);
    }
    return const Stream<Map<String, dynamic>?>.empty();
  }

  /// Streams typed [UserModel] snapshots from `users/{uid}`.
  Stream<UserModel?> streamUserProfile(String uid) {
    final cleanUid = uid.trim();
    if (cleanUid.isEmpty) return const Stream<UserModel?>.empty();
    return streamUserDoc(cleanUid).map((raw) {
      if (raw == null) return null;
      final data = Map<String, dynamic>.from(raw);
      data['id'] = cleanUid;
      final status = (data['accountStatus'] ?? 'active').toString().trim();
      _lastAccountStatus = status.isNotEmpty ? status : 'active';
      _lastSuspensionReason = data['suspensionReason']?.toString();
      return UserModel.fromJson(data);
    });
  }

  FirebaseAuthRepository({
    fb_auth.FirebaseAuth? firebaseAuth,
    FirebaseFirestore? firestore,
    FirebaseFunctionsCallableClient? callableClient,
  })  : _injectedAuth = firebaseAuth,
        _userStore = _FirestoreAuthUserStore(firestore),
        _injectedCallableClient = callableClient,
        _isWeb = kIsWeb,
        _credentialFactory = fb_auth.PhoneAuthProvider.credential;

  @visibleForTesting
  FirebaseAuthRepository.withUserStore({
    required fb_auth.FirebaseAuth firebaseAuth,
    required FirebaseAuthUserStore userStore,
    FirebaseFunctionsCallableClient? callableClient,
    bool? isWebOverride,
    PhoneCredentialFactory? credentialFactory,
  })  : _injectedAuth = firebaseAuth,
        _userStore = userStore,
        _injectedCallableClient = callableClient,
        _isWeb = isWebOverride ?? kIsWeb,
        _credentialFactory =
            credentialFactory ?? fb_auth.PhoneAuthProvider.credential;

  fb_auth.FirebaseAuth get _firebaseAuth =>
      _injectedAuth ?? fb_auth.FirebaseAuth.instance;

  FirebaseFunctionsCallableClient get _callableClient =>
      _injectedCallableClient ?? FirebaseFunctionsCallableClient();

  @override
  bool get isPhoneOtpSupported => !_phoneAuthUnsupportedByStub;

  static bool isValidQatarQid(String qid) => qatarQidRegex.hasMatch(qid.trim());

  /// Normalizes Arabic/Eastern digits and formats a Saudi mobile number (`5xxxxxxxx`)
  /// into strict E.164 format (`+9665XXXXXXXX`), with backward tolerance for 8-digit inputs.
  /// Throws [AuthException] on invalid input.
  static String normalizeQatarE164(String rawPhone) {
    const arabicDigits = ['٠', '١', '٢', '٣', '٤', '٥', '٦', '٧', '٨', '٩'];
    const easternDigits = ['۰', '۱', '۲', '۳', '۴', '۵', '۶', '۷', '۸', '۹'];
    var normalized = rawPhone.trim();
    for (var i = 0; i < 10; i++) {
      normalized = normalized.replaceAll(arabicDigits[i], '$i');
      normalized = normalized.replaceAll(easternDigits[i], '$i');
    }
    normalized = normalized.replaceAll(RegExp(r'[\s\-\(\)]'), '');

    String localDigits = normalized;
    if (localDigits.startsWith('+966')) {
      localDigits = localDigits.substring(4);
    } else if (localDigits.startsWith('00966')) {
      localDigits = localDigits.substring(5);
    } else if (localDigits.length == 12 && localDigits.startsWith('966')) {
      localDigits = localDigits.substring(3);
    } else if (localDigits.length == 10 && localDigits.startsWith('05')) {
      localDigits = localDigits.substring(1);
    }

    if (!qatarLocalPhoneRegex.hasMatch(localDigits)) {
      throw const AuthException(
        code: 'invalid-phone-number',
        messageAr:
            'رقم الجوال السعودي غير صالح. يجب أن يتكون من 9 أرقام ويبدأ بـ 5 (+966).',
        messageEn:
            'Invalid Saudi mobile number. Must be +966 followed by 9 digits starting with 5.',
      );
    }
    return '+966$localDigits';
  }

  static String extractQatarLocalDigits(String phoneOrE164) {
    final trimmed = phoneOrE164.trim();
    if (trimmed.startsWith('+966') &&
        (trimmed.length == 13 || trimmed.length == 12)) {
      return trimmed.substring(4);
    }
    return trimmed;
  }

  /// Maps [fb_auth.FirebaseAuthException] codes into clear bilingual [AuthException]s
  /// for Email+Password (`isEmailFlow: true`), Google (`isGoogleFlow: true`), and `+966` Phone OTP flows.
  static AuthException mapFirebaseAuthException(
    fb_auth.FirebaseAuthException e, {
    bool isEmailFlow = false,
    bool isGoogleFlow = false,
  }) {
    final code = e.code.trim().toLowerCase();
    final rawMessageUpper = (e.message ?? '').toUpperCase();
    if (code == 'configuration-not-found' ||
        rawMessageUpper.contains('CONFIGURATION_NOT_FOUND')) {
      return const AuthException(
        code: 'configuration-not-found',
        suggestEmailFallback: false,
        messageAr:
            'خدمة المصادقة (Firebase Authentication) غير مهيأة بعد في إعدادات المشروع السحابي. يرجى تفعيل Authentication ومزود البريد الإلكتروني في Firebase Console.',
        messageEn:
            'Firebase Authentication is not initialized for this project yet. Enable Authentication and Email/Password sign-in in Firebase Console.',
      );
    }
    switch (code) {
      case 'email-already-in-use':
        return const AuthException(
          code: 'email-already-in-use',
          suggestEmailFallback: false,
          messageAr:
              'هذا البريد الإلكتروني مسجل مسبقاً. يرجى تسجيل الدخول أو استخدام بريد آخر.',
          messageEn:
              'This email address is already registered. Please sign in or use a different email.',
        );
      case 'invalid-credential':
        return const AuthException(
          code: 'invalid-credential',
          suggestEmailFallback: false,
          messageAr:
              'البريد الإلكتروني أو كلمة المرور غير صحيحة. يرجى التحقق والمحاولة مرة أخرى.',
          messageEn:
              'Incorrect email or password. Please check your credentials and try again.',
        );
      case 'wrong-password':
        return const AuthException(
          code: 'wrong-password',
          suggestEmailFallback: false,
          messageAr:
              'كلمة المرور غير صحيحة. يرجى المحاولة مرة أخرى أو استعادة كلمة المرور.',
          messageEn:
              'Incorrect password. Please try again or reset your password.',
        );
      case 'user-not-found':
        return const AuthException(
          code: 'user-not-found',
          suggestEmailFallback: false,
          messageAr: 'لا يوجد حساب مسجل بهذا البريد الإلكتروني.',
          messageEn: 'No account found for this email address.',
        );
      case 'invalid-email':
        return const AuthException(
          code: 'invalid-email',
          suggestEmailFallback: false,
          messageAr: 'صيغة البريد الإلكتروني غير صالحة.',
          messageEn: 'The email address is badly formatted.',
        );
      case 'weak-password':
        return const AuthException(
          code: 'weak-password',
          suggestEmailFallback: false,
          messageAr:
              'كلمة المرور ضعيفة جداً. يجب أن تتكون من 6 أحرف أو أرقام على الأقل.',
          messageEn:
              'Password is too weak. Please choose at least 6 characters.',
        );
      case 'user-disabled':
        return const AuthException(
          code: 'user-disabled',
          suggestEmailFallback: false,
          messageAr: 'تم تعطيل هذا الحساب. يرجى التواصل مع فريق الدعم.',
          messageEn:
              'This user account has been disabled. Please contact support.',
        );
      case 'network-request-failed':
        return const AuthException(
          code: 'network-request-failed',
          suggestEmailFallback: false,
          messageAr:
              'تعذّر الاتصال بالشبكة. تحقق من اتصالك بالإنترنت وأعد المحاولة.',
          messageEn:
              'Network request failed. Check your internet connection and retry.',
        );
      case 'billing-not-enabled':
        return const AuthException(
          code: 'billing-not-enabled',
          suggestEmailFallback: true,
          messageAr:
              'إرسال رسائل SMS (+966) يتطلب تفعيل فوترة الرسائل (Blaze Plan) في Firebase Console. يمكنك المتابعة فوراً بالبريد الإلكتروني وكلمة المرور.',
          messageEn:
              'SMS OTP (+966) requires SMS billing (Blaze plan) enabled in Firebase Console. Please sign in with Email & Password instead.',
        );
      case 'operation-not-allowed':
        if (isGoogleFlow) {
          return const AuthException(
            code: 'operation-not-allowed',
            suggestEmailFallback: true,
            messageAr:
                'مزود الدخول عبر جوجل غير مفعّل حالياً في Firebase Console. يمكنك المتابعة بالبريد الإلكتروني وكلمة المرور.',
            messageEn:
                'Google Sign-In is not enabled in Firebase Console. Please sign in with Email & Password instead.',
          );
        }
        if (isEmailFlow) {
          return const AuthException(
            code: 'operation-not-allowed',
            suggestEmailFallback: false,
            messageAr:
                'مزود الدخول بالبريد الإلكتروني وكلمة المرور غير مفعّل حالياً في Firebase Console.',
            messageEn:
                'Email/Password sign-in is not enabled in Firebase Console.',
          );
        }
        return const AuthException(
          code: 'operation-not-allowed',
          suggestEmailFallback: true,
          messageAr:
              'مزود الدخول برقم الجوال غير مفعّل حالياً في Firebase Console. يرجى تسجيل الدخول بالبريد الإلكتروني وكلمة المرور.',
          messageEn:
              'Phone authentication is not enabled in Firebase Console. Please sign in with Email & Password instead.',
        );
      case 'popup-closed-by-user':
        return const AuthException(
          code: 'popup-closed-by-user',
          suggestEmailFallback: false,
          messageAr:
              'تم إغلاق نافذة تسجيل الدخول عبر جوجل قبل الإتمام. يمكنك المحاولة مرة أخرى.',
          messageEn:
              'Google Sign-In popup was closed before completion. Please try again.',
        );
      case 'cancelled-popup-request':
        return const AuthException(
          code: 'cancelled-popup-request',
          suggestEmailFallback: false,
          messageAr:
              'تم إلغاء طلب تسجيل الدخول السابق عبر جوجل. يرجى المحاولة مرة أخرى.',
          messageEn:
              'Previous Google Sign-In request was cancelled. Please try again.',
        );
      case 'popup-blocked':
        return const AuthException(
          code: 'popup-blocked',
          suggestEmailFallback: false,
          messageAr:
              'حظر المتصفح نافذة تسجيل الدخول عبر جوجل. يرجى السماح بالنوافذ المنبثقة أو المحاولة مرة أخرى.',
          messageEn:
              'The browser blocked the Google Sign-In popup. Please allow popups or try again.',
        );
      case 'account-exists-with-different-credential':
        return const AuthException(
          code: 'account-exists-with-different-credential',
          suggestEmailFallback: true,
          messageAr:
              'يوجد حساب مسجل مسبقاً بنفس البريد الإلكتروني بطريقة دخول مختلفة. يرجى تسجيل الدخول بالبريد الإلكتروني وكلمة المرور.',
          messageEn:
              'An account already exists with this email using a different sign-in method. Please sign in with Email & Password.',
        );
      case 'quota-exceeded':
        return const AuthException(
          code: 'quota-exceeded',
          suggestEmailFallback: true,
          messageAr:
              'تم استنفاد الحصة اليومية لرسائل التحقق SMS في Firebase. يرجى المتابعة بالبريد الإلكتروني وكلمة المرور.',
          messageEn:
              'Firebase SMS quota has been exceeded for today. Please sign in with Email & Password instead.',
        );
      case 'too-many-requests':
        if (isEmailFlow) {
          return const AuthException(
            code: 'too-many-requests',
            suggestEmailFallback: false,
            messageAr:
                'تم حظر الطلبات مؤقتاً لكثرة المحاولات. يرجى الانتظار قليلاً والمحاولة مرة أخرى.',
            messageEn:
                'Too many requests from this device. Please wait a moment and try again.',
          );
        }
        return const AuthException(
          code: 'too-many-requests',
          suggestEmailFallback: true,
          messageAr:
              'تم حظر الطلبات مؤقتاً لكثرة المحاولات. يرجى الانتظار قليلاً أو المتابعة بالبريد الإلكتروني وكلمة المرور.',
          messageEn:
              'Too many SMS verification requests from this device. Please wait or sign in with Email & Password.',
        );
      case 'invalid-verification-code':
        return const AuthException(
          code: 'invalid-verification-code',
          suggestEmailFallback: false,
          messageAr:
              'رمز التحقق غير صحيح. يرجى التأكد من الرمز المكون من 6 أرقام المرسل إلى جوالك.',
          messageEn:
              'Invalid 6-digit verification code. Please check the SMS code and try again.',
        );
      case 'session-expired':
      case 'code-expired':
        return const AuthException(
          code: 'session-expired',
          suggestEmailFallback: true,
          messageAr:
              'انتهت صلاحية رمز التحقق SMS. اطلب رمزاً جديداً أو تابع بالبريد الإلكتروني وكلمة المرور.',
          messageEn:
              'SMS verification code has expired. Request a new code or sign in with Email & Password.',
        );
      case 'invalid-phone-number':
        return const AuthException(
          code: 'invalid-phone-number',
          suggestEmailFallback: false,
          messageAr:
              'رقم الجوال السعودي غير صالح (+966). تأكد من إدخال 9 أرقام تبدأ بـ 5.',
          messageEn:
              'Invalid +966 Saudi phone number. Enter 9 digits starting with 5.',
        );
      case 'captcha-check-failed':
      case 'app-not-authorized':
      case 'missing-client-identifier':
        return const AuthException(
          code: 'captcha-check-failed',
          suggestEmailFallback: true,
          messageAr:
              'تعذّر إتمام فحص الأمان (reCAPTCHA / App Check) لرسائل الجوال. يمكنك المتابعة بالبريد الإلكتروني وكلمة المرور.',
          messageEn:
              'Phone verification security check could not complete. Please sign in with Email & Password instead.',
        );
      case 'unauthorized-domain':
        return const AuthException(
          code: 'unauthorized-domain',
          suggestEmailFallback: false,
          messageAr:
              'النطاق الحالي غير مضاف إلى النطاقات المصرح بها (Authorized Domains) في Firebase Authentication.',
          messageEn:
              'This domain is not listed in Firebase Authentication Authorized Domains.',
        );
      default:
        if (isGoogleFlow) {
          return AuthException(
            code: code.isEmpty ? 'auth-error' : code,
            suggestEmailFallback: true,
            messageAr:
                'تعذّر إتمام تسجيل الدخول عبر جوجل (${e.code}). يمكنك المحاولة مرة أخرى أو المتابعة بالبريد الإلكتروني.',
            messageEn: e.message?.trim().isNotEmpty == true
                ? '${e.message!.trim()} (${e.code})'
                : 'Google Sign-In failed (${e.code}). Please try again or use Email & Password.',
          );
        }
        if (isEmailFlow) {
          return AuthException(
            code: code.isEmpty ? 'auth-error' : code,
            suggestEmailFallback: false,
            messageAr:
                'تعذّر إتمام تسجيل الدخول بالبريد الإلكتروني (${e.code}). يرجى المحاولة مرة أخرى.',
            messageEn: e.message?.trim().isNotEmpty == true
                ? '${e.message!.trim()} (${e.code})'
                : 'Email authentication failed (${e.code}).',
          );
        }
        return AuthException(
          code: code.isEmpty ? 'auth-error' : code,
          suggestEmailFallback: true,
          messageAr:
              'تعذّر إتمام التحقق عبر الجوال (${e.code}). يمكنك استخدام البريد الإلكتروني وكلمة المرور.',
          messageEn: e.message?.trim().isNotEmpty == true
              ? '${e.message!.trim()} (${e.code})'
              : 'Authentication failed (${e.code}). You can sign in with Email & Password.',
        );
    }
  }

  @override
  Future<bool> sendPhoneOtp(String phone) async {
    final e164 = normalizeQatarE164(phone);
    _autoVerifiedCredential = null;

    if (_isWeb) {
      try {
        final confirmation = await _firebaseAuth.signInWithPhoneNumber(e164);
        _webConfirmationResult = confirmation;
        _pendingVerificationId = null;
        _pendingPhoneE164 = e164;
        return true;
      } on fb_auth.FirebaseAuthException catch (e) {
        throw mapFirebaseAuthException(e);
      } on AuthException {
        rethrow;
      } on NoSuchMethodError {
        _phoneAuthUnsupportedByStub = true;
        throw UnsupportedError(
          'Phone OTP requires FirebaseAuth.signInWithPhoneNumber implementation',
        );
      }
    }

    final completer = Completer<bool>();
    // Attach silent listener immediately so synchronous verificationFailed callbacks
    // never trigger an unhandled Zone error before `await completer.future` executes.
    completer.future.ignore();
    try {
      await _firebaseAuth.verifyPhoneNumber(
        phoneNumber: e164,
        timeout: const Duration(seconds: 60),
        forceResendingToken: _resendToken,
        verificationCompleted: (fb_auth.PhoneAuthCredential credential) async {
          try {
            _autoVerifiedCredential =
                await _firebaseAuth.signInWithCredential(credential);
            _pendingPhoneE164 = e164;
            if (!completer.isCompleted) {
              completer.complete(true);
            }
          } on fb_auth.FirebaseAuthException catch (e) {
            if (!completer.isCompleted) {
              completer.completeError(mapFirebaseAuthException(e));
            }
          } catch (e) {
            if (!completer.isCompleted) {
              completer.completeError(e);
            }
          }
        },
        verificationFailed: (fb_auth.FirebaseAuthException e) {
          if (!completer.isCompleted) {
            completer.completeError(mapFirebaseAuthException(e));
          }
        },
        codeSent: (String verificationId, int? resendToken) {
          _pendingVerificationId = verificationId;
          _resendToken = resendToken;
          _pendingPhoneE164 = e164;
          if (!completer.isCompleted) {
            completer.complete(true);
          }
        },
        codeAutoRetrievalTimeout: (String verificationId) {
          _pendingVerificationId = verificationId;
          _pendingPhoneE164 = e164;
          if (!completer.isCompleted) {
            completer.complete(true);
          }
        },
      );
      return await completer.future;
    } on fb_auth.FirebaseAuthException catch (e) {
      throw mapFirebaseAuthException(e);
    } on AuthException {
      rethrow;
    } on NoSuchMethodError {
      _phoneAuthUnsupportedByStub = true;
      throw UnsupportedError(
        'Phone OTP requires FirebaseAuth.verifyPhoneNumber implementation',
      );
    }
  }

  @override
  Future<UserModel> verifyPhoneOtp(String phone, String code) async {
    if (_phoneAuthUnsupportedByStub) {
      throw UnsupportedError(
        'Phone OTP is not supported by this FirebaseAuth test stub',
      );
    }

    const arabicDigits = ['٠', '١', '٢', '٣', '٤', '٥', '٦', '٧', '٨', '٩'];
    const easternDigits = ['۰', '۱', '۲', '۳', '۴', '۵', '۶', '۷', '۸', '۹'];
    var normalizedCode = code.trim();
    for (var i = 0; i < 10; i++) {
      normalizedCode = normalizedCode.replaceAll(arabicDigits[i], '$i');
      normalizedCode = normalizedCode.replaceAll(easternDigits[i], '$i');
    }

    if (!_otpSixDigitsRegex.hasMatch(normalizedCode)) {
      throw const AuthException(
        code: 'invalid-verification-code',
        messageAr: 'يرجى إدخال رمز تحقق صحيح مكون من 6 أرقام.',
        messageEn: 'Please enter a valid 6-digit verification code.',
      );
    }

    final resolvedE164 = _pendingPhoneE164 ??
        (phone.trim().isNotEmpty ? normalizeQatarE164(phone) : '');

    try {
      late final fb_auth.UserCredential userCredential;

      if (_autoVerifiedCredential != null) {
        userCredential = _autoVerifiedCredential!;
        _autoVerifiedCredential = null;
      } else if (_isWeb) {
        final confirmation = _webConfirmationResult;
        if (confirmation == null) {
          throw const AuthException(
            code: 'session-expired',
            suggestEmailFallback: true,
            messageAr:
                'لا توجد جلسة تحقق نشطة. يرجى طلب رمز SMS جديد أولاً أو المتابعة بالبريد الإلكتروني.',
            messageEn:
                'No active phone verification session. Request an SMS code first or sign in with Email & Password.',
          );
        }
        userCredential = await confirmation.confirm(normalizedCode);
        _webConfirmationResult = null;
      } else {
        final verificationId = _pendingVerificationId;
        if (verificationId == null || verificationId.isEmpty) {
          throw const AuthException(
            code: 'session-expired',
            suggestEmailFallback: true,
            messageAr:
                'لا توجد جلسة تحقق نشطة. يرجى طلب رمز SMS جديد أولاً أو المتابعة بالبريد الإلكتروني.',
            messageEn:
                'No active phone verification session. Request an SMS code first or sign in with Email & Password.',
          );
        }
        final credential = _credentialFactory(
          verificationId: verificationId,
          smsCode: normalizedCode,
        );
        userCredential = await _firebaseAuth.signInWithCredential(credential);
        _pendingVerificationId = null;
      }

      final fbUser = userCredential.user;
      if (fbUser == null) {
        throw const AuthException(
          code: 'no-user',
          suggestEmailFallback: true,
          messageAr: 'لم يُرجع نظام المصادقة بيانات المستخدم.',
          messageEn: 'Firebase Phone Auth returned no user.',
        );
      }

      return await _hydrateOrCreateUserDoc(
        fbUser,
        fallbackPhone: resolvedE164.isNotEmpty
            ? extractQatarLocalDigits(resolvedE164)
            : null,
      );
    } on fb_auth.FirebaseAuthException catch (e) {
      throw mapFirebaseAuthException(e);
    } on AuthException {
      rethrow;
    } on NoSuchMethodError {
      _phoneAuthUnsupportedByStub = true;
      throw UnsupportedError(
        'Phone OTP requires FirebaseAuth.signInWithCredential implementation',
      );
    }
  }

  @override
  Future<UserModel> loginWithEmail(String email, String password) async {
    final trimmedEmail = email.trim();
    if (trimmedEmail.isEmpty || password.isEmpty) {
      throw ArgumentError('Email and password are required');
    }
    try {
      final credential = await _firebaseAuth.signInWithEmailAndPassword(
        email: trimmedEmail,
        password: password,
      );
      final fbUser = credential.user;
      if (fbUser == null) {
        throw StateError('FirebaseAuth sign-in returned no user');
      }
      return await _hydrateOrCreateUserDoc(fbUser, fallbackEmail: trimmedEmail);
    } on fb_auth.FirebaseAuthException catch (e) {
      throw mapFirebaseAuthException(e, isEmailFlow: true);
    }
  }

  @override
  Future<UserModel> registerWithEmail({
    required String email,
    required String password,
    String? fullName,
    String? phone,
  }) async {
    final trimmedEmail = email.trim();
    if (trimmedEmail.isEmpty || password.isEmpty) {
      throw ArgumentError('Email and password are required');
    }
    try {
      final credential = await _firebaseAuth.createUserWithEmailAndPassword(
        email: trimmedEmail,
        password: password,
      );
      final fbUser = credential.user;
      if (fbUser == null) {
        throw StateError('FirebaseAuth registration returned no user');
      }

      final cleanName = fullName?.trim();
      if (cleanName != null && cleanName.isNotEmpty) {
        try {
          await fbUser.updateDisplayName(cleanName);
        } catch (_) {
          // Non-fatal: profile hydration still uses cleanName.
        }
      }

      final registeredUser = await _hydrateOrCreateUserDoc(
        fbUser,
        fallbackEmail: trimmedEmail,
        fallbackName: cleanName,
        fallbackPhone: phone?.trim(),
      );

      try {
        try {
          await _firebaseAuth.setLanguageCode('ar');
        } catch (_) {
          // Non-fatal: continue even if language code is unsupported in stubs.
        }
        await fbUser.sendEmailVerification();
      } catch (e) {
        debugPrint('Non-fatal: initial sendEmailVerification skipped: $e');
      }

      return registeredUser;
    } on fb_auth.FirebaseAuthException catch (e) {
      throw mapFirebaseAuthException(e, isEmailFlow: true);
    }
  }

  @override
  Future<void> sendPasswordReset(String email) async {
    final trimmedEmail = email.trim();
    if (trimmedEmail.isEmpty) {
      throw ArgumentError.value(email, 'email', 'Email is required');
    }
    try {
      try {
        await _firebaseAuth.setLanguageCode('ar');
      } catch (_) {
        // Non-fatal: continue sending reset email even if language code fails.
      }
      await _firebaseAuth.sendPasswordResetEmail(email: trimmedEmail);
    } on fb_auth.FirebaseAuthException catch (e) {
      throw mapFirebaseAuthException(e, isEmailFlow: true);
    }
  }

  @override
  Future<void> sendEmailVerification() async {
    final fbUser = _firebaseAuth.currentUser;
    if (fbUser == null) {
      throw const AuthException(
        code: 'unauthenticated',
        messageAr: 'يرجى تسجيل الدخول أولاً لإرسال رابط تأكيد البريد الإلكتروني.',
        messageEn: 'Please sign in first to send a verification email.',
      );
    }
    try {
      try {
        await _firebaseAuth.setLanguageCode('ar');
      } catch (_) {
        // Non-fatal: continue sending verification email even if language code fails.
      }
      await fbUser.sendEmailVerification();
    } on fb_auth.FirebaseAuthException catch (e) {
      throw mapFirebaseAuthException(e, isEmailFlow: true);
    }
  }

  @override
  Future<bool> checkEmailVerified() async {
    final fbUser = _firebaseAuth.currentUser;
    if (fbUser == null) return false;
    try {
      await fbUser.reload();
      return _firebaseAuth.currentUser?.emailVerified ?? false;
    } on fb_auth.FirebaseAuthException catch (e) {
      throw mapFirebaseAuthException(e, isEmailFlow: true);
    }
  }

  @override
  Future<UserModel> signInWithGoogle() async {
    final provider = fb_auth.GoogleAuthProvider()
      ..addScope('email')
      ..addScope('profile')
      ..setCustomParameters({'prompt': 'select_account'});

    try {
      fb_auth.UserCredential credential;
      if (_isWeb) {
        try {
          // Use signInWithPopup as primary on Web so cross-origin Vercel <->
          // firebaseapp.com third-party storage partitioning never drops the
          // OAuth credential (unlike signInWithRedirect).
          credential = await _firebaseAuth.signInWithPopup(provider);
        } on fb_auth.FirebaseAuthException catch (e) {
          final code = e.code.toLowerCase();
          if (code == 'popup-blocked' ||
              code == 'operation-not-supported-in-this-environment') {
            await _firebaseAuth.signInWithRedirect(provider);
            throw const AuthException(
              code: 'redirect-in-progress',
              messageAr: 'جاري تحويلك لاختيار حساب جوجل...',
              messageEn: 'Redirecting to choose your Google account...',
            );
          }
          rethrow;
        }
      } else {
        credential = await _firebaseAuth.signInWithProvider(provider);
      }

      final fbUser = credential.user;
      if (fbUser == null) {
        throw const AuthException(
          code: 'no-user',
          messageAr: 'لم يُرجع نظام المصادقة عبر جوجل بيانات المستخدم.',
          messageEn: 'Google Sign-In returned no user.',
        );
      }

      return await _syncGoogleUserProfile(
        fbUser,
        additionalProfile: credential.additionalUserInfo?.profile,
      );
    } on fb_auth.FirebaseAuthException catch (e) {
      throw mapFirebaseAuthException(e, isGoogleFlow: true);
    } on AuthException {
      rethrow;
    }
  }

  static bool _isPlaceholderName(String name) {
    final trimmed = name.trim();
    if (trimmed.length < 2) return true;
    const placeholders = {
      'مستخدم رفيقك',
      'RAFEEQAK User',
      'RAFEEQAK Provider',
      'User',
    };
    return placeholders.contains(trimmed);
  }

  static String? _sanitizeFirestoreAvatarUrl(String? raw) {
    final trimmed = raw?.trim() ?? '';
    if (trimmed.isEmpty || trimmed.length > 500) return null;
    if (trimmed.startsWith('https://') ||
        trimmed.startsWith('http://') ||
        trimmed.startsWith('gs://') ||
        trimmed.startsWith('assets/')) {
      return trimmed;
    }
    return null;
  }

  static String _sanitizeFirestorePhone(String? raw) {
    final trimmed = raw?.trim() ?? '';
    if (trimmed.isEmpty) return '';
    // Matches `isValidPhone` in firestore.rules: 10-20 chars or Saudi 9-digit mobile.
    if (trimmed.length >= 10 && trimmed.length <= 20) {
      return trimmed;
    }
    if (RegExp(r'^(?:\+?966)?5[0-9]{8}$').hasMatch(trimmed)) {
      return trimmed;
    }
    return '';
  }

  Future<UserModel> _syncGoogleUserProfile(
    fb_auth.User fbUser, {
    Map<String, dynamic>? additionalProfile,
  }) async {
    final profileEmail = additionalProfile?['email']?.toString().trim();
    final googleEmailRaw = (fbUser.email?.trim().isNotEmpty == true)
        ? fbUser.email!.trim()
        : (profileEmail?.isNotEmpty == true ? profileEmail : null);
    final googleEmail =
        (googleEmailRaw != null && googleEmailRaw.length <= 100)
            ? googleEmailRaw
            : null;

    final profileName = additionalProfile?['name']?.toString().trim() ?? '';
    var googleName = (fbUser.displayName?.trim().isNotEmpty == true)
        ? fbUser.displayName!.trim()
        : profileName;
    if (googleName.isEmpty &&
        googleEmail != null &&
        googleEmail.contains('@')) {
      final emailPrefix =
          googleEmail.substring(0, googleEmail.indexOf('@')).trim();
      if (emailPrefix.length >= 2) {
        googleName = emailPrefix;
      }
    }
    if (googleName.length > 100) {
      googleName = googleName.substring(0, 100);
    }
    if (googleName.length < 2) {
      googleName = '';
    }

    final profilePicture = additionalProfile?['picture']?.toString().trim();
    final rawPhoto = (fbUser.photoURL?.trim().isNotEmpty == true)
        ? fbUser.photoURL!.trim()
        : profilePicture;
    final googlePhoto = _sanitizeFirestoreAvatarUrl(rawPhoto);

    final googlePhone = _sanitizeFirestorePhone(fbUser.phoneNumber);

    try {
      final existing = await _userStore.getUserDoc(fbUser.uid);
      if (existing != null) {
        final data = Map<String, dynamic>.from(existing);
        data['id'] = fbUser.uid;

        final patch = <String, dynamic>{};
        final existingEmail = data['email']?.toString().trim() ?? '';
        if (existingEmail.isEmpty && googleEmail != null) {
          patch['email'] = googleEmail;
          data['email'] = googleEmail;
        }
        final existingAvatar = data['avatarUrl']?.toString().trim() ?? '';
        if (existingAvatar.isEmpty && googlePhoto != null) {
          patch['avatarUrl'] = googlePhoto;
          data['avatarUrl'] = googlePhoto;
        }
        final existingName = data['fullName']?.toString().trim() ?? '';
        if (_isPlaceholderName(existingName) && googleName.length >= 2) {
          patch['fullName'] = googleName;
          data['fullName'] = googleName;
        }
        final existingPhone = data['phone']?.toString().trim() ?? '';
        if (existingPhone.isEmpty && googlePhone.isNotEmpty) {
          patch['phone'] = googlePhone;
          data['phone'] = googlePhone;
        }

        if (patch.isNotEmpty) {
          patch['updatedAt'] = FieldValue.serverTimestamp();
          try {
            await _userStore.setUserDoc(fbUser.uid, patch, merge: true);
          } on FirebaseException catch (e) {
            debugPrint(
              'Firestore users/${fbUser.uid} Google profile merge skipped (${e.code}): ${e.message}',
            );
          }
        }

        final status = (data['accountStatus'] ?? 'active').toString().trim();
        _lastAccountStatus = status.isNotEmpty ? status : 'active';
        _lastSuspensionReason = data['suspensionReason']?.toString();
        return UserModel.fromJson(data);
      }
    } on FirebaseException catch (e) {
      debugPrint(
        'Firestore users/${fbUser.uid} read skipped (${e.code}): ${e.message}',
      );
    }

    // New user: strictly satisfies `users/{userId}` create rule in firestore.rules
    // (rating == 0.0, walletBalance == 0.0, isVerified == false, completedRides/Parcels == 0).
    final newUser = UserModel(
      id: fbUser.uid,
      fullName: googleName,
      phone: googlePhone,
      email: googleEmail,
      avatarUrl: googlePhoto ?? '',
      gender: UserGender.preferNotToSay,
      isVerified: false,
      idVerificationStatus: IdVerificationStatus.unverified,
      nationalId: null,
      walletBalance: 0.0,
      rating: 0.0,
      completedRides: 0,
      completedParcels: 0,
    );

    final payload = Map<String, dynamic>.from(newUser.toJson())
      ..['accountStatus'] = 'active'
      ..['createdAt'] = FieldValue.serverTimestamp()
      ..['updatedAt'] = FieldValue.serverTimestamp();
    try {
      await _userStore.setUserDoc(fbUser.uid, payload, merge: true);
    } on FirebaseException catch (e) {
      debugPrint(
        'Firestore users/${fbUser.uid} Google create skipped (${e.code}): ${e.message}',
      );
    }
    _lastAccountStatus = 'active';
    _lastSuspensionReason = null;
    return newUser;
  }

  @override
  Future<bool> isSignedIn() async {
    return _firebaseAuth.currentUser != null;
  }

  @override
  Future<String?> currentUid() async {
    return _firebaseAuth.currentUser?.uid;
  }

  @override
  Future<UserModel?> getCurrentUser() async {
    if (_isWeb) {
      try {
        final redirectResult = await _firebaseAuth.getRedirectResult();
        final redirectUser = redirectResult.user;
        if (redirectUser != null) {
          return await _syncGoogleUserProfile(
            redirectUser,
            additionalProfile: redirectResult.additionalUserInfo?.profile,
          );
        }
      } catch (e) {
        debugPrint('Web getRedirectResult skipped: $e');
      }
    }
    final fbUser = _firebaseAuth.currentUser;
    if (fbUser == null) return null;
    return _hydrateOrCreateUserDoc(fbUser);
  }

  Future<UserModel> _hydrateOrCreateUserDoc(
    fb_auth.User fbUser, {
    String? fallbackEmail,
    String? fallbackName,
    String? fallbackPhone,
  }) async {
    try {
      final existing = await _userStore.getUserDoc(fbUser.uid);
      if (existing != null) {
        final data = Map<String, dynamic>.from(existing);
        data['id'] = fbUser.uid;
        final status = (data['accountStatus'] ?? 'active').toString().trim();
        _lastAccountStatus = status.isNotEmpty ? status : 'active';
        _lastSuspensionReason = data['suspensionReason']?.toString();
        return UserModel.fromJson(data);
      }
    } on FirebaseException catch (e) {
      debugPrint(
        'Firestore users/${fbUser.uid} read skipped (${e.code}): ${e.message}',
      );
    }

    final effectiveEmail = (fbUser.email ?? fallbackEmail)?.trim();
    final trimmedFallbackName = fallbackName?.trim() ?? '';
    final trimmedDisplayName = fbUser.displayName?.trim() ?? '';
    var resolvedFullName = trimmedFallbackName.isNotEmpty
        ? trimmedFallbackName
        : trimmedDisplayName;
    if (resolvedFullName.isEmpty &&
        effectiveEmail != null &&
        effectiveEmail.contains('@')) {
      final emailPrefix =
          effectiveEmail.substring(0, effectiveEmail.indexOf('@')).trim();
      if (emailPrefix.length >= 2) {
        resolvedFullName =
            emailPrefix.length > 100 ? emailPrefix.substring(0, 100) : emailPrefix;
      }
    }

    final trimmedFallbackPhone = fallbackPhone?.trim() ?? '';
    final resolvedPhone = trimmedFallbackPhone.isNotEmpty
        ? trimmedFallbackPhone
        : (fbUser.phoneNumber != null
            ? extractQatarLocalDigits(fbUser.phoneNumber!)
            : '');

    final newUser = UserModel(
      id: fbUser.uid,
      fullName: resolvedFullName,
      phone: resolvedPhone,
      email: effectiveEmail,
      gender: UserGender.preferNotToSay,
      isVerified: false,
      idVerificationStatus: IdVerificationStatus.unverified,
      nationalId: null,
      walletBalance: 0.0,
      rating: 0.0,
      completedRides: 0,
      completedParcels: 0,
    );

    final payload = Map<String, dynamic>.from(newUser.toJson())
      ..['createdAt'] = FieldValue.serverTimestamp()
      ..['updatedAt'] = FieldValue.serverTimestamp();
    try {
      await _userStore.setUserDoc(fbUser.uid, payload, merge: true);
    } on FirebaseException catch (e) {
      debugPrint(
        'Firestore users/${fbUser.uid} write skipped (${e.code}): ${e.message}',
      );
    }
    return newUser;
  }

  @override
  Future<UserModel> updateProfile(UserModel user) async {
    final uid = _firebaseAuth.currentUser?.uid;
    if (uid == null) {
      throw StateError('Authentication required to update profile');
    }

    // Restrict client updates strictly to editable profile attributes so
    // verification flags and financial fields remain server-authoritative.
    // Firestore security rules limit `avatarUrl` to <= 500 chars; inline base64
    // data URIs are persisted locally via SharedPreferences while short URLs /
    // preset identifiers sync directly to Firestore.
    final rawAvatar = user.avatarUrl;
    final canSyncAvatarToFirestore = rawAvatar == null || rawAvatar.length <= 500;
    final safeProfileUpdate = <String, dynamic>{
      'id': uid,
      'fullName': user.fullName,
      'phone': user.phone,
      'gender': user.gender.name,
      if (canSyncAvatarToFirestore) 'avatarUrl': rawAvatar,
      'governorate': user.governorate,
      'city': user.city,
      'birthDate': user.birthDate,
      'email': user.email,
      'emergencyContactName': user.emergencyContactName,
      'emergencyContactPhone': user.emergencyContactPhone,
      'occupation': user.occupation,
      'smokingPreference': user.smokingPreference,
      'tripVibe': user.tripVibe,
      'ladiesOnlyPreference': user.ladiesOnlyPreference,
      'updatedAt': FieldValue.serverTimestamp(),
    };

    await _userStore.setUserDoc(uid, safeProfileUpdate, merge: true);
    final refreshed = await _userStore.getUserDoc(uid);
    if (refreshed != null) {
      final data = Map<String, dynamic>.from(refreshed);
      data['id'] = uid;
      final parsed = UserModel.fromJson(data);
      if (!canSyncAvatarToFirestore) {
        return parsed.copyWith(avatarUrl: rawAvatar);
      }
      return parsed;
    }
    return user.copyWith(id: uid);
  }

  static bool _isValidMediaUrl(String value) {
    final trimmed = value.trim();
    return trimmed.length >= 8 &&
        trimmed.length <= 1000 &&
        (trimmed.startsWith('https://') ||
            trimmed.startsWith('http://') ||
            trimmed.startsWith('gs://'));
  }

  @override
  Future<bool> submitNationalId({
    required String nationalId,
    required String idFrontImage,
    required String idBackImage,
    String selfieImage = '',
  }) async {
    final uid = _firebaseAuth.currentUser?.uid;
    if (uid == null) {
      throw StateError('Authentication required to submit National ID / Iqama verification');
    }

    final trimmedQid = nationalId.trim();
    if (!isValidQatarQid(trimmedQid)) {
      throw ArgumentError.value(
        nationalId,
        'nationalId',
        'Saudi National ID / Iqama must be 10 numeric digits',
      );
    }

    final cleanFront = idFrontImage.trim();
    final cleanBack = idBackImage.trim();
    final cleanSelfie = selfieImage.trim();

    String resolvedFullName =
        _firebaseAuth.currentUser?.displayName?.trim() ?? '';
    if (resolvedFullName.length < 2) {
      try {
        final existingUserDoc = await _userStore.getUserDoc(uid);
        final docName = existingUserDoc?['fullName']?.toString().trim() ?? '';
        if (docName.length >= 2) {
          resolvedFullName = docName;
        }
      } catch (_) {
        // Fallback below when user doc is unreadable.
      }
    }
    if (resolvedFullName.length < 2) {
      resolvedFullName = 'RAFEEQAK Provider';
    }

    // Check whether provider_verifications/{uid} already exists so resubmissions
    // omit immutable `createdAt` (required by firestore.rules update rule).
    bool isExistingVerification = false;
    final store = _userStore;
    if (store is FirebaseLiveAuthUserStore) {
      try {
        final existing =
            await (store as FirebaseLiveAuthUserStore).getProviderVerificationDoc(uid);
        isExistingVerification = existing != null;
      } catch (_) {
        isExistingVerification = false;
      }
    }

    // Strictly complies with `isValidProviderVerification` in `firestore.rules`.
    final verificationDoc = <String, dynamic>{
      'id': uid,
      'providerId': uid,
      'fullName': resolvedFullName,
      'qidNumber': trimmedQid,
      'qidFrontUrl': cleanFront,
      'qidBackUrl': cleanBack,
      if (cleanSelfie.isNotEmpty) 'selfieUrl': cleanSelfie,
      'status': 'pending',
      if (!isExistingVerification) 'createdAt': FieldValue.serverTimestamp(),
      'updatedAt': FieldValue.serverTimestamp(),
    };

    await _userStore.setProviderVerificationDoc(
      uid,
      verificationDoc,
      merge: true,
    );

    final userPatch = <String, dynamic>{
      'id': uid,
      'nationalId': trimmedQid,
      'idVerificationStatus': IdVerificationStatus.underReview.name,
      if (_isValidMediaUrl(cleanFront)) 'idFrontImage': cleanFront,
      if (_isValidMediaUrl(cleanBack)) 'idBackImage': cleanBack,
      if (_isValidMediaUrl(cleanSelfie)) 'selfieImage': cleanSelfie,
      'updatedAt': FieldValue.serverTimestamp(),
    };

    await _userStore.setUserDoc(
      uid,
      userPatch,
      merge: true,
    );
    return true;
  }

  @override
  Future<void> deleteAccount({String? reason}) async {
    final fbUser = _firebaseAuth.currentUser;
    if (fbUser == null) {
      throw const AuthException(
        code: 'unauthenticated',
        messageAr: 'يرجى تسجيل الدخول أولاً لحذف الحساب.',
        messageEn: 'Authentication is required to delete your account.',
      );
    }

    try {
      await _callableClient.call('deleteUserAccount', <String, dynamic>{
        if (reason != null && reason.trim().isNotEmpty) 'reason': reason.trim(),
      });
    } on WorksiteRepositoryException catch (e) {
      if (e.code == 'failed-precondition') {
        throw AuthException(
          code: 'failed-precondition',
          messageAr:
              'لا يمكن حذف الحساب حالياً لوجود طلبات توريد نشطة مرتبطة بحسابك. يرجى إتمامها أو تسويتها أولاً.',
          messageEn: e.messageEn.isNotEmpty
              ? e.messageEn
              : 'Cannot delete account while active worksite supply requests are in progress.',
        );
      }
      throw AuthException(
        code: e.code,
        messageAr: e.messageAr,
        messageEn: e.messageEn,
      );
    }

    try {
      await _firebaseAuth.signOut();
    } catch (_) {
      // Server already deleted Firebase Auth record; ignore local signOut cleanup errors.
    }
    _webConfirmationResult = null;
    _pendingVerificationId = null;
    _pendingPhoneE164 = null;
    _autoVerifiedCredential = null;
  }

  @override
  Future<void> signOut() async {
    _webConfirmationResult = null;
    _pendingVerificationId = null;
    _pendingPhoneE164 = null;
    _autoVerifiedCredential = null;
    await _firebaseAuth.signOut();
  }
}
