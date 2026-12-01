import '../../models/worksite_models.dart';

/// Repository contract for the Qatar Worksite Supply MVP lifecycle:
/// request creation, provider offers, selection, fulfillment progression,
/// handover verification, settlement tracking, ratings, disputes, and audit events.
abstract class IWorksiteRepository {
  Future<WorkRequest> createRequest(WorkRequest request);

  Future<List<WorkRequest>> listRequests({
    WorkRequestStatus? status,
    String? municipality,
    String? requesterId,
    String? assignedProviderId,
    int limit = 50,
  });

  Future<WorkRequest?> getRequestById(String requestId);

  Future<List<WorkOffer>> listOffersForRequest(String requestId);

  Future<WorkOffer> submitOffer(WorkOffer offer);

  Future<void> withdrawOffer({
    required String requestId,
    required String offerId,
    required String providerId,
  });

  Future<WorkRequest> acceptOffer({
    required String requestId,
    required String offerId,
    required String requesterId,
  });

  Future<WorkRequest> cancelRequest({
    required String requestId,
    required String requesterId,
    String? reason,
  });

  Future<WorkRequest> updateFulfillmentStatus({
    required String requestId,
    required WorkRequestStatus nextStatus,
    required String actorId,
    required String actorRole,
    String? note,
    String? receiptImageUrl,
    MoneyMinor? actualReceiptTotalMinor,
  });

  Future<String> getRequesterHandoverCode({
    required String requestId,
    required String requesterId,
  });

  Future<HandoverVerificationResult> verifyHandoverCode({
    required String requestId,
    required String providerId,
    required String code,
  });

  Future<RequestRating> submitRating(RequestRating rating);

  Future<WorkRequest> reportDispute({
    required String requestId,
    required String reporterId,
    required String reporterRole,
    required String reason,
  });

  Future<List<RequestEvent>> listRequestEvents(String requestId);

  Future<WorkRequest> recordPaymentStatus({
    required String requestId,
    required PaymentMethod method,
    required PaymentSettlementStatus settlementStatus,
    required String actorId,
    required String actorRole,
    String? proofUrl,
    String? referenceNumber,
  });

  Stream<List<AppNotificationModel>> streamNotifications({
    required String userId,
    int limit = 50,
  });

  Future<void> markNotificationRead(
    String notificationId, {
    String? userId,
  });
}

/// Optional real-time snapshot stream contract implemented by
/// [FirebaseWorksiteRepository] and [WorksiteRepositoryImpl] without breaking
/// existing `implements IWorksiteRepository` test fakes.
abstract interface class IWorksiteLiveRepository {
  Stream<List<WorkRequest>> streamRequests({
    WorkRequestStatus? status,
    String? municipality,
    String? requesterId,
    String? assignedProviderId,
    int limit = 50,
  });

  Stream<WorkRequest?> streamRequestById(String requestId);

  Stream<List<WorkOffer>> streamOffersForRequest(String requestId);

  Stream<List<WorkOffer>> streamMySubmittedOffers({
    required String providerId,
  });

  Future<List<WorkOffer>> listMySubmittedOffers({
    required String providerId,
  });

  Future<bool> rejectOffer({
    required String requestId,
    required String offerId,
    String? reason,
  });
}

extension WorksiteRepositoryLiveExtension on IWorksiteRepository {
  Stream<List<WorkRequest>> streamRequests({
    WorkRequestStatus? status,
    String? municipality,
    String? requesterId,
    String? assignedProviderId,
    int limit = 50,
  }) {
    final self = this;
    if (self is IWorksiteLiveRepository) {
      return (self as IWorksiteLiveRepository).streamRequests(
        status: status,
        municipality: municipality,
        requesterId: requesterId,
        assignedProviderId: assignedProviderId,
        limit: limit,
      );
    }
    return const Stream<List<WorkRequest>>.empty();
  }

  Stream<WorkRequest?> streamRequestById(String requestId) {
    final self = this;
    if (self is IWorksiteLiveRepository) {
      return (self as IWorksiteLiveRepository).streamRequestById(requestId);
    }
    return const Stream<WorkRequest?>.empty();
  }

  Stream<List<WorkOffer>> streamOffersForRequest(String requestId) {
    final self = this;
    if (self is IWorksiteLiveRepository) {
      return (self as IWorksiteLiveRepository)
          .streamOffersForRequest(requestId);
    }
    return const Stream<List<WorkOffer>>.empty();
  }

  Stream<List<WorkOffer>> streamMySubmittedOffers({
    required String providerId,
  }) {
    final self = this;
    if (self is IWorksiteLiveRepository) {
      return (self as IWorksiteLiveRepository)
          .streamMySubmittedOffers(providerId: providerId);
    }
    return const Stream<List<WorkOffer>>.empty();
  }

  Future<List<WorkOffer>> listMySubmittedOffers({
    required String providerId,
  }) {
    final self = this;
    if (self is IWorksiteLiveRepository) {
      return (self as IWorksiteLiveRepository)
          .listMySubmittedOffers(providerId: providerId);
    }
    return Future<List<WorkOffer>>.value(const []);
  }

  Future<bool> rejectOffer({
    required String requestId,
    required String offerId,
    String? reason,
  }) {
    final self = this;
    if (self is IWorksiteLiveRepository) {
      return (self as IWorksiteLiveRepository).rejectOffer(
        requestId: requestId,
        offerId: offerId,
        reason: reason,
      );
    }
    return Future<bool>.value(true);
  }
}
