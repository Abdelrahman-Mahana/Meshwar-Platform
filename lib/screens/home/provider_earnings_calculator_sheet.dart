import 'package:flutter/material.dart';

import '../../core/constants/app_typography.dart';
import '../../core/localization/app_strings.dart';
import '../../core/theme/app_theme.dart';
import '../../core/utils/route_compatibility.dart';

/// Reusable Gulf-styled interactive trip earnings calculator card for MASHWAR
/// drivers & providers. Can be embedded inline inside the Home Provider Hub or
/// opened in a modal bottom sheet via [DriverEarningsCalculatorCard.showSheet].
class DriverEarningsCalculatorCard extends StatefulWidget {
  const DriverEarningsCalculatorCard({
    super.key,
    this.initialPassengers = 2,
    this.initialParcels = 1,
    this.initialSupplyOrders = 1,
    this.passengerPrice = 27,
    this.parcelPrice = 35,
    this.supplyPrice = 51,
    this.initialExtraExpenses = 10,
    this.corridorLabel,
    this.onPublishTripTap,
    this.isSheet = false,
  });

  final int initialPassengers;
  final int initialParcels;
  final int initialSupplyOrders;
  final double passengerPrice;
  final double parcelPrice;
  final double supplyPrice;
  final double initialExtraExpenses;
  final String? corridorLabel;
  final VoidCallback? onPublishTripTap;
  final bool isSheet;

  /// Presents the calculator inside a Gulf-styled modal bottom sheet.
  static Future<void> showSheet(
    BuildContext context, {
    int initialPassengers = 2,
    int initialParcels = 1,
    int initialSupplyOrders = 1,
    double passengerPrice = 27,
    double parcelPrice = 35,
    double supplyPrice = 51,
    double initialExtraExpenses = 10,
    String? corridorLabel,
    VoidCallback? onPublishTripTap,
  }) {
    return showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (sheetCtx) {
        return Container(
          decoration: const BoxDecoration(
            color: Color(0xFFF4F7FB),
            borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
          ),
          child: SafeArea(
            top: false,
            child: SingleChildScrollView(
              padding: EdgeInsets.only(
                left: 14,
                right: 14,
                top: 10,
                bottom: MediaQuery.of(sheetCtx).viewInsets.bottom + 18,
              ),
              child: DriverEarningsCalculatorCard(
                initialPassengers: initialPassengers,
                initialParcels: initialParcels,
                initialSupplyOrders: initialSupplyOrders,
                passengerPrice: passengerPrice,
                parcelPrice: parcelPrice,
                supplyPrice: supplyPrice,
                initialExtraExpenses: initialExtraExpenses,
                corridorLabel: corridorLabel,
                onPublishTripTap: onPublishTripTap,
                isSheet: true,
              ),
            ),
          ),
        );
      },
    );
  }

  @override
  State<DriverEarningsCalculatorCard> createState() =>
      _DriverEarningsCalculatorCardState();
}

