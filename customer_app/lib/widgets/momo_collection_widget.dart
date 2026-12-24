import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../core/constants/app_config.dart';
import '../providers/order_provider.dart';
import '../services/order_service.dart';
import 'mobile_money_sandbox_widget.dart';

typedef MomoInitiateHandler = SandboxInitiateHandler;
typedef MomoStatusHandler = SandboxStatusHandler;
typedef MomoSimulateHandler = SandboxSimulateHandler;

/// Interactive MTN Mobile Money Collection Widget (Sandbox Mode).
class MomoCollectionSandboxSheet extends StatelessWidget {
  const MomoCollectionSandboxSheet({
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
  final MomoInitiateHandler? onInitiate;
  final MomoStatusHandler? onCheckStatus;
  final MomoSimulateHandler? onSimulate;
  final ValueChanged<MomoPaymentResult>? onStatusResolved;

  static const _style = MobileMoneySandboxStyle(
    brandCode: 'MoMo',
    title: 'MTN MoMo Collection',
    subtitle: 'Test checkout securely in sandbox mode',
    phoneFieldLabel: 'MTN MoMo Phone Number',
    phoneFieldHint: '078... or 46733123453',
    sendPromptLabel: 'Send MoMo Prompt',
    awaitingHeading: 'Awaiting MoMo Approval',
    confirmedHeading: 'MoMo Payment Confirmed',
    failedHeading: 'MoMo Payment Failed',
    liveModeLabel: 'MTN Sandbox API',
    brandBg: AppTheme.momoGold,
    brandFg: AppTheme.ink,
    badgeBg: AppTheme.ink,
    badgeFg: AppTheme.momoGold,
    presets: [
      SandboxPresetChip(
        label: 'Sandbox Pass (46733123453)',
        phone: '46733123453',
      ),
      SandboxPresetChip(
        label: 'Sandbox Fail (46733123450)',
        phone: '46733123450',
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
      builder: (_) => MomoCollectionSandboxSheet(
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
              .initiateMomoSandbox(orderId: id, payerPhone: phone),
      onCheckStatus: onCheckStatus ??
          (id) => context
              .read<OrderProvider>()
              .checkMomoSandboxStatus(orderId: id),
      onSimulate: onSimulate ??
          (id, outcome) => context
              .read<OrderProvider>()
              .simulateMomoSandboxOutcome(orderId: id, outcome: outcome),
      onStatusResolved: onStatusResolved,
    );
  }
}
