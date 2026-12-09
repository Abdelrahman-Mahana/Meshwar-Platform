import 'package:firebase_auth/firebase_auth.dart' as fb_auth;
import 'package:flutter_test/flutter_test.dart';

import 'package:mashwar/data/models/user_model.dart';
import 'package:mashwar/data/repositories/contracts/i_auth_repository.dart';
import 'package:mashwar/data/repositories/implementations/auth_repository_impl.dart';
import 'package:mashwar/data/repositories/implementations/firebase/firebase_auth_repository.dart';
import 'package:mashwar/state/auth_provider.dart';

class _FakeGoogleAuthRepository extends IAuthRepository {
  UserModel? userToReturn;
  Object? errorToThrow;
  int signInWithGoogleCalls = 0;

  @override
  Future<UserModel> signInWithGoogle() async {
    signInWithGoogleCalls++;
    if (errorToThrow != null) throw errorToThrow!;
    return userToReturn!;
  }

  @override
  Future<bool> sendPhoneOtp(String phone) async => false;

  @override
  Future<UserModel> verifyPhoneOtp(String phone, String code) =>
      throw UnimplementedError();

  @override
  Future<UserModel> loginWithEmail(String email, String password) =>
      throw UnimplementedError();

  @override
  Future<UserModel> registerWithEmail({
    required String email,
    required String password,
    String? fullName,
    String? phone,
  }) =>
      throw UnimplementedError();

  @override
  Future<void> sendPasswordReset(String email) async {}

  @override
  Future<bool> isSignedIn() async => false;

  @override
  Future<String?> currentUid() async => null;

  @override
  Future<UserModel?> getCurrentUser() async => null;

  @override
  Future<UserModel> updateProfile(UserModel user) async => user;

  @override
  Future<bool> submitNationalId({
    required String nationalId,
    required String idFrontImage,
    required String idBackImage,
    required String selfieImage,
  }) async =>
      false;

  @override
  Future<void> deleteAccount({String? reason}) async {}

  @override
  Future<void> signOut() async {}
}

/// Minimal subclass that does NOT override `signInWithGoogle()` to verify
/// backward compatibility of the default method body on `IAuthRepository`.
class _LegacyAuthRepoStub extends IAuthRepository {
  @override
  Future<bool> sendPhoneOtp(String phone) async => false;

  @override
  Future<UserModel> verifyPhoneOtp(String phone, String code) =>
      throw UnimplementedError();

  @override
  Future<UserModel> loginWithEmail(String email, String password) =>
      throw UnimplementedError();

  @override
  Future<UserModel> registerWithEmail({
    required String email,
    required String password,
    String? fullName,
    String? phone,
  }) =>
      throw UnimplementedError();

  @override
  Future<void> sendPasswordReset(String email) async {}

  @override
  Future<bool> isSignedIn() async => false;

  @override
  Future<String?> currentUid() async => null;

  @override
  Future<UserModel?> getCurrentUser() async => null;

  @override
  Future<UserModel> updateProfile(UserModel user) async => user;

  @override
  Future<bool> submitNationalId({
    required String nationalId,
    required String idFrontImage,
    required String idBackImage,
    required String selfieImage,
  }) async =>
      false;

  @override
  Future<void> deleteAccount({String? reason}) async {}

  @override
  Future<void> signOut() async {}
}

class _InMemoryUserStore implements FirebaseAuthUserStore {
  final Map<String, Map<String, dynamic>> docs = {};
  final List<Map<String, dynamic>> writeLog = [];

  @override
  Future<Map<String, dynamic>?> getUserDoc(String uid) async {
    final doc = docs[uid];
    return doc == null ? null : Map<String, dynamic>.from(doc);
  }

  @override
  Future<void> setUserDoc(
    String uid,
    Map<String, dynamic> data, {
    bool merge = true,
  }) async {
    writeLog.add(Map<String, dynamic>.from(data));
    if (merge && docs.containsKey(uid)) {
      docs[uid] = {...docs[uid]!, ...data};
    } else {
      docs[uid] = Map<String, dynamic>.from(data);
    }
  }

  @override
  Future<void> setProviderVerificationDoc(
    String uid,
    Map<String, dynamic> data, {
    bool merge = true,
  }) async {}
}

