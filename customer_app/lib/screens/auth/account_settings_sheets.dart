import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../core/constants/app_config.dart';
import '../../models/customer_address_model.dart';
import '../../providers/auth_provider.dart';
import '../../providers/notification_provider.dart';
import '../notifications/notifications_screen.dart';
import 'auth_validators.dart';
import 'widgets/account_3d_widgets.dart';
import 'widgets/auth_3d_widgets.dart';
import 'widgets/password_strength_panel.dart';

/// 1. Personal Information Sheet (view/update full name & phone number).
class PersonalInfoSheet extends StatefulWidget {
  const PersonalInfoSheet({super.key});

  @override
  State<PersonalInfoSheet> createState() => _PersonalInfoSheetState();
}

class _PersonalInfoSheetState extends State<PersonalInfoSheet> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _nameCtrl;
  late final TextEditingController _phoneCtrl;
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    final user = context.read<AuthProvider>().user;
    _nameCtrl = TextEditingController(text: user?.fullName ?? '');
    _phoneCtrl = TextEditingController(text: user?.phoneNumber ?? '');
  }

  @override
  void dispose() {
    _nameCtrl.dispose();
    _phoneCtrl.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    if (!_formKey.currentState!.validate()) return;
    setState(() => _saving = true);
    final auth = context.read<AuthProvider>();
    final ok = await auth.updateProfile(
      fullName: _nameCtrl.text,
      phoneNumber: _phoneCtrl.text,
    );
    if (!mounted) return;
    setState(() => _saving = false);
    if (ok) {
      Navigator.of(context).pop(true);
    } else if (auth.error != null) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(auth.error!)),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final p = AuthPalette.of(context);
    final email = context.watch<AuthProvider>().user?.email ?? '';

    return _SheetContainer(
      title: 'Personal Information',
      icon: Icons.person_outline_rounded,
      child: Form(
        key: _formKey,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
              decoration: BoxDecoration(
                color: p.grooveSurface,
                borderRadius: BorderRadius.circular(14),
                border: Border.all(color: p.border),
              ),
              child: Row(
                children: [
                  Icon(Icons.email_outlined, size: 18, color: p.muted),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Registered Email',
                          style: TextStyle(
                            fontSize: 11,
                            fontWeight: FontWeight.w600,
                            color: p.muted,
                          ),
                        ),
                        Text(
                          email,
                          style: TextStyle(
                            fontSize: 13.8,
                            fontWeight: FontWeight.w700,
                            color: p.ink,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 14),
            TextFormField(
              controller: _nameCtrl,
              textInputAction: TextInputAction.next,
              decoration: const InputDecoration(
                labelText: 'Full name',
                prefixIcon: Icon(Icons.badge_outlined),
              ),
              validator: AuthValidators.validateFullName,
            ),
            const SizedBox(height: 12),
            TextFormField(
              controller: _phoneCtrl,
              keyboardType: TextInputType.phone,
              textInputAction: TextInputAction.done,
              decoration: const InputDecoration(
                labelText: 'Phone number',
                prefixIcon: Icon(Icons.phone_outlined),
              ),
            ),
            const SizedBox(height: 18),
            Tactile3DButton(
              label: 'Save Changes',
              icon: Icons.check_rounded,
              loading: _saving,
              onPressed: _save,
            ),
          ],
        ),
      ),
    );
  }
}

/// 2. Dedicated Saved Addresses Screen (Add, Edit, Delete, Set as Default).
class SavedAddressesScreen extends StatelessWidget {
  const SavedAddressesScreen({super.key});

