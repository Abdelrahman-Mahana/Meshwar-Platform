import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mashwar/core/config/app_environment.dart';
import 'package:mashwar/data/models/board_ad_model.dart';
import 'package:mashwar/data/models/booking_model.dart';
import 'package:mashwar/data/models/chat_message_model.dart';
import 'package:mashwar/data/models/parcel_model.dart';
import 'package:mashwar/data/models/ride_model.dart';
import 'package:mashwar/data/models/user_model.dart';
import 'package:mashwar/data/models/worksite_models.dart';
import 'package:mashwar/data/repositories/app_repositories.dart';
import 'package:mashwar/data/repositories/contracts/i_auth_repository.dart';
import 'package:mashwar/data/repositories/contracts/i_board_repository.dart';
import 'package:mashwar/data/repositories/contracts/i_chat_repository.dart';
import 'package:mashwar/data/repositories/contracts/i_parcels_repository.dart';
import 'package:mashwar/data/repositories/contracts/i_rides_repository.dart';
import 'package:mashwar/data/repositories/implementations/provider_repository_impl.dart';
import 'package:mashwar/data/repositories/implementations/worksite_repository_impl.dart';
import 'package:mashwar/screens/board/board_extra_screens.dart';
import 'package:mashwar/screens/board/make_offer_sheet.dart';
import 'package:mashwar/screens/booking/booking_waiting_screen.dart';
import 'package:mashwar/screens/chat/chat_screen.dart';
import 'package:mashwar/screens/driver/driver_rides_management_screens.dart';
import 'package:mashwar/screens/main_nav_shell.dart';
import 'package:mashwar/screens/trip/active_trip_screen.dart';
import 'package:mashwar/screens/worksite/work_request_details_screen.dart';
import 'package:mashwar/state/auth_provider.dart';
import 'package:mashwar/state/board_provider.dart';
import 'package:mashwar/state/chat_provider.dart';
import 'package:mashwar/state/parcels_provider.dart';
import 'package:mashwar/state/rides_provider.dart';
import 'package:mashwar/state/settings_provider.dart';
import 'package:mashwar/state/worksite_provider.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _TestAuthRepo implements IAuthRepository {
  UserModel? _user;
  _TestAuthRepo(this._user);

  @override
  bool get isPhoneOtpSupported => false;

  @override
  Future<String?> currentUid() async => _user?.id;

  @override
  Future<void> deleteAccount({String? reason}) async {
    _user = null;
  }

  @override
  Future<UserModel?> getCurrentUser() async => _user;

  @override
  Future<bool> isSignedIn() async => _user != null;

  @override
  Future<UserModel> loginWithEmail(String email, String password) async =>
      _user!;

  @override
  Future<UserModel> registerWithEmail({
    required String email,
    required String password,
    String? fullName,
    String? phone,
  }) async =>
      _user!;

  @override
  Future<void> sendPasswordReset(String email) async {}

  @override
  Future<bool> sendPhoneOtp(String phone) async => false;

  @override
  Future<void> signOut() async {
    _user = null;
  }

  @override
  Future<bool> submitNationalId({
    required String nationalId,
    required String idFrontImage,
    required String idBackImage,
    required String selfieImage,
  }) async =>
      true;

  @override
  Future<UserModel> updateProfile(UserModel user) async {
    _user = user;
    return user;
  }

  @override
  Future<UserModel> verifyPhoneOtp(String phone, String code) async => _user!;
}

class _NoopChatRepo implements IChatRepository {
  @override
  void clearSessionCache() {}

  @override
  Future<List<ChatMessageModel>> getMessages(
    String conversationId, {
    String? peerName,
    String? routeContext,
  }) async =>
      const [];

  @override
  Future<void> markConversationRead({
    required String conversationId,
    required String userId,
  }) async {}

  @override
  Future<ChatMessageModel> sendMessage({
    required String conversationId,
    required String senderId,
    required String senderName,
    required String text,
    String? attachmentUrl,
    String? attachmentName,
    String? attachmentType,
    int? attachmentSizeBytes,
    String? recipientId,
    String? recipientName,
    String? tripRoute,
    String? contextType,
    String? contextId,
  }) async {
    return ChatMessageModel(
      id: 'msg_1',
      conversationId: conversationId,
      senderId: senderId,
      senderName: senderName,
      text: text,
      timestamp: DateTime.now().toUtc(),
      attachmentUrl: attachmentUrl,
      attachmentName: attachmentName,
      attachmentType: attachmentType,
      attachmentSizeBytes: attachmentSizeBytes,
    );
  }

  @override
  Stream<List<ChatMessageModel>> streamMessages(String conversationId) =>
      const Stream.empty();

  @override
  Stream<List<ConversationSummary>> streamMyConversations(String userId) =>
      const Stream.empty();
}

class _TwoPartyRidesRepo implements IRidesRepository, IRidesLiveRepository {
  final List<RideModel> _rides = [];
  final List<BookingModel> _bookings = [];
  final String activeUserId;

  _TwoPartyRidesRepo({required this.activeUserId});

  void seedBooking(BookingModel booking) {
    _bookings.removeWhere((b) => b.id == booking.id);
    _bookings.insert(0, booking);
  }

  @override
  Future<List<RideModel>> searchRides({
    required String fromCity,
    required String toCity,
    String? date,
    int? seats,
    bool? isLadiesOnly,
  }) async {
    return _rides
        .where((r) => r.status != 'cancelled' && r.status != 'completed')
        .toList();
  }

  @override
  Future<RideModel?> getRideDetails(String rideId) async {
    for (final r in _rides) {
      if (r.id == rideId) return r;
    }
    return null;
  }

  @override
  Future<RideModel> publishRide(RideModel ride) async {
    _rides.removeWhere((r) => r.id == ride.id);
    _rides.insert(0, ride);
    return ride;
  }

  @override
  Future<List<RideModel>> getMyDriverRides() async =>
      _rides.where((r) => r.driverId == activeUserId).toList();

  @override
  Future<List<RideModel>> getMyBookedRides() async {
    final bookedIds = _bookings
        .where(
          (b) =>
              b.passengerId == activeUserId &&
              b.status != BookingStatus.cancelled,
        )
        .map((b) => b.rideId)
        .toSet();
    return _rides.where((r) => bookedIds.contains(r.id)).toList();
  }

  @override
  Future<List<BookingModel>> getBookingsForMyRides(String driverId) async =>
      _bookings.where((b) => b.driverId == driverId.trim()).toList();

  @override
  Stream<List<RideModel>> streamPublicRides() => Stream.value(_rides);

  @override
  Stream<List<RideModel>> streamMyDriverRides(String driverId) => Stream.value(
        _rides.where((r) => r.driverId == driverId.trim()).toList(),
      );

  @override
  Stream<List<BookingModel>> streamPassengerBookings(String passengerId) =>
      Stream.value(
        _bookings.where((b) => b.passengerId == passengerId.trim()).toList(),
      );

  @override
  Stream<List<BookingModel>> streamDriverBookings(String driverId) =>
      Stream.value(
        _bookings.where((b) => b.driverId == driverId.trim()).toList(),
      );

  @override
  Stream<List<BookingModel>> streamBookingsForDriver(String driverId) =>
      streamDriverBookings(driverId);

  @override
  Future<BookingModel> bookRide({
    required String rideId,
    required int seats,
    required String pickupLocation,
    required String dropoffLocation,
  }) async {
    final idx = _rides.indexWhere((r) => r.id == rideId);
    final ride = idx != -1 ? _rides[idx] : null;
    if (idx != -1 && ride != null) {
      _rides[idx] = ride.copyWith(
        remainingSeats: (ride.remainingSeats - seats).clamp(0, 10),
      );
    }
    final booking = BookingModel(
      id: 'bk_${_bookings.length + 1}',
      rideId: rideId,
      driverId: ride?.driverId,
      passengerId: activeUserId,
      passengerName: 'راشد الهاجري',
      passengerPhone: '55443322',
      seats: seats,
      totalPrice: (ride?.pricePerSeat ?? 25) * seats,
      pickupLocation: pickupLocation,
      dropoffLocation: dropoffLocation,
      status: BookingStatus.pending,
      otpCode: '3849',
      createdAt: DateTime.now().toUtc(),
    );
    _bookings.insert(0, booking);
    return booking;
  }

