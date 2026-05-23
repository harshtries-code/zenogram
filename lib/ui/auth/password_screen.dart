import 'package:flutter/material.dart';
import 'package:zenogram/core/theme/app_theme.dart';
import 'package:zenogram/features/auth/application/auth_controller.dart';
import 'package:zenogram/ui/auth/auth_scaffold.dart';

class PasswordScreen extends StatefulWidget {
  const PasswordScreen({super.key});

  @override
  State<PasswordScreen> createState() => _PasswordScreenState();
}

class _PasswordScreenState extends State<PasswordScreen> {
  final TextEditingController _passwordController = TextEditingController();
  final AuthController _auth = AuthController.instance();
  bool _obscure = true;

  @override
  void dispose() {
    _passwordController.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    final password = _passwordController.text;
    if (password.isEmpty) {
      return;
    }
    await _auth.submitPassword(password);
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _auth,
      builder: (context, _) {
        return ZenogramAuthScaffold(
          title: 'Two-Step Verification',
          subtitle: 'Enter your Telegram password to continue.',
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              ZenogramAuthCard(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    const AuthFieldLabel('Password'),
                    const SizedBox(height: 10),
                    _PasswordField(
                      controller: _passwordController,
                      obscure: _obscure,
                      onToggleVisibility: () =>
                          setState(() => _obscure = !_obscure),
                      onChanged: (_) => _auth.clearError(),
                      onSubmitted: (_) => _submit(),
                    ),
                  ],
                ),
              ),
              if (_auth.lastError != null) ...[
                const SizedBox(height: 14),
                AuthErrorCard(message: _auth.lastError!),
              ],
              const SizedBox(height: 16),
              ZenogramPrimaryButton(
                label: 'Continue',
                onPressed: _submit,
                isLoading: _auth.isBusy,
              ),
            ],
          ),
        );
      },
    );
  }
}

class _PasswordField extends StatelessWidget {
  const _PasswordField({
    required this.controller,
    required this.obscure,
    required this.onToggleVisibility,
    required this.onChanged,
    required this.onSubmitted,
  });

  final TextEditingController controller;
  final bool obscure;
  final VoidCallback onToggleVisibility;
  final ValueChanged<String> onChanged;
  final ValueChanged<String> onSubmitted;

  @override
  Widget build(BuildContext context) {
    final ext = Theme.of(context).extension<ZThemeExtension>()!;
    final border = OutlineInputBorder(
      borderRadius: BorderRadius.circular(18),
      borderSide: BorderSide.none,
    );

    return TextField(
      controller: controller,
      obscureText: obscure,
      textInputAction: TextInputAction.done,
      autofillHints: const [AutofillHints.password],
      style: TextStyle(
        fontSize: 18,
        fontWeight: FontWeight.w600,
        color: ext.textPrimary,
      ),
      decoration: InputDecoration(
        hintText: 'Password',
        hintStyle: TextStyle(color: ext.textSecondary),
        filled: true,
        fillColor: ext.surfaceRaised,
        border: border,
        enabledBorder: border,
        focusedBorder: border,
        suffixIcon: IconButton(
          onPressed: onToggleVisibility,
          icon: Icon(
            obscure ? Icons.visibility_outlined : Icons.visibility_off_outlined,
            color: ext.textSecondary,
          ),
        ),
      ),
      onChanged: onChanged,
      onSubmitted: onSubmitted,
    );
  }
}
