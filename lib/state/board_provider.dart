import 'dart:async';

import 'package:firebase_auth/firebase_auth.dart' as fb_auth;
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/foundation.dart';

import '../core/config/app_environment.dart';
import '../data/mock_data.dart';
import '../data/models/board_ad_model.dart';
import '../data/repositories/app_repositories.dart';
import '../data/repositories/contracts/i_board_repository.dart';
import '../data/repositories/implementations/board_repository_impl.dart';
import '../data/repositories/implementations/firebase/firebase_board_repository.dart';
import '../data/services/qatar_city_matcher.dart';

class BoardProvider extends ChangeNotifier {
  static bool get _isLiveBackendMode =>
      AppEnvironment.isFirebaseRuntimeActive ||
      AppEnvironment.flavor != AppFlavor.development;

  static const List<BoardAdModel> _devSeedMyAds = [
    BoardAdModel(
      id: 'my_ad_1',
      authorId: 'user_01',
      type: BoardAdType.rideRequest,
      authorName: 'عبدالرحمن المهنا',
      isVerified: true,
      tripCount: 14,
      postedAgo: 'منذ ساعتين',
      fromCity: 'الرياض',
      toCity: 'الدمام',
      seatsNeeded: 2,
      timeText: 'الجمعة 6 نوفمبر · صباحاً',
      description: 'أحتاج مقعدين يوم الجمعة صباحاً مع مسافر موثق على طريق الرياض - الدمام السريع',
      priceOrBudget: 75,
      status: BoardAdStatus.active,
    ),
    BoardAdModel(
      id: 'my_ad_2',
      authorId: 'user_01',
      type: BoardAdType.parcelRequest,
      authorName: 'عبدالرحمن المهنا',
      isVerified: true,
      tripCount: 14,
      postedAgo: 'منذ 3 أيام',
      fromCity: 'جدة',
      toCity: 'مكة المكرمة',
      maxParcelSize: 'envelope',
      timeText: 'الثلاثاء · مساءً',
      description: 'إرسال ظرف مستندات رسمية مستعجل مع تسليم بكود الأمان',
      priceOrBudget: 25,
      status: BoardAdStatus.completed,
    ),
    BoardAdModel(
      id: 'my_ad_3',
      authorId: 'user_01',
      type: BoardAdType.parcelRequest,
      authorName: 'عبدالرحمن المهنا',
      isVerified: true,
      tripCount: 14,
      postedAgo: 'منذ 40 دقيقة',
      fromCity: 'الرياض',
      toCity: 'القصيم',
      maxParcelSize: 'small',
      timeText: 'اليوم 5:00 م · علبة معدات قياس صغيرة',
      description:
          'أرغب في إرسال جهاز قياس ليزري مغلف بعناية مع مسافر متجه إلى القصيم هذا المساء بكود تحقق مزدوج.',
      priceOrBudget: 35,
      serviceSubTagAr: 'طرد موثّق · OTP',
      serviceSubTagEn: 'Verified Parcel · OTP',
      status: BoardAdStatus.active,
    ),
  ];

  String? _boundUserId;
  BoardAdType _selectedType = BoardAdType.all;
  int _radiusKm = 50;
  String _searchQuery = '';
  String _fromFilter = '';
  String _toFilter = '';
  bool _isLoading = false;
  String? _lastError;

  final List<BoardAdModel> _ads = [];
  final List<BoardAdModel> _myAds = [];
  final List<BoardAdModel> _mySentOfferAds = [];
  final Map<String, List<BoardOfferModel>> _offersByAd = {};
  final Map<String, int> _pendingOffersCountByAdId = {};

  /// IDs of rides/parcels that are full, matched, closed or expired. Board ads
  /// mirrored from them (`linkedRideId` / `linkedParcelId`) are hidden from
  /// public feeds and reappear automatically if the id leaves these sets.
  Set<String> _closedLinkedRideIds = <String>{};
  Set<String> _closedLinkedParcelIds = <String>{};
  final Set<String> _autoClosingLinkedAdIds = <String>{};
  final Map<String, DateTime> _pendingLocalPostedAdIds = <String, DateTime>{};

  StreamSubscription<List<BoardAdModel>>? _boardAdsSub;
  StreamSubscription<List<BoardAdModel>>? _myAdsSub;
  StreamSubscription<List<BoardAdModel>>? _mySentOffersSub;
  String? _activeStreamUid;

  BoardProvider({String? initialUserId})
      : _boundUserId =
            (initialUserId != null && initialUserId.trim().isNotEmpty)
                ? initialUserId.trim()
                : null {
    if (!_isLiveBackendMode) {
      _ads.addAll(MockData.initialBoardAds);
      _myAds.addAll(_devSeedMyAds);
    }
  }

  void _cancelLiveSubscriptions() {
    unawaited(_boardAdsSub?.cancel());
    unawaited(_myAdsSub?.cancel());
    unawaited(_mySentOffersSub?.cancel());
    _boardAdsSub = null;
    _myAdsSub = null;
    _mySentOffersSub = null;
    _activeStreamUid = null;
  }

  void _applySentOfferOverlaysToFeed() {
    if (_mySentOfferAds.isEmpty || _ads.isEmpty) return;
    final sentByAdId = <String, BoardAdModel>{
      for (final ad in _mySentOfferAds)
        if (ad.id.isNotEmpty) ad.id: ad,
    };
    for (var i = 0; i < _ads.length; i++) {
      final sent = sentByAdId[_ads[i].id];
      if (sent != null) {
        final current = _ads[i];
        final nextStatus = sent.myOfferStatus == 'pending'
            ? (current.isOpenForOffers && sent.isOpenForOffers
                ? BoardAdStatus.offerSent
                : (!current.isOpenForOffers ? current.status : sent.status))
            : (sent.myOfferStatus == 'accepted'
                // Accepted => matched (stays Active) until completed/cancelled.
                ? (sent.status == BoardAdStatus.completed ||
                        sent.status == BoardAdStatus.cancelled ||
                        sent.status == BoardAdStatus.expired
                    ? sent.status
                    : BoardAdStatus.matched)
                : current.status);
        _ads[i] = current.copyWith(
          myOfferPrice: sent.myOfferPrice ?? current.myOfferPrice,
          myOfferStatus: sent.myOfferStatus ?? current.myOfferStatus,
          myOfferId: sent.myOfferId ?? current.myOfferId,
          status: nextStatus,
        );
      }
    }
  }

