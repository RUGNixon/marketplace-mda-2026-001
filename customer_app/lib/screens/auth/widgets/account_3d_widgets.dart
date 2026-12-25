import 'dart:math' as math;

import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/constants/app_config.dart';
import '../../../models/customer_address_model.dart';
import '../../../models/user_model.dart';
import 'auth_3d_widgets.dart';

/// 3D geometric customer identity hero card displayed at the top of the Account screen.
/// Features a centered circular profile picture with a camera upload button,
/// followed by the user's name, email, and Verified Customer badge, plus the
/// notifications bell icon in the top-right corner.
class AccountIdentityHero3D extends StatelessWidget {
  const AccountIdentityHero3D({
    super.key,
    required this.user,
    required this.unreadNotifications,
    required this.onOpenNotifications,
    this.onChangeAvatar,
    this.uploadingAvatar = false,
  });

  final UserModel user;
  final int unreadNotifications;
  final VoidCallback onOpenNotifications;
  final VoidCallback? onChangeAvatar;
  final bool uploadingAvatar;

  String _initials(String fullName) {
    final parts = fullName
        .trim()
        .split(RegExp(r'\s+'))
        .where((s) => s.isNotEmpty)
        .toList();
    if (parts.isEmpty) return 'C';
    if (parts.length == 1) return parts.first[0].toUpperCase();
    return '${parts.first[0]}${parts.last[0]}'.toUpperCase();
  }

