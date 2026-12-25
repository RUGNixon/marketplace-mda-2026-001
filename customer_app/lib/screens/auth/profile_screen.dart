import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../models/customer_address_model.dart';
import '../../providers/auth_provider.dart';
import '../../providers/cart_provider.dart';
import '../../providers/notification_provider.dart';
import '../../providers/order_provider.dart';
import '../../widgets/ambient_food_backdrop.dart';
import '../notifications/notifications_screen.dart';
import 'login_screen.dart';
import 'register_screen.dart';
import 'widgets/account_3d_widgets.dart';
import 'widgets/auth_3d_widgets.dart';

class ProfileScreen extends StatelessWidget {
  const ProfileScreen({super.key});

  Future<void> _openAddressEditor(
    BuildContext context, {
    CustomerAddressModel? existing,
  }) async {
    final auth = context.read<AuthProvider>();
    final user = auth.user;
    if (user == null) return;

    final saved = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => AddressEditorSheet(
        existing: existing,
        defaultRecipientName: user.fullName,
        defaultPhone: user.phoneNumber ?? '',
        onSave: (payload) async {
          final ok = existing == null
              ? await auth.addAddress(
                  label: payload.label,
                  recipientName: payload.recipientName,
                  phoneNumber: payload.phoneNumber,
                  addressLine: payload.addressLine,
                  city: payload.city,
                  district: payload.district,
                  deliveryNotes: payload.deliveryNotes,
                  isDefault: payload.isDefault,
                )
              : await auth.updateAddress(
                  addressId: existing.id,
                  label: payload.label,
                  recipientName: payload.recipientName,
                  phoneNumber: payload.phoneNumber,
                  addressLine: payload.addressLine,
                  city: payload.city,
                  district: payload.district,
                  deliveryNotes: payload.deliveryNotes,
                  isDefault: payload.isDefault,
                );
          if (!ok && context.mounted && auth.error != null) {
            ScaffoldMessenger.of(context).showSnackBar(
              SnackBar(content: Text(auth.error!)),
            );
          }
          return ok;
        },
      ),
    );

