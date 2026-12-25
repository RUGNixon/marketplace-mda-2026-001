import 'package:image_picker/image_picker.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../providers/auth_provider.dart';
import '../../providers/cart_provider.dart';
import '../../providers/notification_provider.dart';
import '../../providers/order_provider.dart';
import '../../widgets/ambient_food_backdrop.dart';
import '../notifications/notifications_screen.dart';
import 'account_settings_sheets.dart';
import 'login_screen.dart';
import 'register_screen.dart';
import 'widgets/account_3d_widgets.dart';
import 'widgets/auth_3d_widgets.dart';

class ProfileScreen extends StatelessWidget {
  const ProfileScreen({super.key});

  Future<void> _pickAndUploadAvatar(BuildContext context) async {
    final source = await showModalBottomSheet<ImageSource>(
      context: context,
      backgroundColor: Colors.transparent,
      builder: (ctx) {
        final p = AuthPalette.of(ctx);
        return Material(
          color: p.cardSurface,
          shape: RoundedRectangleBorder(
            borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
            side: BorderSide(color: p.border),
          ),
          clipBehavior: Clip.antiAlias,
          child: SafeArea(
            top: false,
            child: Padding(
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 18),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Container(
                    width: 40,
                    height: 4,
                    decoration: BoxDecoration(
                      color: p.border,
                      borderRadius: BorderRadius.circular(999),
                    ),
                  ),
                  const SizedBox(height: 14),
                  Text(
                    'Update Profile Photo',
                    style: TextStyle(
                      fontSize: 17,
                      fontWeight: FontWeight.w900,
                      color: p.ink,
                    ),
                  ),
                  const SizedBox(height: 10),
                  ListTile(
                    leading: Icon(Icons.photo_library_outlined, color: p.primary),
                    title: Text(
                      'Choose from Gallery',
                      style: TextStyle(
                        fontWeight: FontWeight.w700,
                        color: p.ink,
                      ),
                    ),
                    onTap: () => Navigator.of(ctx).pop(ImageSource.gallery),
                  ),
                  ListTile(
                    leading: Icon(Icons.camera_alt_outlined, color: p.primary),
                    title: Text(
                      'Take a Photo',
                      style: TextStyle(
                        fontWeight: FontWeight.w700,
                        color: p.ink,
                      ),
                    ),
                    onTap: () => Navigator.of(ctx).pop(ImageSource.camera),
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );

    if (source == null || !context.mounted) return;

    try {
      final picker = ImagePicker();
      final picked = await picker.pickImage(
        source: source,
        maxWidth: 800,
        maxHeight: 800,
        imageQuality: 85,
      );
      if (picked == null || !context.mounted) return;

      final bytes = await picked.readAsBytes();
      if (!context.mounted) return;

      final auth = context.read<AuthProvider>();
      final ok = await auth.uploadProfilePhoto(
        bytes: bytes,
        fileName: picked.name,
      );
      if (!context.mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            ok
                ? 'Profile photo updated.'
                : (auth.error ?? 'Could not upload profile photo.'),
          ),
        ),
      );
    } catch (e) {
      if (!context.mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Could not select photo: $e')),
      );
    }
  }

  Future<void> _openPersonalInfo(BuildContext context) async {
    final updated = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => const PersonalInfoSheet(),
    );
    if (updated == true && context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Personal information updated.')),
      );
    }
  }

  void _openSavedAddresses(BuildContext context) {
    Navigator.of(context).push(
      MaterialPageRoute(builder: (_) => const SavedAddressesScreen()),
    );
  }