  Future<void> _openEditor(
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

  Future<void> _confirmDelete(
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

  Future<void> _setDefault(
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

  @override
  Widget build(BuildContext context) {
    final auth = context.watch<AuthProvider>();
    final p = AuthPalette.of(context);

    return Scaffold(
      backgroundColor: p.bgBottom,
      appBar: AppBar(
        title: const Text('Saved Addresses'),
        actions: [
          Padding(
            padding: const EdgeInsets.only(right: 12),
            child: FilledButton.icon(
              onPressed: auth.busy ? null : () => _openEditor(context),
              style: FilledButton.styleFrom(
                backgroundColor: AppTheme.primary,
                foregroundColor: Colors.white,
                iconColor: Colors.white,
                minimumSize: const Size(0, 40),
                padding: const EdgeInsets.symmetric(horizontal: 12),
              ),
              icon: const Icon(Icons.add_rounded, size: 18),
              label: const Text('Add'),
            ),
          ),
        ],
      ),
      body: SafeArea(
        child: auth.addresses.isEmpty
            ? Center(
                child: Padding(
                  padding: const EdgeInsets.all(24),
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 380),
                    child: Container(
                      padding: const EdgeInsets.all(24),
                      decoration: BoxDecoration(
                        color: p.cardSurface,
                        borderRadius: BorderRadius.circular(24),
                        border: Border.all(color: p.border),
                      ),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          Icon(
                            Icons.add_location_alt_outlined,
                            size: 40,
                            color: p.primary,
                          ),
                          const SizedBox(height: 12),
                          Text(
                            'No saved addresses yet',
                            textAlign: TextAlign.center,
                            style: TextStyle(
                              fontSize: 17,
                              fontWeight: FontWeight.w800,
                              color: p.ink,
                            ),
                          ),
                          const SizedBox(height: 6),
                          Text(
                            'Save your home or office delivery location for faster checkout.',
                            textAlign: TextAlign.center,
                            style: TextStyle(fontSize: 13.5, color: p.muted),
                          ),
                          const SizedBox(height: 18),
                          Tactile3DButton(
                            label: 'Add Delivery Address',
                            icon: Icons.add_rounded,
                            onPressed: () => _openEditor(context),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              )
            : ListView.separated(
                padding: const EdgeInsets.all(16),
                itemCount: auth.addresses.length,
                separatorBuilder: (_, _) => const SizedBox(height: 12),
                itemBuilder: (context, i) {
                  final addr = auth.addresses[i];
                  return SavedAddressCard3D(
                    address: addr,
                    busy: auth.busy,
                    onEdit: () => _openEditor(context, existing: addr),
                    onDelete: () => _confirmDelete(context, addr),
                    onSetDefault: () => _setDefault(context, addr),
                  );
                },
              ),
      ),
    );
  }
}

/// 3. Payment Methods Sheet (preferred Mobile Money provider selection).
class PaymentMethodsSheet extends StatelessWidget {
  const PaymentMethodsSheet({super.key});

  @override
  Widget build(BuildContext context) {
    final auth = context.watch<AuthProvider>();
    final p = AuthPalette.of(context);
    final selected = auth.preferredPaymentProvider;

    return _SheetContainer(
      title: 'Payment Methods',
      icon: Icons.credit_card_outlined,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            'Select your preferred Mobile Money network for faster checkout.',
            style: TextStyle(fontSize: 13.2, color: p.muted, height: 1.4),
          ),
          const SizedBox(height: 14),
          _PaymentOptionTile(
            title: 'MTN Mobile Money',
            subtitle: 'Instant MoMo collection prompt (*182#)',
            accentColor: AppTheme.momoGold,
            selected: selected == 'mtn_momo',
            palette: p,
            onTap: () {
              HapticFeedback.selectionClick();
              auth.setPreferredPaymentProvider('mtn_momo');
            },
          ),
          const SizedBox(height: 10),
          _PaymentOptionTile(
            title: 'Airtel Money',
            subtitle: 'Fast Airtel Money PIN confirmation',
            accentColor: AppTheme.airtelRed,
            selected: selected == 'airtel_money',
            palette: p,
            onTap: () {
              HapticFeedback.selectionClick();
              auth.setPreferredPaymentProvider('airtel_money');
            },
          ),
          const SizedBox(height: 18),
          Tactile3DButton(
            label: 'Done',
            icon: Icons.check_rounded,
            onPressed: () => Navigator.of(context).pop(),
          ),
        ],
      ),
    );
  }
}

class _PaymentOptionTile extends StatelessWidget {
  const _PaymentOptionTile({
    required this.title,
    required this.subtitle,
    required this.accentColor,
    required this.selected,
    required this.palette,
    required this.onTap,
  });

  final String title;
  final String subtitle;
  final Color accentColor;
  final bool selected;
  final AuthPalette palette;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(16),
        child: Container(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            color: selected
                ? palette.primary.withValues(alpha: palette.isDark ? 0.16 : 0.08)
                : palette.inputSurface,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(
              color: selected ? palette.primary : palette.border,
              width: selected ? 1.6 : 1.0,
            ),
          ),
          child: Row(
            children: [
              Container(
                width: 40,
                height: 40,
                decoration: BoxDecoration(
                  color: accentColor.withValues(alpha: 0.20),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Center(
                  child: Container(
                    width: 14,
                    height: 14,
                    decoration: BoxDecoration(
                      color: accentColor,
                      shape: BoxShape.circle,
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      style: TextStyle(
                        fontSize: 14.5,
                        fontWeight: FontWeight.w800,
                        color: palette.ink,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      subtitle,
                      style: TextStyle(fontSize: 12, color: palette.muted),
                    ),
                  ],
                ),
              ),
              Icon(
                selected
                    ? Icons.check_circle_rounded
                    : Icons.radio_button_unchecked_rounded,
                color: selected ? palette.primary : palette.muted,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// 4. Help & Support Center Sheet (FAQs + Submit an Issue preview form).
class HelpSupportSheet extends StatefulWidget {
  const HelpSupportSheet({super.key});

  @override
  State<HelpSupportSheet> createState() => _HelpSupportSheetState();
}

class _HelpSupportSheetState extends State<HelpSupportSheet> {
  final _formKey = GlobalKey<FormState>();
  final _subjectCtrl = TextEditingController();
  final _detailsCtrl = TextEditingController();
  String _category = 'Order Issue';
  bool _submitted = false;

  static const _categories = [
    'Order Issue',
    'Payment',
    'Delivery',
    'Account',
  ];

  @override
  void dispose() {
    _subjectCtrl.dispose();
    _detailsCtrl.dispose();
    super.dispose();
  }

  void _submitIssue() {
    if (!_formKey.currentState!.validate()) return;
    HapticFeedback.lightImpact();
    setState(() => _submitted = true);
  }

  @override
  Widget build(BuildContext context) {
    final p = AuthPalette.of(context);

    return _SheetContainer(
      title: 'Help & Support Center',
      icon: Icons.headset_mic_outlined,
      child: _submitted
          ? Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Icon(
                  Icons.mark_email_read_outlined,
                  size: 44,
                  color: p.primary,
                ),
                const SizedBox(height: 12),
                Text(
                  'Issue Draft Recorded',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.w900,
                    color: p.ink,
                  ),
                ),
                const SizedBox(height: 6),
                Text(
                  'Thanks for reaching out about "$_category". Live support ticket routing is coming soon—our team will integrate direct ticket tracking in an upcoming update.',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    fontSize: 13.2,
                    color: p.muted,
                    height: 1.45,
                  ),
                ),
                const SizedBox(height: 18),
                Tactile3DButton(
                  label: 'Close',
                  onPressed: () => Navigator.of(context).pop(),
                ),
              ],
            )
          : Form(
              key: _formKey,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text(
                    'Need help with an order or payment? Submit an issue below.',
                    style: TextStyle(fontSize: 13, color: p.muted, height: 1.4),
                  ),
                  const SizedBox(height: 12),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: _categories.map((cat) {
                      final active = _category == cat;
                      return ChoiceChip(
                        label: Text(cat),
                        selected: active,
                        onSelected: (_) => setState(() => _category = cat),
                      );
                    }).toList(),
                  ),
                  const SizedBox(height: 12),
                  TextFormField(
                    controller: _subjectCtrl,
                    textInputAction: TextInputAction.next,
                    decoration: const InputDecoration(
                      labelText: 'Subject',
                      hintText: 'Brief summary of your issue',
                    ),
                    validator: (v) => (v == null || v.trim().length < 3)
                        ? 'Please enter a short subject'
                        : null,
                  ),
                  const SizedBox(height: 12),
                  TextFormField(
                    controller: _detailsCtrl,
                    maxLines: 3,
                    textInputAction: TextInputAction.done,
                    decoration: const InputDecoration(
                      labelText: 'Describe the issue',
                      hintText: 'Include your order number if applicable...',
                    ),
                    validator: (v) => (v == null || v.trim().length < 8)
                        ? 'Please provide a few more details'
                        : null,
                  ),
                  const SizedBox(height: 16),
                  Tactile3DButton(
                    label: 'Submit Issue',
                    icon: Icons.send_rounded,
                    onPressed: _submitIssue,
                  ),
                ],
              ),
            ),
    );
  }
}

/// 5. Notification Settings Sheet (enable/disable phone notifications).
class NotificationSettingsSheet extends StatelessWidget {
  const NotificationSettingsSheet({super.key});

