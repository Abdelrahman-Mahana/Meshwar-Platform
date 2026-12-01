import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:mashwar/core/config/app_environment.dart';
import 'package:mashwar/core/theme/app_theme.dart';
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
import 'package:mashwar/data/repositories/implementations/board_repository_impl.dart';
import 'package:mashwar/data/repositories/implementations/parcels_repository_impl.dart';
import 'package:mashwar/data/repositories/implementations/provider_repository_impl.dart';
import 'package:mashwar/data/repositories/implementations/rides_repository_impl.dart';
import 'package:mashwar/data/repositories/implementations/worksite_repository_impl.dart';
import 'package:mashwar/screens/board/post_ad_screen.dart';
import 'package:mashwar/screens/main_nav_shell.dart';
import 'package:mashwar/state/alerts_provider.dart';
import 'package:mashwar/state/auth_provider.dart';
import 'package:mashwar/state/board_provider.dart';
import 'package:mashwar/state/chat_provider.dart';
import 'package:mashwar/state/parcels_provider.dart';
import 'package:mashwar/state/rides_provider.dart';
import 'package:mashwar/state/settings_provider.dart';
import 'package:mashwar/state/worksite_provider.dart';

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
    String? recipientId,
    String? recipientName,
    String? tripRoute,
    String? contextType,
    String? contextId,
  }) async =>
      ChatMessageModel(
        id: 'm1',
        conversationId: conversationId,
        senderId: senderId,
        senderName: senderName,
        text: text,
        timestamp: DateTime.now().toUtc(),
      );

  @override
  Stream<List<ChatMessageModel>> streamMessages(String conversationId) =>
      const Stream.empty();

  @override
  Stream<List<ConversationSummary>> streamMyConversations(String userId) =>
      const Stream.empty();
}

class _InMemoryLiveRidesRepo implements IRidesRepository, IRidesLiveRepository {
  String activeUid;
  final List<RideModel> rides = [];
  final List<BookingModel> bookings = [];
  int _seq = 0;

  _InMemoryLiveRidesRepo({required this.activeUid});

  @override
  Future<List<RideModel>> searchRides({
    required String fromCity,
    required String toCity,
    String? date,
    int? seats,
    bool? isLadiesOnly,
  }) async {
    final now = DateTime.now();
    final minSeats = seats ?? 1;
    return rides
        .where(
          (r) => r.isPubliclyBookableAt(now) && r.remainingSeats >= minSeats,
        )
        .toList();
  }

  @override
  Future<RideModel?> getRideDetails(String rideId) async {
    for (final r in rides) {
      if (r.id == rideId) return r;
    }
    return null;
  }

  @override
  Future<RideModel> publishRide(RideModel ride) async {
    rides.removeWhere((r) => r.id == ride.id);
    rides.insert(0, ride);
    return ride;
  }

  @override
  Future<BookingModel> bookRide({
    required String rideId,
    required int seats,
    required String pickupLocation,
    required String dropoffLocation,
  }) async {
    final idx = rides.indexWhere((r) => r.id == rideId);
    if (idx == -1) throw StateError('Ride not found');
    final ride = rides[idx];
    if (!ride.isPubliclyBookableAt() || ride.remainingSeats < seats) {
      throw StateError('Ride full or expired');
    }
    rides[idx] = ride.copyWith(
      remainingSeats: (ride.remainingSeats - seats).clamp(0, ride.totalSeats),
    );
    final booking = BookingModel(
      id: 'bk_lc_${++_seq}',
      rideId: rideId,
      driverId: ride.driverId,
      passengerId: activeUid,
      passengerName: 'Passenger $activeUid',
      passengerPhone: '55112233',
      seats: seats,
      totalPrice: ride.pricePerSeat * seats,
      pickupLocation: pickupLocation,
      dropoffLocation: dropoffLocation,
      status: BookingStatus.pending,
      otpCode: '4821',
      createdAt: DateTime.now().toUtc(),
    );
    bookings.insert(0, booking);
    return booking;
  }

  @override
  Future<bool> cancelBooking(String bookingId, {String? reason}) async {
    final idx = bookings.indexWhere((b) => b.id == bookingId);
    if (idx == -1) return false;
    final prev = bookings[idx];
    bookings[idx] = prev.copyWith(
      status: BookingStatus.cancelled,
      cancellationReason: reason,
    );
    if (prev.status != BookingStatus.cancelled) {
      final rIdx = rides.indexWhere((r) => r.id == prev.rideId);
      if (rIdx != -1) {
        final r = rides[rIdx];
        rides[rIdx] = r.copyWith(
          remainingSeats:
              (r.remainingSeats + prev.seats).clamp(0, r.totalSeats),
        );
      }
    }
    return true;
  }

  @override
  Future<bool> cancelRide(String rideId, {String? reason}) async {
    final idx = rides.indexWhere((r) => r.id == rideId);
    if (idx == -1) return false;
    rides[idx] = rides[idx].copyWith(status: 'cancelled');
    return true;
  }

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
    final idx = rides.indexWhere((r) => r.id == rideId);
    if (idx == -1) return false;
    rides[idx] = rides[idx].copyWith(status: 'in_transit');
    return true;
  }

  @override
  Future<bool> completeRide(String rideId) async {
    final idx = rides.indexWhere((r) => r.id == rideId);
    if (idx == -1) return false;
    rides[idx] = rides[idx].copyWith(status: 'completed');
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
    final idx = bookings.indexWhere((b) => b.id == bookingId);
    if (idx == -1) return false;
    final parsed = status == 'rejected'
        ? BookingStatus.cancelled
        : BookingStatus.values.firstWhere(
            (e) => e.name == status,
            orElse: () => BookingStatus.confirmed,
          );
    bookings[idx] = bookings[idx].copyWith(
      status: parsed,
      cancellationReason: reason,
    );
    return true;
  }

  @override
  Future<List<RideModel>> getMyBookedRides() async {
    final ids = bookings
        .where(
          (b) =>
              b.passengerId == activeUid && b.status != BookingStatus.cancelled,
        )
        .map((b) => b.rideId)
        .toSet();
    return rides.where((r) => ids.contains(r.id)).toList();
  }

  @override
  Future<List<RideModel>> getMyDriverRides() async =>
      rides.where((r) => r.driverId == activeUid).toList();

  @override
  Future<List<BookingModel>> getBookingsForMyRides(String driverId) async =>
      bookings.where((b) => b.driverId == driverId).toList();

  @override
  Stream<List<RideModel>> streamPublicRides() =>
      Stream.value(rides.where((r) => r.isPubliclyBookableAt()).toList());

  @override
  Stream<List<RideModel>> streamMyDriverRides(String driverId) =>
      Stream.value(rides.where((r) => r.driverId == driverId).toList());

  @override
  Stream<List<BookingModel>> streamPassengerBookings(String passengerId) =>
      Stream.value(
        bookings.where((b) => b.passengerId == passengerId).toList(),
      );

  @override
  Stream<List<BookingModel>> streamDriverBookings(String driverId) =>
      Stream.value(bookings.where((b) => b.driverId == driverId).toList());

  @override
  Stream<List<BookingModel>> streamBookingsForDriver(String driverId) =>
      streamDriverBookings(driverId);
}