  Future<void> _openPaymentMethods(BuildContext context) async {
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => const PaymentMethodsSheet(),
    );
  }

  Future<void> _openHelpSupport(BuildContext context) async {
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => const HelpSupportSheet(),
    );
  }

  Future<void> _openNotificationSettings(BuildContext context) async {
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => const NotificationSettingsSheet(),
    );
  }

  Future<void> _openPrivacySecurity(BuildContext context) async {
    final changed = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => const PrivacySecuritySheet(),
    );
    if (changed == true && context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Login password updated successfully.')),
      );
    }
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
    final addressSummary = auth.addresses.isEmpty
        ? 'Add a delivery address'
        : auth.addresses.map((a) => a.label).take(3).join(', ');
    final paymentSubtitle = auth.preferredPaymentProvider == 'airtel_money'
        ? 'Airtel Money (Preferred), MTN MoMo'
        : 'MTN MoMo (Preferred), Airtel Money';
    final notifSubtitle = notifs.phoneNotificationsEnabled
        ? 'Phone alerts enabled'
        : 'Phone alerts disabled';

    return DecoratedBox(
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [p.bgTop, p.bgBottom],
        ),
      ),
      child: SingleChildScrollView(
        padding: EdgeInsets.fromLTRB(
          16,
          14,
          16,
          28 + MediaQuery.paddingOf(context).bottom,
        ),
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 720),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                // 1. Profile Hero Card (warm gradient, circular photo + camera, name, email, verified badge, notifications bell)
                AccountIdentityHero3D(
                  user: user,
                  unreadNotifications: notifs.unreadCount,
                  uploadingAvatar: auth.uploadingAvatar,
                  onChangeAvatar: () => _pickAndUploadAvatar(context),
                  onOpenNotifications: () {
                    Navigator.of(context).push(
                      MaterialPageRoute(
                        builder: (_) => const NotificationsScreen(),
                      ),
                    );
                  },
                ),
                const SizedBox(height: 14),

                // 2. Unchanged 3 Stat Widgets (Orders, In Cart, Addresses)
                AccountQuickStatsRow(
                  ordersCount: orders.orders.length,
                  cartUnits: cart.totalCount,
                  addressesCount: auth.addresses.length,
                ),
                const SizedBox(height: 22),

                // 3. Account Settings
                _SectionHeader(title: 'Account Settings', palette: p),
                const SizedBox(height: 8),
                _SettingsGroupCard(
                  palette: p,
                  children: [
                    _SettingsNavRow(
                      icon: Icons.person_outline_rounded,
                      title: 'Personal Information',
                      palette: p,
                      onTap: () => _openPersonalInfo(context),
                    ),
                    _SettingsDivider(palette: p),
                    _SettingsNavRow(
                      icon: Icons.location_on_outlined,
                      title: 'Saved Addresses',
                      subtitle: addressSummary,
                      palette: p,
                      onTap: () => _openSavedAddresses(context),
                    ),
                    _SettingsDivider(palette: p),
                    _SettingsNavRow(
                      icon: Icons.credit_card_outlined,
                      title: 'Payment Methods',
                      subtitle: paymentSubtitle,
                      palette: p,
                      onTap: () => _openPaymentMethods(context),
                    ),
                  ],
                ),
                const SizedBox(height: 22),

                // 4. Support & Legal
                _SectionHeader(title: 'Support & Legal', palette: p),
                const SizedBox(height: 8),
                _SettingsGroupCard(
                  palette: p,
                  children: [
                    _SettingsNavRow(
                      icon: Icons.headset_mic_outlined,
                      title: 'Help & Support Center',
                      subtitle: 'FAQs, Submit an Issue',
                      palette: p,
                      onTap: () => _openHelpSupport(context),
                    ),
                    _SettingsDivider(palette: p),
                    _SettingsNavRow(
                      icon: Icons.notifications_none_rounded,
                      title: 'Notification Settings',
                      subtitle: notifSubtitle,
                      palette: p,
                      onTap: () => _openNotificationSettings(context),
                    ),
                    _SettingsDivider(palette: p),
                    _SettingsNavRow(
                      icon: Icons.lock_outline_rounded,
                      title: 'Privacy & Security',
                      subtitle: 'Change login password',
                      palette: p,
                      onTap: () => _openPrivacySecurity(context),
                    ),
                  ],
                ),
                const SizedBox(height: 22),

                // 5. Sign Out Button
                Container(
                  decoration: BoxDecoration(
                    color: p.cardSurface,
                    borderRadius: BorderRadius.circular(18),
                    border: Border.all(color: p.border),
                    boxShadow: [
                      BoxShadow(
                        color: p.shadowColor,
                        blurRadius: 14,
                        offset: const Offset(0, 6),
                      ),
                    ],
                  ),
                  child: Material(
                    color: Colors.transparent,
                    child: InkWell(
                      borderRadius: BorderRadius.circular(18),
                      onTap: () async {
                        await auth.signOut();
                        if (!context.mounted) return;
                        context.read<CartProvider>().clearLocal();
                        context.read<OrderProvider>().clearLocal();
                        context.read<NotificationProvider>().clearLocal();
                      },
                      child: ConstrainedBox(
                        constraints: const BoxConstraints(minHeight: 54),
                        child: Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 18),
                          child: Row(
                            children: [
                              Icon(
                                Icons.logout_rounded,
                                size: 20,
                                color: p.error,
                              ),
                              const SizedBox(width: 12),
                              Expanded(
                                child: Text(
                                  'Sign Out',
                                  style: TextStyle(
                                    fontSize: 15,
                                    fontWeight: FontWeight.w800,
                                    color: p.error,
                                  ),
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

class _SectionHeader extends StatelessWidget {
  const _SectionHeader({required this.title, required this.palette});

  final String title;
  final AuthPalette palette;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(left: 4),
      child: Text(
        title,
        style: TextStyle(
          fontSize: 15.5,
          fontWeight: FontWeight.w800,
          color: palette.ink,
          letterSpacing: -0.2,
        ),
      ),
    );
  }
}

class _SettingsGroupCard extends StatelessWidget {
  const _SettingsGroupCard({
    required this.palette,
    required this.children,
  });

  final AuthPalette palette;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        color: palette.cardSurface,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: palette.border),
        boxShadow: [
          BoxShadow(
            color: palette.shadowColor,
            blurRadius: 18,
            offset: const Offset(0, 8),
          ),
        ],
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(20),
        child: Column(children: children),
      ),
    );
  }
}

class _SettingsDivider extends StatelessWidget {
  const _SettingsDivider({required this.palette});

  final AuthPalette palette;

  @override
  Widget build(BuildContext context) {
    return Divider(
      height: 1,
      thickness: 1,
      indent: 54,
      color: palette.border,
    );
  }
}

class _SettingsNavRow extends StatelessWidget {
  const _SettingsNavRow({
    required this.icon,
    required this.title,
    this.subtitle,
    required this.palette,
    required this.onTap,
  });

  final IconData icon;
  final String title;
  final String? subtitle;
  final AuthPalette palette;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onTap,
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: 58),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
            child: Row(
              children: [
                Icon(icon, size: 22, color: palette.ink),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        title,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 15,
                          fontWeight: FontWeight.w700,
                          color: palette.ink,
                        ),
                      ),
                      if (subtitle != null && subtitle!.isNotEmpty) ...[
                        const SizedBox(height: 2),
                        Text(
                          subtitle!,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: 12.5,
                            color: palette.muted,
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
                const SizedBox(width: 8),
                Icon(
                  Icons.chevron_right_rounded,
                  size: 20,
                  color: palette.muted,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