  @override
  Future<bool> cancelBooking(String bookingId, {String? reason}) async {
    final idx = _bookings.indexWhere((b) => b.id == bookingId);
    if (idx == -1) return false;
    _bookings[idx] = _bookings[idx].copyWith(
      status: BookingStatus.cancelled,
      cancellationReason: reason,
    );
    return true;
  }

  @override
  Future<bool> cancelRide(String rideId, {String? reason}) async => true;

  @override
  Future<bool> rescheduleRide({
    required String rideId,
    required String newDate,
    required String newTime,
    DateTime? departureAt,
  }) async =>
      true;

  @override
  Future<bool> startRide(String rideId) async {
    final idx = _rides.indexWhere((r) => r.id == rideId);
    if (idx == -1) return false;
    _rides[idx] = _rides[idx].copyWith(status: 'in_transit');
    return true;
  }

  @override
  Future<bool> completeRide(String rideId) async {
    final idx = _rides.indexWhere((r) => r.id == rideId);
    if (idx == -1) return false;
    _rides[idx] = _rides[idx].copyWith(status: 'completed');
    return true;
  }

  @override
  Future<bool> respondToBooking({
    required String bookingId,
    required String status,
    String? passengerId,
    String? rideTitle,
    String? reason,
  }) async {
    final idx = _bookings.indexWhere((b) => b.id == bookingId);
    if (idx == -1) return false;
    final parsed = status == 'rejected'
        ? BookingStatus.cancelled
        : BookingStatus.values.firstWhere(
            (e) => e.name == status,
            orElse: () => BookingStatus.confirmed,
          );
    _bookings[idx] = _bookings[idx].copyWith(
      status: parsed,
      cancellationReason: reason,
    );
    return true;
  }
}

class _TwoPartyParcelsRepo implements IParcelsRepository, IParcelsLiveRepository {
  final List<ParcelModel> _parcels = [];

  @override
  Future<List<ParcelModel>> getParcels() async => List.unmodifiable(_parcels);

  @override
  Future<ParcelModel?> getParcelDetails(String parcelId) async {
    for (final p in _parcels) {
      if (p.id == parcelId) return p;
    }
    return null;
  }

  @override
  Future<ParcelModel> createParcel(ParcelModel parcel) async {
    _parcels.removeWhere((p) => p.id == parcel.id);
    _parcels.insert(0, parcel);
    return parcel;
  }

  @override
  Future<bool> verifyPickupOtp(String parcelId, String otp) async => true;

  @override
  Future<bool> verifyDeliveryOtp(String parcelId, String otp) async => true;

  @override
  Future<bool> updateParcelStatus(
    String parcelId,
    ParcelStatusStep status,
  ) async {
    final idx = _parcels.indexWhere((p) => p.id == parcelId);
    if (idx == -1) return false;
    _parcels[idx] = _parcels[idx].copyWith(status: status);
    return true;
  }

  @override
  Future<bool> assignDriver({
    required String parcelId,
    required String driverId,
    String? driverName,
    String? route,
    int? fee,
  }) async {
    final idx = _parcels.indexWhere((p) => p.id == parcelId);
    if (idx == -1) return false;
    _parcels[idx] = _parcels[idx].copyWith(
      driverId: driverId,
      driverName: driverName,
      status: ParcelStatusStep.accepted,
    );
    return true;
  }

  @override
  Future<bool> requestTravelerForParcel({
    required String parcelId,
    required String driverId,
    String? driverName,
    String? route,
    int? fee,
  }) async =>
      true;

  @override
  Future<bool> declineParcelRequest({
    required String parcelId,
    String? reason,
  }) async {
    final idx = _parcels.indexWhere((p) => p.id == parcelId);
    if (idx == -1) return false;
    _parcels[idx] = _parcels[idx].copyWith(
      isCancelled: true,
      declinedByCarrier: true,
      declineReason: reason,
      rawStatus: 'cancelled',
    );
    return true;
  }

  @override
  Stream<List<ParcelModel>> streamParcelsForUser(String uid) =>
      Stream.value(List.unmodifiable(_parcels));
}

class _TwoPartyBoardRepo
    implements
        IBoardRepository,
        IBoardLiveRepository,
        IBoardLifecycleRepository {
  List<BoardAdModel> allAds;
  List<BoardAdModel> myOwnAds;
  List<BoardAdModel> sentOfferAds;
  final Map<String, List<BoardOfferModel>> offersByAd;

  _TwoPartyBoardRepo({
    List<BoardAdModel> allAds = const [],
    List<BoardAdModel> myOwnAds = const [],
    List<BoardAdModel> sentOfferAds = const [],
    this.offersByAd = const {},
  })  : allAds = List<BoardAdModel>.from(allAds),
        myOwnAds = List<BoardAdModel>.from(myOwnAds),
        sentOfferAds = List<BoardAdModel>.from(sentOfferAds);

  @override
  Future<BoardAdModel> createBoardAd(BoardAdModel ad) async => ad;

  @override
  Future<bool> deleteAd(String adId) async => true;

  @override
  Future<List<BoardAdModel>> getBoardAds({
    BoardAdType? type,
    String? fromCity,
    String? toCity,
  }) async =>
      allAds;

  @override
  Future<List<BoardAdModel>> getMyAds() async => myOwnAds;

  @override
  Future<List<BoardAdModel>> getMySentOffers() async => sentOfferAds;

  @override
  Future<List<BoardOfferModel>> getOffersForAd(String adId) async =>
      offersByAd[adId] ?? const [];

  @override
  Future<bool> makeOffer({
    required String adId,
    required int offerPrice,
    required String timeText,
    required String driverName,
    String? note,
    String? driverId,
    double? driverRating,
  }) async =>
      true;

  @override
  Future<bool> respondToOffer({
    required String adId,
    required String offerId,
    required String status,
    String? offererId,
    String? adTitle,
    String? responderName,
  }) async =>
      true;

  @override
  Stream<List<BoardOfferModel>> streamOffersForAd(String adId) =>
      Stream.value(offersByAd[adId] ?? const []);

  @override
  Stream<List<BoardAdModel>> streamBoardAds({
    BoardAdType? type,
    String? fromCity,
    String? toCity,
  }) =>
      Stream.value(allAds);

  @override
  Stream<List<BoardAdModel>> streamMyAds(String authorId) =>
      Stream.value(myOwnAds);

  @override
  Stream<List<BoardAdModel>> streamMySentOffers(String driverId) =>
      Stream.value(sentOfferAds);

  @override
  Future<bool> withdrawOffer(String adId) async => true;

  @override
  Future<bool> completeMatchedAd({
    required String adId,
    String? peerUserId,
    String? adTitle,
  }) async {
    allAds = allAds
        .map((a) => a.id == adId ? a.copyWith(status: BoardAdStatus.completed) : a)
        .toList();
    myOwnAds = myOwnAds
        .map((a) => a.id == adId ? a.copyWith(status: BoardAdStatus.completed) : a)
        .toList();
    sentOfferAds = sentOfferAds
        .map((a) => a.id == adId ? a.copyWith(status: BoardAdStatus.completed) : a)
        .toList();
    return true;
  }
}

Future<AuthProvider> _makeSignedInAuth(UserModel user) async {
  final auth = AuthProvider(
    authRepository: _TestAuthRepo(user),
    useDevMockAuth: false,
  );
  await auth.loginWithEmail(user.email ?? '${user.id}@mashwar.qa', 'Pass1234!');
  return auth;
}