class _SharedBoardRepo
    implements
        IBoardRepository,
        IBoardLiveRepository,
        IBoardLifecycleRepository {
  String activeUid;
  final List<BoardAdModel> ads = [];
  final Map<String, List<BoardOfferModel>> offersByAd = {};
  int _seq = 0;

  _SharedBoardRepo({required this.activeUid});

  @override
  Future<BoardAdModel> createBoardAd(BoardAdModel ad) async {
    ads.removeWhere((a) => a.id == ad.id);
    ads.insert(0, ad);
    return ad;
  }

  @override
  Future<bool> deleteAd(String adId) async {
    ads.removeWhere((a) => a.id == adId);
    offersByAd.remove(adId);
    return true;
  }

  @override
  Future<List<BoardAdModel>> getBoardAds({
    BoardAdType? type,
    String? fromCity,
    String? toCity,
  }) async {
    final now = DateTime.now();
    return ads
        .where((a) => a.isOpenForOffers && !a.isExpiredAt(now))
        .toList();
  }

  @override
  Future<List<BoardAdModel>> getMyAds() async =>
      ads.where((a) => a.authorId == activeUid).toList();

  @override
  Future<List<BoardAdModel>> getMySentOffers() async {
    final out = <BoardAdModel>[];
    for (final entry in offersByAd.entries) {
      for (final offer in entry.value) {
        if (offer.driverId == activeUid) {
          final parent = ads.where((a) => a.id == entry.key).firstOrNull;
          if (parent != null) {
            out.add(
              parent.copyWith(
                myOfferId: offer.id,
                myOfferPrice: offer.price,
                myOfferStatus: offer.status,
              ),
            );
          }
        }
      }
    }
    return out;
  }

  @override
  Future<List<BoardOfferModel>> getOffersForAd(String adId) async =>
      List.unmodifiable(offersByAd[adId] ?? const []);

  @override
  Future<bool> makeOffer({
    required String adId,
    required int offerPrice,
    required String timeText,
    required String driverName,
    String? note,
    String? driverId,
    double? driverRating,
  }) async {
    final offer = BoardOfferModel(
      id: 'off_lc_${++_seq}',
      adId: adId,
      driverId: driverId ?? activeUid,
      driverName: driverName,
      price: offerPrice,
      note: note,
      timeText: timeText,
      status: 'pending',
      createdAt: DateTime.now().toUtc(),
    );
    offersByAd.putIfAbsent(adId, () => []).insert(0, offer);
    return true;
  }

  @override
  Future<bool> respondToOffer({
    required String adId,
    required String offerId,
    required String status,
    String? offererId,
    String? adTitle,
    String? responderName,
  }) async {
    final list = offersByAd[adId];
    if (list == null) return false;
    BoardOfferModel? accepted;
    for (var i = 0; i < list.length; i++) {
      if (list[i].id == offerId) {
        list[i] = list[i].copyWith(status: status);
        if (status == 'accepted') accepted = list[i];
      } else if (status == 'accepted' && list[i].status == 'pending') {
        list[i] = list[i].copyWith(status: 'rejected');
      }
    }
    if (status == 'accepted') {
      final idx = ads.indexWhere((a) => a.id == adId);
      if (idx != -1) {
        ads[idx] = ads[idx].copyWith(
          status: BoardAdStatus.matched,
          acceptedOfferId: offerId,
          acceptedOffererId: offererId ?? accepted?.driverId,
          acceptedOffererName: accepted?.driverName,
          myOfferPrice: accepted?.price,
        );
      }
    }
    return true;
  }

  @override
  Future<bool> completeMatchedAd({
    required String adId,
    String? peerUserId,
    String? adTitle,
  }) async {
    final idx = ads.indexWhere((a) => a.id == adId);
    if (idx == -1) return false;
    ads[idx] = ads[idx].copyWith(status: BoardAdStatus.completed);
    return true;
  }

  @override
  Future<bool> withdrawOffer(String adId) async => true;

  @override
  Stream<List<BoardOfferModel>> streamOffersForAd(String adId) =>
      Stream.value(offersByAd[adId] ?? const []);

  @override
  Stream<List<BoardAdModel>> streamBoardAds({
    BoardAdType? type,
    String? fromCity,
    String? toCity,
  }) =>
      Stream.fromFuture(
        getBoardAds(type: type, fromCity: fromCity, toCity: toCity),
      );

  @override
  Stream<List<BoardAdModel>> streamMyAds(String authorId) =>
      Stream.value(ads.where((a) => a.authorId == authorId).toList());

  @override
  Stream<List<BoardAdModel>> streamMySentOffers(String driverId) =>
      Stream.fromFuture(getMySentOffers());
}

class _SharedParcelsRepo implements IParcelsRepository, IParcelsLiveRepository {
  final List<ParcelModel> parcels = [];

  @override
  Future<List<ParcelModel>> getParcels() async => List.unmodifiable(parcels);

  @override
  Future<ParcelModel?> getParcelDetails(String parcelId) async {
    for (final p in parcels) {
      if (p.id == parcelId) return p;
    }
    return null;
  }

  @override
  Future<ParcelModel> createParcel(ParcelModel parcel) async {
    parcels.removeWhere((p) => p.id == parcel.id);
    parcels.insert(0, parcel);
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
    final idx = parcels.indexWhere((p) => p.id == parcelId);
    if (idx == -1) return false;
    parcels[idx] = parcels[idx].copyWith(status: status);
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
    final idx = parcels.indexWhere((p) => p.id == parcelId);
    if (idx == -1) return false;
    parcels[idx] = parcels[idx].copyWith(
      driverId: driverId,
      driverName: driverName ?? 'Carrier',
      status: ParcelStatusStep.accepted,
      rawStatus: 'accepted',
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
  }) async =>
      true;

