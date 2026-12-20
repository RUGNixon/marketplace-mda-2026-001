import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../core/constants/app_config.dart';
import '../core/utils/formatters.dart';
import '../providers/order_provider.dart';
import '../services/order_service.dart';

typedef MomoInitiateHandler = Future<MomoPaymentResult> Function(
  String orderId,
  String payerPhone,
);
typedef MomoStatusHandler = Future<MomoPaymentResult> Function(String orderId);
typedef MomoSimulateHandler = Future<MomoPaymentResult> Function(
  String orderId,
  String outcome,
);

/// Interactive MTN Mobile Money Collection Widget (Sandbox Mode).
///
/// Initiates requests only through the authenticated backend / Supabase Edge
/// Function so MTN subscription keys stay server-side and order totals are
/// always resolved from the database.
class MomoCollectionSandboxSheet extends StatefulWidget {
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
  });

  final String orderId;
  final String orderNumber;
  final double amount;
  final String currency;
  final String initialPhone;
  final MomoInitiateHandler? onInitiate;
  final MomoStatusHandler? onCheckStatus;
  final MomoSimulateHandler? onSimulate;

  static Future<MomoPaymentResult?> show(
    BuildContext context, {
    required String orderId,
    required String orderNumber,
    required double amount,
    required String currency,
    required String initialPhone,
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
      ),
    );
  }

  @override
  State<MomoCollectionSandboxSheet> createState() =>
      _MomoCollectionSandboxSheetState();
}

