import 'package:flutter/foundation.dart';

import '../core/utils/formatters.dart';
import '../models/customer_address_model.dart';
import '../models/user_model.dart';
import '../services/auth_service.dart';

class AuthProvider extends ChangeNotifier {
  AuthProvider({required this._authService});

  final AuthService _authService;

  UserModel? _user;
  bool _hasJwtToken = false;
  List<CustomerAddressModel> _addresses = const [];
  bool _initializing = true;
  bool _busy = false;
  String? _error;

  UserModel? get user => _user;
  bool get hasJwtToken => _hasJwtToken;
  List<CustomerAddressModel> get addresses => _addresses;
  bool get isAuthenticated => _user != null && _hasJwtToken;
  bool get initializing => _initializing;
  bool get busy => _busy;
  String? get error => _error;

  Future<void> initialize() async {
    _initializing = true;
    notifyListeners();
    try {
      final restored = await _authService.restoreSession();
      final hasToken = await _authService.hasValidAccessToken();
      if (restored != null && hasToken) {
        _user = restored;
        _hasJwtToken = true;
        _addresses = await _authService.fetchAddresses(restored.id);
      } else {
        _user = null;
        _hasJwtToken = false;
        _addresses = const [];
      }
    } catch (_) {
      _user = null;
      _hasJwtToken = false;
      _addresses = const [];
    } finally {
      _initializing = false;
      notifyListeners();
    }
  }

  Future<bool> signIn(String email, String password) async {
    _busy = true;
    _error = null;
    notifyListeners();
    try {
      final res = await _authService.signIn(email: email, password: password);
      final hasToken = await _authService.hasValidAccessToken();
      if (res.user != null && hasToken) {
        _user = res.user;
        _hasJwtToken = true;
        _addresses = await _authService.fetchAddresses(_user!.id);
        return true;
      }
      _user = null;
      _hasJwtToken = false;
      _addresses = const [];
      _error = 'Authentication session token is missing.';
      return false;
    } catch (e) {
      _error = Formatters.extractError(e);
      return false;
    } finally {
      _busy = false;
      notifyListeners();
    }
  }

  Future<AuthResult> register({
    required String fullName,
    required String email,
    required String password,
    String? phoneNumber,
  }) async {
    _busy = true;
    _error = null;
    notifyListeners();
    try {
      final res = await _authService.register(
        fullName: fullName,
        email: email,
        password: password,
        phoneNumber: phoneNumber,
      );
      final hasToken = await _authService.hasValidAccessToken();
      if (res.user != null && hasToken) {
        _user = res.user;
        _hasJwtToken = true;
        _addresses = await _authService.fetchAddresses(_user!.id);
      } else {
        _user = null;
        _hasJwtToken = false;
        _addresses = const [];
      }
      return res;
    } catch (e) {
      _error = Formatters.extractError(e);
      return const AuthResult();
    } finally {
      _busy = false;
      notifyListeners();
    }
  }

  Future<bool> updateProfile({
    required String fullName,
    String? phoneNumber,
  }) async {
    if (_user == null) return false;
    _busy = true;
    _error = null;
    notifyListeners();
    try {
      _user = await _authService.updateProfile(
        userId: _user!.id,
        fullName: fullName,
        phoneNumber: phoneNumber,
      );
      return true;
    } catch (e) {
      _error = Formatters.extractError(e);
      return false;
    } finally {
      _busy = false;
      notifyListeners();
    }
  }

  Future<bool> addAddress({
    required String label,
    required String recipientName,
    required String phoneNumber,
    required String addressLine,
    String? city,
    String? district,
    String? deliveryNotes,
    bool isDefault = false,
  }) async {
    if (_user == null) return false;
    _busy = true;
    _error = null;
    notifyListeners();
    try {
      await _authService.saveAddress(
        userId: _user!.id,
        label: label,
        recipientName: recipientName,
        phoneNumber: phoneNumber,
        addressLine: addressLine,
        city: city,
        district: district,
        deliveryNotes: deliveryNotes,
        isDefault: isDefault,
      );
      _addresses = await _authService.fetchAddresses(_user!.id);
      return true;
    } catch (e) {
      _error = Formatters.extractError(e);
      return false;
    } finally {
      _busy = false;
      notifyListeners();
    }
  }

  Future<bool> updateAddress({
    required String addressId,
    required String label,
    required String recipientName,
    required String phoneNumber,
    required String addressLine,
    String? city,
    String? district,
    String? deliveryNotes,
    bool isDefault = false,
  }) async {
    if (_user == null) return false;
    _busy = true;
    _error = null;
    notifyListeners();
    try {
      await _authService.updateAddress(
        userId: _user!.id,
        addressId: addressId,
        label: label,
        recipientName: recipientName,
        phoneNumber: phoneNumber,
        addressLine: addressLine,
        city: city,
        district: district,
        deliveryNotes: deliveryNotes,
        isDefault: isDefault,
      );
      _addresses = await _authService.fetchAddresses(_user!.id);
      return true;
    } catch (e) {
      _error = Formatters.extractError(e);
      return false;
    } finally {
      _busy = false;
      notifyListeners();
    }
  }

  Future<bool> deleteAddress(String addressId) async {
    if (_user == null) return false;
    _busy = true;
    _error = null;
    notifyListeners();
    try {
      await _authService.deleteAddress(addressId);
      _addresses = await _authService.fetchAddresses(_user!.id);
      return true;
    } catch (e) {
      _error = Formatters.extractError(e);
      return false;
    } finally {
      _busy = false;
      notifyListeners();
    }
  }

  Future<void> signOut() async {
    await _authService.signOut();
    _user = null;
    _hasJwtToken = false;
    _addresses = const [];
    _error = null;
    notifyListeners();
  }

  void clearError() {
    _error = null;
    notifyListeners();
  }
}