  @override
  Stream<List<ParcelModel>> streamParcelsForUser(String uid) =>
      Stream.value(List.unmodifiable(parcels));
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
    child: MaterialApp(
      debugShowCheckedModeBanner: false,
      theme: AppTheme.lightTheme,
      locale: settings.locale,
      supportedLocales: const [Locale('ar', 'QA'), Locale('en', 'US')],
      localizationsDelegates: const [
        GlobalMaterialLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
      ],
      home: const MainNavShell(),
    ),
  );
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    SharedPreferences.setMockInitialValues(<String, Object>{});
    AppEnvironment.setFirebaseRuntimeActive(true);
  });

  tearDown(() {
    AppEnvironment.setFirebaseRuntimeActive(false);
    AppRepositories.instance.useLocalMocks(allowDevMocks: true);
  });

  group('Marketplace Supply/Demand Capacity, Expiry & Lifecycle Invariants', () {
    test(
      '1. Full-seat ride (3/3 seats booked) auto-delists from publicActiveRides, filteredRides & linked BoardAd; cancelling booking restores seats and re-lists both',
      () async {
        final ridesRepo = _InMemoryLiveRidesRepo(activeUid: 'driver_01');
        final boardRepo = _SharedBoardRepo(activeUid: 'driver_01');
        final provRepo = ProviderRepositoryImpl(allowDevMocks: true);
        AppRepositories.instance.configure(
          ridesRepo: ridesRepo,
          parcelsRepo: ParcelsRepositoryImpl(),
          boardRepo: boardRepo,
          chatRepo: _NoopChatRepo(),
          worksiteRepo: WorksiteRepositoryImpl(
            providerRepository: provRepo,
            allowDevMocks: true,
            seedSampleData: false,
          ),
          providerRepo: provRepo,
        );

        final rides = RidesProvider(initialUserId: 'driver_01')
          ..syncAuthSession(uid: 'driver_01');
        final board = BoardProvider(initialUserId: 'driver_01')
          ..syncAuthSession(uid: 'driver_01');

        final departure = DateTime.now().add(const Duration(hours: 6));
        final createdRide = rides.publishRide(
          driverId: 'driver_01',
          driverName: 'سالم المري',
          driverCar: 'Toyota Land Cruiser',
          driverPhone: '55123456',
          fromCity: 'الدوحة',
          toCity: 'الخور',
          departureDate: 'اليوم',
          departureTime: '8:00 م',
          departureAt: departure,
          availableSeats: 3,
          pricePerSeat: 35,
        );

        final linkedAd = board.postAd(
          type: BoardAdType.rideOffer,
          fromCity: 'الدوحة',
          toCity: 'الخور',
          timeText: 'اليوم · 3 مقاعد شاغرة',
          description: 'رحلة تشاركية مباشرة',
          priceOrBudget: 35,
          authorId: 'driver_01',
          authorName: 'سالم المري',
          linkedRideId: createdRide.id,
          expiresAt: createdRide.departureAt,
        );

        board.syncLinkedCatalogStates(
          closedRideIds: rides.closedOrFullRideIds,
          closedParcelIds: const <String>{},
        );
        expect(rides.publicActiveRides.map((r) => r.id), contains(createdRide.id));
        expect(rides.filteredRides.map((r) => r.id), contains(createdRide.id));
        expect(board.filteredAds.map((a) => a.id), contains(linkedAd.id));

        // Passenger 1 books 2 seats -> 1 seat left -> still publicly visible
        ridesRepo.activeUid = 'passenger_01';
        final passengerRides = RidesProvider(initialUserId: 'passenger_01')
          ..syncAuthSession(uid: 'passenger_01');
        await passengerRides.loadRides();
        final ok1 = await passengerRides.bookRide(createdRide, seats: 2);
        expect(ok1, isTrue);

        ridesRepo.activeUid = 'driver_01';
        await rides.loadRides();
        board.syncLinkedCatalogStates(
          closedRideIds: rides.closedOrFullRideIds,
          closedParcelIds: const <String>{},
        );
        expect(
          rides.publicActiveRides
              .firstWhere((r) => r.id == createdRide.id)
              .remainingSeats,
          1,
        );
        expect(board.filteredAds.map((a) => a.id), contains(linkedAd.id));

        // Passenger 2 books final 1 seat -> 0 seats left (3/3 full) -> AUTO-DELISTS!
        ridesRepo.activeUid = 'passenger_02';
        final passenger2Rides = RidesProvider(initialUserId: 'passenger_02')
          ..syncAuthSession(uid: 'passenger_02');
        await passenger2Rides.loadRides();
        final rideWithOneSeat = passenger2Rides.publicActiveRides
            .firstWhere((r) => r.id == createdRide.id);
        final ok2 = await passenger2Rides.bookRide(rideWithOneSeat, seats: 1);
        expect(ok2, isTrue);

        ridesRepo.activeUid = 'driver_01';
        await rides.loadRides();
        board.syncLinkedCatalogStates(
          closedRideIds: rides.closedOrFullRideIds,
          closedParcelIds: const <String>{},
        );
        expect(rides.publicActiveRides.any((r) => r.id == createdRide.id), isFalse);
        expect(rides.filteredRides.any((r) => r.id == createdRide.id), isFalse);
        expect(rides.closedOrFullRideIds, contains(createdRide.id));
        expect(board.filteredAds.any((a) => a.id == linkedAd.id), isFalse);

        // Passenger 2 cancels booking -> seat restored (1 seat) -> RE-LISTS BOTH!
        ridesRepo.activeUid = 'passenger_02';
        final cancelOk = await passenger2Rides.cancelBooking();
        expect(cancelOk, isTrue);

        ridesRepo.activeUid = 'driver_01';
        await rides.loadRides();
        board.syncLinkedCatalogStates(
          closedRideIds: rides.closedOrFullRideIds,
          closedParcelIds: const <String>{},
        );
        expect(rides.publicActiveRides.any((r) => r.id == createdRide.id), isTrue);
        expect(rides.filteredRides.any((r) => r.id == createdRide.id), isTrue);
        expect(
          rides.publicActiveRides
              .firstWhere((r) => r.id == createdRide.id)
              .remainingSeats,
          1,
        );
        expect(board.filteredAds.any((a) => a.id == linkedAd.id), isTrue);

        passenger2Rides.dispose();
        passengerRides.dispose();
        board.dispose();
        rides.dispose();
      },
    );

    test(
      '2. Time-based auto-expiry across Rides, Board Ads, Parcels, Worksite & Route Alerts, while null-timestamp relative strings never falsely expire',
      () async {
        final now = DateTime.now();
        final pastTime = now.subtract(const Duration(hours: 3));
        final futureTime = now.add(const Duration(hours: 5));

        final ridesRepo = RidesRepositoryImpl();
        final parcelsRepo = ParcelsRepositoryImpl();
        final boardRepo = BoardRepositoryImpl();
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

        // A. Rides: past departureAt expires; null departureAt relative string stays bookable
        final rides = RidesProvider(initialUserId: 'drv_exp')
          ..syncAuthSession(uid: 'drv_exp');
        final expiredRide = rides.publishRide(
          driverId: 'drv_exp',
          driverName: 'ناصر الكعبي',
          driverCar: 'Nissan Patrol',
          driverPhone: '55223344',
          fromCity: 'الدوحة',
          toCity: 'الوكرة',
          departureDate: '2020-05-01',
          departureTime: '08:00 ص',
          departureAt: pastTime,
          availableSeats: 2,
          pricePerSeat: 20,
        );
        const relativeRide = RideModel(
          id: 'ride_relative_null_ts',
          driverId: 'drv_exp',
          driverName: 'ناصر الكعبي',
          driverCar: 'Nissan Patrol',
          driverPhone: '55223344',
          fromCity: 'الدوحة',
          toCity: 'لوسيل',
          pickupPoint: 'الدوحة',
          dropoffPoint: 'لوسيل',
          departureDate: 'غداً',
          departureTime: 'صباحاً',
          departureAt: null,
          remainingSeats: 3,
          pricePerSeat: 25,
        );
        await ridesRepo.publishRide(relativeRide);
        await rides.loadRides();

        expect(expiredRide.isExpiredAt(now), isTrue);
        expect(relativeRide.isExpiredAt(now), isFalse);
        expect(rides.publicActiveRides.any((r) => r.id == expiredRide.id), isFalse);
        expect(rides.filteredRides.any((r) => r.id == expiredRide.id), isFalse);
        expect(rides.publicActiveRides.any((r) => r.id == relativeRide.id), isTrue);

        // B. Board Ads: past expiresAt hides from filteredAds; null expiresAt relative text stays active
        final board = BoardProvider(initialUserId: 'usr_board_exp')
          ..syncAuthSession(uid: 'usr_board_exp');
        final expiredAd = board.postAd(
          type: BoardAdType.rideRequest,
          fromCity: 'الدوحة',
          toCity: 'دخان',
          timeText: 'أمس 4:00 م',
          description: 'طلب منتهي',
          priceOrBudget: 40,
          expiresAt: pastTime,
        );
        await Future<void>.delayed(const Duration(milliseconds: 5));
        final relativeAd = board.postAd(
          type: BoardAdType.rideRequest,
          fromCity: 'الدوحة',
          toCity: 'الخور',
          timeText: 'الجمعة صباحاً',
          description: 'طلب مرن بدون تاريخ انتهاء صريح',
          priceOrBudget: 35,
          expiresAt: null,
        );
        expect(expiredAd.isExpiredAt(now), isTrue);
        expect(relativeAd.isExpiredAt(now), isFalse);
        expect(board.filteredAds.any((a) => a.id == expiredAd.id), isFalse);
        expect(board.filteredAds.any((a) => a.id == relativeAd.id), isTrue);
        expect(
          PostAdScreen.resolveAdExpiresAt('Within 2 hours', now: now).isAfter(now),
          isTrue,
        );

        // C. Parcels: past expiresAt hides from openParcels; null expiresAt stays open for carrier
        final sharedParcelsRepo = _SharedParcelsRepo();
        AppRepositories.instance.configure(
          ridesRepo: ridesRepo,
          parcelsRepo: sharedParcelsRepo,
          boardRepo: boardRepo,
          chatRepo: _NoopChatRepo(),
          worksiteRepo: wsRepo,
          providerRepo: provRepo,
        );
        await sharedParcelsRepo.createParcel(
          ParcelModel(
            id: 'prc_expired_1',
            senderId: 'sender_a',
            senderName: 'Sender A',
            route: 'الدوحة ← الخور',
            fromCity: 'الدوحة',
            toCity: 'الخور',
            description: 'طرد منتهي',
            size: ParcelSize.small,
            weightKg: 1.5,
            estimatedValue: 100,
            receiverName: 'Receiver A',
            receiverPhone: '55998877',
            fee: 25,
            pickupOtp: '1234',
            deliveryOtp: '5678',
            status: ParcelStatusStep.requested,
            expiresAt: pastTime,
          ),
        );
        await sharedParcelsRepo.createParcel(
          const ParcelModel(
            id: 'prc_relative_open_2',
            senderId: 'sender_a',
            senderName: 'Sender A',
            route: 'الدوحة ← لوسيل',
            fromCity: 'الدوحة',
            toCity: 'لوسيل',
            description: 'طرد مرن متاح',
            size: ParcelSize.envelope,
            weightKg: 0.5,
            estimatedValue: 50,
            receiverName: 'Receiver B',
            receiverPhone: '55998866',
            fee: 20,
            pickupOtp: '2233',
            deliveryOtp: '4455',
            status: ParcelStatusStep.requested,
            expiresAt: null,
          ),
        );
        final carrierParcels = ParcelsProvider(initialUserId: 'carrier_b')
          ..syncAuthSession(uid: 'carrier_b');
        await carrierParcels.loadParcels();

        expect(
          carrierParcels.openParcels.any((p) => p.id == 'prc_expired_1'),
          isFalse,
        );
        expect(carrierParcels.closedOrMatchedParcelIds, contains('prc_expired_1'));
        expect(
          carrierParcels.openParcels.any((p) => p.id == 'prc_relative_open_2'),
          isTrue,
        );

        // D. Worksite: past scheduledBy expires; null scheduledBy stays in publicOpenRequests
        AppEnvironment.setFirebaseRuntimeActive(false);
        final worksite = WorksiteProvider(
          worksiteRepository: wsRepo,
          providerRepository: provRepo,
          initialUserId: 'req_owner',
          initialUserName: 'المهندس حمد',
        );
        final expiredWorkReq = await wsRepo.createRequest(
          WorkRequest(
            id: '',
            requesterId: 'req_owner',
            requesterName: 'المهندس حمد',
            title: 'توريد كابلات منتهي الموعد',
            description: 'طلب قديم',
            supplyCategory: 'electrical_plumbing',
            pickupLocation: 'المنطقة الصناعية',
            dropoffWorksite: 'موقع لوسيل',
            municipality: 'لوسيل',
            estimatedItemsCostMinor: const MoneyMinor(10000),
            maxItemsCapMinor: const MoneyMinor(12000),
            deliveryFeeBudgetMinor: const MoneyMinor(4000),
            status: WorkRequestStatus.open,
            paymentMethod: PaymentMethod.cashOnDelivery,
            paymentSettlementStatus: PaymentSettlementStatus.unpaid,
            requiresPurchaseReceipt: true,
            scheduledBy: pastTime.toUtc(),
            createdAt: pastTime.subtract(const Duration(hours: 2)).toUtc(),
            updatedAt: pastTime.toUtc(),
          ),
        );
        final flexibleWorkReq = await wsRepo.createRequest(
          WorkRequest(
            id: '',
            requesterId: 'req_owner',
            requesterName: 'المهندس حمد',
            title: 'توريد مستلزمات مرن الموعد',
            description: 'طلب نشط بدون موعد منتهٍ',
            supplyCategory: 'tools_hardware',
            pickupLocation: 'الدوحة',
            dropoffWorksite: 'موقع الريان',
            municipality: 'الريان',
            estimatedItemsCostMinor: const MoneyMinor(8000),
            maxItemsCapMinor: const MoneyMinor(9000),
            deliveryFeeBudgetMinor: const MoneyMinor(3500),
            status: WorkRequestStatus.open,
            paymentMethod: PaymentMethod.cashOnDelivery,
            paymentSettlementStatus: PaymentSettlementStatus.unpaid,
            requiresPurchaseReceipt: true,
            scheduledBy: null,
            createdAt: now.toUtc(),
            updatedAt: now.toUtc(),
          ),
        );
        final futureWorkReq = await wsRepo.createRequest(
          WorkRequest(
            id: '',
            requesterId: 'req_owner',
            requesterName: 'المهندس حمد',
            title: 'توريد مستقبلي',
            description: 'طلب بموعد مستقبلي',
            supplyCategory: 'safety_ppe',
            pickupLocation: 'الدوحة',
            dropoffWorksite: 'موقع الخور',
            municipality: 'الخور',
            estimatedItemsCostMinor: const MoneyMinor(5000),
            maxItemsCapMinor: const MoneyMinor(6000),
            deliveryFeeBudgetMinor: const MoneyMinor(3000),
            status: WorkRequestStatus.open,
            paymentMethod: PaymentMethod.cashOnDelivery,
            paymentSettlementStatus: PaymentSettlementStatus.unpaid,
            requiresPurchaseReceipt: false,
            scheduledBy: futureTime.toUtc(),
            createdAt: now.toUtc(),
            updatedAt: now.toUtc(),
          ),
        );
        await worksite.loadRequests();

        expect(expiredWorkReq.isExpiredAt(now), isTrue);
        expect(flexibleWorkReq.isExpiredAt(now), isFalse);
        expect(futureWorkReq.isExpiredAt(now), isFalse);
        expect(
          worksite.publicOpenRequests.any((r) => r.id == expiredWorkReq.id),
          isFalse,
        );
        expect(worksite.requests.any((r) => r.id == expiredWorkReq.id), isFalse);
        expect(
          worksite.publicOpenRequests.any((r) => r.id == flexibleWorkReq.id),
          isTrue,
        );
        expect(
          worksite.publicOpenRequests.any((r) => r.id == futureWorkReq.id),
          isTrue,
        );

        // E. Route Alerts: past ISO date expires; relative string ('طوال الأسبوع') stays active
        AppEnvironment.setFirebaseRuntimeActive(true);
        final alerts = AlertsProvider(initialUserId: 'usr_alerts_exp')
          ..syncAuthSession(uid: 'usr_alerts_exp');
        alerts.addAlert(
          fromCity: 'الدوحة',
          toCity: 'الخور',
          dateRange: '2020-01-15',
          category: 'ركاب',
        );
        alerts.addAlert(
          fromCity: 'الدوحة',
          toCity: 'لوسيل',
          dateRange: 'طوال الأسبوع',
          category: 'طرد',
        );
        final pastIsoAlert =
            alerts.alerts.firstWhere((a) => a.dateRange == '2020-01-15');
        final relativeAlert =
            alerts.alerts.firstWhere((a) => a.dateRange == 'طوال الأسبوع');
        expect(pastIsoAlert.isExpiredAt(now), isTrue);
        expect(relativeAlert.expiresAt, isNull);
        expect(relativeAlert.isExpiredAt(now), isFalse);
        expect(alerts.activeAlertsCount, 1);

        alerts.dispose();
        worksite.dispose();
        carrierParcels.dispose();
        board.dispose();
        rides.dispose();
      },
    );

    test(
      '3. Matched open Parcel & assigned Worksite request immediately auto-delist from public open feeds and linked Board Ads',
      () async {
        const runnerId = ProviderRepositoryImpl.pilotApprovedProviderId;
        final sharedParcelsRepo = _SharedParcelsRepo();
        final boardRepo = _SharedBoardRepo(activeUid: 'sender_01');
        final provRepo = ProviderRepositoryImpl(allowDevMocks: true);
        final wsRepo = WorksiteRepositoryImpl(
          providerRepository: provRepo,
          allowDevMocks: true,
          seedSampleData: false,
        );
        AppRepositories.instance.configure(
          ridesRepo: RidesRepositoryImpl(),
          parcelsRepo: sharedParcelsRepo,
          boardRepo: boardRepo,
          chatRepo: _NoopChatRepo(),
          worksiteRepo: wsRepo,
          providerRepo: provRepo,
        );

        final senderParcels = ParcelsProvider(initialUserId: 'sender_01')
          ..syncAuthSession(uid: 'sender_01');
        final board = BoardProvider(initialUserId: 'sender_01')
          ..syncAuthSession(uid: 'sender_01');

        final createdParcel = await senderParcels.sendParcelAsync(
          fromCity: 'الدوحة',
          toCity: 'لوسيل',
          description: 'صندوق عينات هندسية',
          receiverName: 'م. جاسم',
          receiverPhone: '+97466112233',
          senderId: 'sender_01',
          senderName: 'م. طارق',
          fee: 30,
          expiresAt: DateTime.now().add(const Duration(hours: 24)),
        );
        expect(createdParcel, isNotNull);

        final linkedParcelAd = board.postAd(
          type: BoardAdType.parcelRequest,
          fromCity: 'الدوحة',
          toCity: 'لوسيل',
          timeText: 'أقرب مسافر متاح',
          description: 'طرد على الطريق',
          priceOrBudget: 30,
          authorId: 'sender_01',
          linkedParcelId: createdParcel!.id,
          expiresAt: createdParcel.expiresAt,
        );

        // Carrier sees open parcel & linked board ad initially
        final carrierParcels = ParcelsProvider(initialUserId: 'carrier_01')
          ..syncAuthSession(uid: 'carrier_01');
        await carrierParcels.loadParcels();
        board.syncLinkedCatalogStates(
          closedRideIds: const <String>{},
          closedParcelIds: carrierParcels.closedOrMatchedParcelIds,
        );
        expect(
          carrierParcels.openParcels.any((p) => p.id == createdParcel.id),
          isTrue,
        );
        expect(
          board.filteredAds.any((a) => a.id == linkedParcelAd.id),
          isTrue,
        );

        // Carrier accepts parcel -> auto-delists from openParcels AND linked BoardAd!
        final acceptedOk = await carrierParcels.acceptParcelRequest(
          createdParcel.id,
          driverId: 'carrier_01',
          driverName: 'سعود الناقل',
        );
        expect(acceptedOk, isTrue);
        board.syncLinkedCatalogStates(
          closedRideIds: const <String>{},
          closedParcelIds: carrierParcels.closedOrMatchedParcelIds,
        );
        expect(
          carrierParcels.openParcels.any((p) => p.id == createdParcel.id),
          isFalse,
        );
        expect(
          carrierParcels.closedOrMatchedParcelIds,
          contains(createdParcel.id),
        );
        expect(
          board.filteredAds.any((a) => a.id == linkedParcelAd.id),
          isFalse,
        );

        // Worksite: open request delists once offer is accepted & provider assigned
        AppEnvironment.setFirebaseRuntimeActive(false);
        final wsProvRepo = ProviderRepositoryImpl(allowDevMocks: true);
        final freshWsRepo = WorksiteRepositoryImpl(
          providerRepository: wsProvRepo,
          allowDevMocks: true,
          seedSampleData: false,
        );
        final nowUtc = DateTime.now().toUtc();
        final createdReq = await freshWsRepo.createRequest(
          WorkRequest(
            id: '',
            requesterId: 'requester_01',
            requesterName: 'شركة الخليج',
            title: 'توريد قواطع كهربائية',
            description: 'مطلوب قواطع أصلية مع فاتورة',
            supplyCategory: 'electrical_plumbing',
            pickupLocation: 'المنطقة الصناعية',
            dropoffWorksite: 'برج لوسيل',
            municipality: 'لوسيل',
            estimatedItemsCostMinor: const MoneyMinor(15000),
            maxItemsCapMinor: const MoneyMinor(18000),
            deliveryFeeBudgetMinor: const MoneyMinor(4500),
            status: WorkRequestStatus.open,
            paymentMethod: PaymentMethod.cashOnDelivery,
            paymentSettlementStatus: PaymentSettlementStatus.unpaid,
            requiresPurchaseReceipt: true,
            createdAt: nowUtc,
            updatedAt: nowUtc,
          ),
        );

        final runnerWs = WorksiteProvider(
          worksiteRepository: freshWsRepo,
          providerRepository: wsProvRepo,
          initialUserId: runnerId,
          initialUserName: 'فهد المنفذ',
        );
        await runnerWs.loadRequests();
        expect(
          runnerWs.publicOpenRequests.any((r) => r.id == createdReq.id),
          isTrue,
        );

        final submittedOffer = await freshWsRepo.submitOffer(
          WorkOffer(
            id: '',
            requestId: createdReq.id,
            providerId: runnerId,
            providerName: 'فهد المنفذ',
            providerRating: 4.9,
            providerCompletedJobs: 12,
            proposedFeeMinor: const MoneyMinor(4500),
            estimatedEtaMinutes: 35,
            notes: 'جاهز للتوريد فوراً',
            createdAt: nowUtc,
            updatedAt: nowUtc,
          ),
        );

        final requesterWs = WorksiteProvider(
          worksiteRepository: freshWsRepo,
          providerRepository: wsProvRepo,
          initialUserId: 'requester_01',
          initialUserName: 'شركة الخليج',
        );
        final assignOk = await requesterWs.acceptOffer(
          requestId: createdReq.id,
          offerId: submittedOffer.id,
        );
        expect(assignOk, isNotNull);

        await runnerWs.loadRequests();
        expect(
          runnerWs.publicOpenRequests.any((r) => r.id == createdReq.id),
          isFalse,
        );
        expect(
          runnerWs.requests.any((r) => r.id == createdReq.id),
          isFalse,
        );

        runnerWs.dispose();
        requesterWs.dispose();
        carrierParcels.dispose();
        board.dispose();
        senderParcels.dispose();
      },
    );

    testWidgets(
      '4. Symmetric BoardAdStatus.matched stays Active in نشاطي for BOTH Author & Accepted Offerer, and completeMatchedAd moves BOTH symmetrically to Past',
      (tester) async {
        addTearDown(() {
          tester.view.resetPhysicalSize();
          tester.view.resetDevicePixelRatio();
        });
        tester.view.physicalSize = const Size(430, 932);
        tester.view.devicePixelRatio = 1.0;

        const authorUser = UserModel(
          id: 'sym_author_01',
          fullName: 'عبدالله الكواري',
          phone: '55101010',
          gender: UserGender.male,
          email: 'sym_author@mashwar.qa',
          isVerified: true,
        );
        const offererUser = UserModel(
          id: 'sym_offerer_02',
          fullName: 'راشد النعيمي',
          phone: '55202020',
          gender: UserGender.male,
          email: 'sym_offerer@mashwar.qa',
          isVerified: true,
        );

        final sharedBoardRepo = _SharedBoardRepo(activeUid: authorUser.id);
        final ridesRepo = _InMemoryLiveRidesRepo(activeUid: authorUser.id);
        final parcelsRepo = _SharedParcelsRepo();
        final provRepo = ProviderRepositoryImpl(allowDevMocks: true);
        final wsRepo = WorksiteRepositoryImpl(
          providerRepository: provRepo,
          allowDevMocks: true,
          seedSampleData: false,
        );
        AppRepositories.instance.configure(
          ridesRepo: ridesRepo,
          parcelsRepo: parcelsRepo,
          boardRepo: sharedBoardRepo,
          chatRepo: _NoopChatRepo(),
          worksiteRepo: wsRepo,
          providerRepo: provRepo,
        );

        // Author posts ad, Offerer submits offer, Author accepts -> matched!
        const seedAd = BoardAdModel(
          id: 'ad_sym_deal_01',
          authorId: 'sym_author_01',
          type: BoardAdType.rideRequest,
          authorName: 'عبدالله الكواري',
          postedAgo: 'الآن',
          fromCity: 'الدوحة',
          toCity: 'الخور',
          timeText: 'اليوم 7:00 م',
          description: 'مشوار مسائي للخور',
          priceOrBudget: 40,
          status: BoardAdStatus.active,
        );
        await sharedBoardRepo.createBoardAd(seedAd);
        sharedBoardRepo.activeUid = offererUser.id;
        await sharedBoardRepo.makeOffer(
          adId: seedAd.id,
          offerPrice: 40,
          timeText: 'اليوم 7:00 م',
          driverName: offererUser.fullName,
          driverId: offererUser.id,
        );
        final createdOfferId =
            sharedBoardRepo.offersByAd[seedAd.id]!.first.id;
        sharedBoardRepo.activeUid = authorUser.id;
        await sharedBoardRepo.respondToOffer(
          adId: seedAd.id,
          offerId: createdOfferId,
          status: 'accepted',
          offererId: offererUser.id,
        );

        // Verify BOTH Author and Offerer see it in Active (نشاطي) with متطابق + تم التنفيذ
        final settings = SettingsProvider()..setLocale(const Locale('ar', 'QA'));
        final authorAuth = await _makeSignedInAuth(authorUser);
        final authorRides = RidesProvider(initialUserId: authorUser.id)
          ..syncAuthSession(uid: authorUser.id);
        final authorParcels = ParcelsProvider(initialUserId: authorUser.id)
          ..syncAuthSession(uid: authorUser.id);
        final authorBoard = BoardProvider(initialUserId: authorUser.id)
          ..syncAuthSession(uid: authorUser.id);
        final authorWs = WorksiteProvider(
          worksiteRepository: wsRepo,
          providerRepository: provRepo,
          initialUserId: authorUser.id,
          initialUserName: authorUser.fullName,
        );
        final authorChat = ChatProvider(initialUserId: authorUser.id);
        await authorBoard.loadBoardAds();

        expect(authorBoard.filteredAds.any((a) => a.id == seedAd.id), isFalse);

        await tester.pumpWidget(
          _buildShellHarness(
            settings: settings,
            auth: authorAuth,
            rides: authorRides,
            parcels: authorParcels,
            board: authorBoard,
            worksite: authorWs,
            chat: authorChat,
          ),
        );
        await tester.pumpAndSettle();
        await tester.tap(find.text('نشاطي').first);
        await tester.pumpAndSettle();

        expect(
          find.byKey(const ValueKey('activity_ad_ad_sym_deal_01')),
          findsOneWidget,
        );
        expect(find.text('متطابق'), findsOneWidget);
        expect(
          find.byKey(const ValueKey('activity_ad_complete_ad_sym_deal_01')),
          findsOneWidget,
        );

        // Switch harness to Accepted Offerer BEFORE completion -> ALSO in Active!
        sharedBoardRepo.activeUid = offererUser.id;
        ridesRepo.activeUid = offererUser.id;
        final offererAuth = await _makeSignedInAuth(offererUser);
        final offererRides = RidesProvider(initialUserId: offererUser.id)
          ..syncAuthSession(uid: offererUser.id);
        final offererParcels = ParcelsProvider(initialUserId: offererUser.id)
          ..syncAuthSession(uid: offererUser.id);
        final offererBoard = BoardProvider(initialUserId: offererUser.id)
          ..syncAuthSession(uid: offererUser.id);
        final offererWs = WorksiteProvider(
          worksiteRepository: wsRepo,
          providerRepository: provRepo,
          initialUserId: offererUser.id,
          initialUserName: offererUser.fullName,
        );
        final offererChat = ChatProvider(initialUserId: offererUser.id);
        await offererBoard.loadBoardAds();
        await offererBoard.loadMySentOffers();

        await tester.pumpWidget(
          _buildShellHarness(
            settings: settings,
            auth: offererAuth,
            rides: offererRides,
            parcels: offererParcels,
            board: offererBoard,
            worksite: offererWs,
            chat: offererChat,
          ),
        );
        await tester.pumpAndSettle();
        await tester.tap(find.text('نشاطي').first);
        await tester.pumpAndSettle();

        expect(
          find.byKey(const ValueKey('activity_ad_ad_sym_deal_01')),
          findsOneWidget,
        );
        expect(find.text('متطابق'), findsOneWidget);
        expect(
          find.byKey(const ValueKey('activity_ad_chat_ad_sym_deal_01')),
          findsOneWidget,
        );
        expect(
          find.byKey(const ValueKey('activity_ad_complete_ad_sym_deal_01')),
          findsOneWidget,
        );

        // Offerer taps Mark Completed -> moves Offerer to Past AND shared repo updates Author symmetrically!
        await tester.tap(
          find.byKey(const ValueKey('activity_ad_complete_ad_sym_deal_01')),
        );
        await tester.pumpAndSettle();

        expect(
          find.byKey(const ValueKey('activity_ad_ad_sym_deal_01')),
          findsNothing,
        );
        await tester.tap(
          find.byKey(const ValueKey('activity_segment_completed')),
        );
        await tester.pumpAndSettle();
        expect(
          find.byKey(const ValueKey('activity_ad_ad_sym_deal_01')),
          findsOneWidget,
        );
        expect(find.text('مكتمل'), findsOneWidget);

        // Verify Author ALSO sees it in Past after reload!
        sharedBoardRepo.activeUid = authorUser.id;
        await authorBoard.loadBoardAds();
        expect(
          authorBoard.myAds.firstWhere((a) => a.id == seedAd.id).status,
          BoardAdStatus.completed,
        );

        await tester.pumpWidget(const SizedBox.shrink());
        await tester.pump();
        offererChat.dispose();
        offererWs.dispose();
        offererBoard.dispose();
        offererParcels.dispose();
        offererRides.dispose();
        offererAuth.dispose();
        authorChat.dispose();
        authorWs.dispose();
        authorBoard.dispose();
        authorParcels.dispose();
        authorRides.dispose();
        authorAuth.dispose();
        settings.dispose();
      },
    );

    testWidgets(
      '5 & 6. cancelParcel retains parcel with isCancelled: true in Past (ملغي), disputed parcel renders متنازع عليه, and BoardAdType.goodsDelivery renders under Filter 3 (التوريد)',
      (tester) async {
        addTearDown(() {
          tester.view.resetPhysicalSize();
          tester.view.resetDevicePixelRatio();
        });
        tester.view.physicalSize = const Size(430, 932);
        tester.view.devicePixelRatio = 1.0;

        const user = UserModel(
          id: 'usr_lifecycle_ui_05',
          fullName: 'يوسف السليطي',
          phone: '55778899',
          gender: UserGender.male,
          email: 'yousef@mashwar.qa',
          isVerified: true,
        );

        final sharedBoardRepo = _SharedBoardRepo(activeUid: user.id);
        final ridesRepo = _InMemoryLiveRidesRepo(activeUid: user.id);
        final parcelsRepo = _SharedParcelsRepo();
        final provRepo = ProviderRepositoryImpl(allowDevMocks: true);
        final wsRepo = WorksiteRepositoryImpl(
          providerRepository: provRepo,
          allowDevMocks: true,
          seedSampleData: false,
        );
        AppRepositories.instance.configure(
          ridesRepo: ridesRepo,
          parcelsRepo: parcelsRepo,
          boardRepo: sharedBoardRepo,
          chatRepo: _NoopChatRepo(),
          worksiteRepo: wsRepo,
          providerRepo: provRepo,
        );

        final settings = SettingsProvider()..setLocale(const Locale('ar', 'QA'));
        final auth = await _makeSignedInAuth(user);
        final rides = RidesProvider(initialUserId: user.id)
          ..syncAuthSession(uid: user.id);
        final parcels = ParcelsProvider(initialUserId: user.id)
          ..syncAuthSession(uid: user.id);
        final board = BoardProvider(initialUserId: user.id)
          ..syncAuthSession(uid: user.id);
        final worksite = WorksiteProvider(
          worksiteRepository: wsRepo,
          providerRepository: provRepo,
          initialUserId: user.id,
          initialUserName: user.fullName,
        );
        final chat = ChatProvider(initialUserId: user.id);

        // Seed two distinct parcels directly (avoids FakeAsync timestamp collisions)
        const cancellableParcel = ParcelModel(
          id: 'parcel_cancel_01',
          senderId: 'usr_lifecycle_ui_05',
          senderName: 'يوسف السليطي',
          route: 'الدوحة ← الوكرة',
          fromCity: 'الدوحة',
          toCity: 'الوكرة',
          description: 'طرد سيتم إلغاؤه',
          size: ParcelSize.small,
          weightKg: 1.0,
          estimatedValue: 100,
          receiverName: 'سعد',
          receiverPhone: '+97455110022',
          fee: 20,
          pickupOtp: '1122',
          deliveryOtp: '3344',
          status: ParcelStatusStep.requested,
        );
        const disputedParcel = ParcelModel(
          id: 'parcel_dispute_02',
          senderId: 'usr_lifecycle_ui_05',
          senderName: 'يوسف السليطي',
          driverId: 'carrier_99',
          driverName: 'سعود الناقل',
          route: 'الدوحة ← لوسيل',
          fromCity: 'الدوحة',
          toCity: 'لوسيل',
          description: 'طرد قيد النزاع',
          size: ParcelSize.small,
          weightKg: 1.5,
          estimatedValue: 200,
          receiverName: 'ماجد',
          receiverPhone: '+97455110033',
          fee: 35,
          pickupOtp: '5566',
          deliveryOtp: '7788',
          status: ParcelStatusStep.inTransit,
        );
        await parcelsRepo.createParcel(cancellableParcel);
        await parcelsRepo.createParcel(disputedParcel);
        await parcels.loadParcels();
        await board.loadBoardAds();

        await parcels.submitParcelDispute(
          parcelId: disputedParcel.id,
          reason: 'تأخر التسليم',
          details: 'تجاوز الموعد المتفق عليه',
        );

        final cancelledOk = await parcels.cancelParcel(cancellableParcel.id);
        expect(cancelledOk, isTrue);
        final retained =
            parcels.parcels.firstWhere((p) => p.id == cancellableParcel.id);
        expect(retained.isCancelled, isTrue);
        // Mirror backend persistence (in prod FirebaseParcelsRepository.cancelParcel writes status:'cancelled')
        await parcelsRepo.createParcel(retained);
        await parcelsRepo.createParcel(
          parcels.parcels.firstWhere((p) => p.id == disputedParcel.id),
        );

        // Post a BoardAdType.goodsDelivery ad
        final goodsAd = board.postAd(
          type: BoardAdType.goodsDelivery,
          fromCity: 'المنطقة الصناعية',
          toCity: 'لوسيل',
          timeText: 'اليوم 4:00 م',
          description: 'توريد معدات لموقع لوسيل',
          priceOrBudget: 55,
          authorId: user.id,
          authorName: user.fullName,
          expiresAt: DateTime.now().add(const Duration(hours: 12)),
        );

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

        // Filter 2 (الطرود / Parcels): disputed parcel is shown with متنازع عليه,
        // cancelled parcel is NOT in Active, and goodsDelivery ad is NOT in Filter 2!
        final parcelsFilter = find.byKey(const ValueKey('activity_filter_parcels'));
        await tester.ensureVisible(parcelsFilter);
        await tester.pumpAndSettle();
        await tester.tap(parcelsFilter);
        await tester.pumpAndSettle();

        expect(
          find.byKey(ValueKey('activity_parcel_${disputedParcel.id}')),
          findsOneWidget,
        );
        expect(find.text('متنازع عليه'), findsOneWidget);
        expect(
          find.byKey(ValueKey('activity_parcel_${cancellableParcel.id}')),
          findsNothing,
        );
        expect(
          find.byKey(ValueKey('activity_ad_${goodsAd.id}')),
          findsNothing,
        );

        // Filter 3 (التوريد / Supply): goodsDelivery ad IS shown here!
        final supplyFilter = find.byKey(const ValueKey('activity_filter_supply'));
        await tester.ensureVisible(supplyFilter);
        await tester.pumpAndSettle();
        await tester.tap(supplyFilter);
        await tester.pumpAndSettle();
        expect(
          find.byKey(ValueKey('activity_ad_${goodsAd.id}')),
          findsOneWidget,
        );

        // Switch to Past (المكتملة والسابقة) under Parcels filter -> cancelled parcel appears with ملغي!
        await tester.ensureVisible(parcelsFilter);
        await tester.pumpAndSettle();
        await tester.tap(parcelsFilter);
        await tester.pumpAndSettle();
        await tester.tap(
          find.byKey(const ValueKey('activity_segment_completed')),
        );
        await tester.pumpAndSettle();

        expect(
          find.byKey(ValueKey('activity_parcel_${cancellableParcel.id}')),
          findsOneWidget,
        );
        expect(find.text('ملغي'), findsOneWidget);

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
  });
}