class _DriverEarningsCalculatorCardState
    extends State<DriverEarningsCalculatorCard> {
  late int _passengers;
  late int _parcels;
  late int _supplyOrders;
  late double _extraExpenses;

  @override
  void initState() {
    super.initState();
    _passengers = widget.initialPassengers.clamp(0, 6);
    _parcels = widget.initialParcels.clamp(0, 6);
    _supplyOrders = widget.initialSupplyOrders.clamp(0, 5);
    _extraExpenses = widget.initialExtraExpenses.clamp(0, 200);
  }

  String _formatQar(double value, bool isAr) {
    final isWhole = (value - value.roundToDouble()).abs() < 0.01;
    final formatted = isWhole ? value.round().toString() : value.toStringAsFixed(2);
    return isAr ? '$formatted ر.س' : '$formatted SAR';
  }

  @override
  Widget build(BuildContext context) {
    final isAr = context.isArabic;
    final estimate = RouteCompatibility.estimateTripEarnings(
      passengers: _passengers,
      parcels: _parcels,
      supplyOrders: _supplyOrders,
      passengerPrice: widget.passengerPrice,
      parcelPrice: widget.parcelPrice,
      supplyPrice: widget.supplyPrice,
      extraExpenses: _extraExpenses,
    );

    final corridorText = (widget.corridorLabel != null &&
            widget.corridorLabel!.trim().isNotEmpty)
        ? widget.corridorLabel!.trim()
        : (isAr ? 'الرياض ← جدة / الدمام' : 'Riyadh → Jeddah / Dammam');

    return Container(
      key: const ValueKey('driver_earnings_calculator_card'),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(widget.isSheet ? 22 : 20),
        border: Border.all(color: const Color(0xFFDCE4EE)),
        boxShadow: [
          BoxShadow(
            color: const Color(0xFF0A2240).withValues(alpha: 0.06),
            blurRadius: 16,
            offset: const Offset(0, 5),
          ),
        ],
      ),
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (widget.isSheet) ...[
            Center(
              child: Container(
                width: 44,
                height: 4.5,
                margin: const EdgeInsets.only(bottom: 14),
                decoration: BoxDecoration(
                  color: const Color(0xFFDCE4EE),
                  borderRadius: BorderRadius.circular(99),
                ),
              ),
            ),
          ],
          // Header
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                width: 40,
                height: 40,
                decoration: BoxDecoration(
                  color: AppTheme.gulfTealSurface,
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(
                    color: AppTheme.gulfTeal.withValues(alpha: 0.22),
                  ),
                ),
                child: const Icon(
                  Icons.calculate_rounded,
                  color: AppTheme.gulfTeal,
                  size: 21,
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      isAr ? 'حاسبة أرباح الرحلة' : 'Trip Earnings Calculator',
                      style: AppTypography.title(color: AppTheme.gulfNavy)
                          .copyWith(fontSize: 16, fontWeight: FontWeight.w700),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      isAr
                          ? 'احسب صافي دخلك المتوقع من دمج الركاب والطرود والتوريد · $corridorText'
                          : 'Estimate net SAR earnings combining seats, parcels & supply · $corridorText',
                      style: AppTypography.bodySmall(color: AppTheme.gulfSlate)
                          .copyWith(fontSize: 12),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),

          // Interactive Steppers
          _buildStepperRow(
            icon: Icons.airline_seat_recline_normal_rounded,
            accentColor: AppTheme.gulfNavy,
            accentSurface: AppTheme.gulfNavySurface,
            title: isAr ? 'الركاب (مقاعد مشتركة)' : 'Passengers (Shared Seats)',
            subtitle: isAr
                ? '${widget.passengerPrice.round()} ر.س / مقعد · رسوم المنصة 11%'
                : '${widget.passengerPrice.round()} SAR / seat · 11% platform fee',
            valueLabel: '$_passengers',
            minusKey: const ValueKey('calc_passengers_minus'),
            plusKey: const ValueKey('calc_passengers_plus'),
            canDecrement: _passengers > 0,
            canIncrement: _passengers < 6,
            onDecrement: () => setState(() => _passengers--),
            onIncrement: () => setState(() => _passengers++),
          ),
          const SizedBox(height: 8),
          _buildStepperRow(
            icon: Icons.inventory_2_rounded,
            accentColor: AppTheme.gulfTeal,
            accentSurface: AppTheme.gulfTealSurface,
            title: isAr ? 'طرود على الطريق' : 'Route Parcels',
            subtitle: isAr
                ? '${widget.parcelPrice.round()} ر.س / طرد · رسوم المنصة 18%'
                : '${widget.parcelPrice.round()} SAR / parcel · 18% platform fee',
            valueLabel: '$_parcels',
            minusKey: const ValueKey('calc_parcels_minus'),
            plusKey: const ValueKey('calc_parcels_plus'),
            canDecrement: _parcels > 0,
            canIncrement: _parcels < 6,
            onDecrement: () => setState(() => _parcels--),
            onIncrement: () => setState(() => _parcels++),
          ),
          const SizedBox(height: 8),
          _buildStepperRow(
            icon: Icons.local_shipping_rounded,
            accentColor: const Color(0xFFB26A00),
            accentSurface: AppTheme.gulfAmberSurface,
            title: isAr ? 'طلبات توريد ومشتريات' : 'Supply Orders',
            subtitle: isAr
                ? '${widget.supplyPrice.round()} ر.س / طلب · رسوم المنصة 18%'
                : '${widget.supplyPrice.round()} SAR / order · 18% platform fee',
            valueLabel: '$_supplyOrders',
            minusKey: const ValueKey('calc_supply_minus'),
            plusKey: const ValueKey('calc_supply_plus'),
            canDecrement: _supplyOrders > 0,
            canIncrement: _supplyOrders < 5,
            onDecrement: () => setState(() => _supplyOrders--),
            onIncrement: () => setState(() => _supplyOrders++),
          ),
          const SizedBox(height: 8),
          _buildStepperRow(
            icon: Icons.local_gas_station_rounded,
            accentColor: AppTheme.gulfSlate,
            accentSurface: AppTheme.gulfPearl,
            title: isAr ? 'مصاريف إضافية (وقود / توقف)' : 'Extra Expenses (Fuel / Stops)',
            subtitle: isAr ? 'تُخصم لتقدير الصافي الواقعي' : 'Deducted for realistic net estimate',
            valueLabel: isAr
                ? '${_extraExpenses.round()} ر.س'
                : '${_extraExpenses.round()} SAR',
            minusKey: const ValueKey('calc_expenses_minus'),
            plusKey: const ValueKey('calc_expenses_plus'),
            canDecrement: _extraExpenses >= 5,
            canIncrement: _extraExpenses <= 195,
            onDecrement: () =>
                setState(() => _extraExpenses = (_extraExpenses - 5).clamp(0, 200)),
            onIncrement: () =>
                setState(() => _extraExpenses = (_extraExpenses + 5).clamp(0, 200)),
          ),

          const SizedBox(height: 14),

          // Live Financial Breakdown Box
          Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: AppTheme.gulfPearl,
              borderRadius: BorderRadius.circular(AppTheme.gulfSurfaceRadius),
              border: Border.all(color: AppTheme.gulfBorder),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                _buildSummaryLine(
                  label: isAr ? 'إجمالي الإيرادات' : 'Gross Revenue',
                  value: _formatQar(estimate.grossRevenueQar, isAr),
                  valueColor: AppTheme.gulfNavy,
                ),
                const SizedBox(height: 6),
                _buildSummaryLine(
                  label: isAr
                      ? 'رسوم المنصة (11% رحلات · 18% توصيل)'
                      : 'Platform Fees (11% rides · 18% fulfillment)',
                  value: '-${_formatQar(estimate.platformFeesQar, isAr)}',
                  valueColor: AppTheme.gulfSlate,
                ),
                const SizedBox(height: 6),
                _buildSummaryLine(
                  label: isAr ? 'المصاريف الإضافية' : 'Extra Expenses',
                  value: '-${_formatQar(estimate.extraExpensesQar, isAr)}',
                  valueColor: AppTheme.gulfSlate,
                ),
                const Padding(
                  padding: EdgeInsets.symmetric(vertical: 10),
                  child: Divider(height: 1, color: AppTheme.gulfBorder),
                ),
                // Net Highlight Banner
                Container(
                  key: const ValueKey('calc_net_earnings_banner'),
                  padding: const EdgeInsets.symmetric(
                    horizontal: 14,
                    vertical: 13,
                  ),
                  decoration: BoxDecoration(
                    gradient: const LinearGradient(
                      colors: [Color(0xFF0A2240), Color(0xFF133259)],
                    ),
                    borderRadius: BorderRadius.circular(16),
                  ),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Flexible(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              isAr
                                  ? 'صافي الربح المتوقع'
                                  : 'Net Estimated Earnings',
                              style: AppTypography.label(
                                color: Colors.white.withValues(alpha: 0.88),
                              ).copyWith(
                                fontSize: 12,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                            Text(
                              isAr
                                  ? 'لرحلة واحدة متكاملة'
                                  : 'Per combined trip',
                              style: AppTypography.bodySmall(
                                color: const Color(0xFFF5A524),
                              ).copyWith(
                                fontSize: 11,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(width: 8),
                      FittedBox(
                        fit: BoxFit.scaleDown,
                        child: Text(
                          _formatQar(estimate.netEarningsQar, isAr),
                          key: const ValueKey('calc_net_earnings_value'),
                          style: AppTypography.largeTitle(color: Colors.white)
                              .copyWith(
                            fontSize: 20,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),

          if (widget.onPublishTripTap != null) ...[
            const SizedBox(height: 14),
            FilledButton.icon(
              key: const ValueKey('calc_publish_trip_btn'),
              style: FilledButton.styleFrom(
                backgroundColor: const Color(0xFFF5A524),
                foregroundColor: const Color(0xFF0A2240),
                minimumSize: const Size.fromHeight(48),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(16),
                ),
              ),
              onPressed: widget.onPublishTripTap,
              icon: const Icon(Icons.add_road_rounded, size: 19),
              label: FittedBox(
                fit: BoxFit.scaleDown,
                child: Text(
                  isAr ? 'انشر رحلتك وابدأ الربح' : 'Publish Trip & Start Earning',
                  style: const TextStyle(fontWeight: FontWeight.w800),
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildStepperRow({
    required IconData icon,
    required Color accentColor,
    required Color accentSurface,
    required String title,
    required String subtitle,
    required String valueLabel,
    required Key minusKey,
    required Key plusKey,
    required bool canDecrement,
    required bool canIncrement,
    required VoidCallback onDecrement,
    required VoidCallback onIncrement,
  }) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 9),
      decoration: BoxDecoration(
        color: AppTheme.gulfPearl,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: AppTheme.gulfBorder),
      ),
      child: Row(
        children: [
          Container(
            width: 34,
            height: 34,
            decoration: BoxDecoration(
              color: accentSurface,
              borderRadius: BorderRadius.circular(10),
            ),
            child: Icon(icon, size: 18, color: accentColor),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: AppTypography.body(color: AppTheme.gulfNavy).copyWith(
                    fontSize: 13,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                Text(
                  subtitle,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: AppTypography.bodySmall(color: AppTheme.gulfSlate)
                      .copyWith(fontSize: 11),
                ),
              ],
            ),
          ),
          const SizedBox(width: 8),
          Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              _StepperCircleButton(
                key: minusKey,
                icon: Icons.remove_rounded,
                enabled: canDecrement,
                onTap: onDecrement,
              ),
              ConstrainedBox(
                constraints: const BoxConstraints(minWidth: 44),
                child: Text(
                  valueLabel,
                  textAlign: TextAlign.center,
                  style: AppTypography.body(color: AppTheme.gulfNavy).copyWith(
                    fontSize: 13.5,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ),
              _StepperCircleButton(
                key: plusKey,
                icon: Icons.add_rounded,
                enabled: canIncrement,
                onTap: onIncrement,
                isPrimary: true,
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildSummaryLine({
    required String label,
    required String value,
    required Color valueColor,
  }) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Expanded(
          child: Text(
            label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: AppTypography.bodySmall(color: AppTheme.gulfSlate).copyWith(
              fontSize: 12.5,
              fontWeight: FontWeight.w600,
            ),
          ),
        ),
        const SizedBox(width: 8),
        Text(
          value,
          style: AppTypography.body(color: valueColor).copyWith(
            fontSize: 13.5,
            fontWeight: FontWeight.w700,
          ),
        ),
      ],
    );
  }
}

class _StepperCircleButton extends StatelessWidget {
  const _StepperCircleButton({
    super.key,
    required this.icon,
    required this.enabled,
    required this.onTap,
    this.isPrimary = false,
  });

  final IconData icon;
  final bool enabled;
  final VoidCallback onTap;
  final bool isPrimary;

  @override
  Widget build(BuildContext context) {
    final bg = !enabled
        ? AppTheme.gulfBorder.withValues(alpha: 0.5)
        : (isPrimary ? AppTheme.gulfNavy : Colors.white);
    final fg = !enabled
        ? AppTheme.gulfSlate.withValues(alpha: 0.45)
        : (isPrimary ? Colors.white : AppTheme.gulfNavy);

    return InkWell(
      borderRadius: BorderRadius.circular(12),
      onTap: enabled ? onTap : null,
      child: SizedBox(
        width: 44,
        height: 44,
        child: Center(
          child: Container(
            width: 34,
            height: 34,
            decoration: BoxDecoration(
              color: bg,
              borderRadius: BorderRadius.circular(10),
              border: Border.all(
                color: isPrimary && enabled
                    ? const Color(0xFF0A2240)
                    : const Color(0xFFDCE4EE),
              ),
            ),
            child: Icon(icon, size: 17, color: fg),
          ),
        ),
      ),
    );
  }
}
