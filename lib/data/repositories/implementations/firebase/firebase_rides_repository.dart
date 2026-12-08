import 'dart:async';
import 'dart:math';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart' as fb_auth;
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/foundation.dart';

import '../../../models/booking_model.dart';
import '../../../models/ride_model.dart';
import '../../../services/firebase_firestore_service.dart';
import '../../contracts/i_rides_repository.dart';
import '../../firebase_notification_writer.dart';

class FirebaseRidesRepository
    implements IRidesRepository, IRidesLiveRepository {
  final FirebaseFirestore? _injectedFirestore;
  final fb_auth.FirebaseAuth? _injectedAuth;

  String? _lastError;
  String? get lastError => _lastError;

  FirebaseRidesRepository({
    FirebaseFirestore? firestore,
    fb_auth.FirebaseAuth? auth,
  })  : _injectedFirestore = firestore,
        _injectedAuth = auth;

  FirebaseFirestore get _firestore =>
      _injectedFirestore ?? FirebaseFirestore.instance;

  bool get _hasFirestoreRuntime {
    if (_injectedFirestore != null) return true;
    try {
      return Firebase.apps.isNotEmpty;
    } catch (_) {
      return false;
    }
  }

  fb_auth.User? get _currentUser {
    try {
      final injected = _injectedAuth;
      if (injected != null) return injected.currentUser;
      if (Firebase.apps.isEmpty) return null;
      return fb_auth.FirebaseAuth.instance.currentUser;
    } catch (_) {
      return null;
    }
  }

  void _logError(String op, Object err) {
    _lastError = err.toString();
    if (kDebugMode) {
      debugPrint('[FirebaseRidesRepository] $op failed: $err');
    }
  }

  static String _normalizeSearchDigits(String raw) {
    const arabicIndic = '٠١٢٣٤٥٦٧٨٩';
    const easternArabic = '۰۱۲۳۴۵۶۷۸۹';
    final buf = StringBuffer();
    for (final rune in raw.runes) {
      final ch = String.fromCharCode(rune);
      final i1 = arabicIndic.indexOf(ch);
      if (i1 >= 0) {
        buf.write(i1);
        continue;
      }
      final i2 = easternArabic.indexOf(ch);
      if (i2 >= 0) {
        buf.write(i2);
        continue;
      }
      buf.write(ch);
    }
    return buf.toString();
  }

  static DateTime? _parseCalendarDay(String raw, {DateTime? now}) {
    final normalized = _normalizeSearchDigits(raw).trim();
    if (normalized.isEmpty) return null;
    final lower = normalized.toLowerCase();
    final ref = (now ?? DateTime.now()).toLocal();

    if (lower == 'اليوم' || lower == 'today') {
      return DateTime(ref.year, ref.month, ref.day);
    }
    if (lower == 'غداً' || lower == 'غدا' || lower == 'tomorrow') {
      final tmrw = ref.add(const Duration(days: 1));
      return DateTime(tmrw.year, tmrw.month, tmrw.day);
    }

    final ymd =
        RegExp(r'(\d{4})[-/](\d{1,2})[-/](\d{1,2})').firstMatch(normalized);
    if (ymd != null) {
      final y = int.tryParse(ymd.group(1)!);
      final m = int.tryParse(ymd.group(2)!);
      final d = int.tryParse(ymd.group(3)!);
      if (y != null && m != null && d != null && m >= 1 && m <= 12 && d >= 1 && d <= 31) {
        return DateTime(y, m, d);
      }
    }

    final dmy =
        RegExp(r'(\d{1,2})[-/](\d{1,2})[-/](\d{4})').firstMatch(normalized);
    if (dmy != null) {
      final d = int.tryParse(dmy.group(1)!);
      final m = int.tryParse(dmy.group(2)!);
      final y = int.tryParse(dmy.group(3)!);
      if (y != null && m != null && d != null && m >= 1 && m <= 12 && d >= 1 && d <= 31) {
        return DateTime(y, m, d);
      }
    }

    final iso = DateTime.tryParse(normalized);
    if (iso != null) {
      final local = iso.toLocal();
      return DateTime(local.year, local.month, local.day);
    }
    return null;
  }

  /// Matches a ride against an optional search `date` filter by comparing
  /// `departureAt` or `departureDate` on the same calendar day (`QA-INT-08`).
  static bool matchesSearchDate(RideModel ride, String rawDate, {DateTime? now}) {
    final cleanTarget = _normalizeSearchDigits(rawDate).trim();
    if (cleanTarget.isEmpty) return true;

    final targetDay = _parseCalendarDay(cleanTarget, now: now);
    if (targetDay != null) {
      final depAt = ride.departureAt;
      if (depAt != null) {
        final localDep = depAt.toLocal();
        final utcDep = depAt.toUtc();
        final sameLocal = localDep.year == targetDay.year &&
            localDep.month == targetDay.month &&
            localDep.day == targetDay.day;
        final sameUtc = utcDep.year == targetDay.year &&
            utcDep.month == targetDay.month &&
            utcDep.day == targetDay.day;
        if (sameLocal || sameUtc) return true;
      }

      final rideDay = _parseCalendarDay(ride.departureDate, now: now);
      if (rideDay != null) {
        return rideDay.year == targetDay.year &&
            rideDay.month == targetDay.month &&
            rideDay.day == targetDay.day;
      }
      return false;
    }

    final cleanRideDate = _normalizeSearchDigits(ride.departureDate).trim();
    return cleanRideDate.toLowerCase() == cleanTarget.toLowerCase();
  }

  @override
  Future<List<RideModel>> searchRides({
    required String fromCity,
    required String toCity,
    String? date,
    int? seats,
    bool? isLadiesOnly,
  }) async {
    _lastError = null;
    try {
      Query<Map<String, dynamic>> query =
          _firestore.collection(FirestoreCollections.rides);

      if (fromCity.trim().isNotEmpty) {
        query = query.where('fromCity', isEqualTo: fromCity.trim());
      }
      if (toCity.trim().isNotEmpty) {
        query = query.where('toCity', isEqualTo: toCity.trim());
      }
      if (isLadiesOnly == true) {
        query = query.where('isLadiesOnly', isEqualTo: true);
      }

      final snapshot = await query.limit(50).get();
      final cleanDate = date?.trim() ?? '';
      return snapshot.docs
          .map(
            (doc) => RideModel.fromJson(
              normalizeFirestoreDocument(doc.data(), fallbackId: doc.id),
            ),
          )
          .where((ride) {
        // Public search only lists active, non-expired rides with open seats.
        if (ride.status != 'active' ||
            ride.remainingSeats <= 0 ||
            ride.isExpiredAt()) {
          return false;
        }
        if (seats != null && ride.remainingSeats < seats) return false;
        if (cleanDate.isNotEmpty && !matchesSearchDate(ride, cleanDate)) {
          return false;
        }
        return true;
      }).toList();
    } catch (e) {
      _logError('searchRides', e);
      return const [];
    }
  }

  @override
  Future<RideModel?> getRideDetails(String rideId) async {
    _lastError = null;
    try {
      final doc = await _firestore
          .collection(FirestoreCollections.rides)
          .doc(rideId)
          .get();
      if (doc.exists && doc.data() != null) {
        return RideModel.fromJson(
          normalizeFirestoreDocument(doc.data()!, fallbackId: doc.id),
        );
      }
      return null;
    } catch (e) {
      _logError('getRideDetails($rideId)', e);
      return null;
    }
  }

  @override
  Future<RideModel> publishRide(RideModel ride) async {
    _lastError = null;
    final user = _currentUser;
    final resolvedDriverId = (user != null && user.uid.isNotEmpty)
        ? user.uid
        : ((ride.driverId != null && ride.driverId!.trim().isNotEmpty)
            ? ride.driverId!.trim()
            : 'usr_driver_01');
    final resolvedRide = ride.copyWith(driverId: resolvedDriverId);
    final payload = <String, dynamic>{
      ...resolvedRide.toJson(),
      'createdAt': FieldValue.serverTimestamp(),
      'updatedAt': FieldValue.serverTimestamp(),
    };

    try {
      await _firestore
          .collection(FirestoreCollections.rides)
          .doc(resolvedRide.id)
          .set(payload);
    } catch (e) {
      _logError('publishRide(${resolvedRide.id})', e);
      rethrow;
    }
    return resolvedRide;
  }

  /// Resolves the initial [BookingStatus] for a ride booking (`QA-INT-08`).
  /// Returns [BookingStatus.confirmed] when `rideData['isInstantBooking'] == true`,
  /// otherwise [BookingStatus.pending].
  static BookingStatus resolveInitialBookingStatus(
    Map<String, dynamic> rideData,
  ) {
    return rideData['isInstantBooking'] == true
        ? BookingStatus.confirmed
        : BookingStatus.pending;
  }

  @override
  Future<BookingModel> bookRide({
    required String rideId,
    required int seats,
    required String pickupLocation,
    required String dropoffLocation,
  }) async {
    _lastError = null;
    final user = _currentUser;
    final passengerId =
        (user != null && user.uid.isNotEmpty) ? user.uid : 'usr_me_01';
    final passengerName = (user?.displayName != null &&
            user!.displayName!.trim().length >= 2)
        ? user.displayName!.trim()
        : 'مستخدم مشوار';
    final rawPhone = user?.phoneNumber?.trim() ?? '';
    final passengerPhone = rawPhone.length >= 8 ? rawPhone : '55123456';

    final rng = Random.secure();
    final otpCode = '${rng.nextInt(9000) + 1000}';
    final now = DateTime.now();

    final bookingRef =
        _firestore.collection(FirestoreCollections.bookings).doc();
    final rideRef =
        _firestore.collection(FirestoreCollections.rides).doc(rideId);

    String driverId = '';
    String routeAr = '';
    String routeEn = '';
    late final BookingModel createdBooking;

    try {
      createdBooking = await _firestore.runTransaction((transaction) async {
        final rideDoc = await transaction.get(rideRef);
        if (!rideDoc.exists || rideDoc.data() == null) {
          throw StateError('Ride not found');
        }

        final rideData = rideDoc.data()!;
        if ((rideData['status']?.toString() ?? 'active') != 'active') {
          throw StateError('Ride is no longer open for booking');
        }
        final rideSnapshotModel = RideModel.fromJson(
          normalizeFirestoreDocument(rideData, fallbackId: rideDoc.id),
        );
        if (rideSnapshotModel.isExpiredAt()) {
          throw StateError('Ride has already departed');
        }
        final rideDriverId = rideData['driverId']?.toString().trim() ?? '';
        if (rideDriverId.isNotEmpty && rideDriverId == passengerId) {
          throw StateError('Drivers cannot book their own ride');
        }
        final currentSeats = (rideData['remainingSeats'] as num?)?.toInt() ?? 0;
        final clampedSeats = seats.clamp(1, 10);
        if (currentSeats < clampedSeats) {
          throw StateError('Insufficient remaining seats');
        }

        final pricePerSeat = (rideData['pricePerSeat'] as num?)?.toInt() ?? 35;
        driverId =
            (rideData['driverId']?.toString().trim().isNotEmpty ?? false)
                ? rideData['driverId'].toString().trim()
                : '';
        final fromCity = rideData['fromCity']?.toString().trim() ?? '';
        final toCity = rideData['toCity']?.toString().trim() ?? '';
        routeAr = (fromCity.isNotEmpty && toCity.isNotEmpty)
            ? '$fromCity ← $toCity'
            : rideId;
        routeEn = (fromCity.isNotEmpty && toCity.isNotEmpty)
            ? '$fromCity -> $toCity'
            : rideId;

        final initialStatus = resolveInitialBookingStatus(rideData);

        final booking = BookingModel(
          id: bookingRef.id,
          rideId: rideId,
          driverId: driverId,
          passengerId: passengerId,
          passengerName: passengerName,
          passengerPhone: passengerPhone,
          seats: clampedSeats,
          totalPrice: (pricePerSeat * clampedSeats).clamp(0, 50000),
          pickupLocation: pickupLocation.trim().isNotEmpty
              ? pickupLocation.trim()
              : 'Main Hub',
          dropoffLocation: dropoffLocation.trim().isNotEmpty
              ? dropoffLocation.trim()
              : 'Dropoff Hub',
          status: initialStatus,
          otpCode: otpCode,
          createdAt: now,
        );

        final firestoreDoc = <String, dynamic>{
          'id': booking.id,
          'rideId': booking.rideId,
          'passengerId': booking.passengerId,
          'passengerName': booking.passengerName,
          'passengerPhone': booking.passengerPhone,
          'driverId': driverId.isNotEmpty ? driverId : 'usr_driver_01',
          'seats': booking.seats,
          'totalPrice': booking.totalPrice,
          'pickupLocation': booking.pickupLocation,
          'dropoffLocation': booking.dropoffLocation,
          'status': booking.status.name,
          'otpCode': booking.otpCode,
          'createdAt': FieldValue.serverTimestamp(),
          'updatedAt': FieldValue.serverTimestamp(),
        };

        // Decrement remainingSeats atomically for every booking.
        transaction.update(rideRef, {
          'remainingSeats': currentSeats - clampedSeats,
          'updatedAt': FieldValue.serverTimestamp(),
        });
        transaction.set(bookingRef, firestoreDoc);
        return booking;
      });
    } catch (e) {
      _logError('bookRide($rideId)', e);
      rethrow;
    }

    if (driverId.isNotEmpty && driverId != passengerId) {
      final isInstantConfirmed =
          createdBooking.status == BookingStatus.confirmed;
      await FirebaseNotificationWriter.send(
        firestore: _firestore,
        auth: _injectedAuth,
        recipientId: driverId,
        senderId: passengerId,
        senderName: passengerName,
        type: 'ride_booking_request',
        category: 'rides',
        title: isInstantConfirmed
            ? 'حجز فوري مؤكد لمقعد ($routeAr)'
            : 'طلب حجز مقعد بانتظار موافقتك ($routeAr)',
        titleAr: isInstantConfirmed
            ? 'حجز فوري مؤكد لمقعد ($routeAr)'
            : 'طلب حجز مقعد بانتظار موافقتك ($routeAr)',
        titleEn: isInstantConfirmed
            ? 'Instant seat booking confirmed ($routeEn)'
            : 'New seat request awaiting your approval ($routeEn)',
        body: isInstantConfirmed
            ? 'حجز $passengerName ${createdBooking.seats} مقعد (${createdBooking.totalPrice} ر.س) بالحجز الفوري وتم التأكيد تلقائياً'
            : 'طلب $passengerName حجز ${createdBooking.seats} مقعد (${createdBooking.totalPrice} ر.س) — افتح الطلبات الواردة للقبول أو الرفض',
        bodyAr: isInstantConfirmed
            ? 'حجز $passengerName ${createdBooking.seats} مقعد (${createdBooking.totalPrice} ر.س) بالحجز الفوري وتم التأكيد تلقائياً'
            : 'طلب $passengerName حجز ${createdBooking.seats} مقعد (${createdBooking.totalPrice} ر.س) — افتح الطلبات الواردة للقبول أو الرفض',
        bodyEn: isInstantConfirmed
            ? '$passengerName booked ${createdBooking.seats} seat(s) (${createdBooking.totalPrice} SAR) with instant booking — automatically confirmed.'
            : '$passengerName requested ${createdBooking.seats} seat(s) (${createdBooking.totalPrice} SAR) — open incoming requests to accept or decline.',
        rideId: rideId,
        bookingId: createdBooking.id,
        targetRoute: '/driver/requests',
      );
    }

    return createdBooking;
  }

  @override
  Future<List<BookingModel>> getBookingsForMyRides(String driverId) async {
    _lastError = null;
    final cleanDriverId = driverId.trim();
    if (cleanDriverId.isEmpty) return const [];

    try {
      final snap = await _firestore
          .collection(FirestoreCollections.bookings)
          .where('driverId', isEqualTo: cleanDriverId)
          .orderBy('createdAt', descending: true)
          .limit(50)
          .get();
      return snap.docs
          .map(
            (doc) => BookingModel.fromJson(
              normalizeFirestoreDocument(doc.data(), fallbackId: doc.id),
            ),
          )
          .toList();
    } on FirebaseException catch (e) {
      if (e.code == 'failed-precondition') {
        try {
          final snap = await _firestore
              .collection(FirestoreCollections.bookings)
              .where('driverId', isEqualTo: cleanDriverId)
              .limit(50)
              .get();
          final list = snap.docs
              .map(
                (doc) => BookingModel.fromJson(
                  normalizeFirestoreDocument(doc.data(), fallbackId: doc.id),
                ),
              )
              .toList()
            ..sort((a, b) => b.createdAt.compareTo(a.createdAt));
          return list;
        } catch (fallbackErr) {
          _logError('getBookingsForMyRides.fallback($cleanDriverId)', fallbackErr);
          return const [];
        }
      }
      _logError('getBookingsForMyRides($cleanDriverId)', e);
      return const [];
    } catch (e) {
      _logError('getBookingsForMyRides($cleanDriverId)', e);
      return const [];
    }
  }

  @override
  Stream<List<BookingModel>> streamBookingsForDriver(String driverId) {
    final cleanDriverId = driverId.trim();
    if (cleanDriverId.isEmpty || !_hasFirestoreRuntime) {
      return Stream<List<BookingModel>>.value(const []);
    }

    return Stream<List<BookingModel>>.multi((subscriber) {
      StreamSubscription<QuerySnapshot<Map<String, dynamic>>>? primarySub;
      StreamSubscription<QuerySnapshot<Map<String, dynamic>>>? fallbackSub;

      void emit(QuerySnapshot<Map<String, dynamic>> snap) {
        final list = snap.docs
            .map(
              (doc) => BookingModel.fromJson(
                normalizeFirestoreDocument(doc.data(), fallbackId: doc.id),
              ),
            )
            .toList()
          ..sort((a, b) => b.createdAt.compareTo(a.createdAt));
        if (!subscriber.isClosed) {
          subscriber.add(List<BookingModel>.unmodifiable(list));
        }
      }

      void startUnorderedFallback() {
        if (fallbackSub != null) return;
        fallbackSub = _firestore
            .collection(FirestoreCollections.bookings)
            .where('driverId', isEqualTo: cleanDriverId)
            .limit(50)
            .snapshots()
            .listen(
              emit,
              onError: (Object err, StackTrace st) {
                _logError('streamBookingsForDriver.fallback($cleanDriverId)', err);
                if (!subscriber.isClosed) subscriber.addError(err, st);
              },
            );
      }

      try {
        primarySub = _firestore
            .collection(FirestoreCollections.bookings)
            .where('driverId', isEqualTo: cleanDriverId)
            .orderBy('createdAt', descending: true)
            .limit(50)
            .snapshots()
            .listen(
              emit,
              onError: (Object err, StackTrace st) {
                if (err is FirebaseException &&
                    err.code == 'failed-precondition') {
                  unawaited(primarySub?.cancel());
                  startUnorderedFallback();
                  return;
                }
                _logError('streamBookingsForDriver($cleanDriverId)', err);
                if (!subscriber.isClosed) subscriber.addError(err, st);
              },
            );
      } catch (err, st) {
        if (err is FirebaseException && err.code == 'failed-precondition') {
          startUnorderedFallback();
        } else if (!subscriber.isClosed) {
          subscriber.addError(err, st);
        }
      }

      subscriber.onCancel = () async {
        await primarySub?.cancel();
        await fallbackSub?.cancel();
      };
    });
  }

  @override
  Stream<List<BookingModel>> streamDriverBookings(String driverId) =>
      streamBookingsForDriver(driverId);

  @override
  Stream<List<BookingModel>> streamPassengerBookings(String passengerId) {
    final cleanUid = passengerId.trim();
    if (cleanUid.isEmpty || !_hasFirestoreRuntime) {
      return Stream<List<BookingModel>>.value(const []);
    }

    return Stream<List<BookingModel>>.multi((subscriber) {
      StreamSubscription<QuerySnapshot<Map<String, dynamic>>>? primarySub;
      StreamSubscription<QuerySnapshot<Map<String, dynamic>>>? fallbackSub;

      void emit(QuerySnapshot<Map<String, dynamic>> snap) {
        final list = snap.docs
            .map(
              (doc) => BookingModel.fromJson(
                normalizeFirestoreDocument(doc.data(), fallbackId: doc.id),
              ),
            )
            .toList()
          ..sort((a, b) => b.createdAt.compareTo(a.createdAt));
        if (!subscriber.isClosed) {
          subscriber.add(List<BookingModel>.unmodifiable(list));
        }
      }

      void startUnorderedFallback() {
        if (fallbackSub != null) return;
        fallbackSub = _firestore
            .collection(FirestoreCollections.bookings)
            .where('passengerId', isEqualTo: cleanUid)
            .limit(50)
            .snapshots()
            .listen(
              emit,
              onError: (Object err, StackTrace st) {
                _logError('streamPassengerBookings.fallback($cleanUid)', err);
                if (!subscriber.isClosed) subscriber.addError(err, st);
              },
            );
      }

      try {
        primarySub = _firestore
            .collection(FirestoreCollections.bookings)
            .where('passengerId', isEqualTo: cleanUid)
            .orderBy('createdAt', descending: true)
            .limit(50)
            .snapshots()
            .listen(
              emit,
              onError: (Object err, StackTrace st) {
                if (err is FirebaseException &&
                    err.code == 'failed-precondition') {
                  unawaited(primarySub?.cancel());
                  startUnorderedFallback();
                  return;
                }
                _logError('streamPassengerBookings($cleanUid)', err);
                if (!subscriber.isClosed) subscriber.addError(err, st);
              },
            );
      } catch (err, st) {
        if (err is FirebaseException && err.code == 'failed-precondition') {
          startUnorderedFallback();
        } else if (!subscriber.isClosed) {
          subscriber.addError(err, st);
        }
      }

      subscriber.onCancel = () async {
        await primarySub?.cancel();
        await fallbackSub?.cancel();
      };
    });
  }

  @override
  Stream<List<RideModel>> streamPublicRides() {
    if (!_hasFirestoreRuntime) {
      return Stream<List<RideModel>>.value(const []);
    }

    return Stream<List<RideModel>>.multi((subscriber) {
      StreamSubscription<QuerySnapshot<Map<String, dynamic>>>? primarySub;
      StreamSubscription<QuerySnapshot<Map<String, dynamic>>>? fallbackSub;

      void emit(QuerySnapshot<Map<String, dynamic>> snap) {
        final list = snap.docs
            .map(
              (doc) => RideModel.fromJson(
                normalizeFirestoreDocument(doc.data(), fallbackId: doc.id),
              ),
            )
            .toList();
        if (!subscriber.isClosed) {
          subscriber.add(List<RideModel>.unmodifiable(list));
        }
      }

      void startUnorderedFallback() {
        if (fallbackSub != null) return;
        fallbackSub = _firestore
            .collection(FirestoreCollections.rides)
            .limit(60)
            .snapshots()
            .listen(
              emit,
              onError: (Object err, StackTrace st) {
                _logError('streamPublicRides.fallback', err);
                if (!subscriber.isClosed) subscriber.addError(err, st);
              },
            );
      }

      try {
        primarySub = _firestore
            .collection(FirestoreCollections.rides)
            .orderBy('createdAt', descending: true)
            .limit(60)
            .snapshots()
            .listen(
              emit,
              onError: (Object err, StackTrace st) {
                if (err is FirebaseException &&
                    err.code == 'failed-precondition') {
                  unawaited(primarySub?.cancel());
                  startUnorderedFallback();
                  return;
                }
                _logError('streamPublicRides', err);
                if (!subscriber.isClosed) subscriber.addError(err, st);
              },
            );
      } catch (err, st) {
        if (err is FirebaseException && err.code == 'failed-precondition') {
          startUnorderedFallback();
        } else if (!subscriber.isClosed) {
          subscriber.addError(err, st);
        }
      }

      subscriber.onCancel = () async {
        await primarySub?.cancel();
        await fallbackSub?.cancel();
      };
    });
  }

  @override
  Stream<List<RideModel>> streamMyDriverRides(String driverId) {
    final cleanDriverId = driverId.trim();
    if (cleanDriverId.isEmpty || !_hasFirestoreRuntime) {
      return Stream<List<RideModel>>.value(const []);
    }

    return Stream<List<RideModel>>.multi((subscriber) {
      StreamSubscription<QuerySnapshot<Map<String, dynamic>>>? primarySub;
      StreamSubscription<QuerySnapshot<Map<String, dynamic>>>? fallbackSub;

      void emit(QuerySnapshot<Map<String, dynamic>> snap) {
        final list = snap.docs
            .map(
              (doc) => RideModel.fromJson(
                normalizeFirestoreDocument(doc.data(), fallbackId: doc.id),
              ),
            )
            .toList();
        if (!subscriber.isClosed) {
          subscriber.add(List<RideModel>.unmodifiable(list));
        }
      }

      void startUnorderedFallback() {
        if (fallbackSub != null) return;
        fallbackSub = _firestore
            .collection(FirestoreCollections.rides)
            .where('driverId', isEqualTo: cleanDriverId)
            .limit(40)
            .snapshots()
            .listen(
              emit,
              onError: (Object err, StackTrace st) {
                _logError('streamMyDriverRides.fallback($cleanDriverId)', err);
                if (!subscriber.isClosed) subscriber.addError(err, st);
              },
            );
      }

      try {
        primarySub = _firestore
            .collection(FirestoreCollections.rides)
            .where('driverId', isEqualTo: cleanDriverId)
            .orderBy('createdAt', descending: true)
            .limit(40)
            .snapshots()
            .listen(
              emit,
              onError: (Object err, StackTrace st) {
                if (err is FirebaseException &&
                    err.code == 'failed-precondition') {
                  unawaited(primarySub?.cancel());
                  startUnorderedFallback();
                  return;
                }
                _logError('streamMyDriverRides($cleanDriverId)', err);
                if (!subscriber.isClosed) subscriber.addError(err, st);
              },
            );
      } catch (err, st) {
        if (err is FirebaseException && err.code == 'failed-precondition') {
          startUnorderedFallback();
        } else if (!subscriber.isClosed) {
          subscriber.addError(err, st);
        }
      }

      subscriber.onCancel = () async {
        await primarySub?.cancel();
        await fallbackSub?.cancel();
      };
    });
  }

  @override
  Future<bool> respondToBooking({
    required String bookingId,
    required String status,
    String? passengerId,
    String? rideTitle,
    String? reason,
  }) async {
    _lastError = null;
    final cleanBookingId = bookingId.trim();
    if (cleanBookingId.isEmpty) return false;

    final normalizedStatus = status.trim() == 'rejected'
        ? BookingStatus.cancelled.name
        : status.trim();
    if (!const {'confirmed', 'active', 'completed', 'cancelled'}
        .contains(normalizedStatus)) {
      _lastError = 'Invalid booking status: $status';
      return false;
    }

    final bookingRef = _firestore
        .collection(FirestoreCollections.bookings)
        .doc(cleanBookingId);

    String resolvedPassengerId = passengerId?.trim() ?? '';
    String rideId = '';
    int seats = 0;
    String prevStatus = '';

    try {
      final snap = await bookingRef.get();
      if (!snap.exists || snap.data() == null) {
        _lastError = 'Booking not found';
        return false;
      }
      final data = snap.data()!;
      if (resolvedPassengerId.isEmpty) {
        resolvedPassengerId = data['passengerId']?.toString().trim() ?? '';
      }
      rideId = data['rideId']?.toString().trim() ?? '';
      seats = (data['seats'] as num?)?.toInt() ?? 1;
      prevStatus = data['status']?.toString() ?? '';

      // Idempotent guard: instant bookings are already `confirmed` (or `active`),
      // and Firestore rules intentionally allow only `pending -> confirmed`
      // transitions. Avoid issuing a redundant no-op update that fails rules.
      if (prevStatus == normalizedStatus ||
          (normalizedStatus == BookingStatus.confirmed.name &&
              prevStatus == BookingStatus.active.name)) {
        return true;
      }

      final patch = <String, dynamic>{
        'status': normalizedStatus,
        'updatedAt': FieldValue.serverTimestamp(),
        if (reason != null && reason.trim().isNotEmpty)
          'cancellationReason': reason.trim().length > 500
              ? reason.trim().substring(0, 500)
              : reason.trim(),
      };
      await bookingRef.update(patch);

      if (normalizedStatus == BookingStatus.cancelled.name &&
          prevStatus != BookingStatus.cancelled.name &&
          rideId.isNotEmpty &&
          seats > 0) {
        await _restoreRideSeats(rideId, seats);
      }
    } catch (e) {
      _logError('respondToBooking($cleanBookingId -> $normalizedStatus)', e);
      return false;
    }

    if (resolvedPassengerId.isNotEmpty) {
      final user = _currentUser;
      final isConfirmed = normalizedStatus == BookingStatus.confirmed.name;
      final label = (rideTitle != null && rideTitle.trim().isNotEmpty)
          ? rideTitle.trim()
          : rideId;
      final reasonSuffix = (reason != null && reason.trim().isNotEmpty)
          ? ' (${reason.trim()})'
          : '';
      await FirebaseNotificationWriter.send(
        firestore: _firestore,
        auth: _injectedAuth,
        recipientId: resolvedPassengerId,
        senderId: user?.uid,
        senderName: user?.displayName,
        type: isConfirmed ? 'ride_booking_confirmed' : 'ride_booking_cancelled',
        category: 'rides',
        title: isConfirmed
            ? 'تم تأكيد حجزك ($label)'
            : 'تحديث على حجزك ($label)',
        titleAr: isConfirmed
            ? 'تم تأكيد حجزك ($label)'
            : 'تم إلغاء/رفض حجزك ($label)',
        titleEn: isConfirmed
            ? 'Your booking is confirmed ($label)'
            : 'Your booking was declined/cancelled ($label)',
        body: isConfirmed
            ? 'وافق الكابتن على حجزك. استعد لموعد الرحلة.'
            : 'تم إلغاء الحجز من قبل الكابتن$reasonSuffix.',
        bodyAr: isConfirmed
            ? 'وافق الكابتن على حجزك. استعد لموعد الرحلة.'
            : 'تم إلغاء الحجز من قبل الكابتن$reasonSuffix.',
        bodyEn: isConfirmed
            ? 'The driver confirmed your seat booking.'
            : 'The booking was declined/cancelled by the driver$reasonSuffix.',
        rideId: rideId.isNotEmpty ? rideId : null,
        bookingId: cleanBookingId,
        targetRoute: isConfirmed
            ? '/trips/active'
            : '/booking/result/$cleanBookingId',
      );
    }

    return true;
  }

  Future<void> _restoreRideSeats(String rideId, int seatsToRestore) async {
    try {
      final rideRef =
          _firestore.collection(FirestoreCollections.rides).doc(rideId);
      await _firestore.runTransaction((tx) async {
        final rideSnap = await tx.get(rideRef);
        if (!rideSnap.exists || rideSnap.data() == null) return;
        final currentSeats =
            (rideSnap.data()!['remainingSeats'] as num?)?.toInt() ?? 0;
        final rawTotal = (rideSnap.data()!['totalSeats'] as num?)?.toInt();
        final totalSeats = (rawTotal != null && rawTotal >= 1)
            ? rawTotal.clamp(1, 10)
            : 10;
        final restored =
            (currentSeats + seatsToRestore).clamp(0, totalSeats).toInt();
        tx.update(rideRef, {
          'remainingSeats': restored,
          'updatedAt': FieldValue.serverTimestamp(),
        });
      });
    } catch (e) {
      if (kDebugMode) {
        debugPrint(
          '[FirebaseRidesRepository] _restoreRideSeats($rideId, +$seatsToRestore) failed: $e',
        );
      }
    }
  }

  /// Updates only mutable status fields on `rides/{rideId}` without touching immutable `createdAt`.
  Future<bool> updateRideStatus(String rideId, String status) async {
    _lastError = null;
    if (!const {'active', 'in_transit', 'completed', 'cancelled'}
        .contains(status)) {
      return false;
    }
    try {
      await _firestore
          .collection(FirestoreCollections.rides)
          .doc(rideId)
          .update({
        'status': status,
        'updatedAt': FieldValue.serverTimestamp(),
      });
      return true;
    } catch (e) {
      _logError('updateRideStatus($rideId -> $status)', e);
      return false;
    }
  }

  Future<List<QueryDocumentSnapshot<Map<String, dynamic>>>>
      _queryBookingsForRide(
    String rideId, {
    String? driverId,
  }) async {
    final cleanDriver = driverId?.trim() ?? '';
    try {
      Query<Map<String, dynamic>> query = _firestore
          .collection(FirestoreCollections.bookings)
          .where('rideId', isEqualTo: rideId);
      if (cleanDriver.isNotEmpty) {
        query = query.where('driverId', isEqualTo: cleanDriver);
      }
      final snap = await query.get();
      return snap.docs;
    } on FirebaseException catch (e) {
      if ((e.code == 'failed-precondition' || e.code == 'permission-denied') &&
          cleanDriver.isNotEmpty) {
        final fallback = await _firestore
            .collection(FirestoreCollections.bookings)
            .where('driverId', isEqualTo: cleanDriver)
            .get();
        return fallback.docs
            .where((d) => d.data()['rideId']?.toString() == rideId)
            .toList();
      }
      rethrow;
    }
  }

  @override
  Future<bool> startRide(String rideId) async {
    _lastError = null;
    final cleanRideId = rideId.trim();
    if (cleanRideId.isEmpty) return false;

    final ok = await updateRideStatus(cleanRideId, 'in_transit');
    if (!ok) return false;

    // A departed ride must vanish from public Board listings immediately.
    await _closeLinkedBoardAds(cleanRideId, newStatus: 'completed');

    final user = _currentUser;
    String routeAr = cleanRideId;
    String routeEn = cleanRideId;
    try {
      final rideSnap = await _firestore
          .collection(FirestoreCollections.rides)
          .doc(cleanRideId)
          .get();
      final rData = rideSnap.data();
      if (rData != null) {
        final from = rData['fromCity']?.toString().trim() ?? '';
        final to = rData['toCity']?.toString().trim() ?? '';
        if (from.isNotEmpty && to.isNotEmpty) {
          routeAr = '$from ← $to';
          routeEn = '$from -> $to';
        }
      }
    } catch (_) {}

    try {
      final bookingDocs = await _queryBookingsForRide(
        cleanRideId,
        driverId: user?.uid,
      );
      for (final doc in bookingDocs) {
        final data = doc.data();
        final currentStatus = data['status']?.toString() ?? '';
        final passengerId = data['passengerId']?.toString().trim() ?? '';
        final seats = (data['seats'] as num?)?.toInt() ?? 1;

        if (currentStatus == BookingStatus.confirmed.name) {
          try {
            await doc.reference.update({
              'status': BookingStatus.active.name,
              'updatedAt': FieldValue.serverTimestamp(),
            });
          } catch (e) {
            if (kDebugMode) {
              debugPrint(
                '[FirebaseRidesRepository] startRide activate booking (${doc.id}) warning: $e',
              );
            }
          }
          if (passengerId.isNotEmpty) {
            await FirebaseNotificationWriter.send(
              firestore: _firestore,
              auth: _injectedAuth,
              recipientId: passengerId,
              senderId: user?.uid,
              senderName: user?.displayName,
              type: 'ride_started',
              category: 'rides',
              title: 'انطلقت رحلتك الآن!',
              titleAr: 'انطلقت رحلتك الآن!',
              titleEn: 'Your ride has started!',
              body: 'بدأ الكابتن رحلة ($routeAr). نتمنى لك مشواراً آمناً!',
              bodyAr: 'بدأ الكابتن رحلة ($routeAr). نتمنى لك مشواراً آمناً!',
              bodyEn: 'Your driver has started the ride ($routeEn). Have a safe trip!',
              rideId: cleanRideId,
              bookingId: doc.id,
              targetRoute: '/trips/active',
            );
          }
        } else if (currentStatus == BookingStatus.pending.name) {
          try {
            await doc.reference.update({
              'status': BookingStatus.cancelled.name,
              'cancellationReason': 'ride_departed',
              'updatedAt': FieldValue.serverTimestamp(),
            });
            if (seats > 0) {
              await _restoreRideSeats(cleanRideId, seats);
            }
          } catch (e) {
            if (kDebugMode) {
              debugPrint(
                '[FirebaseRidesRepository] startRide auto-cancel pending (${doc.id}) warning: $e',
              );
            }
          }
          if (passengerId.isNotEmpty) {
            await FirebaseNotificationWriter.send(
              firestore: _firestore,
              auth: _injectedAuth,
              recipientId: passengerId,
              senderId: user?.uid,
              senderName: user?.displayName,
              type: 'ride_booking_cancelled',
              category: 'rides',
              title: 'انطلقت الرحلة قبل تأكيد الحجز',
              titleAr: 'انطلقت الرحلة قبل تأكيد الحجز',
              titleEn: 'Ride departed before booking confirmation',
              body: 'تم إلغاء طلب حجزك المعلق على ($routeAr) تلقائياً لانطلاق الرحلة.',
              bodyAr: 'تم إلغاء طلب حجزك المعلق على ($routeAr) تلقائياً لانطلاق الرحلة.',
              bodyEn: 'Your pending booking on ($routeEn) was auto-cancelled because the ride departed.',
              rideId: cleanRideId,
              bookingId: doc.id,
              targetRoute: '/booking/result/${doc.id}',
            );
          }
        }
      }
    } catch (e) {
      if (kDebugMode) {
        debugPrint(
          '[FirebaseRidesRepository] startRide($cleanRideId) booking sync warning: $e',
        );
      }
    }
    return true;
  }

  @override
  Future<bool> completeRide(String rideId) async {
    final cleanRideId = rideId.trim();
    if (cleanRideId.isEmpty) return false;
    final ok = await updateRideStatus(cleanRideId, 'completed');
    if (!ok) return false;

    await _notifyRidePassengersAndSyncBookings(
      rideId: cleanRideId,
      targetBookingStatus: BookingStatus.completed.name,
      notificationType: 'ride_completed',
      titleAr: 'اكتملت الرحلة بنجاح',
      titleEn: 'Ride completed',
      bodyAr: 'الحمد لله على السلامة! اكتملت رحلتك، شاركنا تقييمك للكابتن الآن.',
      bodyEn: 'Your ride is complete! Please rate your driver experience now.',
      eligibleStatuses: const {'confirmed', 'active'},
      targetRoute: '/trips/rate',
    );

    // Lingering never-confirmed requests must not stay `pending` forever.
    await _notifyRidePassengersAndSyncBookings(
      rideId: cleanRideId,
      targetBookingStatus: BookingStatus.cancelled.name,
      notificationType: 'ride_booking_cancelled',
      titleAr: 'انتهت الرحلة قبل تأكيد حجزك',
      titleEn: 'Ride ended before your booking was confirmed',
      bodyAr: 'تم إلغاء طلب حجزك المعلق تلقائياً لانتهاء الرحلة.',
      bodyEn:
          'Your pending booking request was auto-cancelled because the ride ended.',
      cancellationReason: 'ride_completed',
      eligibleStatuses: const {'pending'},
      targetRoute: '/trips/history',
    );

    await _closeLinkedBoardAds(
      cleanRideId,
      newStatus: 'completed',
      closeMatched: true,
    );
    await _declineLinkedRequestedParcels(
      cleanRideId,
      reason: 'ride_completed',
    );
    return true;
  }

  @override
  Future<bool> cancelRide(String rideId, {String? reason}) async {
    final cleanRideId = rideId.trim();
    if (cleanRideId.isEmpty) return false;
    final ok = await updateRideStatus(cleanRideId, 'cancelled');
    if (!ok) return false;

    final reasonSuffix = (reason != null && reason.trim().isNotEmpty)
        ? ' (${reason.trim()})'
        : '';
    await _notifyRidePassengersAndSyncBookings(
      rideId: cleanRideId,
      targetBookingStatus: BookingStatus.cancelled.name,
      notificationType: 'ride_cancelled',
      titleAr: 'تم إلغاء الرحلة',
      titleEn: 'Ride cancelled',
      bodyAr: 'قام الكابتن بإلغاء الرحلة$reasonSuffix.',
      bodyEn: 'The driver cancelled the ride$reasonSuffix.',
      cancellationReason: reason,
    );
    await _closeLinkedBoardAds(
      cleanRideId,
      newStatus: 'cancelled',
      closeMatched: true,
    );
    await _declineLinkedRequestedParcels(
      cleanRideId,
      reason: (reason != null && reason.trim().isNotEmpty)
          ? reason.trim()
          : 'ride_cancelled',
    );
    return true;
  }

  /// Best-effort: declines any still-pending `requested` parcels attached to
  /// this ride (`rideId == rideId && driverId == uid`) so they never remain
  /// stuck in `نشاطي -> نشط` after the ride is cancelled or completed.
  Future<void> _declineLinkedRequestedParcels(
    String rideId, {
    required String reason,
  }) async {
    final uid = _currentUser?.uid.trim() ?? '';
    if (uid.isEmpty || rideId.isEmpty) return;
    final boundedReason =
        reason.length > 500 ? reason.substring(0, 500) : reason;
    try {
      List<QueryDocumentSnapshot<Map<String, dynamic>>> docs;
      try {
        final snap = await _firestore
            .collection(FirestoreCollections.parcels)
            .where('rideId', isEqualTo: rideId)
            .where('driverId', isEqualTo: uid)
            .where('status', isEqualTo: 'requested')
            .get();
        docs = snap.docs;
      } catch (_) {
        final fallback = await _firestore
            .collection(FirestoreCollections.parcels)
            .where('driverId', isEqualTo: uid)
            .get();
        docs = fallback.docs.where((d) {
          final data = d.data();
          final st = data['status']?.toString().trim() ?? '';
          return data['rideId']?.toString().trim() == rideId &&
              (st == 'requested' || st == 'pending');
        }).toList();
      }
      for (final doc in docs) {
        final data = doc.data();
        final senderId = data['senderId']?.toString().trim() ?? '';
        if (senderId == uid) continue;
        try {
          await doc.reference.update({
            'status': 'cancelled',
            'declinedByCarrier': true,
            'declineReason': boundedReason,
            'updatedAt': FieldValue.serverTimestamp(),
          });
          final trackingToken = data['trackingToken']?.toString().trim() ?? '';
          if (trackingToken.isNotEmpty) {
            try {
              await _firestore
                  .collection('parcel_tracking_public')
                  .doc(trackingToken)
                  .update({
                'status': 'cancelled',
                'isCancelled': true,
                'etaMinutes': 0,
                'updatedAt': FieldValue.serverTimestamp(),
              });
            } catch (e) {
              if (kDebugMode) {
                debugPrint(
                  '[FirebaseRidesRepository] sync public tracking ($trackingToken) skipped: $e',
                );
              }
            }
          }
          if (senderId.isNotEmpty) {
            final route = data['route']?.toString().trim() ?? doc.id;
            await FirebaseNotificationWriter.send(
              firestore: _firestore,
              auth: _injectedAuth,
              recipientId: senderId,
              senderId: uid,
              senderName: _currentUser?.displayName,
              type: 'parcel_declined',
              category: 'parcels',
              title: 'تم إغلاق طلب الطرد المرتبط بالرحلة ($route)',
              titleAr: 'تم إغلاق طلب الطرد المرتبط بالرحلة ($route)',
              titleEn: 'Ride-linked parcel request closed ($route)',
              body: reason == 'ride_completed'
                  ? 'انتهت الرحلة المرتبطة قبل قبول الطرد؛ يمكنك اختيار مسافر آخر.'
                  : 'تم إلغاء الرحلة المرتبطة بطلب الطرد؛ يمكنك اختيار مسافر آخر.',
              bodyAr: reason == 'ride_completed'
                  ? 'انتهت الرحلة المرتبطة قبل قبول الطرد؛ يمكنك اختيار مسافر آخر.'
                  : 'تم إلغاء الرحلة المرتبطة بطلب الطرد؛ يمكنك اختيار مسافر آخر.',
              bodyEn: reason == 'ride_completed'
                  ? 'The linked ride ended before your parcel was accepted. You may pick another traveler.'
                  : 'The linked ride was cancelled. You may pick another traveler.',
              parcelId: doc.id,
              targetRoute: '/parcels/${doc.id}',
            );
          }
        } catch (e) {
          if (kDebugMode) {
            debugPrint(
              '[FirebaseRidesRepository] decline linked parcel (${doc.id}) skipped: $e',
            );
          }
        }
      }
    } catch (e) {
      if (kDebugMode) {
        debugPrint(
          '[FirebaseRidesRepository] _declineLinkedRequestedParcels($rideId) skipped: $e',
        );
      }
    }
  }

  /// Best-effort: closes the current driver's mirrored `board_ads` documents
  /// (`linkedRideId == rideId`) so Board listings never outlive their ride.
  /// `active`/`offerSent` ads are always closed; `matched` ads only when
  /// [closeMatched] is true (ride finished or cancelled).
  Future<void> _closeLinkedBoardAds(
    String rideId, {
    required String newStatus,
    bool closeMatched = false,
  }) async {
    final uid = _currentUser?.uid.trim() ?? '';
    if (uid.isEmpty || rideId.isEmpty) return;
    try {
      final snap = await _firestore
          .collection(FirestoreCollections.boardAds)
          .where('authorId', isEqualTo: uid)
          .where('linkedRideId', isEqualTo: rideId)
          .get();
      for (final doc in snap.docs) {
        final status = doc.data()['status']?.toString() ?? '';
        final closable = status == 'active' ||
            status == 'offerSent' ||
            (closeMatched && status == 'matched');
        if (!closable) continue;
        try {
          await doc.reference.update({
            'status': newStatus,
            'updatedAt': FieldValue.serverTimestamp(),
          });
        } catch (e) {
          if (kDebugMode) {
            debugPrint(
              '[FirebaseRidesRepository] close linked board ad (${doc.id}) skipped: $e',
            );
          }
        }
      }
    } catch (e) {
      if (kDebugMode) {
        debugPrint(
          '[FirebaseRidesRepository] _closeLinkedBoardAds($rideId) skipped: $e',
        );
      }
    }
  }

  Future<void> _notifyRidePassengersAndSyncBookings({
    required String rideId,
    required String targetBookingStatus,
    required String notificationType,
    required String titleAr,
    required String titleEn,
    required String bodyAr,
    required String bodyEn,
    String? cancellationReason,
    Set<String>? eligibleStatuses,
    String targetRoute = '/trips/active',
  }) async {
    final user = _currentUser;

    try {
      final bookingDocs = await _queryBookingsForRide(
        rideId,
        driverId: user?.uid,
      );
      for (final doc in bookingDocs) {
        final data = doc.data();
        final currentStatus = data['status']?.toString() ?? '';
        if (eligibleStatuses != null) {
          if (!eligibleStatuses.contains(currentStatus)) continue;
        } else if (currentStatus == BookingStatus.cancelled.name ||
            currentStatus == BookingStatus.completed.name) {
          continue;
        }
        try {
          await doc.reference.update({
            'status': targetBookingStatus,
            'updatedAt': FieldValue.serverTimestamp(),
            if (cancellationReason != null &&
                cancellationReason.trim().isNotEmpty)
              'cancellationReason': cancellationReason.trim(),
          });
        } catch (e) {
          if (kDebugMode) {
            debugPrint(
              '[FirebaseRidesRepository] Booking sync update (${doc.id}) skipped: $e',
            );
          }
        }
        final passengerId = data['passengerId']?.toString().trim() ?? '';
        if (passengerId.isNotEmpty) {
          await FirebaseNotificationWriter.send(
            firestore: _firestore,
            auth: _injectedAuth,
            recipientId: passengerId,
            senderId: user?.uid,
            senderName: user?.displayName,
            type: notificationType,
            category: 'rides',
            title: titleAr,
            titleAr: titleAr,
            titleEn: titleEn,
            body: bodyAr,
            bodyAr: bodyAr,
            bodyEn: bodyEn,
            rideId: rideId,
            bookingId: doc.id,
            targetRoute: targetRoute,
          );
        }
      }
    } catch (e) {
      if (kDebugMode) {
        debugPrint(
          '[FirebaseRidesRepository] Notify passengers for ride $rideId failed: $e',
        );
      }
    }
  }

  /// Persists rescheduled departure date/time (and optional `departureAt`) on
  /// `rides/{rideId}` and notifies all `pending|confirmed|active` passengers.
  @override
  Future<bool> rescheduleRide({
    required String rideId,
    required String newDate,
    required String newTime,
    DateTime? departureAt,
  }) async {
    _lastError = null;
    final cleanRideId = rideId.trim();
    if (cleanRideId.isEmpty) return false;
    final cleanDate = newDate.trim();
    final cleanTime = newTime.trim();
    try {
      await _firestore
          .collection(FirestoreCollections.rides)
          .doc(cleanRideId)
          .update({
        'departureDate': cleanDate,
        'departureTime': cleanTime,
        if (departureAt != null)
          'departureAt': departureAt.toUtc().toIso8601String(),
        'updatedAt': FieldValue.serverTimestamp(),
      });
    } catch (e) {
      _logError('rescheduleRide($cleanRideId)', e);
      return false;
    }

    final user = _currentUser;
    try {
      final bookingDocs = await _queryBookingsForRide(
        cleanRideId,
        driverId: user?.uid,
      );
      for (final doc in bookingDocs) {
        final data = doc.data();
        final currentStatus = data['status']?.toString() ?? '';
        if (!const {'pending', 'confirmed', 'active'}
            .contains(currentStatus)) {
          continue;
        }
        final passengerId = data['passengerId']?.toString().trim() ?? '';
        if (passengerId.isNotEmpty) {
          await FirebaseNotificationWriter.send(
            firestore: _firestore,
            auth: _injectedAuth,
            recipientId: passengerId,
            senderId: user?.uid,
            senderName: user?.displayName,
            type: 'ride_rescheduled',
            category: 'rides',
            title: 'تغيير موعد الرحلة',
            titleAr: 'تغيير موعد الرحلة',
            titleEn: 'Ride rescheduled',
            body: 'تم تحديث موعد الرحلة إلى $cleanDate الساعة $cleanTime.',
            bodyAr: 'تم تحديث موعد الرحلة إلى $cleanDate الساعة $cleanTime.',
            bodyEn: 'Your ride departure has been rescheduled to $cleanDate at $cleanTime.',
            rideId: cleanRideId,
            bookingId: doc.id,
            targetRoute: '/trips/active',
          );
        }
      }
    } catch (e) {
      if (kDebugMode) {
        debugPrint(
          '[FirebaseRidesRepository] rescheduleRide($cleanRideId) passenger notifications warning: $e',
        );
      }
    }
    return true;
  }

  /// Updates mutable `driverRating` & `status` on `rides/{rideId}` without overwriting `createdAt`.
  Future<bool> updateRideRating({
    required String rideId,
    required double driverRating,
    String? status,
  }) async {
    _lastError = null;
    try {
      final patch = <String, dynamic>{
        'driverRating': driverRating.clamp(0.0, 5.0),
        if (status != null &&
            const {'active', 'completed', 'cancelled'}.contains(status))
          'status': status,
        'updatedAt': FieldValue.serverTimestamp(),
      };
      await _firestore
          .collection(FirestoreCollections.rides)
          .doc(rideId)
          .update(patch);
      return true;
    } catch (e) {
      _logError('updateRideRating($rideId)', e);
      return false;
    }
  }

  @override
  Future<List<RideModel>> getMyBookedRides() async {
    _lastError = null;
    try {
      final user = _currentUser;
      if (user == null || user.uid.isEmpty) {
        return const [];
      }
      final bookingsSnap = await _firestore
          .collection(FirestoreCollections.bookings)
          .where('passengerId', isEqualTo: user.uid)
          .limit(30)
          .get();
      final rideIds = bookingsSnap.docs
          .map((d) => d.data()['rideId']?.toString() ?? '')
          .where((id) => id.isNotEmpty)
          .toSet();
      final results = <RideModel>[];
      for (final id in rideIds) {
        final ride = await getRideDetails(id);
        if (ride != null) results.add(ride);
      }
      return results;
    } catch (e) {
      _logError('getMyBookedRides', e);
      return const [];
    }
  }

  @override
  Future<List<RideModel>> getMyDriverRides() async {
    _lastError = null;
    try {
      final user = _currentUser;
      if (user == null || user.uid.isEmpty) {
        return const [];
      }
      final snapshot = await _firestore
          .collection(FirestoreCollections.rides)
          .where('driverId', isEqualTo: user.uid)
          .limit(30)
          .get();
      return snapshot.docs
          .map(
            (doc) => RideModel.fromJson(
              normalizeFirestoreDocument(doc.data(), fallbackId: doc.id),
            ),
          )
          .toList();
    } catch (e) {
      _logError('getMyDriverRides', e);
      return const [];
    }
  }

  @override
  Future<bool> cancelBooking(String bookingId, {String? reason}) async {
    _lastError = null;
    final cleanId = bookingId.trim();
    if (cleanId.isEmpty) return false;

    try {
      final bookingRef = _firestore
          .collection(FirestoreCollections.bookings)
          .doc(cleanId);
      final bookingDoc = await bookingRef.get();
      if (!bookingDoc.exists || bookingDoc.data() == null) return false;

      final data = bookingDoc.data()!;
      final prevStatus = data['status']?.toString() ?? '';
      final rideId = data['rideId']?.toString().trim() ?? '';
      final seats = (data['seats'] as num?)?.toInt() ?? 1;
      final passengerId = data['passengerId']?.toString().trim() ?? '';
      final driverId = data['driverId']?.toString().trim() ?? '';
      final passengerName = data['passengerName']?.toString().trim() ?? 'الراكب';

      final cleanReason = reason?.trim();
      final patch = <String, dynamic>{
        'status': BookingStatus.cancelled.name,
        'updatedAt': FieldValue.serverTimestamp(),
        if (cleanReason != null && cleanReason.isNotEmpty)
          'cancellationReason': cleanReason.length > 500
              ? cleanReason.substring(0, 500)
              : cleanReason,
      };
      await bookingRef.update(patch);

      if (prevStatus != BookingStatus.cancelled.name &&
          rideId.isNotEmpty &&
          seats > 0) {
        await _restoreRideSeats(rideId, seats);
      }

      final callerUid = _currentUser?.uid.trim() ?? '';
      final isPassengerCaller = callerUid.isEmpty || callerUid == passengerId;
      final counterpartyId = isPassengerCaller ? driverId : passengerId;
      final reasonSuffix =
          (cleanReason != null && cleanReason.isNotEmpty) ? ' ($cleanReason)' : '';

      if (counterpartyId.isNotEmpty) {
        await FirebaseNotificationWriter.send(
          firestore: _firestore,
          auth: _injectedAuth,
          recipientId: counterpartyId,
          senderId: callerUid.isNotEmpty ? callerUid : null,
          senderName: isPassengerCaller ? passengerName : _currentUser?.displayName,
          type: 'ride_booking_cancelled',
          category: 'rides',
          title: 'تم إلغاء حجز مقعد',
          titleAr: 'تم إلغاء حجز مقعد',
          titleEn: 'Seat booking cancelled',
          body: isPassengerCaller
              ? 'قام $passengerName بإلغاء حجز $seats مقعد$reasonSuffix.'
              : 'تم إلغاء حجزك من قبل الكابتن$reasonSuffix.',
          bodyAr: isPassengerCaller
              ? 'قام $passengerName بإلغاء حجز $seats مقعد$reasonSuffix.'
              : 'تم إلغاء حجزك من قبل الكابتن$reasonSuffix.',
          bodyEn: isPassengerCaller
              ? '$passengerName cancelled their booking ($seats seat(s))$reasonSuffix.'
              : 'Your booking was cancelled by the driver$reasonSuffix.',
          rideId: rideId.isNotEmpty ? rideId : null,
          bookingId: cleanId,
          targetRoute: isPassengerCaller
              ? '/driver/requests'
              : '/booking/result/$cleanId',
        );
      }

      return true;
    } catch (e) {
      _logError('cancelBooking($cleanId)', e);
      return false;
    }
  }
}
