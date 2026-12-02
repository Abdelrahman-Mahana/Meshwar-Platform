import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:mashwar/core/config/app_environment.dart';
import 'package:mashwar/core/theme/app_theme.dart';
import 'package:mashwar/data/mock_data.dart';
import 'package:mashwar/data/models/board_ad_model.dart';
import 'package:mashwar/data/models/booking_model.dart';
import 'package:mashwar/data/models/chat_message_model.dart';
import 'package:mashwar/data/models/parcel_model.dart';
import 'package:mashwar/data/models/ride_model.dart';
import 'package:mashwar/data/models/route_alert_model.dart';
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
    String? attachmentName,
    String? attachmentType,
    int? attachmentSizeBytes,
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
        attachmentUrl: attachmentUrl,
        attachmentName: attachmentName,
        attachmentType: attachmentType,
        attachmentSizeBytes: attachmentSizeBytes,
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

class _TestProviderRepo extends ProviderRepositoryImpl {
  _TestProviderRepo() : super(allowDevMocks: true);

  @override
  bool get isDevMockActive => true;
}

class _OverrideWorksiteRepo extends WorksiteRepositoryImpl {
  final Map<String, WorkRequest> overrides = {};

  _OverrideWorksiteRepo({
    required super.providerRepository,
    super.allowDevMocks = true,
    super.seedSampleData = false,
  });

  @override
  bool get isDevMockActive => true;

  @override
  Future<WorkRequest?> getRequestById(String requestId) async {
    if (overrides.containsKey(requestId)) return overrides[requestId];
    return super.getRequestById(requestId);
  }