class _MomoCollectionSandboxSheetState
    extends State<MomoCollectionSandboxSheet> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _phoneCtrl;

  bool _busy = false;
  String? _error;
  MomoPaymentResult? _result;

  @override
  void initState() {
    super.initState();
    _phoneCtrl = TextEditingController(text: widget.initialPhone.trim());
  }

  @override
  void dispose() {
    _phoneCtrl.dispose();
    super.dispose();
  }

  Future<void> _initiate() async {
    if (!_formKey.currentState!.validate()) return;
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      final phone = _phoneCtrl.text.trim();
      final res = widget.onInitiate != null
          ? await widget.onInitiate!(widget.orderId, phone)
          : await context.read<OrderProvider>().initiateMomoSandbox(
                orderId: widget.orderId,
                payerPhone: phone,
              );
      if (!mounted) return;
      setState(() => _result = res);
    } catch (e) {
      if (!mounted) return;
      setState(() => _error = Formatters.extractError(e));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _checkStatus() async {
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      final res = widget.onCheckStatus != null
          ? await widget.onCheckStatus!(widget.orderId)
          : await context.read<OrderProvider>().checkMomoSandboxStatus(
                orderId: widget.orderId,
              );
      if (!mounted) return;
      setState(() => _result = res);
    } catch (e) {
      if (!mounted) return;
      setState(() => _error = Formatters.extractError(e));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _simulate(String outcome) async {
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      final res = widget.onSimulate != null
          ? await widget.onSimulate!(widget.orderId, outcome)
          : await context.read<OrderProvider>().simulateMomoSandboxOutcome(
                orderId: widget.orderId,
                outcome: outcome,
              );
      if (!mounted) return;
      setState(() => _result = res);
    } catch (e) {
      if (!mounted) return;
      setState(() => _error = Formatters.extractError(e));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  void _applyPreset(String phone) {
    setState(() {
      _phoneCtrl.text = phone;
      _error = null;
    });
  }

  @override
  Widget build(BuildContext context) {
    final bottomInset = MediaQuery.viewInsetsOf(context).bottom;
    final result = _result;

    return Padding(
      padding: EdgeInsets.only(bottom: bottomInset),
      child: Container(
        decoration: const BoxDecoration(
          color: AppTheme.surface,
          borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
        ),
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(20, 14, 20, 24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Center(
                child: Container(
                  width: 44,
                  height: 4,
                  decoration: BoxDecoration(
                    color: AppTheme.border,
                    borderRadius: BorderRadius.circular(999),
                  ),
                ),
              ),
              const SizedBox(height: 14),
              Container(
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: AppTheme.momoGold,
                  borderRadius: BorderRadius.circular(16),
                ),
                child: Row(
                  children: [
                    Container(
                      width: 40,
                      height: 40,
                      decoration: BoxDecoration(
                        color: AppTheme.ink,
                        borderRadius: BorderRadius.circular(10),
                      ),
                      alignment: Alignment.center,
                      child: const Text(
                        'MoMo',
                        style: TextStyle(
                          color: AppTheme.momoGold,
                          fontWeight: FontWeight.w900,
                          fontSize: 12,
                        ),
                      ),
                    ),
                    const SizedBox(width: 12),
                    const Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'MTN MoMo Collection',
                            style: TextStyle(
                              color: AppTheme.ink,
                              fontWeight: FontWeight.w800,
                              fontSize: 16,
                            ),
                          ),
                          Text(
                            'Test checkout securely in sandbox mode',
                            style: TextStyle(
                              color: AppTheme.ink,
                              fontSize: 12,
                            ),
                          ),
                        ],
                      ),
                    ),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 4,
                      ),
                      decoration: BoxDecoration(
                        color: AppTheme.ink,
                        borderRadius: BorderRadius.circular(999),
                      ),
                      child: const Text(
                        'SANDBOX',
                        style: TextStyle(
                          color: AppTheme.momoGold,
                          fontWeight: FontWeight.w800,
                          fontSize: 10,
                          letterSpacing: 0.6,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 14),
              Container(
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: AppTheme.canvas,
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(color: AppTheme.border),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Text(
                          'Order #${widget.orderNumber}',
                          style: const TextStyle(
                            fontWeight: FontWeight.w700,
                            color: AppTheme.ink,
                          ),
                        ),
                        Text(
                          Formatters.currency(widget.amount, widget.currency),
                          style: const TextStyle(
                            fontWeight: FontWeight.w900,
                            fontSize: 17,
                            color: AppTheme.primaryDark,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 6),
                    const Row(
                      children: [
                        Icon(
                          Icons.verified_user_outlined,
                          size: 15,
                          color: AppTheme.muted,
                        ),
                        SizedBox(width: 6),
                        Expanded(
                          child: Text(
                            'Amount locked by server. No live money is charged in sandbox.',
                            style: TextStyle(
                              fontSize: 12,
                              color: AppTheme.muted,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
              if (_error != null) ...[
                const SizedBox(height: 12),
                Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: const Color(0xFFFEF2F2),
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: const Color(0xFFFECACA)),
                  ),
                  child: Row(
                    children: [
                      const Icon(
                        Icons.error_outline,
                        color: Color(0xFFDC2626),
                        size: 18,
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          _error!,
                          style: const TextStyle(
                            color: Color(0xFF991B1B),
                            fontSize: 13,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
              const SizedBox(height: 16),
              if (result == null) _buildPhoneForm() else _buildStatusStage(result),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildPhoneForm() {
    final trimmedInitial = widget.initialPhone.trim();
    return Form(
      key: _formKey,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          TextFormField(
            controller: _phoneCtrl,
            keyboardType: TextInputType.phone,
            enabled: !_busy,
            decoration: const InputDecoration(
              labelText: 'MTN MoMo Phone Number',
              hintText: '078... or 46733123453',
              prefixIcon: Icon(Icons.phone_android_outlined),
            ),
            validator: (value) {
              final digits = (value ?? '').replaceAll(RegExp(r'\D'), '');
              if (digits.length < 8 || digits.length > 15) {
                return 'Enter a valid 8-15 digit phone number.';
              }
              return null;
            },
          ),
          const SizedBox(height: 10),
          Wrap(
            spacing: 8,
            runSpacing: 6,
            children: [
              if (trimmedInitial.isNotEmpty)
                ActionChip(
                  label: Text('Use $trimmedInitial'),
                  onPressed: _busy ? null : () => _applyPreset(trimmedInitial),
                ),
              ActionChip(
                label: const Text('Sandbox Pass (46733123453)'),
                onPressed: _busy ? null : () => _applyPreset('46733123453'),
              ),
              ActionChip(
                label: const Text('Sandbox Fail (46733123450)'),
                onPressed: _busy ? null : () => _applyPreset('46733123450'),
              ),
            ],
          ),
          const SizedBox(height: 16),
          Row(
            children: [
              Expanded(
                child: OutlinedButton(
                  onPressed: _busy ? null : () => Navigator.of(context).pop(),
                  child: const Text('Later'),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                flex: 2,
                child: FilledButton.icon(
                  onPressed: _busy ? null : _initiate,
                  style: FilledButton.styleFrom(
                    backgroundColor: AppTheme.momoGold,
                    foregroundColor: AppTheme.ink,
                  ),
                  icon: _busy
                      ? const SizedBox(
                          width: 18,
                          height: 18,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        )
                      : const Icon(Icons.send_to_mobile_outlined),
                  label: Text(
                    _busy ? 'Sending...' : 'Send MoMo Prompt',
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildStatusStage(MomoPaymentResult result) {
    final Color cardBg;
    final Color cardBorder;
    final Color iconColor;
    final IconData iconData;
    final String heading;

    if (result.isSuccessful) {
      cardBg = const Color(0xFFF0FDF4);
      cardBorder = const Color(0xFFBBF7D0);
      iconColor = const Color(0xFF16A34A);
      iconData = Icons.check_circle_outline;
      heading = 'MoMo Payment Confirmed';
    } else if (result.isFailed) {
      cardBg = const Color(0xFFFEF2F2);
      cardBorder = const Color(0xFFFECACA);
      iconColor = const Color(0xFFDC2626);
      iconData = Icons.cancel_outlined;
      heading = 'MoMo Payment Failed';
    } else {
      cardBg = const Color(0xFFFFFBEB);
      cardBorder = const Color(0xFFFDE68A);
      iconColor = const Color(0xFFD97706);
      iconData = Icons.hourglass_top_rounded;
      heading = 'Awaiting MoMo Approval';
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Container(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            color: cardBg,
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: cardBorder),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Icon(iconData, color: iconColor, size: 22),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      heading,
                      style: TextStyle(
                        fontWeight: FontWeight.w800,
                        fontSize: 15,
                        color: iconColor,
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              Text(
                result.message,
                style: const TextStyle(fontSize: 13, color: AppTheme.ink),
              ),
              const SizedBox(height: 8),
              Text(
                'Payer: ${result.payerPhone}  •  Mode: ${result.isSimulator ? "Sandbox Simulator" : "MTN Sandbox API"}',
                style: const TextStyle(fontSize: 12, color: AppTheme.muted),
              ),
              if (result.internalReference.isNotEmpty)
                Padding(
                  padding: const EdgeInsets.only(top: 2),
                  child: Text(
                    'Ref: ${result.internalReference}',
                    style: const TextStyle(fontSize: 11, color: AppTheme.muted),
                  ),
                ),
              if (result.externalReference != null &&
                  result.externalReference!.isNotEmpty)
                Padding(
                  padding: const EdgeInsets.only(top: 2),
                  child: Text(
                    'Provider Txn ID: ${result.externalReference}',
                    style: const TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.w600,
                      color: AppTheme.ink,
                    ),
                  ),
                ),
            ],
          ),
        ),
        const SizedBox(height: 14),
        if (result.isWaiting) ...[
          OutlinedButton.icon(
            onPressed: _busy ? null : _checkStatus,
            icon: _busy
                ? const SizedBox(
                    width: 16,
                    height: 16,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  )
                : const Icon(Icons.refresh),
            label: const Text('Check Payment Status'),
          ),
          if (result.isSimulator) ...[
            const SizedBox(height: 12),
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: AppTheme.canvas,
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: AppTheme.border),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  const Text(
                    'Sandbox PIN Prompt Simulator',
                    style: TextStyle(
                      fontWeight: FontWeight.w700,
                      fontSize: 12,
                      color: AppTheme.muted,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Row(
                    children: [
                      Expanded(
                        child: OutlinedButton.icon(
                          onPressed: _busy ? null : () => _simulate('failed'),
                          style: OutlinedButton.styleFrom(
                            foregroundColor: const Color(0xFFDC2626),
                            side: const BorderSide(color: Color(0xFFFCA5A5)),
                          ),
                          icon: const Icon(Icons.close, size: 18),
                          label: const Text('Decline'),
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: FilledButton.icon(
                          onPressed:
                              _busy ? null : () => _simulate('successful'),
                          style: FilledButton.styleFrom(
                            backgroundColor: const Color(0xFF16A34A),
                            foregroundColor: Colors.white,
                          ),
                          icon: const Icon(Icons.check, size: 18),
                          label: const Text('Approve'),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ],
          const SizedBox(height: 10),
          TextButton(
            onPressed: _busy ? null : () => Navigator.of(context).pop(result),
            child: const Text('Close for Now'),
          ),
        ] else if (result.isFailed) ...[
          Row(
            children: [
              Expanded(
                child: OutlinedButton(
                  onPressed:
                      _busy ? null : () => Navigator.of(context).pop(result),
                  child: const Text('Close'),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                flex: 2,
                child: FilledButton.icon(
                  onPressed: _busy
                      ? null
                      : () => setState(() {
                            _result = null;
                            _error = null;
                          }),
                  style: FilledButton.styleFrom(
                    backgroundColor: AppTheme.momoGold,
                    foregroundColor: AppTheme.ink,
                  ),
                  icon: const Icon(Icons.replay),
                  label: const Text('Try Again'),
                ),
              ),
            ],
          ),
        ] else ...[
          FilledButton.icon(
            onPressed: () => Navigator.of(context).pop(result),
            icon: const Icon(Icons.done_all),
            label: const Text('Done'),
          ),
        ],
      ],
    );
  }
}