class _FakeFbUser implements fb_auth.User {
  @override
  final String uid;
  @override
  final String? displayName;
  @override
  final String? email;
  @override
  final String? photoURL;
  @override
  final String? phoneNumber;

  _FakeFbUser({
    required this.uid,
    this.displayName,
    this.email,
    this.photoURL,
    this.phoneNumber,
  });

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _FakeAdditionalUserInfo implements fb_auth.AdditionalUserInfo {
  @override
  final Map<String, dynamic>? profile;

  _FakeAdditionalUserInfo({this.profile});

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _FakeUserCredential implements fb_auth.UserCredential {
  @override
  final fb_auth.User? user;
  @override
  final fb_auth.AdditionalUserInfo? additionalUserInfo;

  _FakeUserCredential({this.user, this.additionalUserInfo});

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _FakeFirebaseAuth implements fb_auth.FirebaseAuth {
  fb_auth.User? _currentUser;
  fb_auth.UserCredential? popupResult;
  fb_auth.UserCredential? providerResult;
  fb_auth.UserCredential? redirectResult;
  Object? popupError;
  Object? providerError;
  int signInWithPopupCalls = 0;
  int signInWithRedirectCalls = 0;
  int signInWithProviderCalls = 0;

  @override
  fb_auth.User? get currentUser => _currentUser;

  @override
  Future<fb_auth.UserCredential> signInWithPopup(
    fb_auth.AuthProvider provider,
  ) async {
    signInWithPopupCalls++;
    if (popupError != null) throw popupError!;
    _currentUser = popupResult?.user;
    return popupResult!;
  }

  @override
  Future<void> signInWithRedirect(fb_auth.AuthProvider provider) async {
    signInWithRedirectCalls++;
  }

  @override
  Future<fb_auth.UserCredential> getRedirectResult() async {
    if (redirectResult != null) {
      _currentUser = redirectResult!.user;
      return redirectResult!;
    }
    return _FakeUserCredential(user: null);
  }

  @override
  Future<fb_auth.UserCredential> signInWithProvider(
    fb_auth.AuthProvider provider,
  ) async {
    signInWithProviderCalls++;
    if (providerError != null) throw providerError!;
    _currentUser = providerResult?.user;
    return providerResult!;
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

void main() {
  group('AuthProvider.signInWithGoogle', () {
    test('populates Google profile fields, sets authMethod=google and isAuthenticated=true', () async {
      final fakeRepo = _FakeGoogleAuthRepository()
        ..userToReturn = const UserModel(
          id: 'google_uid_01',
          fullName: 'سارة القحطاني',
          phone: '+966512345678',
          email: 'sara.q@gmail.com',
          avatarUrl: 'https://lh3.googleusercontent.com/a/sara-avatar',
          gender: UserGender.preferNotToSay,
        );

      final provider = AuthProvider.forTesting(
        authRepository: fakeRepo,
        status: AuthStatus.unauthenticated,
        useDevMockAuth: false,
      );

      final ok = await provider.signInWithGoogle();

      expect(ok, isTrue);
      expect(fakeRepo.signInWithGoogleCalls, 1);
      expect(provider.authMethod, 'google');
      expect(provider.isAuthenticated, isTrue);
      expect(provider.status, AuthStatus.authenticated);
      expect(provider.isLoading, isFalse);
      expect(provider.user.id, 'google_uid_01');
      expect(provider.user.fullName, 'سارة القحطاني');
      expect(provider.user.email, 'sara.q@gmail.com');
      expect(
        provider.user.avatarUrl,
        'https://lh3.googleusercontent.com/a/sara-avatar',
      );
      expect(provider.email, 'sara.q@gmail.com');
      expect(provider.phoneNumber, '+966512345678');
      expect(provider.lastError, isNull);
      expect(provider.lastAuthException, isNull);

      provider.dispose();
    });

    test('works with AuthRepositoryImpl dev mock returning realistic Saudi user', () async {
      final devRepo = AuthRepositoryImpl(allowDevMocks: true);
      final provider = AuthProvider.forTesting(
        authRepository: devRepo,
        status: AuthStatus.unauthenticated,
        useDevMockAuth: true,
      );

      final ok = await provider.signInWithGoogle();

      expect(ok, isTrue);
      expect(provider.authMethod, 'google');
      expect(provider.isAuthenticated, isTrue);
      expect(provider.user.fullName, 'عبدالرحمن العتيبي');
      expect(provider.user.email, 'abdulrahman.google@mashwar.sa');
      expect(provider.user.avatarUrl, '');
      expect(provider.user.governorate, 'الرياض');

      provider.dispose();
    });

    test('handles AuthException cleanly without authenticating', () async {
      final fakeRepo = _FakeGoogleAuthRepository()
        ..errorToThrow = const AuthException(
          code: 'popup-closed-by-user',
          messageAr: 'تم إغلاق نافذة تسجيل الدخول عبر جوجل.',
          messageEn: 'Google Sign-In popup was closed.',
        );

      final provider = AuthProvider.forTesting(
        authRepository: fakeRepo,
        status: AuthStatus.unauthenticated,
        useDevMockAuth: false,
      );

      final ok = await provider.signInWithGoogle();

      expect(ok, isFalse);
      expect(provider.isAuthenticated, isFalse);
      expect(provider.isLoading, isFalse);
      expect(provider.lastAuthException, isNotNull);
      expect(provider.lastAuthException!.code, 'popup-closed-by-user');
      expect(
        provider.localizedError(isArabic: true),
        'تم إغلاق نافذة تسجيل الدخول عبر جوجل.',
      );
      expect(
        provider.localizedError(isArabic: false),
        'Google Sign-In popup was closed.',
      );

      provider.dispose();
    });
  });

  group('IAuthRepository default signInWithGoogle', () {
    test('legacy mock without override throws operation-not-allowed AuthException', () async {
      final legacy = _LegacyAuthRepoStub();
      await expectLater(
        legacy.signInWithGoogle(),
        throwsA(
          isA<AuthException>().having(
            (e) => e.code,
            'code',
            'operation-not-allowed',
          ),
        ),
      );
    });
  });

  group('FirebaseAuthRepository Google Sign-In & Profile Sync', () {
    test('creates Firestore user doc on Web popup with firestore.rules-compliant defaults', () async {
      final store = _InMemoryUserStore();
      final fbAuth = _FakeFirebaseAuth()
        ..popupResult = _FakeUserCredential(
          user: _FakeFbUser(
            uid: 'uid_google_new',
            displayName: 'خالد الدوسري',
            email: 'khalid@gmail.com',
            photoURL: 'https://lh3.googleusercontent.com/a/khalid',
            phoneNumber: '+966501112233',
          ),
        );

      final repo = FirebaseAuthRepository.withUserStore(
        firebaseAuth: fbAuth,
        userStore: store,
        isWebOverride: true,
      );

      final user = await repo.signInWithGoogle();

      expect(fbAuth.signInWithPopupCalls, 1);
      expect(user.id, 'uid_google_new');
      expect(user.fullName, 'خالد الدوسري');
      expect(user.email, 'khalid@gmail.com');
      expect(user.avatarUrl, 'https://lh3.googleusercontent.com/a/khalid');
      expect(user.phone, '+966501112233');
      expect(user.isVerified, isFalse);
      expect(user.walletBalance, 0.0);
      expect(user.rating, 0.0);

      final savedDoc = store.docs['uid_google_new']!;
      expect(savedDoc['id'], 'uid_google_new');
      expect(savedDoc['fullName'], 'خالد الدوسري');
      expect(savedDoc['email'], 'khalid@gmail.com');
      expect(savedDoc['avatarUrl'], 'https://lh3.googleusercontent.com/a/khalid');
      expect(savedDoc['accountStatus'], 'active');
      expect(savedDoc['isVerified'], isFalse);
      expect(savedDoc['idVerificationStatus'], 'unverified');
      expect(savedDoc['walletBalance'], 0.0);
      expect(savedDoc['rating'], 0.0);
      expect(savedDoc['completedRides'], 0);
      expect(savedDoc['completedParcels'], 0);
    });

    test('existing user on Mobile merges only missing fields and preserves verified/wallet/rating', () async {
      final store = _InMemoryUserStore();
      store.docs['uid_existing'] = {
        'id': 'uid_existing',
        'fullName': 'محمد الشمري',
        'phone': '+966559998877',
        'email': '',
        'avatarUrl': '',
        'gender': 'male',
        'isVerified': true,
        'idVerificationStatus': 'verified',
        'accountStatus': 'active',
        'walletBalance': 250.5,
        'rating': 4.9,
        'completedRides': 14,
        'completedParcels': 3,
      };

      final fbAuth = _FakeFirebaseAuth()
        ..providerResult = _FakeUserCredential(
          user: _FakeFbUser(
            uid: 'uid_existing',
            displayName: 'Google Display Name',
            email: 'mohammed@gmail.com',
            photoURL: 'https://lh3.googleusercontent.com/a/mohammed',
          ),
        );

      final repo = FirebaseAuthRepository.withUserStore(
        firebaseAuth: fbAuth,
        userStore: store,
        isWebOverride: false,
      );

      final user = await repo.signInWithGoogle();

      expect(fbAuth.signInWithProviderCalls, 1);
      // Existing verified data MUST NOT be overwritten
      expect(user.fullName, 'محمد الشمري');
      expect(user.isVerified, isTrue);
      expect(user.walletBalance, 250.5);
      expect(user.rating, 4.9);
      expect(user.completedRides, 14);
      // Missing fields merged cleanly
      expect(user.email, 'mohammed@gmail.com');
      expect(user.avatarUrl, 'https://lh3.googleusercontent.com/a/mohammed');

      // Patch written to Firestore must NOT touch protected fields
      expect(store.writeLog.length, 1);
      final patch = store.writeLog.single;
      expect(patch['email'], 'mohammed@gmail.com');
      expect(patch['avatarUrl'], 'https://lh3.googleusercontent.com/a/mohammed');
      expect(patch.containsKey('fullName'), isFalse);
      expect(patch.containsKey('walletBalance'), isFalse);
      expect(patch.containsKey('isVerified'), isFalse);
      expect(patch.containsKey('rating'), isFalse);
    });

    test('Web popup-blocked falls back to signInWithRedirect and getCurrentUser syncs redirect result', () async {
      final store = _InMemoryUserStore();
      final fbAuth = _FakeFirebaseAuth()
        ..popupError = fb_auth.FirebaseAuthException(code: 'popup-blocked')
        ..redirectResult = _FakeUserCredential(
          user: _FakeFbUser(
            uid: 'uid_redirect',
            displayName: null,
            email: 'noura.redirect@gmail.com',
            photoURL: null,
          ),
          additionalUserInfo: _FakeAdditionalUserInfo(
            profile: {
              'name': 'نورة السبيعي',
              'picture': 'https://lh3.googleusercontent.com/a/noura',
            },
          ),
        );

      final repo = FirebaseAuthRepository.withUserStore(
        firebaseAuth: fbAuth,
        userStore: store,
        isWebOverride: true,
      );

      await expectLater(
        repo.signInWithGoogle(),
        throwsA(
          isA<AuthException>().having(
            (e) => e.code,
            'code',
            'redirect-in-progress',
          ),
        ),
      );
      expect(fbAuth.signInWithRedirectCalls, 1);

      final synced = await repo.getCurrentUser();
      expect(synced, isNotNull);
      expect(synced!.id, 'uid_redirect');
      expect(synced.fullName, 'نورة السبيعي');
      expect(synced.email, 'noura.redirect@gmail.com');
      expect(synced.avatarUrl, 'https://lh3.googleusercontent.com/a/noura');
    });

    test('maps Google FirebaseAuthException codes to bilingual AuthExceptions', () {
      const codes = [
        'popup-closed-by-user',
        'cancelled-popup-request',
        'unauthorized-domain',
        'operation-not-allowed',
        'account-exists-with-different-credential',
        'network-request-failed',
      ];
      for (final code in codes) {
        final mapped = FirebaseAuthRepository.mapFirebaseAuthException(
          fb_auth.FirebaseAuthException(code: code),
          isGoogleFlow: true,
        );
        expect(mapped.code, code);
        expect(mapped.messageAr.trim(), isNotEmpty);
        expect(mapped.messageEn.trim(), isNotEmpty);
      }
    });
  });
}