  void _bindLiveStreams(String uid) {
    if (!_isLiveBackendMode || AppEnvironment.useDevMocks) return;
    if (_activeStreamUid == uid && _boardAdsSub != null) return;
    _cancelLiveSubscriptions();
    _activeStreamUid = uid;

    final repo = AppRepositories.instance.board;
    try {
      _boardAdsSub = repo.streamBoardAds().listen(
        (remoteAds) {
          if (_isDisposed || _boundUserId != uid) return;
          final mergedById = <String, BoardAdModel>{
            for (final ad in remoteAds)
              if (ad.id.isNotEmpty) ad.id: ad,
          };
          for (final own in _myAds) {
            if (own.status == BoardAdStatus.active ||
                own.status == BoardAdStatus.offerSent) {
              mergedById.putIfAbsent(own.id, () => own);
            }
          }
          _ads
            ..clear()
            ..addAll(mergedById.values);
          _applySentOfferOverlaysToFeed();
          notifyListeners();
        },
        onError: (Object e) {
          if (kDebugMode) {
            debugPrint('[BoardProvider] streamBoardAds error: $e');
          }
        },
      );

      _myAdsSub = repo.streamMyAds(uid).listen(
        (remoteMyAds) {
          if (_isDisposed || _boundUserId != uid) return;
          for (final ad in remoteMyAds) {
            _pendingLocalPostedAdIds.remove(ad.id);
          }
          _myAds
            ..clear()
            ..addAll(remoteMyAds);
          notifyListeners();
          unawaited(refreshIncomingOfferCountsForMyAds());
          _lazilyCloseOwnLinkedCatalogAds();
        },
        onError: (Object e) {
          if (kDebugMode) {
            debugPrint('[BoardProvider] streamMyAds error: $e');
          }
        },
      );

      _mySentOffersSub = repo.streamMySentOffers(uid).listen(
        (sentOffers) {
          if (_isDisposed || _boundUserId != uid) return;
          _mySentOfferAds
            ..clear()
            ..addAll(sentOffers);
          _applySentOfferOverlaysToFeed();
          notifyListeners();
        },
        onError: (Object e) {
          if (kDebugMode) {
            debugPrint('[BoardProvider] streamMySentOffers error: $e');
          }
        },
      );
    } catch (e) {
      if (kDebugMode) {
        debugPrint('[BoardProvider] _bindLiveStreams($uid) warning: $e');
      }
    }
  }

  /// Syncs active auth user identity from [AuthProvider], clearing previous
  /// account ads/offers on sign-out or user switch and auto-binding live streams.
  void syncAuthSession({required String? uid}) {
    final clean = uid?.trim();
    final normalizedNext =
        (clean != null && clean.isNotEmpty) ? clean : null;
    final previousUid = _boundUserId;
    _boundUserId = normalizedNext;

    final uidChanged = previousUid != normalizedNext;
    final shouldClearOnNull = normalizedNext == null &&
        (_isLiveBackendMode || uidChanged) &&
        (_myAds.isNotEmpty ||
            _mySentOfferAds.isNotEmpty ||
            _offersByAd.isNotEmpty ||
            _pendingOffersCountByAdId.isNotEmpty ||
            _boardAdsSub != null ||
            (_isLiveBackendMode && _ads.isNotEmpty));

    if (uidChanged || shouldClearOnNull) {
      _cancelLiveSubscriptions();
      _myAds.clear();
      _mySentOfferAds.clear();
      _offersByAd.clear();
      _pendingOffersCountByAdId.clear();
      _autoClosingLinkedAdIds.clear();
      _pendingLocalPostedAdIds.clear();
      _lastError = null;
      if (_isLiveBackendMode) {
        _ads.clear();
      }
      notifyListeners();

      if (normalizedNext != null && _isLiveBackendMode) {
        _bindLiveStreams(normalizedNext);
        unawaited(loadBoardAds());
        unawaited(loadMySentOffers());
      }
    } else if (normalizedNext != null &&
        _isLiveBackendMode &&
        _activeStreamUid != normalizedNext) {
      _bindLiveStreams(normalizedNext);
    }
  }

  bool _isDisposed = false;

  @override
  void notifyListeners() {
    if (_isDisposed) return;
    super.notifyListeners();
  }

  @override
  void dispose() {
    _isDisposed = true;
    _cancelLiveSubscriptions();
    super.dispose();
  }

  BoardAdType get selectedType => _selectedType;
  int get radiusKm => _radiusKm;
  String get searchQuery => _searchQuery;
  String get fromFilter => _fromFilter;
  String get toFilter => _toFilter;
  bool get isLoading => _isLoading;
  String? get lastError => _lastError;
  bool get hasRouteFilter =>
      _fromFilter.trim().isNotEmpty || _toFilter.trim().isNotEmpty;
  List<BoardAdModel> get allAds => List.unmodifiable(_ads);
  List<BoardAdModel> get myAds => List.unmodifiable(_myAds);
  List<BoardAdModel> get mySentOffers {
    if (_mySentOfferAds.isNotEmpty) {
      return List.unmodifiable(_mySentOfferAds);
    }
    if (_isLiveBackendMode) {
      return const [];
    }
    return List.unmodifiable(
      _ads.where((ad) => ad.status == BoardAdStatus.offerSent),
    );
  }

  List<BoardOfferModel> offersForAd(String adId) =>
      List.unmodifiable(_offersByAd[adId.trim()] ?? const []);

