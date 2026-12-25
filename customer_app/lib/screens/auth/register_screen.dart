import 'package:material_ui/material_ui.dart';

import 'auth_flow_screen.dart';

/// Entry point opening the unified 3D authentication flow in Sign Up mode.
class RegisterScreen extends StatelessWidget {
  const RegisterScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return const AuthFlowScreen(initialMode: AuthMode.signUp);
  }
}