  @override
  Widget build(BuildContext context) {
    final notifs = context.watch<NotificationProvider>();
    final p = AuthPalette.of(context);

    return _SheetContainer(
      title: 'Notification Settings',
      icon: Icons.notifications_none_rounded,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          SwitchListTile.adaptive(
            contentPadding: EdgeInsets.zero,
            value: notifs.phoneNotificationsEnabled,
            activeThumbColor: p.primary,
            onChanged: (enabled) => notifs.setPhoneNotificationsEnabled(enabled),
            title: Text(
              'Phone Notifications',
              style: TextStyle(
                fontSize: 15,
                fontWeight: FontWeight.w800,
                color: p.ink,
              ),
            ),
            subtitle: Text(
              notifs.phoneNotificationsEnabled
                  ? 'Receive instant alerts on your phone when payments or orders update.'
                  : 'Phone alerts are paused. You can still view alerts inside the app.',
              style: TextStyle(fontSize: 12.5, color: p.muted, height: 1.35),
            ),
          ),
          const SizedBox(height: 12),
          OutlinedButton.icon(
            onPressed: () {
              Navigator.of(context).pop();
              Navigator.of(context).push(
                MaterialPageRoute(builder: (_) => const NotificationsScreen()),
              );
            },
            style: OutlinedButton.styleFrom(
              minimumSize: const Size(0, 48),
              foregroundColor: p.ink,
              side: BorderSide(color: p.border),
            ),
            icon: Icon(Icons.notifications_active_outlined,
                size: 18, color: p.primary),
            label: const Text('View Notification History'),
          ),
        ],
      ),
    );
  }
}