    if (saved == true && context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            existing == null
                ? 'Delivery address saved.'
                : 'Delivery address updated.',
          ),
        ),
      );
    }
  }

  Future<void> _confirmDeleteAddress(
    BuildContext context,
    CustomerAddressModel address,
  ) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Delete Address?'),
        content: Text(
          'Remove "${address.label}" (${address.formattedAddress}) from your saved delivery addresses?',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(
              backgroundColor: const Color(0xFFDC2626),
              foregroundColor: Colors.white,
            ),
            onPressed: () => Navigator.of(ctx).pop(true),
            child: const Text('Delete'),
          ),
        ],
      ),
    );

    if (confirmed != true || !context.mounted) return;
    final auth = context.read<AuthProvider>();
    final ok = await auth.deleteAddress(address.id);
    if (!context.mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          ok
              ? 'Address removed.'
              : (auth.error ?? 'Could not remove address.'),
        ),
      ),
    );
  }

  Future<void> _setDefaultAddress(
    BuildContext context,
    CustomerAddressModel address,
  ) async {
    final auth = context.read<AuthProvider>();
    final ok = await auth.updateAddress(
      addressId: address.id,
      label: address.label,
      recipientName: address.recipientName,
      phoneNumber: address.phoneNumber,
      addressLine: address.addressLine,
      city: address.city,
      district: address.district,
      deliveryNotes: address.deliveryNotes,
      isDefault: true,
    );
    if (!context.mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          ok
              ? '"${address.label}" set as default address.'
              : (auth.error ?? 'Could not update default address.'),
        ),
      ),
    );
  }

  Future<void> _copyEmail(BuildContext context, String email) async {
    await Clipboard.setData(ClipboardData(text: email));
    HapticFeedback.selectionClick();
    if (!context.mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('Email copied to clipboard.')),
    );
  }

  Widget _buildGuestState(BuildContext context, AuthPalette p) {
    return Center(
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(20),
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 420),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Auth3DHeroHeader(
                isSignUp: false,
                title: 'Sign in to your account',
                subtitle:
                    'Sign in or create an account to manage your saved delivery addresses, notifications, and order history.',
              ),
              const SizedBox(height: 18),
              Container(
                padding: const EdgeInsets.all(22),
                decoration: BoxDecoration(
                  color: p.cardSurface,
                  borderRadius: BorderRadius.circular(24),
                  border: Border.all(color: p.border),
                  boxShadow: [
                    BoxShadow(
                      color: p.shadowColor,
                      blurRadius: 26,
                      offset: const Offset(0, 14),
                    ),
                    BoxShadow(
                      color: p.highlightEdge,
                      blurRadius: 0,
                      offset: const Offset(0, -1),
                    ),
                  ],
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Tactile3DButton(
                      label: 'Sign In',
                      icon: Icons.login_rounded,
                      onPressed: () {
                        Navigator.of(context).push(
                          MaterialPageRoute(
                            builder: (_) => const LoginScreen(),
                          ),
                        );
                      },
                    ),
                    const SizedBox(height: 12),
                    SizedBox(
                      height: 50,
                      child: OutlinedButton.icon(
                        onPressed: () {
                          Navigator.of(context).push(
                            MaterialPageRoute(
                              builder: (_) => const RegisterScreen(),
                            ),
                          );
                        },
                        style: OutlinedButton.styleFrom(
                          foregroundColor: p.ink,
                          backgroundColor: p.inputSurface,
                          side: BorderSide(color: p.border),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(15),
                          ),
                        ),
                        icon: Icon(
                          Icons.person_add_alt_1_rounded,
                          size: 18,
                          color: p.primary,
                        ),
                        label: const Text(
                          'Create Account',
                          style: TextStyle(
                            fontSize: 14.5,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final auth = context.watch<AuthProvider>();
    final cart = context.watch<CartProvider>();
    final orders = context.watch<OrderProvider>();
    final notifs = context.watch<NotificationProvider>();
    final p = AuthPalette.of(context);

    if (!auth.isAuthenticated) {
      return DecoratedBox(
        decoration: BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [p.bgTop, p.bgBottom],
          ),
        ),
        child: AmbientFoodBackdrop(
          child: _buildGuestState(context, p),
        ),
      );
    }

    final user = auth.user!;
    final defaultAddr = auth.addresses.where((a) => a.isDefault).firstOrNull ??
        (auth.addresses.isNotEmpty ? auth.addresses.first : null);
    final contactPhone =
        (user.phoneNumber != null && user.phoneNumber!.trim().isNotEmpty)
            ? user.phoneNumber!.trim()
            : (defaultAddr?.phoneNumber ?? 'Not set yet');

    return DecoratedBox(
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [p.bgTop, p.bgBottom],
        ),
      ),
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(16, 14, 16, 92),
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 720),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                // 1. 3D Geometric Identity Hero Card
                AccountIdentityHero3D(
                  user: user,
                  unreadNotifications: notifs.unreadCount,
                  onOpenNotifications: () {
                    Navigator.of(context).push(
                      MaterialPageRoute(
                        builder: (_) => const NotificationsScreen(),
                      ),
                    );
                  },
                ),
                const SizedBox(height: 14),

                // 2. Live Activity Overview Tiles (Orders, In Cart, Addresses)
                AccountQuickStatsRow(
                  ordersCount: orders.orders.length,
                  cartUnits: cart.totalCount,
                  addressesCount: auth.addresses.length,
                ),
                const SizedBox(height: 16),

                // 3. Saved Delivery Addresses Card (Add + Edit + Delete + Set Default)
                _AccountSectionCard(
                  palette: p,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Row(
                        children: [
                          Container(
                            width: 36,
                            height: 36,
                            decoration: BoxDecoration(
                              color: p.primary.withValues(alpha: 0.14),
                              borderRadius: BorderRadius.circular(11),
                            ),
                            child: Icon(
                              Icons.location_on_outlined,
                              size: 19,
                              color: p.primary,
                            ),
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  'Saved Delivery Addresses',
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: TextStyle(
                                    fontSize: 16,
                                    fontWeight: FontWeight.w900,
                                    color: p.ink,
                                    letterSpacing: -0.2,
                                  ),
                                ),
                                Text(
                                  'Used to pre-fill checkout in one tap',
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: TextStyle(
                                    fontSize: 12,
                                    color: p.muted,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(width: 8),
                          FilledButton.icon(
                            onPressed: auth.busy
                                ? null
                                : () => _openAddressEditor(context),
                            style: FilledButton.styleFrom(
                              minimumSize: const Size(0, 48),
                              backgroundColor: p.primary,
                              foregroundColor: Colors.white,
                              iconColor: Colors.white,
                              padding:
                                  const EdgeInsets.symmetric(horizontal: 14),
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(13),
                              ),
                            ),
                            icon: const Icon(Icons.add_rounded, size: 18),
                            label: const Text(
                              'Add',
                              style: TextStyle(fontWeight: FontWeight.w800),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 14),
                      if (auth.addresses.isEmpty)
                        Container(
                          padding: const EdgeInsets.all(18),
                          decoration: BoxDecoration(
                            color: p.inputSurface,
                            borderRadius: BorderRadius.circular(18),
                            border: Border.all(color: p.border),
                          ),
                          child: Column(
                            children: [
                              Icon(
                                Icons.add_location_alt_outlined,
                                size: 32,
                                color: p.primary,
                              ),
                              const SizedBox(height: 8),
                              Text(
                                'No saved addresses yet',
                                style: TextStyle(
                                  fontSize: 14.5,
                                  fontWeight: FontWeight.w800,
                                  color: p.ink,
                                ),
                              ),
                              const SizedBox(height: 4),
                              Text(
                                'Save your home or office delivery location for faster Mobile Money checkout.',
                                textAlign: TextAlign.center,
                                style: TextStyle(
                                  fontSize: 12.5,
                                  color: p.muted,
                                  height: 1.4,
                                ),
                              ),
                            ],
                          ),
                        )
                      else
                        for (int i = 0; i < auth.addresses.length; i++) ...[
                          if (i > 0) const SizedBox(height: 12),
                          SavedAddressCard3D(
                            address: auth.addresses[i],
                            busy: auth.busy,
                            onEdit: () => _openAddressEditor(
                              context,
                              existing: auth.addresses[i],
                            ),
                            onDelete: () => _confirmDeleteAddress(
                              context,
                              auth.addresses[i],
                            ),
                            onSetDefault: () => _setDefaultAddress(
                              context,
                              auth.addresses[i],
                            ),
                          ),
                        ],
                    ],
                  ),
                ),
                const SizedBox(height: 16),

                // 4. Account Overview & Marketplace Preferences Card
                _AccountSectionCard(
                  palette: p,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Row(
                        children: [
                          Container(
                            width: 36,
                            height: 36,
                            decoration: BoxDecoration(
                              color: p.secondary.withValues(alpha: 0.14),
                              borderRadius: BorderRadius.circular(11),
                            ),
                            child: Icon(
                              Icons.badge_outlined,
                              size: 19,
                              color: p.secondary,
                            ),
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: Text(
                              'Account & Marketplace Info',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                fontSize: 16,
                                fontWeight: FontWeight.w900,
                                color: p.ink,
                                letterSpacing: -0.2,
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 14),
                      _InfoTileRow(
                        icon: Icons.email_outlined,
                        label: 'Registered email',
                        value: user.email,
                        palette: p,
                        trailing: IconButton(
                          tooltip: 'Copy email',
                          onPressed: () => _copyEmail(context, user.email),
                          icon: Icon(
                            Icons.copy_rounded,
                            size: 16,
                            color: p.primary,
                          ),
                        ),
                      ),
                      Divider(height: 16, color: p.border),
                      _InfoTileRow(
                        icon: Icons.phone_iphone_rounded,
                        label: 'Contact phone',
                        value: contactPhone,
                        palette: p,
                      ),
                      Divider(height: 16, color: p.border),
                      _InfoTileRow(
                        icon: Icons.payments_outlined,
                        label: 'Currency & payments',
                        value: 'RWF • MTN MoMo & Airtel Money',
                        palette: p,
                      ),
                      Divider(height: 16, color: p.border),
                      _InfoTileRow(
                        icon: Icons.shield_outlined,
                        label: 'Account status',
                        value: user.isActive
                            ? 'Active • Customer Protection Enabled'
                            : 'Inactive',
                        palette: p,
                      ),
                      Divider(height: 16, color: p.border),
                      // Interactive Notifications & New Arrivals shortcut (48dp+)
                      Material(
                        color: Colors.transparent,
                        child: InkWell(
                          onTap: () {
                            Navigator.of(context).push(
                              MaterialPageRoute(
                                builder: (_) => const NotificationsScreen(),
                              ),
                            );
                          },
                          borderRadius: BorderRadius.circular(12),
                          child: ConstrainedBox(
                            constraints: const BoxConstraints(minHeight: 48),
                            child: Row(
                              children: [
                                Container(
                                  width: 34,
                                  height: 34,
                                  decoration: BoxDecoration(
                                    color: p.primary.withValues(alpha: 0.12),
                                    borderRadius: BorderRadius.circular(10),
                                  ),
                                  child: Icon(
                                    Icons.notifications_active_outlined,
                                    size: 17,
                                    color: p.primary,
                                  ),
                                ),
                                const SizedBox(width: 11),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        'Notifications & New Arrivals',
                                        style: TextStyle(
                                          fontSize: 13.5,
                                          fontWeight: FontWeight.w800,
                                          color: p.ink,
                                        ),
                                      ),
                                      Text(
                                        notifs.unreadCount > 0
                                            ? '${notifs.unreadCount} unread alert${notifs.unreadCount == 1 ? '' : 's'}'
                                            : 'All caught up on order & payment alerts',
                                        style: TextStyle(
                                          fontSize: 12,
                                          color: notifs.unreadCount > 0
                                              ? p.primary
                                              : p.muted,
                                          fontWeight: notifs.unreadCount > 0
                                              ? FontWeight.w700
                                              : FontWeight.w500,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                                Icon(
                                  Icons.chevron_right_rounded,
                                  color: p.muted,
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 20),

                // 5. Tactile Sign Out Action
                SizedBox(
                  height: 52,
                  child: OutlinedButton.icon(
                    onPressed: () async {
                      await auth.signOut();
                      if (!context.mounted) return;
                      context.read<CartProvider>().clearLocal();
                      context.read<OrderProvider>().clearLocal();
                      context.read<NotificationProvider>().clearLocal();
                    },
                    style: OutlinedButton.styleFrom(
                      foregroundColor: p.error,
                      backgroundColor: p.cardSurface,
                      side: BorderSide(color: p.error.withValues(alpha: 0.45)),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(16),
                      ),
                    ),
                    icon: const Icon(Icons.logout_rounded, size: 19),
                    label: const Text(
                      'Sign Out',
                      style: TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _AccountSectionCard extends StatelessWidget {
  const _AccountSectionCard({
    required this.palette,
    required this.child,
  });

  final AuthPalette palette;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: palette.cardSurface,
        borderRadius: BorderRadius.circular(24),
        border: Border.all(color: palette.border),
        boxShadow: [
          BoxShadow(
            color: palette.shadowColor,
            blurRadius: 22,
            offset: const Offset(0, 10),
          ),
          BoxShadow(
            color: palette.highlightEdge,
            blurRadius: 0,
            offset: const Offset(0, -1),
          ),
        ],
      ),
      child: child,
    );
  }
}

class _InfoTileRow extends StatelessWidget {
  const _InfoTileRow({
    required this.icon,
    required this.label,
    required this.value,
    required this.palette,
    this.trailing,
  });

  final IconData icon;
  final String label;
  final String value;
  final AuthPalette palette;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Container(
          width: 34,
          height: 34,
          decoration: BoxDecoration(
            color: palette.grooveSurface,
            borderRadius: BorderRadius.circular(10),
          ),
          child: Icon(icon, size: 17, color: palette.muted),
        ),
        const SizedBox(width: 11),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                label,
                style: TextStyle(
                  fontSize: 11.5,
                  fontWeight: FontWeight.w600,
                  color: palette.muted,
                ),
              ),
              const SizedBox(height: 1),
              Text(
                value,
                style: TextStyle(
                  fontSize: 13.5,
                  fontWeight: FontWeight.w800,
                  color: palette.ink,
                ),
              ),
            ],
          ),
        ),
        ?trailing,
      ],
    );
  }
}