  int pendingOffersCountForAd(String adId) {
    final cleanId = adId.trim();
    if (cleanId.isEmpty) return 0;
    return _pendingOffersCountByAdId[cleanId] ?? 0;
  }

  int get totalPendingIncomingBoardOffers {
    final now = DateTime.now();
    var total = 0;
    for (final entry in _pendingOffersCountByAdId.entries) {
      BoardAdModel? matchedAd;
      for (final ad in _myAds) {
        if (ad.id.trim() == entry.key) {
          matchedAd = ad;
          break;
        }
      }
      if (matchedAd != null &&
          (!matchedAd.isOpenForOffers ||
              matchedAd.isExpiredAt(now) ||
              isLinkedCatalogClosed(matchedAd))) {
        continue;
      }
      total += entry.value;
    }
    return total;
  }

  void _updatePendingCountForAd(String adId, List<BoardOfferModel> offers) {
    final cleanId = adId.trim();
    if (cleanId.isEmpty) return;
    final pendingCount = offers.where((o) => o.status == 'pending').length;
    if (pendingCount > 0) {
      _pendingOffersCountByAdId[cleanId] = pendingCount;
    } else {
      _pendingOffersCountByAdId.remove(cleanId);
    }
  }

  /// Queries incoming offers for active, non-expired, non-linked-closed ads in
  /// [myAds] and caches the number of `pending` offers per author ad ID.
  Future<void> refreshIncomingOfferCountsForMyAds() async {
    final uidAtStart = _boundUserId;
    final now = DateTime.now();
    final activeAds = _myAds
        .where(
          (ad) =>
              ad.id.trim().isNotEmpty &&
              (ad.status == BoardAdStatus.active ||
                  ad.status == BoardAdStatus.offerSent) &&
              !ad.isExpiredAt(now) &&
              !isLinkedCatalogClosed(ad),
        )
        .toList(growable: false);

    final activeIds = {for (final ad in activeAds) ad.id.trim()};
    _pendingOffersCountByAdId.removeWhere((id, _) => !activeIds.contains(id));

    if (activeAds.isEmpty) {
      notifyListeners();
      return;
    }

    final repo = AppRepositories.instance.board;
    await Future.wait(
      activeAds.map((ad) async {
        final cleanId = ad.id.trim();
        try {
          final offers = await repo.getOffersForAd(cleanId);
          if (_isDisposed ||
              (_isLiveBackendMode && _boundUserId != uidAtStart)) {
            return;
          }
          _offersByAd[cleanId] = offers;
          _updatePendingCountForAd(cleanId, offers);
        } catch (e) {
          if (kDebugMode) {
            debugPrint(
              '[BoardProvider] refreshIncomingOfferCountsForMyAds($cleanId) warning: $e',
            );
          }
        }
      }),
    );

    if (_isDisposed || (_isLiveBackendMode && _boundUserId != uidAtStart)) {
      return;
    }
    notifyListeners();
  }

  Stream<List<BoardOfferModel>> streamOffersForAd(String adId) {
    final cleanId = adId.trim();
    return AppRepositories.instance.board.streamOffersForAd(cleanId).map(
      (offers) {
        _offersByAd[cleanId] = offers;
        _updatePendingCountForAd(cleanId, offers);
        return offers;
      },
    );
  }

  Future<List<BoardOfferModel>> loadOffersForAd(String adId) async {
    final cleanId = adId.trim();
    if (cleanId.isEmpty) return const [];
    try {
      final offers = await AppRepositories.instance.board.getOffersForAd(cleanId);
      _offersByAd[cleanId] = offers;
      _updatePendingCountForAd(cleanId, offers);
      notifyListeners();
      return offers;
    } catch (e) {
      _lastError = e.toString();
      if (kDebugMode) {
        debugPrint('[BoardProvider] loadOffersForAd($cleanId) failed: $e');
      }
      notifyListeners();
      return const [];
    }
  }

  Future<void> loadMySentOffers() async {
    final uidAtStart = _boundUserId;
    try {
      final sent = await AppRepositories.instance.board.getMySentOffers();
      if (_isDisposed || (_isLiveBackendMode && _boundUserId != uidAtStart)) {
        return;
      }
      _mySentOfferAds
        ..clear()
        ..addAll(sent);
      notifyListeners();
    } catch (e) {
      if (_isDisposed || (_isLiveBackendMode && _boundUserId != uidAtStart)) {
        return;
      }
      _lastError = e.toString();
      if (kDebugMode) {
        debugPrint('[BoardProvider] loadMySentOffers failed: $e');
      }
      notifyListeners();
    }
  }

  static bool _matchesRouteToken(String query, List<String?> candidates) =>
      QatarCityMatcher.matchesCityField(query, candidates);

