import 'package:material_ui/material_ui.dart';

class StatusBadge extends StatelessWidget {
  const StatusBadge({super.key, required this.status, this.label});

  final String status;
  final String? label;

  @override
  Widget build(BuildContext context) {
    final normalized = status.toLowerCase();
    final (bg, fg, icon, text) = switch (normalized) {
      'approved' || 'successful' || 'delivered' => (
          const Color(0xFFDCFCE7),
          const Color(0xFF166534),
          Icons.check_circle_outline,
          _pretty(normalized),
        ),
      'pending' || 'waiting_for_approval' => (
          const Color(0xFFFEF3C7),
          const Color(0xFF92400E),
          Icons.schedule,
          _pretty(normalized),
        ),
      'confirmed' || 'processing' || 'shipped' || 'refunded' => (
          const Color(0xFFDBEAFE),
          const Color(0xFF1E40AF),
          normalized == 'shipped'
              ? Icons.local_shipping_outlined
              : Icons.sync_outlined,
          _pretty(normalized),
        ),
      'rejected' || 'cancelled' || 'failed' => (
          const Color(0xFFFEE2E2),
          const Color(0xFF991B1B),
          Icons.cancel_outlined,
          _pretty(normalized),
        ),
      _ => (
          const Color(0xFFE2E8F0),
          const Color(0xFF334155),
          Icons.info_outline,
          _pretty(normalized),
        ),
    };

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(999),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 13, color: fg),
          const SizedBox(width: 4),
          Text(
            label ?? text,
            style: TextStyle(
              color: fg,
              fontSize: 12,
              fontWeight: FontWeight.w700,
            ),
          ),
        ],
      ),
    );
  }

  String _pretty(String raw) {
    return raw
        .split('_')
        .where((s) => s.isNotEmpty)
        .map((s) => '${s[0].toUpperCase()}${s.substring(1)}')
        .join(' ');
  }
}

