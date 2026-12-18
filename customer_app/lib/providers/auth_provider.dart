import 'package:flutter/foundation.dart';

import '../core/utils/formatters.dart';
import '../models/customer_address_model.dart';
import '../models/user_model.dart';
import '../services/auth_service.dart';

class AuthProvider extends ChangeNotifier {
  AuthProvider({required this._authService});

  final AuthService _authService;

  UserModel? _user;
  List<CustomerAddressModel> _addresses = const [];
  bool _initializing = true;
  bool _busy = false;
  String? _error;

  UserModel? get user => _user;
  List<CustomerAddressModel> get addresses => _addresses;
  bool get isAuthenticated => _user != null;
  bool get initializing => _initializing;
  bool get busy => _busy;
  String? get error => _error;

  Future<void> initialize() async {
    _initializing = true;
    notifyListeners();
    try {
      _user = await _authService.restoreSession();
      if (_user != null) {
        _addresses = await _authService.fetchAddresses(_user!.id);
      }
    } catch (_) {
      _user = null;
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
      _user = res.user;
      if (_user != null) {
        _addresses = await _authService.fetchAddresses(_user!.id);
      }
      return true;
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
      _user = res.user;
      if (_user != null) {
        _addresses = await _authService.fetchAddresses(_user!.id);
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

  Future<void> deleteAddress(String addressId) async {
    if (_user == null) return;
    try {
      await _authService.deleteAddress(addressId);
      _addresses = await _authService.fetchAddresses(_user!.id);
      notifyListeners();
    } catch (e) {
      _error = Formatters.extractError(e);
      notifyListeners();
    }
  }

  Future<void> signOut() async {
    await _authService.signOut();
    _user = null;
    _addresses = const [];
    _error = null;
    notifyListeners();
  }

  void clearError() {
    _error = null;
    notifyListeners();
  }
}