/// 6. Privacy & Security Sheet (change login password).
class PrivacySecuritySheet extends StatefulWidget {
  const PrivacySecuritySheet({super.key});

  @override
  State<PrivacySecuritySheet> createState() => _PrivacySecuritySheetState();
}

class _PrivacySecuritySheetState extends State<PrivacySecuritySheet> {
  final _formKey = GlobalKey<FormState>();
  final _newPassCtrl = TextEditingController();
  final _confirmPassCtrl = TextEditingController();
  bool _obscureNew = true;
  bool _obscureConfirm = true;
  bool _saving = false;

  @override
  void dispose() {
    _newPassCtrl.dispose();
    _confirmPassCtrl.dispose();
    super.dispose();
  }

  Future<void> _updatePassword() async {
    if (!_formKey.currentState!.validate()) {
      HapticFeedback.heavyImpact();
      return;
    }
    setState(() => _saving = true);
    final auth = context.read<AuthProvider>();
    final ok = await auth.changePassword(_newPassCtrl.text);
    if (!mounted) return;
    setState(() => _saving = false);
    if (ok) {
      Navigator.of(context).pop(true);
    } else if (auth.error != null) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(auth.error!)),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final p = AuthPalette.of(context);
    final eval = AuthValidators.evaluatePassword(_newPassCtrl.text);

    return _SheetContainer(
      title: 'Privacy & Security',
      icon: Icons.lock_outline_rounded,
      child: Form(
        key: _formKey,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              'Change your account login password. Use at least 8 characters with letters, numbers, and a symbol.',
              style: TextStyle(fontSize: 13, color: p.muted, height: 1.4),
            ),
            const SizedBox(height: 14),
            TextFormField(
              controller: _newPassCtrl,
              obscureText: _obscureNew,
              textInputAction: TextInputAction.next,
              onChanged: (_) => setState(() {}),
              decoration: InputDecoration(
                labelText: 'New password',
                prefixIcon: const Icon(Icons.lock_outline_rounded),
                suffixIcon: IconButton(
                  tooltip: _obscureNew ? 'Show password' : 'Hide password',
                  onPressed: () => setState(() => _obscureNew = !_obscureNew),
                  icon: Icon(
                    _obscureNew
                        ? Icons.visibility_outlined
                        : Icons.visibility_off_outlined,
                  ),
                ),
              ),
              validator: AuthValidators.validateSignUpPassword,
            ),
            PasswordStrengthPanel(
              evaluation: eval,
              visible: _newPassCtrl.text.isNotEmpty,
            ),
            const SizedBox(height: 12),
            TextFormField(
              controller: _confirmPassCtrl,
              obscureText: _obscureConfirm,
              textInputAction: TextInputAction.done,
              decoration: InputDecoration(
                labelText: 'Confirm new password',
                prefixIcon: const Icon(Icons.lock_reset_rounded),
                suffixIcon: IconButton(
                  tooltip: _obscureConfirm ? 'Show password' : 'Hide password',
                  onPressed: () =>
                      setState(() => _obscureConfirm = !_obscureConfirm),
                  icon: Icon(
                    _obscureConfirm
                        ? Icons.visibility_outlined
                        : Icons.visibility_off_outlined,
                  ),
                ),
              ),
              validator: (v) =>
                  AuthValidators.validateConfirmPassword(v, _newPassCtrl.text),
            ),
            const SizedBox(height: 18),
            Tactile3DButton(
              label: 'Update Password',
              icon: Icons.shield_outlined,
              loading: _saving,
              onPressed: _updatePassword,
            ),
          ],
        ),
      ),
    );
  }
}

class _SheetContainer extends StatelessWidget {
  const _SheetContainer({
    required this.title,
    required this.icon,
    required this.child,
  });

  final String title;
  final IconData icon;
  final Widget child;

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
                      child: Icon(icon, color: p.primary, size: 20),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Text(
                        title,
                        style: TextStyle(
                          fontSize: 18,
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
                        onPressed: () => Navigator.of(context).pop(),
                        icon: Icon(Icons.close_rounded, color: p.muted),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 14),
                child,
              ],
            ),
          ),
        ),
      ),
    );
  }
}