  @override
  Widget build(BuildContext context) {
    final hasAvatar =
        user.avatarUrl != null && user.avatarUrl!.trim().isNotEmpty;
    final hasPhone =
        user.phoneNumber != null && user.phoneNumber!.trim().isNotEmpty;
    final contactLine =
        hasPhone ? '${user.email} • ${user.phoneNumber!.trim()}' : user.email;

    return Container(
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [Color(0xFF3B190B), Color(0xFF9A3412), Color(0xFFF26B21)],
        ),
        borderRadius: BorderRadius.circular(26),
        boxShadow: [
          BoxShadow(
            color: const Color(0xFFF26B21).withValues(alpha: 0.28),
            blurRadius: 24,
            offset: const Offset(0, 12),
          ),
        ],
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(26),
        child: Stack(
          children: [
            const Positioned.fill(
              child: CustomPaint(painter: _AccountHeroBackdropPainter()),
            ),
            // Top-right 48x48 glass Notifications bell button
            Positioned(
              top: 14,
              right: 14,
              child: SizedBox(
                width: 48,
                height: 48,
                child: Material(
                  color: Colors.white.withValues(alpha: 0.16),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(14),
                    side: BorderSide(
                      color: Colors.white.withValues(alpha: 0.28),
                    ),
                  ),
                  child: InkWell(
                    borderRadius: BorderRadius.circular(14),
                    onTap: onOpenNotifications,
                    child: Tooltip(
                      message: 'Notifications',
                      child: Center(
                        child: Badge(
                          isLabelVisible: unreadNotifications > 0,
                          label: Text(
                            unreadNotifications > 9
                                ? '9+'
                                : '$unreadNotifications',
                          ),
                          child: const Icon(
                            Icons.notifications_outlined,
                            color: Colors.white,
                            size: 21,
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 22, 20, 22),
              child: SizedBox(
                width: double.infinity,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.center,
                  children: [
                    // Centered circular profile picture + camera upload button
                    SizedBox(
                      width: 108,
                      height: 104,
                      child: Stack(
                        alignment: Alignment.center,
                        clipBehavior: Clip.none,
                        children: [
                          Container(
                            width: 96,
                            height: 96,
                            padding: const EdgeInsets.all(3),
                            decoration: BoxDecoration(
                              shape: BoxShape.circle,
                              border: Border.all(
                                color: Colors.white.withValues(alpha: 0.85),
                                width: 2.5,
                              ),
                              boxShadow: [
                                BoxShadow(
                                  color: Colors.black.withValues(alpha: 0.28),
                                  blurRadius: 18,
                                  offset: const Offset(0, 8),
                                ),
                              ],
                            ),
                            child: ClipOval(
                              child: uploadingAvatar
                                  ? Container(
                                      color:
                                          Colors.white.withValues(alpha: 0.18),
                                      child: const Center(
                                        child: SizedBox(
                                          width: 24,
                                          height: 24,
                                          child: CircularProgressIndicator(
                                            strokeWidth: 2.5,
                                            color: Colors.white,
                                          ),
                                        ),
                                      ),
                                    )
                                  : hasAvatar
                                      ? CachedNetworkImage(
                                          imageUrl: user.avatarUrl!,
                                          fit: BoxFit.cover,
                                          memCacheWidth: 280,
                                          placeholder: (_, _) =>
                                              _avatarInitials(user.fullName),
                                          errorWidget: (_, _, _) =>
                                              _avatarInitials(user.fullName),
                                        )
                                      : _avatarInitials(user.fullName),
                            ),
                          ),
                          // Camera button to upload/replace profile photo
                          Positioned(
                            right: -2,
                            bottom: -2,
                            child: Tooltip(
                              message: 'Change profile photo',
                              child: SizedBox(
                                width: 48,
                                height: 48,
                                child: Material(
                                  color: Colors.transparent,
                                  child: InkWell(
                                    onTap: uploadingAvatar
                                        ? null
                                        : onChangeAvatar,
                                    customBorder: const CircleBorder(),
                                    child: Center(
                                      child: Container(
                                        width: 34,
                                        height: 34,
                                        decoration: BoxDecoration(
                                          color: AppTheme.primary,
                                          shape: BoxShape.circle,
                                          border: Border.all(
                                            color: Colors.white,
                                            width: 2.2,
                                          ),
                                          boxShadow: [
                                            BoxShadow(
                                              color: Colors.black
                                                  .withValues(alpha: 0.28),
                                              blurRadius: 8,
                                              offset: const Offset(0, 3),
                                            ),
                                          ],
                                        ),
                                        child: const Icon(
                                          Icons.camera_alt_rounded,
                                          size: 16,
                                          color: Colors.white,
                                        ),
                                      ),
                                    ),
                                  ),
                                ),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 12),

                    // Name below profile picture
                    Text(
                      user.fullName,
                      textAlign: TextAlign.center,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 21,
                        fontWeight: FontWeight.w900,
                        letterSpacing: -0.4,
                        height: 1.15,
                      ),
                    ),
                    const SizedBox(height: 4),

                    // Email (and phone if set)
                    Text(
                      contactLine,
                      textAlign: TextAlign.center,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        color: Colors.white.withValues(alpha: 0.86),
                        fontSize: 13,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    const SizedBox(height: 10),

                    // Verified Customer badge
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 5,
                      ),
                      decoration: BoxDecoration(
                        color: Colors.white.withValues(alpha: 0.18),
                        borderRadius: BorderRadius.circular(999),
                        border: Border.all(
                          color: Colors.white.withValues(alpha: 0.30),
                        ),
                      ),
                      child: const Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(
                            Icons.verified_rounded,
                            size: 13.5,
                            color: Color(0xFFFDE68A),
                          ),
                          SizedBox(width: 5),
                          Text(
                            'Verified Customer',
                            style: TextStyle(
                              color: Colors.white,
                              fontSize: 11.5,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _avatarInitials(String fullName) {
    return Container(
      alignment: Alignment.center,
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [
            Colors.white.withValues(alpha: 0.28),
            Colors.white.withValues(alpha: 0.12),
          ],
        ),
      ),
      child: Text(
        _initials(fullName),
        style: const TextStyle(
          color: Colors.white,
          fontSize: 30,
          fontWeight: FontWeight.w900,
          letterSpacing: -0.5,
        ),
      ),
    );
  }
}

class _AccountHeroBackdropPainter extends CustomPainter {
  const _AccountHeroBackdropPainter();

  @override
  void paint(Canvas canvas, Size size) {
    final orb = Offset(size.width * 0.88, size.height * 0.2);
    canvas.drawCircle(
      orb,
      110,
      Paint()
        ..shader = RadialGradient(
          colors: [
            const Color(0xFFFDBA74).withValues(alpha: 0.30),
            Colors.transparent,
          ],
        ).createShader(Rect.fromCircle(center: orb, radius: 110)),
    );

    canvas.save();
    canvas.translate(size.width * 0.84, size.height * 0.65);
    canvas.rotate(-0.24);
    final shard = RRect.fromRectAndRadius(
      const Rect.fromLTWH(-52, -36, 118, 78),
      const Radius.circular(20),
    );
    canvas.drawRRect(
      shard,
      Paint()..color = Colors.white.withValues(alpha: 0.06),
    );
    canvas.drawRRect(
      shard,
      Paint()
        ..color = Colors.white.withValues(alpha: 0.14)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1,
    );
    canvas.restore();

    final dotPaint = Paint()..color = Colors.white.withValues(alpha: 0.07);
    for (double x = 18; x < size.width; x += 28) {
      for (double y = 18; y < size.height; y += 28) {
        final d = (Offset(x, y) - orb).distance;
        canvas.drawCircle(Offset(x, y), math.max(0.6, 1.6 - d / 240), dotPaint);
      }
    }
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}

/// 3-tile 3D customer activity summary row (Orders, In Cart, Addresses).
class AccountQuickStatsRow extends StatelessWidget {
  const AccountQuickStatsRow({
    super.key,
    required this.ordersCount,
    required this.cartUnits,
    required this.addressesCount,
  });

  final int ordersCount;
  final int cartUnits;
  final int addressesCount;

  @override
  Widget build(BuildContext context) {
    final p = AuthPalette.of(context);

    return Row(
      children: [
        Expanded(
          child: _StatCard3D(
            icon: Icons.receipt_long_rounded,
            value: '$ordersCount',
            label: 'Orders',
            accent: p.secondary,
            palette: p,
          ),
        ),
        const SizedBox(width: 10),
        Expanded(
          child: _StatCard3D(
            icon: Icons.shopping_cart_outlined,
            value: '$cartUnits',
            label: 'In Cart',
            accent: p.primary,
            palette: p,
          ),
        ),
        const SizedBox(width: 10),
        Expanded(
          child: _StatCard3D(
            icon: Icons.location_on_outlined,
            value: '$addressesCount',
            label: 'Addresses',
            accent: const Color(0xFF10B981),
            palette: p,
          ),
        ),
      ],
    );
  }
}

class _StatCard3D extends StatelessWidget {
  const _StatCard3D({
    required this.icon,
    required this.value,
    required this.label,
    required this.accent,
    required this.palette,
  });

  final IconData icon;
  final String value;
  final String label;
  final Color accent;
  final AuthPalette palette;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 14),
      decoration: BoxDecoration(
        color: palette.cardSurface,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: palette.border),
        boxShadow: [
          BoxShadow(
            color: palette.shadowColor,
            blurRadius: 16,
            offset: const Offset(0, 8),
          ),
          BoxShadow(
            color: palette.highlightEdge,
            blurRadius: 0,
            offset: const Offset(0, -1),
          ),
        ],
      ),
      child: Column(
        children: [
          Container(
            width: 34,
            height: 34,
            decoration: BoxDecoration(
              color: accent.withValues(alpha: palette.isDark ? 0.22 : 0.12),
              borderRadius: BorderRadius.circular(11),
            ),
            child: Icon(icon, size: 18, color: accent),
          ),
          const SizedBox(height: 8),
          Text(
            value,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              fontSize: 18,
              fontWeight: FontWeight.w900,
              color: palette.ink,
              height: 1.1,
            ),
          ),
          const SizedBox(height: 2),
          Text(
            label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              fontSize: 11.5,
              fontWeight: FontWeight.w700,
              color: palette.muted,
            ),
          ),
        ],
      ),
    );
  }
}

/// Elevated 3D card displaying saved delivery address with Edit, Delete,
/// and quick Set Default controls.
class SavedAddressCard3D extends StatelessWidget {
  const SavedAddressCard3D({
    super.key,
    required this.address,
    required this.busy,
    required this.onEdit,
    required this.onDelete,
    this.onSetDefault,
  });

  final CustomerAddressModel address;
  final bool busy;
  final VoidCallback onEdit;
  final VoidCallback onDelete;
  final VoidCallback? onSetDefault;

  IconData _labelIcon(String rawLabel) {
    final l = rawLabel.trim().toLowerCase();
    if (l.contains('home')) return Icons.home_outlined;
    if (l.contains('work') || l.contains('office')) return Icons.work_outline;
    if (l.contains('school') || l.contains('campus')) {
      return Icons.school_outlined;
    }
    return Icons.location_on_outlined;
  }

  @override
  Widget build(BuildContext context) {
    final p = AuthPalette.of(context);
    final hasNotes = address.deliveryNotes != null &&
        address.deliveryNotes!.trim().isNotEmpty;

    return Container(
      padding: const EdgeInsets.all(15),
      decoration: BoxDecoration(
        color: p.inputSurface,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(
          color: address.isDefault
              ? p.primary.withValues(alpha: 0.55)
              : p.border,
          width: address.isDefault ? 1.5 : 1.0,
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 38,
                height: 38,
                decoration: BoxDecoration(
                  color: address.isDefault
                      ? p.primary.withValues(alpha: p.isDark ? 0.24 : 0.14)
                      : p.grooveSurface,
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Icon(
                  _labelIcon(address.label),
                  size: 19,
                  color: address.isDefault ? p.primary : p.muted,
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Wrap(
                  spacing: 8,
                  runSpacing: 4,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    Text(
                      address.label,
                      style: TextStyle(
                        fontSize: 15.5,
                        fontWeight: FontWeight.w900,
                        color: p.ink,
                      ),
                    ),
                    if (address.isDefault)
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 9,
                          vertical: 3,
                        ),
                        decoration: BoxDecoration(
                          color: p.primary
                              .withValues(alpha: p.isDark ? 0.24 : 0.14),
                          borderRadius: BorderRadius.circular(999),
                          border: Border.all(
                            color: p.primary.withValues(alpha: 0.35),
                          ),
                        ),
                        child: Text(
                          'Default',
                          style: TextStyle(
                            fontSize: 11,
                            fontWeight: FontWeight.w800,
                            color: p.primary,
                          ),
                        ),
                      ),
                  ],
                ),
              ),
              // 48x48 Edit button
              SizedBox(
                width: 48,
                height: 48,
                child: IconButton(
                  tooltip: 'Edit address',
                  onPressed: busy ? null : onEdit,
                  icon: Icon(
                    Icons.edit_outlined,
                    size: 20,
                    color: busy ? p.muted.withValues(alpha: 0.4) : p.primary,
                  ),
                ),
              ),
              // 48x48 Delete button
              SizedBox(
                width: 48,
                height: 48,
                child: IconButton(
                  tooltip: 'Delete address',
                  onPressed: busy ? null : onDelete,
                  icon: Icon(
                    Icons.delete_outline_rounded,
                    size: 20,
                    color: busy ? p.muted.withValues(alpha: 0.4) : p.error,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Row(
            children: [
              Icon(Icons.person_outline_rounded, size: 15, color: p.muted),
              const SizedBox(width: 6),
              Expanded(
                child: Text(
                  '${address.recipientName} • ${address.phoneNumber}',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w700,
                    color: p.ink,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 5),
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Padding(
                padding: const EdgeInsets.only(top: 1.5),
                child: Icon(
                  Icons.place_outlined,
                  size: 15,
                  color: p.muted,
                ),
              ),
              const SizedBox(width: 6),
              Expanded(
                child: Text(
                  address.formattedAddress,
                  style: TextStyle(
                    fontSize: 13,
                    color: p.muted,
                    height: 1.38,
                  ),
                ),
              ),
            ],
          ),
          if (hasNotes) ...[
            const SizedBox(height: 6),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
              decoration: BoxDecoration(
                color: p.grooveSurface,
                borderRadius: BorderRadius.circular(10),
              ),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Icon(
                    Icons.sticky_note_2_outlined,
                    size: 14,
                    color: p.secondary,
                  ),
                  const SizedBox(width: 6),
                  Expanded(
                    child: Text(
                      address.deliveryNotes!.trim(),
                      style: TextStyle(
                        fontSize: 12,
                        color: p.muted,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],
          if (!address.isDefault && onSetDefault != null) ...[
            const SizedBox(height: 8),
            Align(
              alignment: Alignment.centerLeft,
              child: TextButton.icon(
                onPressed: busy ? null : onSetDefault,
                style: TextButton.styleFrom(
                  minimumSize: const Size(48, 40),
                  padding: const EdgeInsets.symmetric(horizontal: 8),
                  foregroundColor: p.primary,
                  tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                ),
                icon: const Icon(Icons.check_circle_outline_rounded, size: 16),
                label: const Text(
                  'Set as Default',
                  style: TextStyle(
                    fontSize: 12.2,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class AddressFormPayload {
  const AddressFormPayload({
    required this.label,
    required this.recipientName,
    required this.phoneNumber,
    required this.addressLine,
    this.city,
    this.district,
    this.deliveryNotes,
    required this.isDefault,
  });

  final String label;
  final String recipientName;
  final String phoneNumber;
  final String addressLine;
  final String? city;
  final String? district;
  final String? deliveryNotes;
  final bool isDefault;
}

/// Modern keyboard-safe modal bottom sheet for creating or editing a saved address.
class AddressEditorSheet extends StatefulWidget {
  const AddressEditorSheet({
    super.key,
    this.existing,
    this.defaultRecipientName = '',
    this.defaultPhone = '',
    required this.onSave,
  });

  final CustomerAddressModel? existing;
  final String defaultRecipientName;
  final String defaultPhone;
  final Future<bool> Function(AddressFormPayload payload) onSave;

  @override
  State<AddressEditorSheet> createState() => _AddressEditorSheetState();
}

class _AddressEditorSheetState extends State<AddressEditorSheet> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _labelCtrl;
  late final TextEditingController _recipientCtrl;
  late final TextEditingController _phoneCtrl;
  late final TextEditingController _addressCtrl;
  late final TextEditingController _districtCtrl;
  late final TextEditingController _cityCtrl;
  late final TextEditingController _notesCtrl;
  late bool _isDefault;
  bool _saving = false;

  static const _presetLabels = ['Home', 'Work', 'Campus', 'Other'];

  bool get _isEditing => widget.existing != null;

  @override
  void initState() {
    super.initState();
    final e = widget.existing;
    _labelCtrl = TextEditingController(text: e?.label ?? 'Home');
    _recipientCtrl = TextEditingController(
      text: e?.recipientName ?? widget.defaultRecipientName,
    );
    _phoneCtrl = TextEditingController(
      text: e?.phoneNumber ?? widget.defaultPhone,
    );
    _addressCtrl = TextEditingController(text: e?.addressLine ?? '');
    _districtCtrl = TextEditingController(text: e?.district ?? '');
    _cityCtrl = TextEditingController(text: e?.city ?? 'Kigali');
    _notesCtrl = TextEditingController(text: e?.deliveryNotes ?? '');
    _isDefault = e?.isDefault ?? true;
  }

  @override
  void dispose() {
    _labelCtrl.dispose();
    _recipientCtrl.dispose();
    _phoneCtrl.dispose();
    _addressCtrl.dispose();
    _districtCtrl.dispose();
    _cityCtrl.dispose();
    _notesCtrl.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (!_formKey.currentState!.validate()) {
      HapticFeedback.heavyImpact();
      return;
    }
    setState(() => _saving = true);
    final ok = await widget.onSave(
      AddressFormPayload(
        label: _labelCtrl.text.trim().isEmpty ? 'Home' : _labelCtrl.text.trim(),
        recipientName: _recipientCtrl.text.trim(),
        phoneNumber: _phoneCtrl.text.trim(),
        addressLine: _addressCtrl.text.trim(),
        district: _districtCtrl.text.trim(),
        city: _cityCtrl.text.trim(),
        deliveryNotes: _notesCtrl.text.trim(),
        isDefault: _isDefault,
      ),
    );
    if (!mounted) return;
    setState(() => _saving = false);
    if (ok) {
      Navigator.of(context).pop(true);
    }
  }

  @override
  Widget build(BuildContext context) {
    final p = AuthPalette.of(context);
    final viewInsets = MediaQuery.viewInsetsOf(context);

    return Padding(
      padding: EdgeInsets.only(bottom: viewInsets.bottom),
      child: Material(
        color: p.cardSurface,
        shape: RoundedRectangleBorder(
          borderRadius: const BorderRadius.vertical(top: Radius.circular(28)),
          side: BorderSide(color: p.border),
        ),
        clipBehavior: Clip.antiAlias,
        child: SafeArea(
          top: false,
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(20, 12, 20, 22),
            child: Form(
              key: _formKey,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Center(
                    child: Container(
                      width: 42,
                      height: 4,
                      decoration: BoxDecoration(
                        color: p.border,
                        borderRadius: BorderRadius.circular(999),
                      ),
                    ),
                  ),
                  const SizedBox(height: 14),
                  Row(
                    children: [
                      Container(
                        width: 40,
                        height: 40,
                        decoration: BoxDecoration(
                          color: p.primary.withValues(alpha: 0.14),
                          borderRadius: BorderRadius.circular(13),
                        ),
                        child: Icon(
                          _isEditing
                              ? Icons.edit_location_alt_outlined
                              : Icons.add_location_alt_outlined,
                          color: p.primary,
                          size: 21,
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Text(
                          _isEditing
                              ? 'Edit Delivery Address'
                              : 'Add Delivery Address',
                          style: TextStyle(
                            fontSize: 18.5,
                            fontWeight: FontWeight.w900,
                            color: p.ink,
                            letterSpacing: -0.3,
                          ),
                        ),
                      ),
                      SizedBox(
                        width: 48,
                        height: 48,
                        child: IconButton(
                          tooltip: 'Close',
                          onPressed: () => Navigator.of(context).pop(false),
                          icon: Icon(Icons.close_rounded, color: p.muted),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 14),

                  // Quick preset label pills
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: _presetLabels.map((preset) {
                      final active = _labelCtrl.text.trim().toLowerCase() ==
                          preset.toLowerCase();
                      return ChoiceChip(
                        label: Text(preset),
                        selected: active,
                        onSelected: (_) =>
                            setState(() => _labelCtrl.text = preset),
                      );
                    }).toList(),
                  ),
                  const SizedBox(height: 12),

                  TextFormField(
                    controller: _labelCtrl,
                    textInputAction: TextInputAction.next,
                    decoration: const InputDecoration(
                      labelText: 'Address label (Home, Work, etc.)',
                      prefixIcon: Icon(Icons.label_outline_rounded),
                    ),
                    validator: (v) =>
                        v == null || v.trim().isEmpty ? 'Enter a label' : null,
                  ),
                  const SizedBox(height: 12),
                  TextFormField(
                    controller: _recipientCtrl,
                    textInputAction: TextInputAction.next,
                    decoration: const InputDecoration(
                      labelText: 'Recipient full name',
                      prefixIcon: Icon(Icons.person_outline_rounded),
                    ),
                    validator: (v) => v == null || v.trim().isEmpty
                        ? 'Recipient name is required'
                        : null,
                  ),
                  const SizedBox(height: 12),
                  TextFormField(
                    controller: _phoneCtrl,
                    keyboardType: TextInputType.phone,
                    textInputAction: TextInputAction.next,
                    decoration: const InputDecoration(
                      labelText: 'Phone number',
                      prefixIcon: Icon(Icons.phone_outlined),
                    ),
                    validator: (v) => v == null || v.trim().isEmpty
                        ? 'Phone number is required'
                        : null,
                  ),
                  const SizedBox(height: 12),
                  TextFormField(
                    controller: _addressCtrl,
                    maxLines: 2,
                    textInputAction: TextInputAction.next,
                    decoration: const InputDecoration(
                      labelText: 'Street / Sector / House details',
                      prefixIcon: Icon(Icons.home_work_outlined),
                    ),
                    validator: (v) => v == null || v.trim().isEmpty
                        ? 'Street or house address is required'
                        : null,
                  ),
                  const SizedBox(height: 12),
                  Row(
                    children: [
                      Expanded(
                        child: TextFormField(
                          controller: _districtCtrl,
                          textInputAction: TextInputAction.next,
                          decoration: const InputDecoration(
                            labelText: 'District (optional)',
                          ),
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: TextFormField(
                          controller: _cityCtrl,
                          textInputAction: TextInputAction.next,
                          decoration: const InputDecoration(
                            labelText: 'City',
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  TextFormField(
                    controller: _notesCtrl,
                    textInputAction: TextInputAction.done,
                    decoration: const InputDecoration(
                      labelText: 'Delivery notes / landmark (optional)',
                      prefixIcon: Icon(Icons.sticky_note_2_outlined),
                    ),
                  ),
                  const SizedBox(height: 8),
                  SwitchListTile.adaptive(
                    contentPadding: EdgeInsets.zero,
                    value: _isDefault,
                    activeThumbColor: p.primary,
                    onChanged: (v) => setState(() => _isDefault = v),
                    title: Text(
                      'Set as default delivery address',
                      style: TextStyle(
                        fontSize: 13.8,
                        fontWeight: FontWeight.w700,
                        color: p.ink,
                      ),
                    ),
                  ),
                  const SizedBox(height: 12),
                  Tactile3DButton(
                    label: _isEditing ? 'Save Changes' : 'Save Address',
                    icon: Icons.check_rounded,
                    loading: _saving,
                    onPressed: _submit,
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
