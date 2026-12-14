import 'package:flutter_test/flutter_test.dart';
import 'package:mashwar/data/models/parcel_model.dart';
import 'package:mashwar/data/repositories/implementations/firebase/firebase_parcels_repository.dart';
import 'package:mashwar/state/parcels_provider.dart';

ParcelModel _parcel({
  required String id,
  String? rideId,
  ParcelStatusStep status = ParcelStatusStep.accepted,
  bool isCancelled = false,
  String? driverId = 'driver-1',
}) {
  return ParcelModel(
    id: id,
    senderId: 'sender-1',
    senderName: 'Sender',
    route: 'Riyadh → Dammam',
    fromCity: 'Riyadh',
    toCity: 'Dammam',
    description: 'Box',
    size: ParcelSize.medium,
    weightKg: 4,
    estimatedValue: 200,
    receiverName: 'Receiver',
    receiverPhone: '+966500000000',
    fee: 45,
    pickupOtp: '5142',
    deliveryOtp: '8390',
    status: status,
    isCancelled: isCancelled,
    rawStatus: status.name,
    rideId: rideId,
    driverId: driverId,
    driverName: driverId == null ? '' : 'Fahad',
    expiresAt: DateTime(2026, 12, 31, 7, 30),
  );
}

void main() {
  group('cancelling a trip releases its parcels', () {
    test('an accepted parcel on the cancelled trip is selected', () {
      final parcels = <ParcelModel>[
        _parcel(id: 'p1', rideId: 'ride-1'),
        _parcel(id: 'p2', rideId: 'ride-2'),
        _parcel(id: 'p3', rideId: null),
      ];
      final released =
          ParcelsProvider.parcelsToReleaseForRide(parcels, 'ride-1');
      expect(released.map((p) => p.id), <String>['p1']);
    });

    test('parcels already handed over or cancelled are left alone', () {
      final parcels = <ParcelModel>[
        _parcel(id: 'inTransit', rideId: 'ride-1',
            status: ParcelStatusStep.inTransit),
        _parcel(id: 'delivered', rideId: 'ride-1',
            status: ParcelStatusStep.delivered),
        _parcel(id: 'cancelled', rideId: 'ride-1', isCancelled: true),
        _parcel(id: 'waiting', rideId: 'ride-1'),
      ];
      final released =
          ParcelsProvider.parcelsToReleaseForRide(parcels, 'ride-1');
      expect(released.map((p) => p.id), <String>['waiting']);
    });

    test('an empty ride id releases nothing', () {
      final parcels = <ParcelModel>[_parcel(id: 'p1', rideId: '')];
      expect(ParcelsProvider.parcelsToReleaseForRide(parcels, '  '), isEmpty);
    });

    test('a released parcel is back in the pool with no carrier or trip', () {
      final before = _parcel(id: 'p1', rideId: 'ride-1');
      final after = before.releasedToPool();
      expect(after.status, ParcelStatusStep.requested);
      expect(after.rawStatus, 'open');
      expect(after.driverId, isNull);
      expect(after.driverName, isEmpty);
      expect(after.rideId, isNull);
      expect(after.expiresAt, isNull);
      expect(after.isCancelled, isFalse);
      // The sender's own material survives, so they can still track it.
      expect(after.pickupOtp, before.pickupOtp);
      expect(after.deliveryOtp, before.deliveryOtp);
      expect(after.senderId, before.senderId);
      expect(after.fee, before.fee);
    });
  });

  group('the sender is told what happened', () {
    // The fields firestore.rules allows on a client-created notification.
    const allowed = <String>{
      'id', 'userId', 'senderId', 'senderName', 'type', 'category',
      'title', 'titleAr', 'titleEn', 'body', 'bodyAr', 'bodyEn',
      'isRead', 'createdAt', 'updatedAt', 'readAt',
      'requestId', 'adId', 'offerId', 'conversationId',
      'rideId', 'bookingId', 'parcelId',
      'targetRoute', 'actionUrl', 'data',
    };

    test('the notification is addressed to the sender, from the driver', () {
      final n = FirebaseParcelsRepository.buildParcelReleasedNotification(
        parcelId: 'p1',
        senderId: 'sender-1',
        driverId: 'driver-1',
        driverName: 'Fahad',
        route: 'Riyadh → Dammam',
      );
      expect(n['userId'], 'sender-1');
      expect(n['senderId'], 'driver-1');
      expect(n['parcelId'], 'p1');
      expect(n['isRead'], false);
      expect(n['readAt'], isNull);
      expect(n['type'], 'parcel');
    });

    test('every field it carries is one the rules allow', () {
      final n = FirebaseParcelsRepository.buildParcelReleasedNotification(
        parcelId: 'p1',
        senderId: 'sender-1',
        driverId: 'driver-1',
        driverName: 'Fahad',
      );
      expect(n.keys.toSet().difference(allowed), isEmpty);
      expect((n['title'] as String).length, lessThanOrEqualTo(200));
      expect((n['body'] as String).length, lessThanOrEqualTo(1000));
    });

    test('it says the trip was cancelled, the parcel is back, and it can be '
        'cancelled', () {
      final n = FirebaseParcelsRepository.buildParcelReleasedNotification(
        parcelId: 'p1',
        senderId: 'sender-1',
        driverId: 'driver-1',
        driverName: 'Fahad',
        route: 'Riyadh → Dammam',
      );
      final body = n['body'] as String;
      expect(body, contains('cancelled the trip'));
      expect(body, contains('back in the open pool'));
      expect(body, contains('cancel the request'));
      expect(body, contains('Riyadh → Dammam'));
    });
  });
}
