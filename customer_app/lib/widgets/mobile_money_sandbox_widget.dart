import 'package:material_ui/material_ui.dart';

import '../core/constants/app_config.dart';
import '../core/utils/formatters.dart';
import '../services/order_service.dart';

typedef SandboxInitiateHandler = Future<MomoPaymentResult> Function(
  String orderId,
  String payerPhone,
);
typedef SandboxStatusHandler = Future<MomoPaymentResult> Function(
  String orderId,
);
typedef SandboxSimulateHandler = Future<MomoPaymentResult> Function(
  String orderId,
  String outcome,
);

class SandboxPresetChip {
  const SandboxPresetChip({required this.label, required this.phone});

  final String label;
  final String phone;
}

class MobileMoneySandboxStyle {
  const MobileMoneySandboxStyle({
    required this.brandCode,
    required this.title,
    required this.subtitle,
    required this.phoneFieldLabel,
    required this.phoneFieldHint,
    required this.sendPromptLabel,
    required this.awaitingHeading,
    required this.confirmedHeading,
    required this.failedHeading,
    required this.liveModeLabel,
    required this.brandBg,
    required this.brandFg,
    required this.badgeBg,
    required this.badgeFg,
    required this.presets,
  });

  final String brandCode;
  final String title;
  final String subtitle;
  final String phoneFieldLabel;
  final String phoneFieldHint;
  final String sendPromptLabel;
  final String awaitingHeading;
  final String confirmedHeading;
  final String failedHeading;
  final String liveModeLabel;
  final Color brandBg;
  final Color brandFg;
  final Color badgeBg;
  final Color badgeFg;
  final List<SandboxPresetChip> presets;
}

/// Shared bottom-sheet collection sandbox widget parameterized by provider style
/// (MTN MoMo or Airtel Money). Authoritative amounts always come from the server.
class MobileMoneySandboxSheet extends StatefulWidget {
  const MobileMoneySandboxSheet({
    super.key,
    required this.style,
    required this.orderId,
    required this.orderNumber,
    required this.amount,
    required this.currency,
    required this.initialPhone,
    required this.onInitiate,
    required this.onCheckStatus,
    required this.onSimulate,
    this.onStatusResolved,
  });

  final MobileMoneySandboxStyle style;
  final String orderId;
  final String orderNumber;
  final double amount;
  final String currency;
  final String initialPhone;
  final SandboxInitiateHandler onInitiate;
  final SandboxStatusHandler onCheckStatus;
  final SandboxSimulateHandler onSimulate;
  final ValueChanged<MomoPaymentResult>? onStatusResolved;

  @override
  State<MobileMoneySandboxSheet> createState() =>
      _MobileMoneySandboxSheetState();
}

class _MobileMoneySandboxSheetState extends State<MobileMoneySandboxSheet> {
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
      final res = await widget.onInitiate(widget.orderId, _phoneCtrl.text.trim());
      if (!mounted) return;
      setState(() => _result = res);
      if (res.isSuccessful || res.isFailed) {
        widget.onStatusResolved?.call(res);
      }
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
      final res = await widget.onCheckStatus(widget.orderId);
      if (!mounted) return;
      setState(() => _result = res);
      if (res.isSuccessful || res.isFailed) {
        widget.onStatusResolved?.call(res);
      }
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
      final res = await widget.onSimulate(widget.orderId, outcome);
      if (!mounted) return;
      setState(() => _result = res);
      if (res.isSuccessful || res.isFailed) {
        widget.onStatusResolved?.call(res);
      }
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
    final style = widget.style;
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
                  color: style.brandBg,
                  borderRadius: BorderRadius.circular(16),
                ),
                child: Row(
                  children: [
                    Container(
                      width: 42,
                      height: 40,
                      decoration: BoxDecoration(
                        color: style.badgeBg,
                        borderRadius: BorderRadius.circular(10),
                      ),
                      alignment: Alignment.center,
                      child: Text(
                        style.brandCode,
                        style: TextStyle(
                          color: style.badgeFg,
                          fontWeight: FontWeight.w900,
                          fontSize: 11,
                        ),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            style.title,
                            style: TextStyle(
                              color: style.brandFg,
                              fontWeight: FontWeight.w800,
                              fontSize: 16,
                            ),
                          ),
                          Text(
                            style.subtitle,
                            style: TextStyle(
                              color: style.brandFg,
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
                        color: style.badgeBg,
                        borderRadius: BorderRadius.circular(999),
                      ),
                      child: Text(
                        'SANDBOX',
                        style: TextStyle(
                          color: style.badgeFg,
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
              if (result == null)
                _buildPhoneForm(style)
              else
                _buildStatusStage(style, result),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildPhoneForm(MobileMoneySandboxStyle style) {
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
            decoration: InputDecoration(
              labelText: style.phoneFieldLabel,
              hintText: style.phoneFieldHint,
              prefixIcon: const Icon(Icons.phone_android_outlined),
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
              ...style.presets.map(
                (chip) => ActionChip(
                  label: Text(chip.label),
                  onPressed: _busy ? null : () => _applyPreset(chip.phone),
                ),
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
                    backgroundColor: style.brandBg,
                    foregroundColor: style.brandFg,
                  ),
                  icon: _busy
                      ? const SizedBox(
                          width: 18,
                          height: 18,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        )
                      : const Icon(Icons.send_to_mobile_outlined),
                  label: Text(_busy ? 'Sending...' : style.sendPromptLabel),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildStatusStage(
    MobileMoneySandboxStyle style,
    MomoPaymentResult result,
  ) {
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
      heading = style.confirmedHeading;
    } else if (result.isFailed) {
      cardBg = const Color(0xFFFEF2F2);
      cardBorder = const Color(0xFFFECACA);
      iconColor = const Color(0xFFDC2626);
      iconData = Icons.cancel_outlined;
      heading = style.failedHeading;
    } else {
      cardBg = const Color(0xFFFFFBEB);
      cardBorder = const Color(0xFFFDE68A);
      iconColor = const Color(0xFFD97706);
      iconData = Icons.hourglass_top_rounded;
      heading = style.awaitingHeading;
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
                'Payer: ${result.payerPhone}  •  Mode: ${result.isSimulator ? "Sandbox Simulator" : style.liveModeLabel}',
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
                    backgroundColor: style.brandBg,
                    foregroundColor: style.brandFg,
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

