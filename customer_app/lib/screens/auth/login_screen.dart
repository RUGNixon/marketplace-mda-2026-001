import 'package:material_ui/material_ui.dart';

import 'auth_flow_screen.dart';

/// Entry point opening the unified 3D authentication flow in Sign In mode.
class LoginScreen extends StatelessWidget {
  const LoginScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return const AuthFlowScreen(initialMode: AuthMode.signIn);
  }
}
