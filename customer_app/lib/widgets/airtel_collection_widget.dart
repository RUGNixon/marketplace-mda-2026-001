import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../core/constants/app_config.dart';
import '../providers/order_provider.dart';
import '../services/order_service.dart';
import 'mobile_money_sandbox_widget.dart';

/// Interactive Airtel Money Collection Widget (Sandbox Mode).
class AirtelCollectionSandboxSheet extends StatelessWidget {
  const AirtelCollectionSandboxSheet({
    super.key,
    required this.orderId,
    required this.orderNumber,
    required this.amount,
    required this.currency,
    required this.initialPhone,
    this.onInitiate,
    this.onCheckStatus,
    this.onSimulate,
    this.onStatusResolved,
  });

  final String orderId;
  final String orderNumber;
  final double amount;
  final String currency;
  final String initialPhone;
  final SandboxInitiateHandler? onInitiate;
  final SandboxStatusHandler? onCheckStatus;
  final SandboxSimulateHandler? onSimulate;
  final ValueChanged<MomoPaymentResult>? onStatusResolved;

  static const _style = MobileMoneySandboxStyle(
    brandCode: 'Airtel',
    title: 'Airtel Money Collection',
    subtitle: 'Test Airtel UAT checkout securely in sandbox mode',
    phoneFieldLabel: 'Airtel Money Phone Number',
    phoneFieldHint: '073... or 072...',
    sendPromptLabel: 'Send Airtel Prompt',
    awaitingHeading: 'Awaiting Airtel PIN Approval',
    confirmedHeading: 'Airtel Payment Confirmed',
    failedHeading: 'Airtel Payment Failed',
    liveModeLabel: 'Airtel UAT API',
    brandBg: AppTheme.airtelRed,
    brandFg: Colors.white,
    badgeBg: Colors.white,
    badgeFg: AppTheme.airtelRed,
    presets: [
      SandboxPresetChip(
        label: 'Airtel Pass (0730000001)',
        phone: '0730000001',
      ),
      SandboxPresetChip(
        label: 'Airtel Fail (0730000000)',
        phone: '0730000000',
      ),
    ],
  );

  static Future<MomoPaymentResult?> show(
    BuildContext context, {
    required String orderId,
    required String orderNumber,
    required double amount,
    required String currency,
    required String initialPhone,
    ValueChanged<MomoPaymentResult>? onStatusResolved,
  }) {
    return showModalBottomSheet<MomoPaymentResult>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      backgroundColor: Colors.transparent,
      builder: (_) => AirtelCollectionSandboxSheet(
        orderId: orderId,
        orderNumber: orderNumber,
        amount: amount,
        currency: currency,
        initialPhone: initialPhone,
        onStatusResolved: onStatusResolved,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return MobileMoneySandboxSheet(
      style: _style,
      orderId: orderId,
      orderNumber: orderNumber,
      amount: amount,
      currency: currency,
      initialPhone: initialPhone,
      onInitiate: onInitiate ??
          (id, phone) => context
              .read<OrderProvider>()
              .initiateAirtelSandbox(orderId: id, payerPhone: phone),
      onCheckStatus: onCheckStatus ??
          (id) => context
              .read<OrderProvider>()
              .checkAirtelSandboxStatus(orderId: id),
      onSimulate: onSimulate ??
          (id, outcome) => context
              .read<OrderProvider>()
              .simulateAirtelSandboxOutcome(orderId: id, outcome: outcome),
      onStatusResolved: onStatusResolved,
    );
  }
}