  /// Fetches live `board_ads` and user-owned ads from [AppRepositories.instance.board].
  /// In live Firebase/production mode, never merges [MockData.initialBoardAds].
  Future<void> loadBoardAds() async {
    final uidAtStart = _boundUserId;
    _isLoading = true;
    _lastError = null;
    notifyListeners();
    try {
      final repo = AppRepositories.instance.board;
      if (_isLiveBackendMode) {
        final results = await Future.wait<List<BoardAdModel>>([
          repo.getBoardAds(),
          repo.getMyAds(),
          repo.getMySentOffers(),
        ]);
        if (_isDisposed || _boundUserId != uidAtStart) {
          return;
        }
        final remoteAds = results[0];
        final remoteMyAds = results[1];
        final remoteSentOffers = results[2];

        final nowUtc = DateTime.now().toUtc();
        _pendingLocalPostedAdIds.removeWhere(
          (_, ts) => nowUtc.difference(ts) > const Duration(seconds: 15),
        );

        final myById = <String, BoardAdModel>{
          for (final ad in remoteMyAds)
            if (ad.id.isNotEmpty) ad.id: ad,
        };
        for (final localOwn in _myAds) {
          if (localOwn.id.isNotEmpty &&
              _pendingLocalPostedAdIds.containsKey(localOwn.id)) {
            myById.putIfAbsent(localOwn.id, () => localOwn);
          }
        }
        _myAds
          ..clear()
          ..addAll(myById.values);

        _mySentOfferAds
          ..clear()
          ..addAll(remoteSentOffers);

        final mergedById = <String, BoardAdModel>{
          for (final ad in remoteAds)
            if (ad.id.isNotEmpty) ad.id: ad,
        };
        for (final own in _myAds) {
          if (own.status == BoardAdStatus.active ||
              own.status == BoardAdStatus.offerSent) {
            mergedById.putIfAbsent(own.id, () => own);
          }
        }
        _ads
          ..clear()
          ..addAll(mergedById.values);
        _applySentOfferOverlaysToFeed();
        _lazilyCloseOwnLinkedCatalogAds();
        await refreshIncomingOfferCountsForMyAds();
        return;
      }

      final remoteAds = await repo.getBoardAds();
      final mergedById = <String, BoardAdModel>{};
      for (final ad in remoteAds) {
        if (ad.id.isNotEmpty) {
          mergedById[ad.id] = ad;
        }
      }
      for (final own in _myAds) {
        if (own.status == BoardAdStatus.active ||
            own.status == BoardAdStatus.offerSent) {
          mergedById.putIfAbsent(own.id, () => own);
        }
      }
      for (final seed in MockData.initialBoardAds) {
        mergedById.putIfAbsent(seed.id, () => seed);
      }
      _ads
        ..clear()
        ..addAll(mergedById.values);
    } catch (e) {
      _lastError = e.toString();
      if (kDebugMode) {
        debugPrint('[BoardProvider] loadBoardAds failed: $e');
      }
      if (!_isLiveBackendMode && _ads.isEmpty) {
        _ads.addAll(MockData.initialBoardAds);
      }
    } finally {
      _isLoading = false;
      notifyListeners();
    }
  }

  /// Updates the closed ride/parcel catalogs used to hide mirrored ads.
  /// Also lazily closes the signed-in author's own live Firestore mirrored
  /// `board_ads` whose linked parcel (or permanently closed ride) has closed.
  /// Does NOT notify listeners when nothing changed.
  void syncLinkedCatalogStates({
    required Set<String> closedRideIds,
    required Set<String> closedParcelIds,
    Set<String>? permanentlyClosedRideIds,
  }) {
    final nextRides = Set<String>.unmodifiable(closedRideIds);
    final nextParcels = Set<String>.unmodifiable(closedParcelIds);
    final changed = !setEquals(nextRides, _closedLinkedRideIds) ||
        !setEquals(nextParcels, _closedLinkedParcelIds);
    _closedLinkedRideIds = nextRides;
    _closedLinkedParcelIds = nextParcels;
    _lazilyCloseOwnLinkedCatalogAds(
      permanentlyClosedRideIds: permanentlyClosedRideIds,
    );
    if (!changed) return;
    notifyListeners();
  }

  /// Lazily closes the current user's own `active`/`offerSent` mirrored
  /// `board_ads` in Firestore when their linked parcel (or permanently closed
  /// ride) is closed, guarded against repeated updates.
  void _lazilyCloseOwnLinkedCatalogAds({
    Set<String>? permanentlyClosedRideIds,
  }) {
    if (!_isLiveBackendMode || _isDisposed) return;
    final repo = AppRepositories.instance.board;
    if (repo is! FirebaseBoardRepository) return;
    final currentUid =
        (_resolveCurrentAuthUser()?.uid ?? _boundUserId ?? '').trim();
    if (currentUid.isEmpty) return;

    for (final ad in _myAds) {
      if (!ad.isOpenForOffers) continue;
      if (!ad.isOwnedBy(currentUid)) continue;
      final cleanAdId = ad.id.trim();
      if (cleanAdId.isEmpty || _autoClosingLinkedAdIds.contains(cleanAdId)) {
        continue;
      }
      final parcelClosed = ad.linkedParcelId != null &&
          _closedLinkedParcelIds.contains(ad.linkedParcelId);
      final ridePermanentlyClosed = permanentlyClosedRideIds != null &&
          ad.linkedRideId != null &&
          permanentlyClosedRideIds.contains(ad.linkedRideId);
      if (!parcelClosed && !ridePermanentlyClosed) continue;

      _autoClosingLinkedAdIds.add(cleanAdId);
      unawaited(
        repo.updateMyAdStatus(cleanAdId, BoardAdStatus.completed).then((ok) {
          if (!ok) {
            _autoClosingLinkedAdIds.remove(cleanAdId);
          }
        }).catchError((Object _) {
          _autoClosingLinkedAdIds.remove(cleanAdId);
        }),
      );
    }
  }

  /// True when [ad] mirrors a ride or parcel that is full, matched, closed,
  /// or expired. Publicly exposed for `نشاطي` and Board management screens.
  bool isLinkedCatalogClosed(BoardAdModel ad) {
    final rideId = ad.linkedRideId;
    if (rideId != null && _closedLinkedRideIds.contains(rideId)) return true;
    final parcelId = ad.linkedParcelId;
    return parcelId != null && _closedLinkedParcelIds.contains(parcelId);
  }

