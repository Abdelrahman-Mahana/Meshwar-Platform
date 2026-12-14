import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/constants/app_typography.dart';
import '../../core/theme/app_theme.dart';
import '../../data/models/ride_model.dart';
import '../../state/rides_provider.dart';
import 'booking_review_screen.dart';

/// Development-only entry point that opens the booking review screen directly
/// from a fixture ride, so the screen can be reviewed without walking the
/// search, results and ride-details flow first. Registered at
/// `/dev/booking-review` and reachable only when USE_DEV_MOCKS is on.
class DevBookingReviewRoute extends StatelessWidget {
  const DevBookingReviewRoute({super.key, this.rideIndex = 0});

  final int rideIndex;

  @override
  Widget build(BuildContext context) {
    final rides = context.watch<RidesProvider>();
    final all = rides.allRides;
    if (all.isEmpty) {
      return Scaffold(
        backgroundColor: context.mwPage,
        body: Center(
          child: Text(
            'Fixture rides not loaded yet',
            style: AppTypography.body(color: context.mwTextSecondary),
          ),
        ),
      );
    }
    final RideModel ride = all[rideIndex.clamp(0, all.length - 1)];
    return BookingReviewScreen(ride: ride);
  }
}
