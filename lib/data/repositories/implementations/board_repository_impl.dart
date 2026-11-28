import 'dart:async';

import '../../mock_data.dart';
import '../../models/board_ad_model.dart';
import '../contracts/i_board_repository.dart';

class BoardRepositoryImpl implements IBoardRepository {
  final List<BoardAdModel> _ads = List.from(MockData.initialBoardAds);
  final List<BoardAdModel> _myOffers = [];
  final Map<String, List<BoardOfferModel>> _offersByAd = {};
  final Map<String, StreamController<List<BoardOfferModel>>> _offerControllers =
      {};
  int _offerSeq = 0;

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
    double? driverRating,
  }) async {
    await Future.delayed(const Duration(milliseconds: 300));
    final index = _ads.indexWhere((a) => a.id == adId);
    final offer = BoardOfferModel(
      id: 'offer_${DateTime.now().millisecondsSinceEpoch}_${++_offerSeq}',
      adId: adId,
      driverId: (driverId != null && driverId.trim().isNotEmpty)
          ? driverId.trim()
          : MockData.currentUser.id,
      driverName: driverName.trim().isNotEmpty
          ? driverName.trim()
          : MockData.currentUser.fullName,
      driverRating: driverRating ?? 4.9,
      price: offerPrice,
      note: (note != null && note.trim().isNotEmpty) ? note.trim() : null,
      timeText: timeText,
      status: 'pending',
      createdAt: DateTime.now().toUtc(),
    );
    _offersByAd.putIfAbsent(adId, () => <BoardOfferModel>[]).insert(0, offer);
    _emitOffers(adId);

    if (index != -1) {
      final updated = _ads[index].copyWith(
        status: BoardAdStatus.offerSent,
        myOfferPrice: offerPrice,
      );
      _ads[index] = updated;
      _myOffers.removeWhere((a) => a.id == adId);
      _myOffers.add(updated);
      return true;
    }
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
        offers[idx] = offers[idx].copyWith(
          status: status,
          respondedAt: DateTime.now().toUtc(),
        );
        if (status == 'accepted') {
          final adIdx = _ads.indexWhere((a) => a.id == cleanAdId);
          if (adIdx != -1) {
            _ads[adIdx] = _ads[adIdx].copyWith(
              status: BoardAdStatus.completed,
              myOfferPrice: offers[idx].price,
            );
          }
        }
        _emitOffers(cleanAdId);
        return true;
      }
    }
    return false;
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
    final index = _ads.indexWhere((a) => a.id == adId);
    if (index != -1) {
      _ads[index] = _ads[index].copyWith(
        status: BoardAdStatus.active,
        clearMyOfferPrice: true,
      );
      _myOffers.removeWhere((a) => a.id == adId);
      return true;
    }
    return false;
  }

  @override
  Future<List<BoardAdModel>> getMyAds() async {
    return _ads
        .where((a) => a.authorName == 'أحمد محمود' || a.id.startsWith('my_ad_'))
        .toList();
  }

  @override
  Future<List<BoardAdModel>> getMySentOffers() async {
    return _myOffers;
  }

  @override
  Future<bool> deleteAd(String adId) async {
    _ads.removeWhere((a) => a.id == adId);
    _offersByAd.remove(adId);
    return true;
  }
}