  List<BoardAdModel> get filteredAds {
    final now = DateTime.now();
    Iterable<BoardAdModel> result = _ads.where(
      (ad) =>
          (ad.status == BoardAdStatus.active ||
              ad.status == BoardAdStatus.offerSent) &&
          !ad.isExpiredAt(now) &&
          !isLinkedCatalogClosed(ad),
    );
    if (_selectedType != BoardAdType.all) {
      result = result.where((ad) => ad.type == _selectedType);
    }
    if (_fromFilter.trim().isNotEmpty) {
      result = result.where(
        (ad) => _matchesRouteToken(
          _fromFilter,
          [ad.fromCity, ad.stopoverCity],
        ),
      );
    }
    if (_toFilter.trim().isNotEmpty) {
      result = result.where(
        (ad) => _matchesRouteToken(
          _toFilter,
          [ad.toCity, ad.stopoverCity],
        ),
      );
    }
    final q = _searchQuery.trim().toLowerCase();
    if (q.isNotEmpty) {
      result = result.where(
        (ad) =>
            ad.fromCity.toLowerCase().contains(q) ||
            ad.toCity.toLowerCase().contains(q) ||
            (ad.stopoverCity?.toLowerCase().contains(q) ?? false) ||
            ad.authorName.toLowerCase().contains(q) ||
            ad.description.toLowerCase().contains(q) ||
            ad.timeText.toLowerCase().contains(q) ||
            ad.displaySubTag(true).toLowerCase().contains(q) ||
            ad.displaySubTag(false).toLowerCase().contains(q) ||
            (ad.notes?.toLowerCase().contains(q) ?? false),
      );
    }
    return result.toList();
  }

  void setSelectedType(BoardAdType type) {
    _selectedType = type;
    notifyListeners();
  }

  void setRadiusKm(int radius) {
    _radiusKm = radius;
    notifyListeners();
  }

  void setSearchQuery(String query) {
    _searchQuery = query;
    notifyListeners();
  }

  void setRouteFilter({String? from, String? to}) {
    if (from != null) _fromFilter = from.trim();
    if (to != null) _toFilter = to.trim();
    notifyListeners();
  }

  void clearRouteFilter() {
    _fromFilter = '';
    _toFilter = '';
    notifyListeners();
  }

  fb_auth.User? _resolveCurrentAuthUser() {
    try {
      if (Firebase.apps.isEmpty) return null;
      return fb_auth.FirebaseAuth.instance.currentUser;
    } catch (_) {
      return null;
    }
  }

  BoardAdModel postAd({
    required BoardAdType type,
    required String fromCity,
    required String toCity,
    String? stopoverCity,
    required String timeText,
    required String description,
    required int priceOrBudget,
    String? authorName,
    String? authorId,
    String? maxParcelSize,
    int? seatsNeeded,
    String? notes,
    bool isLadiesOnly = false,
    String? serviceSubTagAr,
    String? serviceSubTagEn,
    bool hasEscrowProtection = true,
    bool requiresReceiptProof = false,
    int? estimatedItemCost,
    bool isProviderOffer = false,
    bool isVerified = false,
    int tripCount = 0,
    DateTime? expiresAt,
    String? linkedRideId,
    String? linkedParcelId,
  }) {
    final authUser = _resolveCurrentAuthUser();
    final resolvedAuthorId = (authorId != null && authorId.trim().isNotEmpty)
        ? authorId.trim()
        : ((authUser != null && authUser.uid.isNotEmpty)
            ? authUser.uid
            : (_boundUserId ??
                (_isLiveBackendMode ? '' : MockData.currentUser.id)));
    final resolvedAuthorName =
        (authorName != null && authorName.trim().length >= 2)
            ? authorName.trim()
            : ((authUser?.displayName != null &&
                    authUser!.displayName!.trim().length >= 2)
                ? authUser.displayName!.trim()
                : (_isLiveBackendMode ? 'عضو مشوار' : MockData.currentUser.fullName));

    final cleanTimeText = timeText.trim();
    DateTime? resolvedExpiresAt = expiresAt;
    if (resolvedExpiresAt == null) {
      final probe = BoardAdModel(
        id: '_probe',
        type: type,
        authorName: resolvedAuthorName,
        postedAgo: 'الآن',
        fromCity: fromCity.trim(),
        toCity: toCity.trim(),
        timeText: cleanTimeText,
        description: description.trim(),
        priceOrBudget: priceOrBudget.clamp(0, 50000),
      );
      resolvedExpiresAt = probe.effectiveExpiresAt ??
          (_isLiveBackendMode
              ? DateTime.now().toUtc().add(const Duration(hours: 48))
              : null);
    }

    final newAd = BoardAdModel(
      id: 'ad_${DateTime.now().millisecondsSinceEpoch}',
      authorId: resolvedAuthorId,
      type: type,
      authorName: resolvedAuthorName,
      isVerified: isVerified,
      tripCount: tripCount,
      postedAgo: 'الآن',
      fromCity: fromCity.trim(),
      toCity: toCity.trim(),
      stopoverCity:
          (stopoverCity != null && stopoverCity.trim().isNotEmpty)
              ? stopoverCity.trim()
              : null,
      timeText: cleanTimeText,
      description: description.trim(),
      priceOrBudget: priceOrBudget.clamp(0, 50000),
      notes: (notes != null && notes.trim().isNotEmpty) ? notes.trim() : null,
      isLadiesOnly: isLadiesOnly,
      status: BoardAdStatus.active,
      serviceSubTagAr: serviceSubTagAr,
      serviceSubTagEn: serviceSubTagEn,
      hasEscrowProtection: hasEscrowProtection,
      requiresReceiptProof: requiresReceiptProof,
      estimatedItemCost: estimatedItemCost,
      isProviderOffer: isProviderOffer || type == BoardAdType.rideOffer,
      maxParcelSize: maxParcelSize,
      seatsNeeded: seatsNeeded,
      expiresAt: resolvedExpiresAt,
      linkedRideId: (linkedRideId != null && linkedRideId.trim().isNotEmpty)
          ? linkedRideId.trim()
          : null,
      linkedParcelId:
          (linkedParcelId != null && linkedParcelId.trim().isNotEmpty)
              ? linkedParcelId.trim()
              : null,
    );
    _pendingLocalPostedAdIds[newAd.id] = DateTime.now().toUtc();
    _ads.insert(0, newAd);
    _myAds.insert(0, newAd);
    notifyListeners();
    AppRepositories.instance.board.createBoardAd(newAd).catchError((Object e) {
      _pendingLocalPostedAdIds.remove(newAd.id);
      _ads.removeWhere((a) => a.id == newAd.id);
      _myAds.removeWhere((a) => a.id == newAd.id);
      _lastError = e.toString();
      if (kDebugMode) {
        debugPrint('[BoardProvider] createBoardAd failed & rolled back: $e');
      }
      notifyListeners();
      return newAd;
    });
    return newAd;
  }