  @override
  Future<List<WorkRequest>> listRequests({
    WorkRequestStatus? status,
    String? municipality,
    String? requesterId,
    String? assignedProviderId,
    int limit = 50,
  }) async {
    final base = await super.listRequests(
      status: status,
      municipality: municipality,
      requesterId: requesterId,
      assignedProviderId: assignedProviderId,
      limit: limit,
    );
    return base.map((r) => overrides[r.id] ?? r).toList();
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
  bool? enableLiveClockTicker,
  DateTime Function()? nowBuilder,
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
      home: MainNavShell(
        enableLiveClockTicker: enableLiveClockTicker,
        nowBuilder: nowBuilder,
      ),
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

        // E. Route Alerts: past ISO date expires; relative string ('طوال الأسبوع') resolves to +7d future expiresAt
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
        expect(relativeAlert.expiresAt, isNotNull);
        expect(relativeAlert.expiresAt!.isAfter(now), isTrue);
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

    test(
      '7. Legacy Firestore docs (null departureAt/expiresAt/scheduledBy + createdAt 8 days ago) auto-expire, MockData stays active, and slot/weekday parsers resolve accurately',
      () {
        final now = DateTime(2026, 12, 1, 14, 0);
        final eightDaysAgo = now.subtract(const Duration(days: 8)).toUtc();

        // A. Legacy persisted Firestore docs with createdAt 8 days ago expire cleanly
        final legacyRide = RideModel.fromJson({
          'id': 'legacy_ride_01',
          'driverId': 'drv_leg_1',
          'driverName': 'كابتن قديم',
          'driverCar': 'لاندكروزر',
          'driverPhone': '55110011',
          'fromCity': 'الدوحة',
          'toCity': 'الخور',
          'pickupPoint': 'مشيرب',
          'dropoffPoint': 'الخور',
          'departureDate': 'اليوم',
          'departureTime': 'أي وقت',
          'remainingSeats': 3,
          'pricePerSeat': 25,
          'status': 'active',
          'createdAt': eightDaysAgo.toIso8601String(),
        });
        expect(legacyRide.departureAt, isNull);
        expect(legacyRide.createdAt, isNotNull);
        expect(legacyRide.toJson().containsKey('createdAt'), isFalse);
        expect(legacyRide.isExpiredAt(now), isTrue);

        final legacyBoardAd = BoardAdModel.fromJson({
          'id': 'legacy_ad_01',
          'type': BoardAdType.rideRequest.name,
          'authorId': 'usr_leg_1',
          'authorName': 'عضو قديم',
          'fromCity': 'الدوحة',
          'toCity': 'الوكرة',
          'timeText': 'اليوم مساءً',
          'description': 'طلب قديم بدون expiresAt',
          'priceOrBudget': 30,
          'status': BoardAdStatus.active.name,
          'createdAt': eightDaysAgo.toIso8601String(),
        });
        expect(legacyBoardAd.expiresAt, isNull);
        expect(legacyBoardAd.toJson().containsKey('createdAt'), isFalse);
        expect(legacyBoardAd.isExpiredAt(now), isTrue);

        final legacyParcel = ParcelModel(
          id: 'legacy_parcel_01',
          senderId: 'usr_leg_1',
          route: 'الدوحة ← لوسيل',
          description: 'طرد قديم بدون expiresAt',
          size: ParcelSize.small,
          weightKg: 1.0,
          estimatedValue: 100,
          receiverName: 'خالد',
          receiverPhone: '55112233',
          fee: 20,
          pickupOtp: '1234',
          status: ParcelStatusStep.requested,
          createdAt: eightDaysAgo,
        );
        expect(legacyParcel.isExpiredAt(now), isTrue);

        final legacyWorkReq = WorkRequest(
          id: 'wr_legacy_real_01',
          requesterId: 'usr_leg_1',
          requesterName: 'مقاول',
          title: 'طلب توريد قديم بدون scheduledBy',
          description: 'مواد بناء',
          supplyCategory: 'building_materials',
          pickupLocation: 'الصناعية',
          dropoffWorksite: 'لوسيل',
          municipality: 'لوسيل',
          estimatedItemsCostMinor: MoneyMinor.fromMajorQar(200),
          maxItemsCapMinor: MoneyMinor.fromMajorQar(250),
          deliveryFeeBudgetMinor: MoneyMinor.fromMajorQar(40),
          status: WorkRequestStatus.open,
          paymentMethod: PaymentMethod.cashOnDelivery,
          createdAt: eightDaysAgo,
          updatedAt: eightDaysAgo,
        );
        expect(legacyWorkReq.isExpiredAt(now), isTrue);

        final legacyAlert = RouteAlertModel.fromJson({
          'id': 'legacy_alert_01',
          'fromCity': 'الدوحة',
          'toCity': 'دخان',
          'dateRange': 'غداً',
          'category': 'ركاب',
          'createdAt': eightDaysAgo.toIso8601String(),
        });
        expect(legacyAlert.toJson().containsKey('createdAt'), isFalse);
        expect(legacyAlert.isExpiredAt(now), isTrue);

        // B. MockData (createdAt == null) and dev_req_* seed items NEVER expire
        for (final r in MockData.initialRides.where((r) => r.status == 'active')) {
          expect(r.isExpiredAt(now), isFalse);
        }
        for (final a in MockData.initialBoardAds) {
          expect(a.isExpiredAt(now), isFalse);
        }
        final devSeedWorkReq = legacyWorkReq.copyWith(id: 'dev_req_sample_01');
        expect(devSeedWorkReq.isExpiredAt(now), isFalse);

        // C. RidesProvider.parseDateTimeLabels for picker slots
        final refMorning = DateTime(2026, 12, 1, 8, 30); // Tuesday
        final anyTimeSlot = RidesProvider.parseDateTimeLabels(
          departureDate: 'اليوم',
          departureTime: 'أي وقت',
          now: refMorning,
        );
        expect(anyTimeSlot, DateTime(2026, 12, 1, 23, 59, 59));

        final morningRange = RidesProvider.parseDateTimeLabels(
          departureDate: 'اليوم',
          departureTime: 'صباحاً 5-12',
          now: refMorning,
        );
        expect(morningRange, DateTime(2026, 12, 1, 12, 0));
        expect(morningRange!.isAfter(refMorning), isTrue);

        final noonRange = RidesProvider.parseDateTimeLabels(
          departureDate: 'اليوم',
          departureTime: 'ظهراً 12-4',
          now: DateTime(2026, 12, 1, 13, 30),
        );
        expect(noonRange, DateTime(2026, 12, 1, 16, 0));

        final eveningRange = RidesProvider.parseDateTimeLabels(
          departureDate: 'اليوم',
          departureTime: 'مساءً 4-9',
          now: DateTime(2026, 12, 1, 17, 30),
        );
        expect(eveningRange, DateTime(2026, 12, 1, 21, 0));

        // D. PostAdScreen.resolveAdExpiresAt for weekday-without-digits & before-noon
        // 2026-12-01 is Tuesday -> next Friday is 2026-12-04 at 15:00
        final friAfternoon = PostAdScreen.resolveAdExpiresAt(
          'الجمعة بعد الظهر',
          now: refMorning,
        );
        expect(friAfternoon, DateTime(2026, 12, 4, 15, 0));

        final todayBeforeNoon = PostAdScreen.resolveAdExpiresAt(
          'اليوم قبل الظهر',
          now: refMorning,
        );
        expect(todayBeforeNoon, DateTime(2026, 12, 1, 12, 30));
      },
    );

    testWidgets(
      '8. Expired Ride, Board Ad, Parcel & Worksite Request all route to Past in نشاطي with منتهية الموعد / منتهي الصلاحية badges and ZERO Action Needed banner inflation',
      (tester) async {
        addTearDown(() {
          tester.view.resetPhysicalSize();
          tester.view.resetDevicePixelRatio();
        });
        tester.view.physicalSize = const Size(430, 1200);
        tester.view.devicePixelRatio = 1.0;

        const user = UserModel(
          id: 'usr_exp_all_08',
          fullName: 'عبدالعزيز الكواري',
          phone: '55112244',
          gender: UserGender.male,
          email: 'abdulaziz@mashwar.qa',
          isVerified: true,
        );

        final ridesRepo = _InMemoryLiveRidesRepo(activeUid: user.id);
        final parcelsRepo = _SharedParcelsRepo();
        final boardRepo = _SharedBoardRepo(activeUid: user.id);
        final provRepo = _TestProviderRepo();
        final wsRepo = _OverrideWorksiteRepo(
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

        final pastTime = DateTime.now().subtract(const Duration(hours: 4));

        // 1. Expired published ride + stale pending passenger booking on it
        final expiredRide = RideModel(
          id: 'ride_exp_ui_01',
          driverId: user.id,
          driverName: user.fullName,
          driverCar: 'نيسان باترول',
          driverPhone: user.phone,
          fromCity: 'الدوحة',
          toCity: 'الخور',
          pickupPoint: 'مشيرب',
          dropoffPoint: 'الخور',
          departureDate: 'أمس',
          departureTime: '08:00 ص',
          departureAt: pastTime,
          remainingSeats: 2,
          pricePerSeat: 30,
          status: 'active',
        );
        await ridesRepo.publishRide(expiredRide);
        ridesRepo.bookings.add(
          BookingModel(
            id: 'bk_on_expired_ride',
            rideId: expiredRide.id,
            driverId: user.id,
            passengerId: 'pass_other_99',
            passengerName: 'راكب متأخر',
            passengerPhone: '55998877',
            seats: 1,
            totalPrice: 30,
            pickupLocation: 'الدوحة',
            dropoffLocation: 'الخور',
            status: BookingStatus.pending,
            otpCode: '1111',
            createdAt: pastTime.toUtc(),
          ),
        );

        // 2. Expired Board Ad with a stale pending incoming offer
        final expiredAd = BoardAdModel(
          id: 'ad_exp_ui_01',
          type: BoardAdType.rideRequest,
          authorId: user.id,
          authorName: user.fullName,
          fromCity: 'لوسيل',
          toCity: 'الدوحة',
          timeText: 'أمس',
          description: 'طلب رحلة منتهي الصلاحية',
          priceOrBudget: 25,
          postedAgo: 'أمس',
          status: BoardAdStatus.active,
          expiresAt: pastTime,
        );
        await boardRepo.createBoardAd(expiredAd);
        await boardRepo.makeOffer(
          adId: expiredAd.id,
          offerPrice: 25,
          timeText: 'أمس',
          driverName: 'سائق خارجي',
          driverId: 'other_offerer_01',
        );

        // 3. Expired unaccepted incoming Parcel
        await parcelsRepo.createParcel(
          ParcelModel(
            id: 'parcel_exp_ui_01',
            senderId: 'sender_other_01',
            senderName: 'مرسل',
            driverId: user.id,
            driverName: user.fullName,
            fromCity: 'الدوحة',
            toCity: 'الوكرة',
            route: 'الدوحة ← الوكرة',
            description: 'طرد منتهي الموعد',
            size: ParcelSize.small,
            weightKg: 1.0,
            estimatedValue: 100,
            receiverName: 'مستلم',
            receiverPhone: '55223344',
            fee: 20,
            pickupOtp: '2222',
            deliveryOtp: '3333',
            status: ParcelStatusStep.requested,
            expiresAt: pastTime,
          ),
        );

        // 4. Expired unassigned Worksite request with offerReceived
        final expiredWorkReq = await wsRepo.createRequest(
          WorkRequest(
            id: 'wr_exp_ui_01',
            requesterId: user.id,
            requesterName: user.fullName,
            title: 'طلب توريد منتهي الموعد',
            description: 'أسمنت وحديد',
            supplyCategory: 'building_materials',
            pickupLocation: 'الصناعية',
            dropoffWorksite: 'الريان',
            municipality: 'الريان',
            estimatedItemsCostMinor: MoneyMinor.fromMajorQar(300),
            maxItemsCapMinor: MoneyMinor.fromMajorQar(350),
            deliveryFeeBudgetMinor: MoneyMinor.fromMajorQar(50),
            scheduledBy: pastTime.toUtc(),
            status: WorkRequestStatus.open,
            paymentMethod: PaymentMethod.cashOnDelivery,
            createdAt: pastTime.subtract(const Duration(hours: 2)).toUtc(),
            updatedAt: pastTime.toUtc(),
          ),
        );
        await wsRepo.submitOffer(
          WorkOffer(
            id: 'wo_on_exp_08',
            requestId: expiredWorkReq.id,
            providerId: ProviderRepositoryImpl.pilotApprovedProviderId,
            providerName: 'سالم المندوب',
            providerRating: 4.9,
            providerCompletedJobs: 12,
            proposedFeeMinor: MoneyMinor.fromMajorQar(45),
            estimatedEtaMinutes: 35,
            createdAt: pastTime.subtract(const Duration(hours: 1)).toUtc(),
            updatedAt: pastTime.subtract(const Duration(hours: 1)).toUtc(),
          ),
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

        await rides.loadRides();
        await rides.loadDriverBookings(driverId: user.id);
        await parcels.loadParcels();
        await board.loadBoardAds();
        await board.refreshIncomingOfferCountsForMyAds();
        await worksite.loadRequests();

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

        // Active tab has 0 items, empty state is shown, and Action Needed banner is NOT rendered!
        expect(find.text('النشطة والجارية (0)'), findsOneWidget);
        expect(find.text('المكتملة والسابقة (4)'), findsOneWidget);
        expect(
          find.byKey(const ValueKey('activity_action_needed_banner')),
          findsNothing,
        );
        expect(
          find.byKey(const ValueKey('activity_empty_state_card')),
          findsOneWidget,
        );

        // Switch to Past -> all 4 expired cards appear with Expired badges and no stale Review Offers CTA
        await tester.tap(
          find.byKey(const ValueKey('activity_segment_completed')),
        );
        await tester.pumpAndSettle();

        expect(
          find.byKey(ValueKey('activity_trip_${expiredRide.id}')),
          findsOneWidget,
        );
        expect(
          find.byKey(ValueKey('activity_ad_${expiredAd.id}')),
          findsOneWidget,
        );
        expect(
          find.byKey(const ValueKey('activity_parcel_parcel_exp_ui_01')),
          findsOneWidget,
        );
        expect(
          find.byKey(ValueKey('activity_card_${expiredWorkReq.id}')),
          findsOneWidget,
        );
        expect(find.text('منتهية الموعد'), findsOneWidget);
        expect(find.text('منتهي الصلاحية'), findsOneWidget);
        expect(find.text('منتهي الموعد'), findsNWidgets(2));
        expect(find.textContaining('مراجعة العروض'), findsNothing);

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
      '9. Losing Board Offerer & Losing Worksite Runner (offerSelected/assigned to other) move to Past; Author mirrored BoardAds deduplicate & never stick in Active when linked ride/parcel closes',
      (tester) async {
        addTearDown(() {
          tester.view.resetPhysicalSize();
          tester.view.resetDevicePixelRatio();
        });
        tester.view.physicalSize = const Size(430, 1200);
        tester.view.devicePixelRatio = 1.0;

        // Part A: Losing Runner / Offerer view
        const runnerId = ProviderRepositoryImpl.pilotApprovedProviderId;
        const runnerUser = UserModel(
          id: runnerId,
          fullName: 'سالم المندوب',
          phone: '55334455',
          gender: UserGender.male,
          email: 'runner@mashwar.qa',
          isVerified: true,
        );

        final ridesRepo = _InMemoryLiveRidesRepo(activeUid: runnerId);
        final parcelsRepo = _SharedParcelsRepo();
        final boardRepo = _SharedBoardRepo(activeUid: runnerId);
        final provRepo = _TestProviderRepo();
        final wsRepo = _OverrideWorksiteRepo(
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

        final futureTime = DateTime.now().add(const Duration(hours: 6));

        // Board Ad matched to ANOTHER offerer while this user's offer doc remained 'pending'
        final matchedOtherAd = BoardAdModel(
          id: 'ad_lost_offer_09',
          type: BoardAdType.rideRequest,
          authorId: 'author_99',
          authorName: 'صاحب الإعلان',
          fromCity: 'الدوحة',
          toCity: 'لوسيل',
          timeText: 'اليوم 8:00 م',
          description: 'مشوار مسائي',
          priceOrBudget: 40,
          postedAgo: 'الآن',
          status: BoardAdStatus.matched,
          acceptedOfferId: 'off_winner_99',
          acceptedOffererId: 'winner_driver_99',
          acceptedOffererName: 'الفائز',
          expiresAt: futureTime,
        );
        await boardRepo.createBoardAd(matchedOtherAd);
        boardRepo.offersByAd[matchedOtherAd.id] = [
          BoardOfferModel(
            id: 'off_loser_01',
            adId: matchedOtherAd.id,
            driverId: runnerId,
            driverName: runnerUser.fullName,
            price: 45,
            timeText: 'اليوم 8:00 م',
            status: 'pending',
            createdAt: DateTime.now().toUtc(),
          ),
        ];

        // Worksite Request in offerSelected where ANOTHER offer was selected
        final selectedOtherReq = await wsRepo.createRequest(
          WorkRequest(
            id: 'wr_lost_offer_selected_09',
            requesterId: 'contractor_99',
            requesterName: 'مقاول',
            title: 'توريد أخشاب',
            description: 'أخشاب تسليح',
            supplyCategory: 'building_materials',
            pickupLocation: 'الصناعية',
            dropoffWorksite: 'الدوحة',
            municipality: 'الدوحة',
            estimatedItemsCostMinor: MoneyMinor.fromMajorQar(500),
            maxItemsCapMinor: MoneyMinor.fromMajorQar(600),
            deliveryFeeBudgetMinor: MoneyMinor.fromMajorQar(60),
            scheduledBy: futureTime.toUtc(),
            status: WorkRequestStatus.open,
            paymentMethod: PaymentMethod.cashOnDelivery,
            createdAt: DateTime.now().toUtc(),
            updatedAt: DateTime.now().toUtc(),
          ),
        );
        await wsRepo.submitOffer(
          WorkOffer(
            id: 'wo_loser_09',
            requestId: selectedOtherReq.id,
            providerId: runnerId,
            providerName: runnerUser.fullName,
            providerRating: 4.8,
            providerCompletedJobs: 10,
            proposedFeeMinor: MoneyMinor.fromMajorQar(65),
            estimatedEtaMinutes: 45,
            createdAt: DateTime.now().toUtc(),
            updatedAt: DateTime.now().toUtc(),
          ),
        );
        wsRepo.overrides[selectedOtherReq.id] = selectedOtherReq.copyWith(
          status: WorkRequestStatus.offerSelected,
          selectedOfferId: 'wo_other_winner_99',
          offerCount: 2,
        );

        final settings = SettingsProvider()..setLocale(const Locale('ar', 'QA'));
        final runnerAuth = await _makeSignedInAuth(runnerUser);
        final runnerRides = RidesProvider(initialUserId: runnerId)
          ..syncAuthSession(uid: runnerId);
        final runnerParcels = ParcelsProvider(initialUserId: runnerId)
          ..syncAuthSession(uid: runnerId);
        final runnerBoard = BoardProvider(initialUserId: runnerId)
          ..syncAuthSession(uid: runnerId);
        final runnerWs = WorksiteProvider(
          worksiteRepository: wsRepo,
          providerRepository: provRepo,
          initialUserId: runnerId,
          initialUserName: runnerUser.fullName,
        );
        final runnerChat = ChatProvider(initialUserId: runnerId);

        await runnerBoard.loadBoardAds();
        await runnerBoard.loadMySentOffers();
        await runnerWs.loadRequests();
        await runnerWs.loadMySubmittedOffers(providerId: runnerId);

        await tester.pumpWidget(
          _buildShellHarness(
            settings: settings,
            auth: runnerAuth,
            rides: runnerRides,
            parcels: runnerParcels,
            board: runnerBoard,
            worksite: runnerWs,
            chat: runnerChat,
          ),
        );
        await tester.pumpAndSettle();
        await tester.tap(find.text('نشاطي').first);
        await tester.pumpAndSettle();

        // Neither lost offer stays in Active!
        expect(find.text('النشطة والجارية (0)'), findsOneWidget);
        expect(find.text('المكتملة والسابقة (2)'), findsOneWidget);

        await tester.tap(
          find.byKey(const ValueKey('activity_segment_completed')),
        );
        await tester.pumpAndSettle();
        expect(
          find.byKey(ValueKey('activity_ad_${matchedOtherAd.id}')),
          findsOneWidget,
        );
        expect(
          find.byKey(ValueKey('activity_card_${selectedOtherReq.id}')),
          findsOneWidget,
        );
        expect(find.text('مرفوض'), findsNWidgets(2));

        // Part B: Author with published Ride + mirrored linkedRideId Board Ad & Sent Parcel + mirrored linkedParcelId Board Ad
        const authorUser = UserModel(
          id: 'usr_mirror_author_09',
          fullName: 'ناصر العطية',
          phone: '55667700',
          gender: UserGender.male,
          email: 'nasser@mashwar.qa',
          isVerified: true,
        );
        ridesRepo.activeUid = authorUser.id;
        boardRepo.activeUid = authorUser.id;

        final myRide = RideModel(
          id: 'ride_mirror_09',
          driverId: authorUser.id,
          driverName: authorUser.fullName,
          driverCar: 'لكزس',
          driverPhone: authorUser.phone,
          fromCity: 'الدوحة',
          toCity: 'الخور',
          pickupPoint: 'اللؤلؤة',
          dropoffPoint: 'الخور',
          departureDate: 'غداً',
          departureTime: '09:00 ص',
          departureAt: futureTime,
          remainingSeats: 2,
          pricePerSeat: 30,
          status: 'active',
        );
        await ridesRepo.publishRide(myRide);
        await boardRepo.createBoardAd(
          BoardAdModel(
            id: 'ad_mirror_ride_09',
            type: BoardAdType.rideOffer,
            authorId: authorUser.id,
            authorName: authorUser.fullName,
            fromCity: 'الدوحة',
            toCity: 'الخور',
            timeText: 'غداً · 09:00 ص',
            description: 'نسخة لوحة لرحلة منشورة',
            priceOrBudget: 30,
            postedAgo: 'الآن',
            linkedRideId: myRide.id,
            expiresAt: futureTime,
          ),
        );

        const myParcel = ParcelModel(
          id: 'parcel_mirror_09',
          senderId: 'usr_mirror_author_09',
          senderName: 'ناصر العطية',
          fromCity: 'الدوحة',
          toCity: 'الوكرة',
          route: 'الدوحة ← الوكرة',
          description: 'طرد مع إعلان مرآة',
          size: ParcelSize.small,
          weightKg: 1.0,
          estimatedValue: 150,
          receiverName: 'جاسم',
          receiverPhone: '55009988',
          fee: 25,
          pickupOtp: '4455',
          deliveryOtp: '6677',
          status: ParcelStatusStep.requested,
        );
        await parcelsRepo.createParcel(myParcel);
        await boardRepo.createBoardAd(
          BoardAdModel(
            id: 'ad_mirror_parcel_09',
            type: BoardAdType.parcelRequest,
            authorId: authorUser.id,
            authorName: authorUser.fullName,
            fromCity: 'الدوحة',
            toCity: 'الوكرة',
            timeText: 'غداً',
            description: 'نسخة لوحة لطرد مرسل',
            priceOrBudget: 25,
            postedAgo: 'الآن',
            linkedParcelId: myParcel.id,
            expiresAt: futureTime,
          ),
        );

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

        await authorRides.loadRides();
        await authorParcels.loadParcels();
        await authorBoard.loadBoardAds();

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

        // Deduplicated: only 2 primary cards (1 Ride + 1 Parcel), NOT 4!
        expect(find.text('النشطة والجارية (2)'), findsOneWidget);
        expect(
          find.byKey(const ValueKey('activity_ad_ad_mirror_ride_09')),
          findsNothing,
        );
        expect(
          find.byKey(const ValueKey('activity_ad_ad_mirror_parcel_09')),
          findsNothing,
        );

        // Now cancel both primary ride and primary parcel -> Active drops to 0 (neither mirrored ad sticks in Active!)
        await authorRides.cancelRide(myRide.id);
        await authorParcels.cancelParcel(myParcel.id);
        await tester.pumpAndSettle();

        expect(find.text('النشطة والجارية (0)'), findsOneWidget);
        expect(find.text('المكتملة والسابقة (2)'), findsOneWidget);

        await tester.pumpWidget(const SizedBox.shrink());
        await tester.pump();
        authorChat.dispose();
        authorWs.dispose();
        authorBoard.dispose();
        authorParcels.dispose();
        authorRides.dispose();
        authorAuth.dispose();
        runnerChat.dispose();
        runnerWs.dispose();
        runnerBoard.dispose();
        runnerParcels.dispose();
        runnerRides.dispose();
        runnerAuth.dispose();
        settings.dispose();
      },
    );

    testWidgets(
      '10. Disputed requested parcel (read-only), requested parcel on closed rideId, stale in_transit ride (>18h), cancelled BoardAd, delivered parcel (no OTP chips), filtered segment counts & live 30s clock ticker',
      (tester) async {
        addTearDown(() {
          tester.view.resetPhysicalSize();
          tester.view.resetDevicePixelRatio();
        });
        tester.view.physicalSize = const Size(430, 1400);
        tester.view.devicePixelRatio = 1.0;

        const user = UserModel(
          id: 'usr_comprehensive_10',
          fullName: 'تميم المهندي',
          phone: '55881122',
          gender: UserGender.male,
          email: 'tamim@mashwar.qa',
          isVerified: true,
        );

        final ridesRepo = _InMemoryLiveRidesRepo(activeUid: user.id);
        final parcelsRepo = _SharedParcelsRepo();
        final boardRepo = _SharedBoardRepo(activeUid: user.id);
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

        // 1. Stale in_transit ride (> 20h past departureAt) -> MUST move to Past with NO Track Trip CTA!
        final staleInTransitRide = RideModel(
          id: 'ride_stale_transit_10',
          driverId: 'other_drv_10',
          driverName: 'كابتن سابق',
          driverCar: 'تويوتا',
          driverPhone: '55119900',
          fromCity: 'الدوحة',
          toCity: 'الرويس',
          pickupPoint: 'الدوحة',
          dropoffPoint: 'الرويس',
          departureDate: 'أمس',
          departureTime: '10:00 ص',
          departureAt: DateTime.now().subtract(const Duration(hours: 20)),
          remainingSeats: 1,
          pricePerSeat: 45,
          status: 'in_transit',
        );
        await ridesRepo.publishRide(staleInTransitRide);
        ridesRepo.bookings.add(
          BookingModel(
            id: 'bk_stale_transit_10',
            rideId: staleInTransitRide.id,
            driverId: 'other_drv_10',
            passengerId: user.id,
            passengerName: user.fullName,
            passengerPhone: user.phone,
            seats: 1,
            totalPrice: 45,
            pickupLocation: 'الدوحة',
            dropoffLocation: 'الرويس',
            status: BookingStatus.active,
            otpCode: '5555',
            createdAt:
                DateTime.now().subtract(const Duration(hours: 21)).toUtc(),
          ),
        );

        // 2. Cancelled ride referenced by a requested parcel -> parcel MUST move to Past!
        const closedTargetRide = RideModel(
          id: 'ride_cancelled_target_10',
          driverId: 'other_drv_11',
          driverName: 'كابتن ملغي',
          driverCar: 'كامري',
          driverPhone: '55229900',
          fromCity: 'الدوحة',
          toCity: 'الخور',
          pickupPoint: 'الدوحة',
          dropoffPoint: 'الخور',
          departureDate: 'غداً',
          departureTime: '04:00 م',
          remainingSeats: 2,
          pricePerSeat: 30,
          status: 'cancelled',
        );
        ridesRepo.rides.add(closedTargetRide);

        await parcelsRepo.createParcel(
          ParcelModel(
            id: 'parcel_linked_closed_ride_10',
            senderId: 'sender_other_10',
            senderName: 'مرسل',
            driverId: user.id,
            driverName: user.fullName,
            rideId: closedTargetRide.id,
            fromCity: 'الدوحة',
            toCity: 'الخور',
            route: 'الدوحة ← الخور',
            description: 'طرد مرتبط برحلة ملغاة',
            size: ParcelSize.small,
            weightKg: 1.0,
            estimatedValue: 100,
            receiverName: 'مستلم',
            receiverPhone: '55331122',
            fee: 25,
            pickupOtp: '1212',
            deliveryOtp: '3434',
            status: ParcelStatusStep.requested,
            expiresAt: DateTime.now().add(const Duration(hours: 24)),
          ),
        );

        // 3. Disputed parcel parsed with status: ParcelStatusStep.requested (carrier side)
        // -> MUST render متنازع عليه, ZERO Accept/Decline buttons, ZERO Action Needed banner!
        await parcelsRepo.createParcel(
          ParcelModel.fromJson({
            'id': 'parcel_disputed_req_10',
            'senderId': 'sender_other_10',
            'senderName': 'مرسل النزاع',
            'driverId': user.id,
            'driverName': user.fullName,
            'fromCity': 'الدوحة',
            'toCity': 'لوسيل',
            'route': 'الدوحة ← لوسيل',
            'description': 'طرد متنازع عليه',
            'size': 'small',
            'weightKg': 2.0,
            'estimatedValue': 300,
            'receiverName': 'مستلم',
            'receiverPhone': '55441122',
            'fee': 30,
            'pickupOtp': '7878',
            'deliveryOtp': '9090',
            'status': 'disputed',
          }),
        );

        // 4. Delivered parcel (sender side) -> Past, badge تم التسليم, ZERO OTP chips!
        await parcelsRepo.createParcel(
          ParcelModel(
            id: 'parcel_delivered_10',
            senderId: user.id,
            senderName: user.fullName,
            driverId: 'carrier_other_10',
            driverName: 'ناقل أمين',
            fromCity: 'لوسيل',
            toCity: 'الدوحة',
            route: 'لوسيل ← الدوحة',
            description: 'طرد تم تسليمه',
            size: ParcelSize.small,
            weightKg: 1.2,
            estimatedValue: 200,
            receiverName: 'سعيد',
            receiverPhone: '55661122',
            fee: 20,
            pickupOtp: '8182',
            deliveryOtp: '9394',
            status: ParcelStatusStep.delivered,
          ),
        );

        // 5. Cancelled Board Ad on Offerer's sent offers -> Past with ملغي (NEVER بانتظار الموافقة / متطابق)
        const cancelledAd = BoardAdModel(
          id: 'ad_cancelled_offerer_10',
          type: BoardAdType.rideRequest,
          authorId: 'author_other_10',
          authorName: 'صاحب طلب ملغي',
          fromCity: 'الدوحة',
          toCity: 'الوكرة',
          timeText: 'غداً',
          description: 'إعلان ألغاه صاحبه',
          priceOrBudget: 35,
          postedAgo: 'اليوم',
          status: BoardAdStatus.cancelled,
        );
        await boardRepo.createBoardAd(cancelledAd);
        boardRepo.offersByAd[cancelledAd.id] = [
          BoardOfferModel(
            id: 'off_on_cancelled_10',
            adId: cancelledAd.id,
            driverId: user.id,
            driverName: user.fullName,
            price: 35,
            timeText: 'غداً',
            status: 'accepted',
            createdAt: DateTime.now().toUtc(),
          ),
        ];

        // 6. Short-lived Board Ad (expires in 15s) to verify live 30s clock ticker auto-moves Active -> Past!
        final startFakeClock = tester.binding.clock.now();
        final startRealNow = DateTime.now();
        DateTime currentTestNow() => startRealNow.add(
              tester.binding.clock.now().difference(startFakeClock),
            );

        final shortLivedAd = BoardAdModel(
          id: 'ad_live_tick_10',
          type: BoardAdType.goodsDelivery,
          authorId: user.id,
          authorName: user.fullName,
          fromCity: 'الصناعية',
          toCity: 'لوسيل',
          timeText: 'الآن',
          description: 'إعلان ينتهي خلال ثوانٍ',
          priceOrBudget: 50,
          postedAgo: 'الآن',
          status: BoardAdStatus.active,
          expiresAt: startRealNow.add(const Duration(seconds: 15)),
        );
        await boardRepo.createBoardAd(shortLivedAd);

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

        await rides.loadRides();
        await parcels.loadParcels();
        await board.loadBoardAds();
        await board.loadMySentOffers();

        await tester.pumpWidget(
          _buildShellHarness(
            settings: settings,
            auth: auth,
            rides: rides,
            parcels: parcels,
            board: board,
            worksite: worksite,
            chat: chat,
            enableLiveClockTicker: true,
            nowBuilder: currentTestNow,
          ),
        );
        await tester.pumpAndSettle();
        await tester.tap(find.text('نشاطي').first);
        await tester.pumpAndSettle();

        // All filter (0): Active = 2 (disputed parcel + short-lived supply ad), Past = 4
        expect(find.text('النشطة والجارية (2)'), findsOneWidget);
        expect(find.text('المكتملة والسابقة (4)'), findsOneWidget);
        // Zero Action Needed banner inflation from disputed parcel!
        expect(
          find.byKey(const ValueKey('activity_action_needed_banner')),
          findsNothing,
        );
        // Disputed parcel has متنازع عليه badge and ZERO Accept/Decline buttons!
        expect(find.text('متنازع عليه'), findsOneWidget);
        expect(
          find.byKey(
            const ValueKey('activity_parcel_accept_parcel_disputed_req_10'),
          ),
          findsNothing,
        );
        expect(
          find.byKey(
            const ValueKey('activity_parcel_decline_parcel_disputed_req_10'),
          ),
          findsNothing,
        );

        // Verify filtered segment counts match exact rendered cards per filter!
        // Trips filter (1): Active = 0, Past = 2 (stale in_transit ride + cancelled ride ad)
        await tester.tap(find.byKey(const ValueKey('activity_filter_trips')));
        await tester.pumpAndSettle();
        expect(find.text('النشطة والجارية (0)'), findsOneWidget);
        expect(find.text('المكتملة والسابقة (2)'), findsOneWidget);

        // Parcels filter (2): Active = 1 (disputed parcel), Past = 2 (linked-closed parcel + delivered parcel)
        await tester.tap(find.byKey(const ValueKey('activity_filter_parcels')));
        await tester.pumpAndSettle();
        expect(find.text('النشطة والجارية (1)'), findsOneWidget);
        expect(find.text('المكتملة والسابقة (2)'), findsOneWidget);

        // Supply filter (3): Active = 1 (shortLivedAd), Past = 0
        final supplyFilter =
            find.byKey(const ValueKey('activity_filter_supply'));
        await tester.ensureVisible(supplyFilter);
        await tester.pumpAndSettle();
        await tester.tap(supplyFilter);
        await tester.pumpAndSettle();
        expect(find.text('النشطة والجارية (1)'), findsOneWidget);
        expect(find.text('المكتملة والسابقة (0)'), findsOneWidget);

        // Advance clock by 31s -> live 30s ticker auto-moves shortLivedAd from Active (1->0) to Past (0->1)!
        await tester.pump(const Duration(seconds: 31));
        await tester.pump(const Duration(milliseconds: 300));
        expect(find.text('النشطة والجارية (0)'), findsOneWidget);
        expect(find.text('المكتملة والسابقة (1)'), findsOneWidget);

        // Switch to All + Past -> verify Stale in_transit (no Track Trip CTA), Cancelled Ad ('ملغي'), and Delivered Parcel ('تم التسليم', no OTP)
        final allFilter = find.byKey(const ValueKey('activity_filter_all'));
        await tester.ensureVisible(allFilter);
        await tester.pumpAndSettle();
        await tester.tap(allFilter);
        await tester.pumpAndSettle();
        await tester.tap(
          find.byKey(const ValueKey('activity_segment_completed')),
        );
        await tester.pumpAndSettle();

        expect(find.text('المكتملة والسابقة (5)'), findsOneWidget);
        expect(
          find.byKey(
            ValueKey('activity_trip_primary_${staleInTransitRide.id}'),
          ),
          findsNothing,
        );
        expect(find.text('ملغي'), findsOneWidget);
        expect(find.text('تم التسليم'), findsOneWidget);
        expect(find.textContaining('8182'), findsNothing);
        expect(find.textContaining('9394'), findsNothing);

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
