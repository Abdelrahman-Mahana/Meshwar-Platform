import '../../models/board_ad_model.dart';

abstract class IBoardRepository {
  Future<List<BoardAdModel>> getBoardAds({
    BoardAdType? type,
    String? fromCity,
    String? toCity,
  });

  Future<BoardAdModel> createBoardAd(BoardAdModel ad);

  Future<bool> makeOffer({
    required String adId,
    required int offerPrice,
    required String timeText,
    required String driverName,
    String? note,
    String? driverId,
    double? driverRating,
  });

  Stream<List<BoardOfferModel>> streamOffersForAd(String adId);

  Future<List<BoardOfferModel>> getOffersForAd(String adId);

  Future<bool> respondToOffer({
    required String adId,
    required String offerId,
    required String status,
    String? offererId,
    String? adTitle,
    String? responderName,
  });

  Future<bool> withdrawOffer(String adId);
  Future<List<BoardAdModel>> getMyAds();
  Future<List<BoardAdModel>> getMySentOffers();
  Future<bool> deleteAd(String adId);
}

/// Optional live snapshot streams implemented by [FirebaseBoardRepository] and
/// [BoardRepositoryImpl] without breaking existing `implements IBoardRepository` fakes.
abstract interface class IBoardLiveRepository {
  Stream<List<BoardAdModel>> streamBoardAds({
    BoardAdType? type,
    String? fromCity,
    String? toCity,
  });
  Stream<List<BoardAdModel>> streamMyAds(String authorId);
  Stream<List<BoardAdModel>> streamMySentOffers(String driverId);
}

/// Optional lifecycle capability (kept separate from [IBoardLiveRepository] so
/// existing implements IBoardLiveRepository fakes keep compiling).
abstract interface class IBoardLifecycleRepository {
  /// Marks a matched ad as completed and notifies the counterparty so
  /// BOTH author and accepted offerer move to Past/History symmetrically.
  Future<bool> completeMatchedAd({
    required String adId,
    String? peerUserId,
    String? adTitle,
  });
}

extension BoardRepositoryLiveExtension on IBoardRepository {
  Stream<List<BoardAdModel>> streamBoardAds({
    BoardAdType? type,
    String? fromCity,
    String? toCity,
  }) {
    final self = this;
    if (self is IBoardLiveRepository) {
      return (self as IBoardLiveRepository).streamBoardAds(
        type: type,
        fromCity: fromCity,
        toCity: toCity,
      );
    }
    return const Stream<List<BoardAdModel>>.empty();
  }

  Stream<List<BoardAdModel>> streamMyAds(String authorId) {
    final self = this;
    if (self is IBoardLiveRepository) {
      return (self as IBoardLiveRepository).streamMyAds(authorId);
    }
    return const Stream<List<BoardAdModel>>.empty();
  }

  Stream<List<BoardAdModel>> streamMySentOffers(String driverId) {
    final self = this;
    if (self is IBoardLiveRepository) {
      return (self as IBoardLiveRepository).streamMySentOffers(driverId);
    }
    return const Stream<List<BoardAdModel>>.empty();
  }

  /// Completes a matched ad for both parties. Returns false when the
  /// repository does not support lifecycle completion.
  Future<bool> completeMatchedAd({
    required String adId,
    String? peerUserId,
    String? adTitle,
  }) {
    final self = this;
    if (self is IBoardLifecycleRepository) {
      return (self as IBoardLifecycleRepository).completeMatchedAd(
        adId: adId,
        peerUserId: peerUserId,
        adTitle: adTitle,
      );
    }
    return Future<bool>.value(false);
  }
}