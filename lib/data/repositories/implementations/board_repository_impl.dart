import 'dart:async';

import '../../mock_data.dart';
import '../../models/board_ad_model.dart';
import '../contracts/i_board_repository.dart';

class BoardRepositoryImpl
    implements IBoardRepository, IBoardLiveRepository, IBoardLifecycleRepository {
  final List<BoardAdModel> _ads;
  final List<BoardAdModel> _myOffers = [];
  final Map<String, List<BoardOfferModel>> _offersByAd = {};
  final Map<String, StreamController<List<BoardOfferModel>>> _offerControllers =
      {};
  final StreamController<void> _adsChangeController =
      StreamController<void>.broadcast();
  int _offerSeq = 0;

  BoardRepositoryImpl({bool seedSampleData = true})
      : _ads = seedSampleData
            ? List<BoardAdModel>.from(MockData.initialBoardAds)
            : <BoardAdModel>[];

  void _emitAdsChanged() {
    if (!_adsChangeController.isClosed) {
      _adsChangeController.add(null);
    }
  }

  void _emitOffers(String adId) {
    final controller = _offerControllers[adId];
    if (controller != null && !controller.isClosed) {
      final list = List<BoardOfferModel>.from(_offersByAd[adId] ?? const [])
        ..sort((a, b) => b.createdAt.compareTo(a.createdAt));
      controller.add(List<BoardOfferModel>.unmodifiable(list));
    }
  }

  @override
  Future<List<BoardAdModel>> getBoardAds({
    BoardAdType? type,
    String? fromCity,
    String? toCity,
  }) async {
    await Future.delayed(const Duration(milliseconds: 250));
    return _ads.where((ad) {
      if (!ad.isOpenForOffers || ad.isExpiredAt()) return false;
      if (type != null && type != BoardAdType.all && ad.type != type) {
        return false;
      }
      if (fromCity != null &&
          fromCity.isNotEmpty &&
          !ad.fromCity.contains(fromCity)) {
        return false;
      }
      if (toCity != null && toCity.isNotEmpty && !ad.toCity.contains(toCity)) {
        return false;
      }
      return true;
    }).toList();
  }

  @override
  Future<BoardAdModel> createBoardAd(BoardAdModel ad) async {
    await Future.delayed(const Duration(milliseconds: 350));
    _ads.insert(0, ad);
    return ad;
  }

  @override
  Future<bool> makeOffer({
    required String adId,
    required int offerPrice,
    required String timeText,
    required String driverName,
    String? note,
    String? driverId,
    String? driverPhone,
    double? driverRating,
  }) async {
    await Future.delayed(const Duration(milliseconds: 300));
    final index = _ads.indexWhere((a) => a.id == adId);
    final resolvedDriverId = (driverId != null && driverId.trim().isNotEmpty)
        ? driverId.trim()
        : MockData.currentUser.id;
    final existingOffers =
        _offersByAd.putIfAbsent(adId, () => <BoardOfferModel>[]);
    for (var i = 0; i < existingOffers.length; i++) {
      if (existingOffers[i].driverId == resolvedDriverId &&
          existingOffers[i].status == 'pending') {
        existingOffers[i] = existingOffers[i].copyWith(status: 'withdrawn');
      }
    }

    final offer = BoardOfferModel(
      id: 'offer_${DateTime.now().millisecondsSinceEpoch}_${++_offerSeq}',
      adId: adId,
      driverId: resolvedDriverId,
      driverName: driverName.trim().isNotEmpty
          ? driverName.trim()
          : MockData.currentUser.fullName,
      driverPhone: driverPhone?.trim(),
      driverRating: driverRating ?? 4.9,
      price: offerPrice,
      note: (note != null && note.trim().isNotEmpty) ? note.trim() : null,
      timeText: timeText,
      status: 'pending',
      createdAt: DateTime.now().toUtc(),
    );
    existingOffers.insert(0, offer);
    _emitOffers(adId);

    if (index != -1) {
      final updated = _ads[index].copyWith(
        status: BoardAdStatus.offerSent,
        myOfferPrice: offerPrice,
        myOfferStatus: 'pending',
        myOfferId: offer.id,
      );
      _ads[index] = updated;
      _myOffers.removeWhere((a) => a.id == adId);
      _myOffers.add(updated);
      _emitAdsChanged();
      return true;
    }
    _emitAdsChanged();
    return true;
  }

  @override
  Stream<List<BoardOfferModel>> streamOffersForAd(String adId) {
    final cleanId = adId.trim();
    if (cleanId.isEmpty) {
      return Stream<List<BoardOfferModel>>.value(const []);
    }
    final controller = _offerControllers.putIfAbsent(
      cleanId,
      () => StreamController<List<BoardOfferModel>>.broadcast(),
    );
    return Stream<List<BoardOfferModel>>.multi((subscriber) {
      final initial = List<BoardOfferModel>.from(
        _offersByAd[cleanId] ?? const [],
      )..sort((a, b) => b.createdAt.compareTo(a.createdAt));
      subscriber.add(List<BoardOfferModel>.unmodifiable(initial));
      final sub = controller.stream.listen(
        subscriber.add,
        onError: subscriber.addError,
        onDone: subscriber.close,
      );
      subscriber.onCancel = sub.cancel;
    });
  }

  @override
  Future<List<BoardOfferModel>> getOffersForAd(String adId) async {
    final list = List<BoardOfferModel>.from(_offersByAd[adId.trim()] ?? const [])
      ..sort((a, b) => b.createdAt.compareTo(a.createdAt));
    return List<BoardOfferModel>.unmodifiable(list);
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
    final cleanAdId = adId.trim();
    final offers = _offersByAd[cleanAdId];
    if (offers != null) {
      final idx = offers.indexWhere((o) => o.id == offerId);
      if (idx != -1) {
        final nowUtc = DateTime.now().toUtc();
        offers[idx] = offers[idx].copyWith(
          status: status,
          respondedAt: nowUtc,
        );
        if (status == 'accepted') {
          for (var i = 0; i < offers.length; i++) {
            if (i != idx && offers[i].status == 'pending') {
              offers[i] = offers[i].copyWith(
                status: 'rejected',
                respondedAt: nowUtc,
              );
            }
          }
          final adIdx = _ads.indexWhere((a) => a.id == cleanAdId);
          if (adIdx != -1) {
            // Matched (not completed): both parties keep the deal in Active
            // until `completeMatchedAd`.
            _ads[adIdx] = _ads[adIdx].copyWith(
              status: BoardAdStatus.matched,
              myOfferPrice: offers[idx].price,
              myOfferStatus: 'accepted',
              myOfferId: offers[idx].id,
              acceptedOfferId: offers[idx].id,
              acceptedOffererId: offers[idx].driverId,
              acceptedOffererName: offers[idx].driverName,
            );
            final myIdx = _myOffers.indexWhere((a) => a.id == cleanAdId);
            if (myIdx != -1 && offers[idx].driverId == MockData.currentUser.id) {
              _myOffers[myIdx] = _myOffers[myIdx].copyWith(
                status: BoardAdStatus.matched,
                myOfferStatus: 'accepted',
                acceptedOfferId: offers[idx].id,
                acceptedOffererId: offers[idx].driverId,
                acceptedOffererName: offers[idx].driverName,
              );
            }
          }
        }
        _emitOffers(cleanAdId);
        _emitAdsChanged();
        return true;
      }
    }
    return false;
  }

  void _rejectPendingOffersInMemory(String adId) {
    final offers = _offersByAd[adId];
    if (offers == null) return;
    final nowUtc = DateTime.now().toUtc();
    var changed = false;
    for (var i = 0; i < offers.length; i++) {
      if (offers[i].status == 'pending') {
        offers[i] = offers[i].copyWith(
          status: 'rejected',
          respondedAt: nowUtc,
        );
        changed = true;
      }
    }
    if (changed) _emitOffers(adId);
  }

  Future<bool> updateMyAdStatus(
    String adId,
    BoardAdStatus status, {
    int? acceptedPrice,
  }) async {
    final cleanId = adId.trim();
    if (cleanId.isEmpty) return false;
    final idx = _ads.indexWhere((a) => a.id == cleanId);
    if (idx != -1) {
      _ads[idx] = _ads[idx].copyWith(
        status: status,
        myOfferPrice: acceptedPrice ?? _ads[idx].myOfferPrice,
      );
    }
    final myIdx = _myOffers.indexWhere((a) => a.id == cleanId);
    if (myIdx != -1) {
      _myOffers[myIdx] = _myOffers[myIdx].copyWith(status: status);
    }
    if (status == BoardAdStatus.cancelled ||
        status == BoardAdStatus.completed ||
        status == BoardAdStatus.expired) {
      _rejectPendingOffersInMemory(cleanId);
    }
    _emitAdsChanged();
    return true;
  }

  @override
  Future<bool> withdrawOffer(String adId) async {
    await Future.delayed(const Duration(milliseconds: 200));
    final offers = _offersByAd[adId];
    if (offers != null) {
      for (var i = 0; i < offers.length; i++) {
        if (offers[i].status == 'pending') {
          offers[i] = offers[i].copyWith(status: 'withdrawn');
        }
      }
      _emitOffers(adId);
    }
    _myOffers.removeWhere((a) => a.id == adId);
    final index = _ads.indexWhere((a) => a.id == adId);
    if (index != -1) {
      _ads[index] = _ads[index].copyWith(
        status: BoardAdStatus.active,
        clearMyOfferPrice: true,
        clearMyOfferStatus: true,
        clearMyOfferId: true,
      );
      _emitAdsChanged();
      return true;
    }
    _emitAdsChanged();
    return true;
  }

  @override
  Future<List<BoardAdModel>> getMyAds() async {
    return _ads
        .where((a) => a.authorName == 'أحمد محمود' || a.id.startsWith('my_ad_'))
        .map((a) => a.applyExpiry())
        .toList();
  }

  @override
  Future<bool> completeMatchedAd({
    required String adId,
    String? peerUserId,
    String? adTitle,
  }) async {
    final cleanId = adId.trim();
    final idx = _ads.indexWhere((a) => a.id == cleanId);
    if (cleanId.isEmpty) return false;
    // Lenient in the in-memory mock: provider-level state may be ahead of the
    // repository copy, so an unknown/unmatched ad is simply a no-op success.
    if (idx != -1 &&
        _ads[idx].status != BoardAdStatus.cancelled &&
        _ads[idx].status != BoardAdStatus.expired) {
      _ads[idx] = _ads[idx].copyWith(status: BoardAdStatus.completed);
    }
    final myIdx = _myOffers.indexWhere((a) => a.id == cleanId);
    if (myIdx != -1) {
      _myOffers[myIdx] =
          _myOffers[myIdx].copyWith(status: BoardAdStatus.completed);
    }
    _rejectPendingOffersInMemory(cleanId);
    _emitAdsChanged();
    return true;
  }

  @override
  Future<List<BoardAdModel>> getMySentOffers() async {
    return _myOffers;
  }

  @override
  Future<bool> deleteAd(String adId) async {
    _rejectPendingOffersInMemory(adId);
    _ads.removeWhere((a) => a.id == adId);
    _myOffers.removeWhere((a) => a.id == adId);
    _offersByAd.remove(adId);
    _emitAdsChanged();
    return true;
  }

  @override
  Stream<List<BoardAdModel>> streamBoardAds({
    BoardAdType? type,
    String? fromCity,
    String? toCity,
  }) {
    List<BoardAdModel> filter() => List<BoardAdModel>.unmodifiable(
          _ads.where((ad) {
            if (!ad.isOpenForOffers || ad.isExpiredAt()) return false;
            if (type != null && type != BoardAdType.all && ad.type != type) {
              return false;
            }
            if (fromCity != null &&
                fromCity.isNotEmpty &&
                !ad.fromCity.contains(fromCity)) {
              return false;
            }
            if (toCity != null &&
                toCity.isNotEmpty &&
                !ad.toCity.contains(toCity)) {
              return false;
            }
            return true;
          }),
        );
    return Stream<List<BoardAdModel>>.multi((subscriber) {
      subscriber.add(filter());
      final sub = _adsChangeController.stream.listen((_) {
        if (!subscriber.isClosed) subscriber.add(filter());
      });
      subscriber.onCancel = sub.cancel;
    });
  }

  @override
  Stream<List<BoardAdModel>> streamMyAds(String authorId) {
    final clean = authorId.trim();
    if (clean.isEmpty) return Stream<List<BoardAdModel>>.value(const []);
    List<BoardAdModel> filter() => List<BoardAdModel>.unmodifiable(
          _ads.where((a) => a.authorId == clean).map((a) => a.applyExpiry()),
        );
    return Stream<List<BoardAdModel>>.multi((subscriber) {
      subscriber.add(filter());
      final sub = _adsChangeController.stream.listen((_) {
        if (!subscriber.isClosed) subscriber.add(filter());
      });
      subscriber.onCancel = sub.cancel;
    });
  }

  @override
  Stream<List<BoardAdModel>> streamMySentOffers(String driverId) {
    final clean = driverId.trim();
    if (clean.isEmpty) return Stream<List<BoardAdModel>>.value(const []);
    List<BoardAdModel> filter() => List<BoardAdModel>.unmodifiable(_myOffers);
    return Stream<List<BoardAdModel>>.multi((subscriber) {
      subscriber.add(filter());
      final sub = _adsChangeController.stream.listen((_) {
        if (!subscriber.isClosed) subscriber.add(filter());
      });
      subscriber.onCancel = sub.cancel;
    });
  }
}