Widget _buildShellHarness({
  required SettingsProvider settings,
  required AuthProvider auth,
  required RidesProvider rides,
  required ParcelsProvider parcels,
  required BoardProvider board,
  required WorksiteProvider worksite,
  required ChatProvider chat,
}) {
  return MultiProvider(
    providers: [
      ChangeNotifierProvider<SettingsProvider>.value(value: settings),
      ChangeNotifierProvider<AuthProvider>.value(value: auth),
      ChangeNotifierProvider<RidesProvider>.value(value: rides),
      ChangeNotifierProvider<ParcelsProvider>.value(value: parcels),
      ChangeNotifierProvider<BoardProvider>.value(value: board),
      ChangeNotifierProvider<WorksiteProvider>.value(value: worksite),
      ChangeNotifierProvider<ChatProvider>.value(value: chat),
    ],
    child: Consumer<SettingsProvider>(
      builder: (_, s, __) => MaterialApp(
        locale: s.locale,
        builder: (context, child) => Directionality(
          textDirection: s.isArabic ? TextDirection.rtl : TextDirection.ltr,
          child: child!,
        ),
        home: const MainNavShell(),
      ),
    ),
  );
}

void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues({});
  });

  tearDown(() {
    AppEnvironment.setFirebaseRuntimeActive(false);
    AppRepositories.instance.useLocalMocks(allowDevMocks: true);
  });

  group('My Activity (نشاطي) Full Two-Party Visibility & Control Suite', () {
    testWidgets(
      'Service 1A (Shared Rides — Driver): sees published ride, pending count, Action Needed banner, and opens DriverRequestsScreen / DriverPreTripScreen (never passenger ActiveTripScreen)',
      (tester) async {
        addTearDown(() {
          tester.view.resetPhysicalSize();
          tester.view.resetDevicePixelRatio();
        });
        tester.view.physicalSize = const Size(430, 932);
        tester.view.devicePixelRatio = 1.0;

        AppEnvironment.setFirebaseRuntimeActive(true);
        const driverUser = UserModel(
          id: 'drv_act_01',
          fullName: 'سالم الكواري',
          phone: '55112233',
          gender: UserGender.male,
          email: 'driver@mashwar.qa',
          isVerified: true,
        );

        final ridesRepo = _TwoPartyRidesRepo(activeUserId: driverUser.id);
        final parcelsRepo = _TwoPartyParcelsRepo();
        final boardRepo = _TwoPartyBoardRepo();
        final provRepo = ProviderRepositoryImpl(allowDevMocks: true);
        final wsRepo = WorksiteRepositoryImpl(
          providerRepository: provRepo,
          allowDevMocks: true,
          seedSampleData: false,
        );
        AppRepositories.instance.configure(
          ridesRepo: ridesRepo,
          parcelsRepo: parcelsRepo,
          boardRepo: boardRepo,
          chatRepo: _NoopChatRepo(),
          worksiteRepo: wsRepo,
          providerRepo: provRepo,
        );

        const publishedRide = RideModel(
          id: 'ride_drv_pub_01',
          driverId: 'drv_act_01',
          driverName: 'سالم الكواري',
          driverCar: 'لاندكروزر 2025',
          driverPhone: '55112233',
          fromCity: 'الدوحة',
          toCity: 'لوسيل',
          pickupPoint: 'مشيرب',
          dropoffPoint: 'مارينا لوسيل',
          departureTime: '08:30 ص',
          departureDate: 'اليوم',
          remainingSeats: 3,
          pricePerSeat: 25,
        );
        await ridesRepo.publishRide(publishedRide);
        ridesRepo.seedBooking(
          BookingModel(
            id: 'bk_in_01',
            rideId: publishedRide.id,
            driverId: driverUser.id,
            passengerId: 'pass_01',
            passengerName: 'ناصر المري',
            passengerPhone: '55998811',
            seats: 1,
            totalPrice: 25,
            pickupLocation: 'مشيرب',
            dropoffLocation: 'مارينا لوسيل',
            status: BookingStatus.pending,
            otpCode: '4912',
            createdAt: DateTime.now().toUtc(),
          ),
        );

        final auth = await _makeSignedInAuth(driverUser);
        final settings = SettingsProvider()..setLocale(const Locale('ar', 'QA'));
        final rides = RidesProvider(initialUserId: driverUser.id)
          ..syncAuthSession(uid: driverUser.id);
        final parcels = ParcelsProvider(initialUserId: driverUser.id)
          ..syncAuthSession(uid: driverUser.id);
        final board = BoardProvider(initialUserId: driverUser.id)
          ..syncAuthSession(uid: driverUser.id);
        final worksite = WorksiteProvider(
          worksiteRepository: wsRepo,
          providerRepository: provRepo,
          initialUserId: driverUser.id,
          initialUserName: driverUser.fullName,
        );
        final chat = ChatProvider(initialUserId: driverUser.id);

        await rides.loadRides();
        await rides.loadDriverBookings(driverId: driverUser.id);

        await tester.pumpWidget(
          _buildShellHarness(
            settings: settings,
            auth: auth,
            rides: rides,
            parcels: parcels,
            board: board,
            worksite: worksite,
            chat: chat,
          ),
        );
        await tester.pumpAndSettle();

        await tester.tap(find.text('نشاطي').first);
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);

        expect(
          find.byKey(const ValueKey('activity_action_needed_banner')),
          findsOneWidget,
        );
        expect(find.textContaining('تحتاج إجراءك الآن (1)'), findsOneWidget);
        expect(
          find.byKey(const ValueKey('activity_trip_ride_drv_pub_01')),
          findsOneWidget,
        );
        expect(find.text('رحلتي المنشورة (كابتن)'), findsOneWidget);
        expect(find.text('طلب جديد (1)'), findsOneWidget);
        expect(
          find.text('طلبات جديدة: 1 · ركاب مؤكدون: 0'),
          findsOneWidget,
        );

        final reviewBtn = find.byKey(
          const ValueKey('activity_trip_primary_ride_drv_pub_01'),
        );
        expect(reviewBtn, findsOneWidget);
        await tester.ensureVisible(reviewBtn);
        await tester.tap(reviewBtn);
        await tester.pumpAndSettle();

        expect(find.byType(DriverRequestsScreen), findsOneWidget);
        expect(find.byType(ActiveTripScreen), findsNothing);

        Navigator.of(tester.element(find.byType(DriverRequestsScreen))).pop();
        await tester.pumpAndSettle();

        final preTripBtn = find.byKey(
          const ValueKey('activity_trip_secondary_ride_drv_pub_01'),
        );
        expect(preTripBtn, findsOneWidget);
        await tester.ensureVisible(preTripBtn);
        await tester.tap(preTripBtn);
        await tester.pumpAndSettle();

        expect(find.byType(DriverPreTripScreen), findsOneWidget);
        expect(find.byType(ActiveTripScreen), findsNothing);

        await tester.pumpWidget(const SizedBox.shrink());
        await tester.pump();
        chat.dispose();
        worksite.dispose();
        board.dispose();
        parcels.dispose();
        rides.dispose();
        auth.dispose();
        settings.dispose();
      },
    );

    testWidgets(
      'Service 1B (Shared Rides — Passenger): pending booking opens BookingWaitingScreen; confirmed booking opens ActiveTripScreen',
      (tester) async {
        addTearDown(() {
          tester.view.resetPhysicalSize();
          tester.view.resetDevicePixelRatio();
        });
        tester.view.physicalSize = const Size(430, 932);
        tester.view.devicePixelRatio = 1.0;

        AppEnvironment.setFirebaseRuntimeActive(true);
        const passengerUser = UserModel(
          id: 'pass_act_01',
          fullName: 'راشد الهاجري',
          phone: '55443322',
          gender: UserGender.male,
          email: 'passenger@mashwar.qa',
          isVerified: true,
        );

        final ridesRepo = _TwoPartyRidesRepo(activeUserId: passengerUser.id);
        final parcelsRepo = _TwoPartyParcelsRepo();
        final boardRepo = _TwoPartyBoardRepo();
        final provRepo = ProviderRepositoryImpl(allowDevMocks: true);
        final wsRepo = WorksiteRepositoryImpl(
          providerRepository: provRepo,
          allowDevMocks: true,
          seedSampleData: false,
        );
        AppRepositories.instance.configure(
          ridesRepo: ridesRepo,
          parcelsRepo: parcelsRepo,
          boardRepo: boardRepo,
          chatRepo: _NoopChatRepo(),
          worksiteRepo: wsRepo,
          providerRepo: provRepo,
        );

        const ride = RideModel(
          id: 'ride_for_pass_01',
          driverId: 'other_driver_99',
          driverName: 'حمد النعيمي',
          driverCar: 'كامري 2025',
          driverPhone: '55001122',
          fromCity: 'الخور',
          toCity: 'الدوحة',
          pickupPoint: 'مدخل الخور',
          dropoffPoint: 'مشيرب',
          departureTime: '07:15 ص',
          departureDate: 'اليوم',
          remainingSeats: 2,
          pricePerSeat: 35,
        );
        await ridesRepo.publishRide(ride);

        final auth = await _makeSignedInAuth(passengerUser);
        final settings = SettingsProvider()..setLocale(const Locale('ar', 'QA'));
        final rides = RidesProvider(initialUserId: passengerUser.id)
          ..syncAuthSession(uid: passengerUser.id);
        final parcels = ParcelsProvider(initialUserId: passengerUser.id)
          ..syncAuthSession(uid: passengerUser.id);
        final board = BoardProvider(initialUserId: passengerUser.id)
          ..syncAuthSession(uid: passengerUser.id);
        final worksite = WorksiteProvider(
          worksiteRepository: wsRepo,
          providerRepository: provRepo,
          initialUserId: passengerUser.id,
          initialUserName: passengerUser.fullName,
        );
        final chat = ChatProvider(initialUserId: passengerUser.id);

        await rides.loadRides();
        final bookedOk = await rides.confirmBooking(ride, seats: 1);
        expect(bookedOk, isTrue);
        final pendingBooking = rides.bookingForRide(ride.id)!;
        expect(pendingBooking.status, BookingStatus.pending);

        await tester.pumpWidget(
          _buildShellHarness(
            settings: settings,
            auth: auth,
            rides: rides,
            parcels: parcels,
            board: board,
            worksite: worksite,
            chat: chat,
          ),
        );
        await tester.pumpAndSettle();

        await tester.tap(find.text('نشاطي').first);
        await tester.pumpAndSettle();

        expect(find.text('مقعد محجوز'), findsOneWidget);
        expect(find.text('بانتظار الموافقة'), findsOneWidget);

        await tester.tap(
          find.byKey(const ValueKey('activity_trip_ride_for_pass_01')),
        );
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 400));

        expect(find.byType(BookingWaitingScreen), findsOneWidget);
        expect(find.byType(ActiveTripScreen), findsNothing);

        Navigator.of(tester.element(find.byType(BookingWaitingScreen))).pop();
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 400));

        await rides.respondToBooking(
          bookingId: pendingBooking.id,
          status: 'confirmed',
          passengerId: passengerUser.id,
        );
        await tester.pumpAndSettle();

        expect(find.text('متابعة الرحلة'), findsOneWidget);
        await tester.tap(
          find.byKey(const ValueKey('activity_trip_primary_ride_for_pass_01')),
        );
        await tester.pumpAndSettle();

        expect(find.byType(ActiveTripScreen), findsOneWidget);

        await tester.pumpWidget(const SizedBox.shrink());
        await tester.pump();
        chat.dispose();
        worksite.dispose();
        board.dispose();
        parcels.dispose();
        rides.dispose();
        auth.dispose();
        settings.dispose();
      },
    );

    testWidgets(
      'Service 2A (Route Parcels — Carrier): sees incoming targeted parcel with Action Needed banner, inline Accept & Decline buttons, and ZERO plain-text OTP',
      (tester) async {
        addTearDown(() {
          tester.view.resetPhysicalSize();
          tester.view.resetDevicePixelRatio();
        });
        tester.view.physicalSize = const Size(430, 932);
        tester.view.devicePixelRatio = 1.0;

        AppEnvironment.setFirebaseRuntimeActive(true);
        const carrierUser = UserModel(
          id: 'carrier_act_01',
          fullName: 'فهد المنصوري',
          phone: '55776655',
          gender: UserGender.male,
          email: 'carrier@mashwar.qa',
          isVerified: true,
        );

        final parcelsRepo = _TwoPartyParcelsRepo();
        final ridesRepo = _TwoPartyRidesRepo(activeUserId: carrierUser.id);
        final boardRepo = _TwoPartyBoardRepo();
        final provRepo = ProviderRepositoryImpl(allowDevMocks: true);
        final wsRepo = WorksiteRepositoryImpl(
          providerRepository: provRepo,
          allowDevMocks: true,
          seedSampleData: false,
        );
        AppRepositories.instance.configure(
          ridesRepo: ridesRepo,
          parcelsRepo: parcelsRepo,
          boardRepo: boardRepo,
          chatRepo: _NoopChatRepo(),
          worksiteRepo: wsRepo,
          providerRepo: provRepo,
        );

        final incomingAcceptParcel = await parcelsRepo.createParcel(
          const ParcelModel(
            id: 'parcel_carrier_in_01',
            senderId: 'sender_act_01',
            senderName: 'جاسم العذبة',
            senderPhone: '55332211',
            driverId: 'carrier_act_01',
            driverName: 'فهد المنصوري',
            fromCity: 'الدوحة',
            toCity: 'الخور',
            route: 'الدوحة ← الخور',
            description: 'حقيبة مستندات هندسية',
            size: ParcelSize.small,
            weightKg: 1.5,
            estimatedValue: 300,
            receiverName: 'سعد الكعبي',
            receiverPhone: '55889900',
            fee: 30,
            pickupOtp: '7391',
            deliveryOtp: '8462',
            status: ParcelStatusStep.requested,
            rawStatus: 'requested',
          ),
        );
        await parcelsRepo.createParcel(
          const ParcelModel(
            id: 'parcel_carrier_decline_02',
            senderId: 'sender_act_01',
            senderName: 'جاسم العذبة',
            senderPhone: '55332211',
            driverId: 'carrier_act_01',
            driverName: 'فهد المنصوري',
            fromCity: 'الدوحة',
            toCity: 'الوكرة',
            route: 'الدوحة ← الوكرة',
            description: 'صندوق قطع غيار',
            size: ParcelSize.medium,
            weightKg: 4.0,
            estimatedValue: 500,
            receiverName: 'علي المري',
            receiverPhone: '55110099',
            fee: 40,
            pickupOtp: '9182',
            deliveryOtp: '3746',
            status: ParcelStatusStep.requested,
            rawStatus: 'requested',
          ),
        );

        final carrierAuth = await _makeSignedInAuth(carrierUser);
        final settings = SettingsProvider()..setLocale(const Locale('ar', 'QA'));
        final carrierRides = RidesProvider(initialUserId: carrierUser.id)
          ..syncAuthSession(uid: carrierUser.id);
        final carrierParcels = ParcelsProvider(initialUserId: carrierUser.id)
          ..syncAuthSession(uid: carrierUser.id);
        final carrierBoard = BoardProvider(initialUserId: carrierUser.id)
          ..syncAuthSession(uid: carrierUser.id);
        final carrierWs = WorksiteProvider(
          worksiteRepository: wsRepo,
          providerRepository: provRepo,
          initialUserId: carrierUser.id,
          initialUserName: carrierUser.fullName,
        );
        final carrierChat = ChatProvider(initialUserId: carrierUser.id);

        await carrierParcels.loadParcels();

        await tester.pumpWidget(
          _buildShellHarness(
            settings: settings,
            auth: carrierAuth,
            rides: carrierRides,
            parcels: carrierParcels,
            board: carrierBoard,
            worksite: carrierWs,
            chat: carrierChat,
          ),
        );
        await tester.pumpAndSettle();

        await tester.tap(find.text('نشاطي').first);
        await tester.pumpAndSettle();

        expect(
          find.byKey(const ValueKey('activity_action_needed_banner')),
          findsOneWidget,
        );
        expect(find.text('طلب طرد وارد لك (ناقل)'), findsNWidgets(2));
        expect(
          find.byKey(
            ValueKey('activity_parcel_accept_${incomingAcceptParcel.id}'),
          ),
          findsOneWidget,
        );
        expect(
          find.byKey(
            ValueKey('activity_parcel_decline_${incomingAcceptParcel.id}'),
          ),
          findsOneWidget,
        );
        expect(find.textContaining('7391'), findsNothing);
        expect(find.textContaining('8462'), findsNothing);

        // Inline Accept transitions parcel to Carrying Parcel with Manage Handover CTA (still zero OTP leak!)
        final acceptBtn = find.byKey(
          ValueKey('activity_parcel_accept_${incomingAcceptParcel.id}'),
        );
        await tester.ensureVisible(acceptBtn);
        await tester.tap(acceptBtn);
        await tester.pumpAndSettle();

        expect(find.text('طرد قيد النقل (بصفتك ناقلاً)'), findsOneWidget);
        expect(find.text('إدارة التسليم و OTP'), findsOneWidget);
        expect(find.textContaining('7391'), findsNothing);
        expect(find.textContaining('8462'), findsNothing);

        // Inline Decline moves declined parcel out of Active into Completed
        final declineBtn = find.byKey(
          const ValueKey('activity_parcel_decline_parcel_carrier_decline_02'),
        );
        await tester.ensureVisible(declineBtn);
        await tester.tap(declineBtn);
        await tester.pumpAndSettle();

        expect(
          find.byKey(
            const ValueKey('activity_parcel_parcel_carrier_decline_02'),
          ),
          findsNothing,
        );

        await tester.tap(
          find.byKey(const ValueKey('activity_segment_completed')),
        );
        await tester.pumpAndSettle();
        expect(
          find.byKey(
            const ValueKey('activity_parcel_parcel_carrier_decline_02'),
          ),
          findsOneWidget,
        );

        await tester.pumpWidget(const SizedBox.shrink());
        await tester.pump();
        carrierChat.dispose();
        carrierWs.dispose();
        carrierBoard.dispose();
        carrierParcels.dispose();
        carrierRides.dispose();
        carrierAuth.dispose();
        settings.dispose();
      },
    );

    testWidgets(
      'Service 2B (Route Parcels — Sender): sees Sent Parcel with locked OTP while requested, and unlocked OTP chips once accepted',
      (tester) async {
        addTearDown(() {
          tester.view.resetPhysicalSize();
          tester.view.resetDevicePixelRatio();
        });
        tester.view.physicalSize = const Size(430, 932);
        tester.view.devicePixelRatio = 1.0;

        AppEnvironment.setFirebaseRuntimeActive(true);
        const senderUser = UserModel(
          id: 'sender_act_01',
          fullName: 'جاسم العذبة',
          phone: '55332211',
          gender: UserGender.male,
          email: 'sender@mashwar.qa',
          isVerified: true,
        );

        final parcelsRepo = _TwoPartyParcelsRepo();
        final ridesRepo = _TwoPartyRidesRepo(activeUserId: senderUser.id);
        final boardRepo = _TwoPartyBoardRepo();
        final provRepo = ProviderRepositoryImpl(allowDevMocks: true);
        final wsRepo = WorksiteRepositoryImpl(
          providerRepository: provRepo,
          allowDevMocks: true,
          seedSampleData: false,
        );
        AppRepositories.instance.configure(
          ridesRepo: ridesRepo,
          parcelsRepo: parcelsRepo,
          boardRepo: boardRepo,
          chatRepo: _NoopChatRepo(),
          worksiteRepo: wsRepo,
          providerRepo: provRepo,
        );

        await parcelsRepo.createParcel(
          const ParcelModel(
            id: 'parcel_sender_pending_01',
            senderId: 'sender_act_01',
            senderName: 'جاسم العذبة',
            senderPhone: '55332211',
            driverId: 'carrier_act_01',
            driverName: 'فهد المنصوري',
            fromCity: 'لوسيل',
            toCity: 'الدوحة',
            route: 'لوسيل ← الدوحة',
            description: 'مظروف عقود رسمية',
            size: ParcelSize.envelope,
            weightKg: 0.4,
            estimatedValue: 100,
            receiverName: 'محمد الكواري',
            receiverPhone: '55667788',
            fee: 20,
            pickupOtp: '5193',
            deliveryOtp: '6284',
            status: ParcelStatusStep.requested,
            rawStatus: 'requested',
          ),
        );

        final senderAuth = await _makeSignedInAuth(senderUser);
        final settings = SettingsProvider()..setLocale(const Locale('ar', 'QA'));
        final rides = RidesProvider(initialUserId: senderUser.id)
          ..syncAuthSession(uid: senderUser.id);
        final senderParcels = ParcelsProvider(initialUserId: senderUser.id)
          ..syncAuthSession(uid: senderUser.id);
        final board = BoardProvider(initialUserId: senderUser.id)
          ..syncAuthSession(uid: senderUser.id);
        final worksite = WorksiteProvider(
          worksiteRepository: wsRepo,
          providerRepository: provRepo,
          initialUserId: senderUser.id,
          initialUserName: senderUser.fullName,
        );
        final chat = ChatProvider(initialUserId: senderUser.id);

        await senderParcels.loadParcels();

        await tester.pumpWidget(
          _buildShellHarness(
            settings: settings,
            auth: senderAuth,
            rides: rides,
            parcels: senderParcels,
            board: board,
            worksite: worksite,
            chat: chat,
          ),
        );
        await tester.pumpAndSettle();

        await tester.tap(find.text('نشاطي').first);
        await tester.pumpAndSettle();

        // While status == requested, Sender sees Sent Parcel + locked OTP notice (no plain-text OTP)
        expect(find.text('طرد أرسلته'), findsOneWidget);
        expect(
          find.text('رموز الاستلام والتسليم مقفلة حتى موافقة الناقل'),
          findsOneWidget,
        );
        expect(find.textContaining('5193'), findsNothing);
        expect(find.textContaining('6284'), findsNothing);

        // Carrier accepts -> Sender immediately sees unlocked Pickup & Delivery OTP chips!
        await parcelsRepo.assignDriver(
          parcelId: 'parcel_sender_pending_01',
          driverId: 'carrier_act_01',
          driverName: 'فهد المنصوري',
        );
        await senderParcels.loadParcels();
        await tester.pumpAndSettle();

        expect(find.textContaining('كود الاستلام: 5193'), findsOneWidget);
        expect(find.textContaining('كود التسليم: 6284'), findsOneWidget);

        await tester.pumpWidget(const SizedBox.shrink());
        await tester.pump();
        chat.dispose();
        worksite.dispose();
        board.dispose();
        senderParcels.dispose();
        rides.dispose();
        senderAuth.dispose();
        settings.dispose();
      },
    );

    testWidgets(
      'Service 3A (Board Ads — Author): sees incoming pending offer count, Action Needed banner, and opens BoardAdOffersScreen directly',
      (tester) async {
        addTearDown(() {
          tester.view.resetPhysicalSize();
          tester.view.resetDevicePixelRatio();
        });
        tester.view.physicalSize = const Size(430, 932);
        tester.view.devicePixelRatio = 1.0;

        AppEnvironment.setFirebaseRuntimeActive(true);
        const authorUser = UserModel(
          id: 'board_author_01',
          fullName: 'خالد السليطي',
          phone: '55123499',
          gender: UserGender.male,
          email: 'author@mashwar.qa',
          isVerified: true,
        );

        const authorAd = BoardAdModel(
          id: 'ad_author_live_01',
          authorId: 'board_author_01',
          type: BoardAdType.rideRequest,
          authorName: 'خالد السليطي',
          postedAgo: 'الآن',
          fromCity: 'الدوحة',
          toCity: 'الخور',
          timeText: 'غداً 7:00 ص',
          description: 'مطلوب مقعد صباحي إلى الخور',
          priceOrBudget: 35,
          status: BoardAdStatus.active,
        );

        final authorBoardRepo = _TwoPartyBoardRepo(
          allAds: const [authorAd],
          myOwnAds: const [authorAd],
          offersByAd: {
            authorAd.id: [
              BoardOfferModel(
                id: 'bo_1',
                adId: authorAd.id,
                driverId: 'board_offerer_01',
                driverName: 'تميم المهندي',
                price: 35,
                timeText: '7:00 ص',
                status: 'pending',
                createdAt: DateTime.now().toUtc(),
              ),
              BoardOfferModel(
                id: 'bo_2',
                adId: authorAd.id,
                driverId: 'board_offerer_02',
                driverName: 'سعد الكواري',
                price: 40,
                timeText: '7:10 ص',
                status: 'pending',
                createdAt: DateTime.now().toUtc(),
              ),
            ],
          },
        );

        final ridesRepo = _TwoPartyRidesRepo(activeUserId: authorUser.id);
        final parcelsRepo = _TwoPartyParcelsRepo();
        final provRepo = ProviderRepositoryImpl(allowDevMocks: true);
        final wsRepo = WorksiteRepositoryImpl(
          providerRepository: provRepo,
          allowDevMocks: true,
          seedSampleData: false,
        );
        AppRepositories.instance.configure(
          ridesRepo: ridesRepo,
          parcelsRepo: parcelsRepo,
          boardRepo: authorBoardRepo,
          chatRepo: _NoopChatRepo(),
          worksiteRepo: wsRepo,
          providerRepo: provRepo,
        );

        final authorAuth = await _makeSignedInAuth(authorUser);
        final settings = SettingsProvider()..setLocale(const Locale('ar', 'QA'));
        final rides = RidesProvider(initialUserId: authorUser.id)
          ..syncAuthSession(uid: authorUser.id);
        final parcels = ParcelsProvider(initialUserId: authorUser.id)
          ..syncAuthSession(uid: authorUser.id);
        final authorBoard = BoardProvider(initialUserId: authorUser.id)
          ..syncAuthSession(uid: authorUser.id);
        final worksite = WorksiteProvider(
          worksiteRepository: wsRepo,
          providerRepository: provRepo,
          initialUserId: authorUser.id,
          initialUserName: authorUser.fullName,
        );
        final chat = ChatProvider(initialUserId: authorUser.id);

        await authorBoard.loadBoardAds();
        await authorBoard.refreshIncomingOfferCountsForMyAds();

        await tester.pumpWidget(
          _buildShellHarness(
            settings: settings,
            auth: authorAuth,
            rides: rides,
            parcels: parcels,
            board: authorBoard,
            worksite: worksite,
            chat: chat,
          ),
        );
        await tester.pumpAndSettle();

        await tester.tap(find.text('نشاطي').first);
        await tester.pumpAndSettle();

        expect(
          find.byKey(const ValueKey('activity_action_needed_banner')),
          findsOneWidget,
        );
        expect(find.text('إعلاني المنشور'), findsOneWidget);
        expect(find.text('2 عرض وارد'), findsOneWidget);

        await tester.tap(
          find.byKey(const ValueKey('activity_ad_review_ad_author_live_01')),
        );
        await tester.pumpAndSettle();

        expect(find.byType(BoardAdOffersScreen), findsOneWidget);
        expect(find.byType(MyBoardAdsScreen), findsNothing);
        Navigator.of(tester.element(find.byType(BoardAdOffersScreen))).pop();
        await tester.pumpAndSettle();

        // Author accepts bo_1 -> Ad transitions to matched & stays in Active
        await authorBoard.respondToOffer(
          adId: authorAd.id,
          offerId: 'bo_1',
          status: 'accepted',
          offererId: 'board_offerer_01',
          acceptedPrice: 35,
        );
        await tester.pumpAndSettle();

        expect(
          find.byKey(const ValueKey('activity_ad_ad_author_live_01')),
          findsOneWidget,
        );
        expect(find.text('متطابق'), findsOneWidget);
        expect(
          find.byKey(const ValueKey('activity_ad_complete_ad_author_live_01')),
          findsOneWidget,
        );

        // Author taps Mark Completed -> Ad moves symmetrically to Past
        await tester.tap(
          find.byKey(const ValueKey('activity_ad_complete_ad_author_live_01')),
        );
        await tester.pumpAndSettle();
        expect(
          find.byKey(const ValueKey('activity_ad_ad_author_live_01')),
          findsNothing,
        );

        await tester.tap(
          find.byKey(const ValueKey('activity_segment_completed')),
        );
        await tester.pumpAndSettle();
        expect(
          find.byKey(const ValueKey('activity_ad_ad_author_live_01')),
          findsOneWidget,
        );
        expect(find.text('مكتمل'), findsOneWidget);

        await tester.pumpWidget(const SizedBox.shrink());
        await tester.pump();
        chat.dispose();
        worksite.dispose();
        authorBoard.dispose();
        parcels.dispose();
        rides.dispose();
        authorAuth.dispose();
        settings.dispose();
      },
    );

    testWidgets(
      'Service 3B (Board Ads — Offerer): Accepted offer stays in Active with Chat & Details; Rejected offer moves to Completed with zero next steps',
      (tester) async {
        addTearDown(() {
          tester.view.resetPhysicalSize();
          tester.view.resetDevicePixelRatio();
        });
        tester.view.physicalSize = const Size(430, 932);
        tester.view.devicePixelRatio = 1.0;

        AppEnvironment.setFirebaseRuntimeActive(true);
        const offererUser = UserModel(
          id: 'board_offerer_01',
          fullName: 'تميم المهندي',
          phone: '55987611',
          gender: UserGender.male,
          email: 'offerer@mashwar.qa',
          isVerified: true,
        );

        const acceptedSentAd = BoardAdModel(
          id: 'ad_offer_accepted_01',
          authorId: 'board_author_01',
          type: BoardAdType.rideRequest,
          authorName: 'خالد السليطي',
          postedAgo: 'منذ 5 دقائق',
          fromCity: 'الدوحة',
          toCity: 'لوسيل',
          timeText: 'اليوم 5:00 م',
          description: 'مشوار مسائي إلى لوسيل',
          priceOrBudget: 30,
          status: BoardAdStatus.matched,
          myOfferId: 'my_off_acc_1',
          myOfferPrice: 30,
          myOfferStatus: 'accepted',
          acceptedOfferId: 'my_off_acc_1',
          acceptedOffererId: 'board_offerer_01',
          acceptedOffererName: 'تميم المهندي',
        );
        const rejectedSentAd = BoardAdModel(
          id: 'ad_offer_rejected_02',
          authorId: 'board_author_01',
          type: BoardAdType.parcelRequest,
          authorName: 'خالد السليطي',
          postedAgo: 'منذ ساعة',
          fromCity: 'الوكرة',
          toCity: 'الدوحة',
          timeText: 'اليوم 3:00 م',
          description: 'توصيل طرد صغير',
          priceOrBudget: 25,
          status: BoardAdStatus.active,
          myOfferId: 'my_off_rej_2',
          myOfferPrice: 25,
          myOfferStatus: 'rejected',
        );

        final offererBoardRepo = _TwoPartyBoardRepo(
          allAds: const [acceptedSentAd, rejectedSentAd],
          myOwnAds: const [],
          sentOfferAds: const [acceptedSentAd, rejectedSentAd],
        );
        final ridesRepo = _TwoPartyRidesRepo(activeUserId: offererUser.id);
        final parcelsRepo = _TwoPartyParcelsRepo();
        final provRepo = ProviderRepositoryImpl(allowDevMocks: true);
        final wsRepo = WorksiteRepositoryImpl(
          providerRepository: provRepo,
          allowDevMocks: true,
          seedSampleData: false,
        );
        AppRepositories.instance.configure(
          ridesRepo: ridesRepo,
          parcelsRepo: parcelsRepo,
          boardRepo: offererBoardRepo,
          chatRepo: _NoopChatRepo(),
          worksiteRepo: wsRepo,
          providerRepo: provRepo,
        );

        final offererAuth = await _makeSignedInAuth(offererUser);
        final settings = SettingsProvider()..setLocale(const Locale('ar', 'QA'));
        final rides = RidesProvider(initialUserId: offererUser.id)
          ..syncAuthSession(uid: offererUser.id);
        final parcels = ParcelsProvider(initialUserId: offererUser.id)
          ..syncAuthSession(uid: offererUser.id);
        final offererBoard = BoardProvider(initialUserId: offererUser.id)
          ..syncAuthSession(uid: offererUser.id);
        final worksite = WorksiteProvider(
          worksiteRepository: wsRepo,
          providerRepository: provRepo,
          initialUserId: offererUser.id,
          initialUserName: offererUser.fullName,
        );
        final chat = ChatProvider(initialUserId: offererUser.id);

        await offererBoard.loadBoardAds();
        await offererBoard.loadMySentOffers();

        await tester.pumpWidget(
          _buildShellHarness(
            settings: settings,
            auth: offererAuth,
            rides: rides,
            parcels: parcels,
            board: offererBoard,
            worksite: worksite,
            chat: chat,
          ),
        );
        await tester.pumpAndSettle();

        await tester.tap(find.text('نشاطي').first);
        await tester.pumpAndSettle();

        expect(
          find.byKey(const ValueKey('activity_ad_ad_offer_accepted_01')),
          findsOneWidget,
        );
        expect(find.text('عرض مرسل مني'), findsOneWidget);
        expect(find.text('متطابق'), findsOneWidget);
        expect(
          find.byKey(const ValueKey('activity_ad_chat_ad_offer_accepted_01')),
          findsOneWidget,
        );
        expect(
          find.byKey(
            const ValueKey('activity_ad_details_ad_offer_accepted_01'),
          ),
          findsOneWidget,
        );
        expect(
          find.byKey(
            const ValueKey('activity_ad_complete_ad_offer_accepted_01'),
          ),
          findsOneWidget,
        );
        expect(
          find.byKey(const ValueKey('activity_ad_ad_offer_rejected_02')),
          findsNothing,
        );

        await tester.tap(
          find.byKey(
            const ValueKey('activity_ad_details_ad_offer_accepted_01'),
          ),
        );
        await tester.pumpAndSettle();
        expect(find.byType(MakeOfferSheet), findsOneWidget);
        expect(
          find.byKey(const ValueKey('make_offer_complete_matched_btn')),
          findsOneWidget,
        );
        Navigator.of(tester.element(find.byType(MakeOfferSheet))).pop();
        await tester.pumpAndSettle();

        await tester.tap(
          find.byKey(const ValueKey('activity_ad_chat_ad_offer_accepted_01')),
        );
        await tester.pumpAndSettle();
        expect(find.byType(ChatScreen), findsOneWidget);
        Navigator.of(tester.element(find.byType(ChatScreen))).pop();
        await tester.pumpAndSettle();

        // Accepted Offerer taps Mark Completed -> moves symmetrically to Past
        await tester.tap(
          find.byKey(
            const ValueKey('activity_ad_complete_ad_offer_accepted_01'),
          ),
        );
        await tester.pumpAndSettle();
        expect(
          find.byKey(const ValueKey('activity_ad_ad_offer_accepted_01')),
          findsNothing,
        );

        // Switch to Completed -> Completed deal + Rejected offer appear with zero active CTAs
        await tester.tap(
          find.byKey(const ValueKey('activity_segment_completed')),
        );
        await tester.pumpAndSettle();

        expect(
          find.byKey(const ValueKey('activity_ad_ad_offer_accepted_01')),
          findsOneWidget,
        );
        expect(find.text('مكتمل'), findsOneWidget);
        expect(
          find.byKey(
            const ValueKey('activity_ad_complete_ad_offer_accepted_01'),
          ),
          findsNothing,
        );
        expect(
          find.byKey(const ValueKey('activity_ad_ad_offer_rejected_02')),
          findsOneWidget,
        );
        expect(find.text('مرفوض'), findsOneWidget);
        expect(
          find.byKey(const ValueKey('activity_ad_chat_ad_offer_rejected_02')),
          findsNothing,
        );
        expect(
          find.byKey(const ValueKey('activity_ad_offer_ad_offer_rejected_02')),
          findsNothing,
        );

        await tester.pumpWidget(const SizedBox.shrink());
        await tester.pump();
        chat.dispose();
        worksite.dispose();
        offererBoard.dispose();
        parcels.dispose();
        rides.dispose();
        offererAuth.dispose();
        settings.dispose();
      },
    );

    testWidgets(
      'Service 4A (Worksite Supply — Runner): sees pending submitted offer (assignedProviderId == null) in Active tab and opens WorkRequestDetailsScreen',
      (tester) async {
        addTearDown(() {
          tester.view.resetPhysicalSize();
          tester.view.resetDevicePixelRatio();
        });
        tester.view.physicalSize = const Size(430, 932);
        tester.view.devicePixelRatio = 1.0;

        const contractorId = 'contractor_act_01';
        const runnerId = ProviderRepositoryImpl.pilotApprovedProviderId;

        const runnerUser = UserModel(
          id: runnerId,
          fullName: 'سالم المندوب المعتمد',
          phone: '55405060',
          gender: UserGender.male,
          email: 'runner@mashwar.qa',
          isVerified: true,
        );

        final provRepo = ProviderRepositoryImpl(allowDevMocks: true);
        final wsRepo = WorksiteRepositoryImpl(
          providerRepository: provRepo,
          allowDevMocks: true,
          seedSampleData: false,
        );
        final ridesRepo = _TwoPartyRidesRepo(activeUserId: runnerId);
        final parcelsRepo = _TwoPartyParcelsRepo();
        final boardRepo = _TwoPartyBoardRepo();
        AppRepositories.instance.configure(
          ridesRepo: ridesRepo,
          parcelsRepo: parcelsRepo,
          boardRepo: boardRepo,
          chatRepo: _NoopChatRepo(),
          worksiteRepo: wsRepo,
          providerRepo: provRepo,
        );

        final now = DateTime.now().toUtc().add(const Duration(minutes: 5));
        final openReq = await wsRepo.createRequest(
          WorkRequest(
            id: '',
            requesterId: contractorId,
            requesterName: 'المقاول عبدالله',
            title: 'توريد كابلات كهربائية لمشروع لوسيل',
            description:
                'مطلوب توريد كابلات نحاس 16مم وقواطع معتمدة مع فاتورة',
            supplyCategory: 'electrical_plumbing',
            pickupLocation: 'المنطقة الصناعية',
            dropoffWorksite: 'موقع برج لوسيل',
            municipality: 'لوسيل',
            estimatedItemsCostMinor: MoneyMinor.fromMajorQar(400),
            maxItemsCapMinor: MoneyMinor.fromMajorQar(500),
            deliveryFeeBudgetMinor: MoneyMinor.fromMajorQar(80),
            status: WorkRequestStatus.open,
            paymentMethod: PaymentMethod.cashOnDelivery,
            createdAt: now,
            updatedAt: now,
          ),
        );

        await wsRepo.submitOffer(
          WorkOffer(
            id: '',
            requestId: openReq.id,
            providerId: runnerId,
            providerName: runnerUser.fullName,
            providerRating: 4.9,
            providerCompletedJobs: 18,
            proposedFeeMinor: MoneyMinor.fromMajorQar(75),
            estimatedEtaMinutes: 40,
            notes: 'جاهز للتوريد الفوري مع فاتورة رسمية',
            createdAt: now,
            updatedAt: now,
          ),
        );

        final runnerAuth = await _makeSignedInAuth(runnerUser);
        final settings = SettingsProvider()..setLocale(const Locale('ar', 'QA'));
        final rides = RidesProvider(initialUserId: runnerId)
          ..syncAuthSession(uid: runnerId);
        final parcels = ParcelsProvider(initialUserId: runnerId)
          ..syncAuthSession(uid: runnerId);
        final board = BoardProvider(initialUserId: runnerId)
          ..syncAuthSession(uid: runnerId);
        final runnerWs = WorksiteProvider(
          worksiteRepository: wsRepo,
          providerRepository: provRepo,
          initialUserId: runnerId,
          initialUserName: runnerUser.fullName,
        );
        final chat = ChatProvider(initialUserId: runnerId);

        await runnerWs.loadRequests();
        await runnerWs.loadMySubmittedOffers(providerId: runnerId);

        await tester.pumpWidget(
          _buildShellHarness(
            settings: settings,
            auth: runnerAuth,
            rides: rides,
            parcels: parcels,
            board: board,
            worksite: runnerWs,
            chat: chat,
          ),
        );
        await tester.pumpAndSettle();

        await tester.tap(find.text('نشاطي').first);
        await tester.pumpAndSettle();
        final supplyFilterA = find.byKey(const ValueKey('activity_filter_supply'));
        await tester.ensureVisible(supplyFilterA);
        await tester.pumpAndSettle();
        await tester.tap(supplyFilterA);
        await tester.pumpAndSettle();

        expect(
          find.byKey(ValueKey('activity_card_${openReq.id}')),
          findsOneWidget,
        );
        expect(find.text('عرض توريد مرسل مني'), findsOneWidget);
        expect(find.text('بانتظار موافقة المقاول'), findsOneWidget);
        expect(find.text('متابعة عرضي'), findsOneWidget);

        await tester.tap(
          find.byKey(ValueKey('activity_details_${openReq.id}')),
        );
        await tester.pumpAndSettle();
        expect(find.byType(WorkRequestDetailsScreen), findsOneWidget);

        await tester.pumpWidget(const SizedBox.shrink());
        await tester.pump();
        chat.dispose();
        runnerWs.dispose();
        board.dispose();
        parcels.dispose();
        rides.dispose();
        runnerAuth.dispose();
        settings.dispose();
      },
    );

    testWidgets(
      'Service 4B (Worksite Supply — Contractor): sees Action Needed banner, offerReceived badge, and Review Offers button opening WorkRequestDetailsScreen',
      (tester) async {
        addTearDown(() {
          tester.view.resetPhysicalSize();
          tester.view.resetDevicePixelRatio();
        });
        tester.view.physicalSize = const Size(430, 932);
        tester.view.devicePixelRatio = 1.0;

        const contractorId = 'contractor_act_01';
        const runnerId = ProviderRepositoryImpl.pilotApprovedProviderId;

        const contractorUser = UserModel(
          id: contractorId,
          fullName: 'المقاول عبدالله',
          phone: '55102030',
          gender: UserGender.male,
          email: 'contractor@mashwar.qa',
          isVerified: true,
        );

        final provRepo = ProviderRepositoryImpl(allowDevMocks: true);
        final wsRepo = WorksiteRepositoryImpl(
          providerRepository: provRepo,
          allowDevMocks: true,
          seedSampleData: false,
        );
        final ridesRepo = _TwoPartyRidesRepo(activeUserId: contractorId);
        final parcelsRepo = _TwoPartyParcelsRepo();
        final boardRepo = _TwoPartyBoardRepo();
        AppRepositories.instance.configure(
          ridesRepo: ridesRepo,
          parcelsRepo: parcelsRepo,
          boardRepo: boardRepo,
          chatRepo: _NoopChatRepo(),
          worksiteRepo: wsRepo,
          providerRepo: provRepo,
        );

        final now = DateTime.now().toUtc().add(const Duration(minutes: 5));
        final openReq = await wsRepo.createRequest(
          WorkRequest(
            id: '',
            requesterId: contractorId,
            requesterName: contractorUser.fullName,
            title: 'توريد كابلات كهربائية لمشروع لوسيل',
            description:
                'مطلوب توريد كابلات نحاس 16مم وقواطع معتمدة مع فاتورة',
            supplyCategory: 'electrical_plumbing',
            pickupLocation: 'المنطقة الصناعية',
            dropoffWorksite: 'موقع برج لوسيل',
            municipality: 'لوسيل',
            estimatedItemsCostMinor: MoneyMinor.fromMajorQar(400),
            maxItemsCapMinor: MoneyMinor.fromMajorQar(500),
            deliveryFeeBudgetMinor: MoneyMinor.fromMajorQar(80),
            status: WorkRequestStatus.open,
            paymentMethod: PaymentMethod.cashOnDelivery,
            createdAt: now,
            updatedAt: now,
          ),
        );

        await wsRepo.submitOffer(
          WorkOffer(
            id: '',
            requestId: openReq.id,
            providerId: runnerId,
            providerName: 'سالم المندوب المعتمد',
            providerRating: 4.9,
            providerCompletedJobs: 18,
            proposedFeeMinor: MoneyMinor.fromMajorQar(75),
            estimatedEtaMinutes: 40,
            notes: 'جاهز للتوريد الفوري مع فاتورة رسمية',
            createdAt: now,
            updatedAt: now,
          ),
        );

        final contractorAuth = await _makeSignedInAuth(contractorUser);
        final settings = SettingsProvider()..setLocale(const Locale('ar', 'QA'));
        final rides = RidesProvider(initialUserId: contractorId)
          ..syncAuthSession(uid: contractorId);
        final parcels = ParcelsProvider(initialUserId: contractorId)
          ..syncAuthSession(uid: contractorId);
        final board = BoardProvider(initialUserId: contractorId)
          ..syncAuthSession(uid: contractorId);
        final contractorWs = WorksiteProvider(
          worksiteRepository: wsRepo,
          providerRepository: provRepo,
          initialUserId: contractorId,
          initialUserName: contractorUser.fullName,
        );
        final chat = ChatProvider(initialUserId: contractorId);

        await contractorWs.loadRequests();

        await tester.pumpWidget(
          _buildShellHarness(
            settings: settings,
            auth: contractorAuth,
            rides: rides,
            parcels: parcels,
            board: board,
            worksite: contractorWs,
            chat: chat,
          ),
        );
        await tester.pumpAndSettle();

        await tester.tap(find.text('نشاطي').first);
        await tester.pumpAndSettle();
        final supplyFilterB = find.byKey(const ValueKey('activity_filter_supply'));
        await tester.ensureVisible(supplyFilterB);
        await tester.pumpAndSettle();
        await tester.tap(supplyFilterB);
        await tester.pumpAndSettle();

        expect(
          find.byKey(const ValueKey('activity_action_needed_banner')),
          findsOneWidget,
        );
        expect(find.text('طلب توريد خاص بي'), findsWidgets);
        expect(find.text('1 عروض واردة'), findsOneWidget);
        expect(find.text('مراجعة العروض (1)'), findsOneWidget);

        final reviewDetailsBtn = find.byKey(
          ValueKey('activity_details_${openReq.id}'),
        );
        await tester.ensureVisible(reviewDetailsBtn);
        await tester.tap(reviewDetailsBtn);
        await tester.pumpAndSettle();
        expect(find.byType(WorkRequestDetailsScreen), findsOneWidget);

        await tester.pumpWidget(const SizedBox.shrink());
        await tester.pump();
        chat.dispose();
        contractorWs.dispose();
        board.dispose();
        parcels.dispose();
        rides.dispose();
        contractorAuth.dispose();
        settings.dispose();
      },
    );
  });
}