  /// Submits an offer on [adId] and returns `true` ONLY if persistence succeeds.
  /// Records [lastError] and reverts optimistic local state on failure.
  Future<bool> submitOffer({
    required String adId,
    required int offerPrice,
    String? note,
    String? driverName,
    String? driverId,
    String? driverPhone,
    String? timeText,
  }) async {
    _lastError = null;
    final index = _ads.indexWhere((a) => a.id == adId);
    final previousAd = index != -1 ? _ads[index] : null;

    final authUser = _resolveCurrentAuthUser();
    final resolvedDriverId = (driverId != null && driverId.trim().isNotEmpty)
        ? driverId.trim()
        : ((authUser != null && authUser.uid.isNotEmpty)
            ? authUser.uid
            : (_boundUserId ?? ''));
    final resolvedDriverName =
        (driverName != null && driverName.trim().length >= 2)
            ? driverName.trim()
            : ((authUser?.displayName != null &&
                    authUser!.displayName!.trim().length >= 2)
                ? authUser.displayName!.trim()
                : (_isLiveBackendMode
                    ? 'مسافر مشوار'
                    : MockData.currentUser.fullName));
    final cleanNote =
        (note != null && note.trim().isNotEmpty) ? note.trim() : null;
    final resolvedTimeText = (timeText != null && timeText.trim().isNotEmpty)
        ? timeText.trim()
        : (previousAd?.timeText ?? 'Flexible');

    if (index != -1 && previousAd != null) {
      _ads[index] = previousAd.copyWith(
        status: BoardAdStatus.offerSent,
        myOfferPrice: offerPrice,
        myOfferStatus: 'pending',
        notes: cleanNote ?? previousAd.notes,
      );
      notifyListeners();
    }

    final repo = AppRepositories.instance.board;
    try {
      final bool ok;
      if (repo is FirebaseBoardRepository) {
        ok = await repo.makeOffer(
          adId: adId,
          offerPrice: offerPrice,
          timeText: resolvedTimeText,
          driverName: resolvedDriverName,
          note: cleanNote,
          driverId: resolvedDriverId,
          driverPhone: driverPhone,
        );
      } else {
        ok = await repo.makeOffer(
          adId: adId,
          offerPrice: offerPrice,
          timeText: resolvedTimeText,
          driverName: resolvedDriverName,
          note: cleanNote,
          driverId: resolvedDriverId,
        );
      }
      if (!ok) {
        if (index != -1 && previousAd != null && index < _ads.length) {
          _ads[index] = previousAd;
        }
        _lastError = (repo is FirebaseBoardRepository && repo.lastError != null)
            ? repo.lastError
            : 'Failed to submit offer.';
        notifyListeners();
        return false;
      }

      if (index != -1 && index < _ads.length) {
        final updatedAd = _ads[index];
        _mySentOfferAds.removeWhere((a) => a.id == adId);
        _mySentOfferAds.insert(0, updatedAd);
        notifyListeners();
      }
      return true;
    } catch (e) {
      if (index != -1 && previousAd != null && index < _ads.length) {
        _ads[index] = previousAd;
      }
      _lastError = e.toString();
      if (kDebugMode) {
        debugPrint('[BoardProvider] submitOffer($adId) failed: $e');
      }
      notifyListeners();
      return false;
    }
  }

  /// Accepts or rejects a specific [BoardOfferModel] on an ad, persisting to
  /// Firestore and notifying the offerer.
  Future<bool> respondToOffer({
    required String adId,
    required String offerId,
    required String status,
    String? offererId,
    String? adTitle,
    String? responderName,
    int? acceptedPrice,
  }) async {
    _lastError = null;
    final repo = AppRepositories.instance.board;
    try {
      final ok = await repo.respondToOffer(
        adId: adId,
        offerId: offerId,
        status: status,
        offererId: offererId,
        adTitle: adTitle,
        responderName: responderName,
      );
      if (!ok) {
        _lastError = (repo is FirebaseBoardRepository && repo.lastError != null)
            ? repo.lastError
            : 'Failed to respond to offer.';
        notifyListeners();
        return false;
      }

      final cachedOffers = _offersByAd[adId];
      if (cachedOffers != null) {
        final nowUtc = DateTime.now().toUtc();
        final updatedOffers = cachedOffers
            .map((o) {
              if (o.id == offerId) {
                return o.copyWith(status: status, respondedAt: nowUtc);
              }
              if (status == 'accepted' && o.status == 'pending') {
                return o.copyWith(status: 'rejected', respondedAt: nowUtc);
              }
              return o;
            })
            .toList();
        _offersByAd[adId] = updatedOffers;
        _updatePendingCountForAd(adId, updatedOffers);
      } else if (status == 'accepted') {
        _pendingOffersCountByAdId.remove(adId.trim());
      } else if (status == 'rejected') {
        final cleanId = adId.trim();
        final current = _pendingOffersCountByAdId[cleanId] ?? 0;
        if (current <= 1) {
          _pendingOffersCountByAdId.remove(cleanId);
        } else {
          _pendingOffersCountByAdId[cleanId] = current - 1;
        }
      }

      if (status == 'accepted') {
        BoardOfferModel? acceptedOffer;
        for (final o in _offersByAd[adId] ?? const <BoardOfferModel>[]) {
          if (o.id == offerId) {
            acceptedOffer = o;
            break;
          }
        }
        final resolvedOffererId = (offererId != null && offererId.trim().isNotEmpty)
            ? offererId.trim()
            : acceptedOffer?.driverId;
        // `matched` (not `completed`): both parties stay Active until
        // `completeMatchedAd` moves the deal to History for both.
        final myIdx = _myAds.indexWhere((a) => a.id == adId);
        if (myIdx != -1) {
          _myAds[myIdx] = _myAds[myIdx].copyWith(
            status: BoardAdStatus.matched,
            myOfferPrice: acceptedPrice ?? _myAds[myIdx].myOfferPrice,
            acceptedOfferId: offerId,
            acceptedOffererId: resolvedOffererId,
            acceptedOffererName: acceptedOffer?.driverName,
          );
        }
        final allIdx = _ads.indexWhere((a) => a.id == adId);
        if (allIdx != -1) {
          _ads[allIdx] = _ads[allIdx].copyWith(
            status: BoardAdStatus.matched,
            myOfferPrice: acceptedPrice ?? _ads[allIdx].myOfferPrice,
            acceptedOfferId: offerId,
            acceptedOffererId: resolvedOffererId,
            acceptedOffererName: acceptedOffer?.driverName,
          );
        }
      }
      notifyListeners();
      return true;
    } catch (e) {
      _lastError = e.toString();
      if (kDebugMode) {
        debugPrint('[BoardProvider] respondToOffer($adId/$offerId) failed: $e');
      }
      notifyListeners();
      return false;
    }
  }

  Future<bool> acceptOfferOnMyAd(
    String adId, {
    int? acceptedPrice,
    String? providerName,
    String? offerId,
    String? offererId,
    String? responderName,
  }) async {
    if (offerId != null && offerId.trim().isNotEmpty) {
      BoardAdModel? targetAd;
      for (final ad in [..._myAds, ..._ads]) {
        if (ad.id == adId) {
          targetAd = ad;
          break;
        }
      }
      return respondToOffer(
        adId: adId,
        offerId: offerId.trim(),
        status: 'accepted',
        offererId: offererId,
        adTitle: targetAd?.route,
        responderName: responderName,
        acceptedPrice: acceptedPrice,
      );
    }

    int? resolvedPrice = acceptedPrice;
    final myIdx = _myAds.indexWhere((a) => a.id == adId);
    if (myIdx != -1) {
      final existing = _myAds[myIdx];
      resolvedPrice ??= existing.myOfferPrice ?? existing.priceOrBudget;
      final updatedNote =
          (providerName != null && providerName.trim().isNotEmpty)
              ? '${existing.notes != null && existing.notes!.isNotEmpty ? "${existing.notes} · " : ""}${providerName.trim()}'
              : existing.notes;
      _myAds[myIdx] = existing.copyWith(
        status: BoardAdStatus.matched,
        myOfferPrice: resolvedPrice,
        notes: updatedNote,
      );
    }

    final allIdx = _ads.indexWhere((a) => a.id == adId);
    if (allIdx != -1) {
      final existing = _ads[allIdx];
      resolvedPrice ??= existing.myOfferPrice ?? existing.priceOrBudget;
      _ads[allIdx] = existing.copyWith(
        status: BoardAdStatus.matched,
        myOfferPrice: resolvedPrice,
      );
    }
    _pendingOffersCountByAdId.remove(adId.trim());

    notifyListeners();
    final repo = AppRepositories.instance.board;
    if (repo is FirebaseBoardRepository) {
      final ok = await repo.updateMyAdStatus(
        adId,
        BoardAdStatus.matched,
        acceptedPrice: resolvedPrice,
      );
      if (!ok) {
        _lastError = repo.lastError;
        notifyListeners();
      }
      return ok;
    }
    return true;
  }

  Future<bool> withdrawOffer(String adId) async {
    _lastError = null;
    final cleanId = adId.trim();
    final index = _ads.indexWhere((a) => a.id == cleanId);
    final previous = index != -1 ? _ads[index] : null;
    final prevSentIdx = _mySentOfferAds.indexWhere((a) => a.id == cleanId);
    final prevSent = prevSentIdx != -1 ? _mySentOfferAds[prevSentIdx] : null;

    if (index != -1 && previous != null) {
      _ads[index] = previous.copyWith(
        status: BoardAdStatus.active,
        clearMyOfferPrice: true,
        clearMyOfferStatus: true,
        clearMyOfferId: true,
      );
    }
    _mySentOfferAds.removeWhere((a) => a.id == cleanId);
    notifyListeners();

    final ok = await AppRepositories.instance.board.withdrawOffer(cleanId);
    if (!ok) {
      if (index != -1 && previous != null && index < _ads.length) {
        _ads[index] = previous;
      }
      if (prevSent != null && !_mySentOfferAds.any((a) => a.id == cleanId)) {
        _mySentOfferAds.insert(
          prevSentIdx.clamp(0, _mySentOfferAds.length),
          prevSent,
        );
      }
      final repo = AppRepositories.instance.board;
      _lastError = (repo is FirebaseBoardRepository && repo.lastError != null)
          ? repo.lastError
          : 'Failed to withdraw offer.';
      notifyListeners();
    }
    return ok;
  }

  /// Marks an ad as completed directly (`BoardAdStatus.completed`) and rejects
  /// any remaining pending offers. For a `matched` ad, routes through
  /// [completeMatchedAd] so the counterparty is notified symmetrically.
  void markAdCompleted(String adId) {
    final cleanId = adId.trim();
    if (cleanId.isEmpty) return;
    final isMatched = [..._myAds, ..._ads, ..._mySentOfferAds]
        .any((a) => a.id == cleanId && a.status == BoardAdStatus.matched);
    if (isMatched) {
      unawaited(completeMatchedAd(cleanId));
      return;
    }
    unawaited(_closeMyAdWithStatus(cleanId, BoardAdStatus.completed));
  }

  /// Cancels an author's ad directly (`BoardAdStatus.cancelled`) and rejects
  /// any remaining pending offers so offerers' `نشاطي` clears cleanly.
  Future<bool> cancelMyAd(String adId) {
    final cleanId = adId.trim();
    if (cleanId.isEmpty) return Future<bool>.value(false);
    return _closeMyAdWithStatus(cleanId, BoardAdStatus.cancelled);
  }

  Future<bool> _closeMyAdWithStatus(
    String cleanId,
    BoardAdStatus targetStatus,
  ) async {
    _lastError = null;
    int idxIn(List<BoardAdModel> list) => list.indexWhere((a) => a.id == cleanId);
    final myIdx = idxIn(_myAds);
    final allIdx = idxIn(_ads);
    final sentIdx = idxIn(_mySentOfferAds);
    final prevMy = myIdx != -1 ? _myAds[myIdx] : null;
    final prevAll = allIdx != -1 ? _ads[allIdx] : null;
    final prevSent = sentIdx != -1 ? _mySentOfferAds[sentIdx] : null;

    if (prevMy != null) {
      _myAds[myIdx] = prevMy.copyWith(status: targetStatus);
    }
    if (prevAll != null) {
      _ads[allIdx] = prevAll.copyWith(status: targetStatus);
    }
    if (prevSent != null) {
      _mySentOfferAds[sentIdx] = prevSent.copyWith(status: targetStatus);
    }
    final cachedOffers = _offersByAd[cleanId];
    if (cachedOffers != null) {
      final nowUtc = DateTime.now().toUtc();
      _offersByAd[cleanId] = cachedOffers
          .map(
            (o) => o.status == 'pending'
                ? o.copyWith(status: 'rejected', respondedAt: nowUtc)
                : o,
          )
          .toList();
    }
    _pendingOffersCountByAdId.remove(cleanId);
    notifyListeners();

    final repo = AppRepositories.instance.board;
    bool ok;
    try {
      if (repo is FirebaseBoardRepository) {
        ok = await repo.updateMyAdStatus(cleanId, targetStatus);
      } else if (repo is BoardRepositoryImpl) {
        ok = await repo.updateMyAdStatus(cleanId, targetStatus);
      } else if (targetStatus == BoardAdStatus.completed) {
        ok = await repo.completeMatchedAd(adId: cleanId);
      } else {
        ok = await repo.deleteAd(cleanId);
      }
    } catch (e) {
      ok = false;
      _lastError = e.toString();
    }
    if (!ok) {
      final idxMy = idxIn(_myAds);
      if (prevMy != null && idxMy != -1) _myAds[idxMy] = prevMy;
      final idxAll = idxIn(_ads);
      if (prevAll != null && idxAll != -1) _ads[idxAll] = prevAll;
      final idxSent = idxIn(_mySentOfferAds);
      if (prevSent != null && idxSent != -1) _mySentOfferAds[idxSent] = prevSent;
      _lastError ??= (repo is FirebaseBoardRepository && repo.lastError != null)
          ? repo.lastError
          : 'Failed to update ad status.';
      notifyListeners();
    }
    return ok;
  }

  /// Completes a `matched` ad so BOTH author and accepted offerer move
  /// symmetrically from Active to Past/History, notifying the counterparty
  /// (`board_deal_completed`). Optimistic with rollback on failure.
  Future<bool> completeMatchedAd(
    String adId, {
    String? peerUserId,
    String? adTitle,
  }) async {
    _lastError = null;
    final cleanId = adId.trim();
    if (cleanId.isEmpty) return false;

    int idxIn(List<BoardAdModel> list) => list.indexWhere((a) => a.id == cleanId);
    final myIdx = idxIn(_myAds);
    final allIdx = idxIn(_ads);
    final sentIdx = idxIn(_mySentOfferAds);
    final prevMy = myIdx != -1 ? _myAds[myIdx] : null;
    final prevAll = allIdx != -1 ? _ads[allIdx] : null;
    final prevSent = sentIdx != -1 ? _mySentOfferAds[sentIdx] : null;

    if (prevMy != null) {
      _myAds[myIdx] = prevMy.copyWith(status: BoardAdStatus.completed);
    }
    if (prevAll != null) {
      _ads[allIdx] = prevAll.copyWith(status: BoardAdStatus.completed);
    }
    if (prevSent != null) {
      _mySentOfferAds[sentIdx] =
          prevSent.copyWith(status: BoardAdStatus.completed);
    }
    _pendingOffersCountByAdId.remove(cleanId);
    notifyListeners();

    final repo = AppRepositories.instance.board;
    final resolvedTitle =
        adTitle ?? (prevMy ?? prevAll ?? prevSent)?.route;
    bool ok;
    try {
      ok = await repo.completeMatchedAd(
        adId: cleanId,
        peerUserId: peerUserId,
        adTitle: resolvedTitle,
      );
    } catch (e) {
      ok = false;
      _lastError = e.toString();
    }
    if (!ok) {
      final idxMy = idxIn(_myAds);
      if (prevMy != null && idxMy != -1) _myAds[idxMy] = prevMy;
      final idxAll = idxIn(_ads);
      if (prevAll != null && idxAll != -1) _ads[idxAll] = prevAll;
      final idxSent = idxIn(_mySentOfferAds);
      if (prevSent != null && idxSent != -1) _mySentOfferAds[idxSent] = prevSent;
      _lastError ??= (repo is FirebaseBoardRepository && repo.lastError != null)
          ? repo.lastError
          : 'Failed to complete deal.';
      notifyListeners();
    }
    return ok;
  }

  Future<bool> deleteMyAd(String adId) async {
    _myAds.removeWhere((a) => a.id == adId);
    _ads.removeWhere((a) => a.id == adId);
    _offersByAd.remove(adId);
    _pendingOffersCountByAdId.remove(adId.trim());
    notifyListeners();
    final ok = await AppRepositories.instance.board.deleteAd(adId);
    if (!ok) {
      final repo = AppRepositories.instance.board;
      _lastError = (repo is FirebaseBoardRepository && repo.lastError != null)
          ? repo.lastError
          : 'Failed to delete ad.';
      notifyListeners();
    }
    return ok;
  }
}
