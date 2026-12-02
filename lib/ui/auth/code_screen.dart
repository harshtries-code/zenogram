import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:zenogram/core/theme/app_theme.dart';
import 'package:zenogram/features/auth/application/auth_controller.dart';
import 'package:zenogram/ui/auth/auth_scaffold.dart';

class CodeScreen extends StatefulWidget {
  const CodeScreen({super.key});

  @override
  State<CodeScreen> createState() => _CodeScreenState();
}

class _CodeScreenState extends State<CodeScreen> {
  static const codeLength = 5;

  final TextEditingController _codeController = TextEditingController();
  final FocusNode _focusNode = FocusNode();
  final AuthController _auth = AuthController.instance();
  Timer? _resendTimer;
  int _resendCooldownSeconds = 60;

  @override
  void initState() {
    super.initState();
    _startResendCooldown();
  }

  @override
  void dispose() {
    _resendTimer?.cancel();
    _codeController.dispose();
    _focusNode.dispose();
    super.dispose();
  }

  void _startResendCooldown() {
    _resendTimer?.cancel();
    setState(() => _resendCooldownSeconds = 60);
    _resendTimer = Timer.periodic(const Duration(seconds: 1), (timer) {
      if (!mounted) {
        timer.cancel();
        return;
      }
      if (_resendCooldownSeconds <= 1) {
        timer.cancel();
        setState(() => _resendCooldownSeconds = 0);
        return;
      }
      setState(() => _resendCooldownSeconds -= 1);
    });
  }

  Future<void> _resend() async {
    await _auth.resendCode();
    if (!mounted) {
      return;
    }
    if (_auth.lastError == null) {
      _startResendCooldown();
    }
  }

  Future<void> _submit() async {
    final code = _codeController.text.trim();
    if (code.length < codeLength) {
      return;
    }
    await _auth.submitCode(code);
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _auth,
      builder: (context, _) {
        return ZenogramAuthScaffold(
          title: 'Enter code',
          subtitle: 'Check your Telegram messages for the login code.',
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              ZenogramAuthCard(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    const AuthFieldLabel('Verification code'),
                    const SizedBox(height: 14),
                    _CodeEntryField(
                      controller: _codeController,
                      focusNode: _focusNode,
                      onChanged: (value) {
                        _auth.clearError();
                        if (value.length == codeLength && !_auth.isBusy) {
                          _submit();
                        }
                      },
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
              const SizedBox(height: 10),
              TextButton(
                onPressed: _auth.isBusy || _resendCooldownSeconds > 0
                    ? null
                    : _resend,
                child: Text(
                  _resendCooldownSeconds > 0
                      ? 'Send code again in ${_resendCooldownSeconds ~/ 60}:${(_resendCooldownSeconds % 60).toString().padLeft(2, '0')}'
                      : 'Send code again',
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}

class _CodeEntryField extends StatelessWidget {
  const _CodeEntryField({
    required this.controller,
    required this.focusNode,
    required this.onChanged,
  });

  final TextEditingController controller;
  final FocusNode focusNode;
  final ValueChanged<String> onChanged;

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: Listenable.merge([controller, focusNode]),
      builder: (context, _) {
        final ext = Theme.of(context).extension<ZThemeExtension>()!;
        final code = controller.text;
        final currentIndex = code.length.clamp(
          0,
          _CodeScreenState.codeLength - 1,
        );

        return GestureDetector(
          onTap: focusNode.requestFocus,
          child: SizedBox(
            height: 72,
            child: Stack(
              fit: StackFit.expand,
              children: [
                TextField(
                  controller: controller,
                  focusNode: focusNode,
                  autofocus: true,
                  keyboardType: TextInputType.number,
                  textInputAction: TextInputAction.done,
                  autofillHints: const [AutofillHints.oneTimeCode],
                  cursorColor: Colors.transparent,
                  style: const TextStyle(
                    color: Colors.transparent,
                    fontSize: 1,
                    height: 1,
                  ),
                  decoration: const InputDecoration(
                    border: InputBorder.none,
                    counterText: '',
                    contentPadding: EdgeInsets.zero,
                  ),
                  inputFormatters: [
                    FilteringTextInputFormatter.digitsOnly,
                    LengthLimitingTextInputFormatter(
                      _CodeScreenState.codeLength,
                    ),
                  ],
                  onChanged: onChanged,
                  onSubmitted: (_) => onChanged(controller.text),
                ),
                IgnorePointer(
                  child: Row(
                    children: List.generate(_CodeScreenState.codeLength, (
                      index,
                    ) {
                      final hasValue = index < code.length;
                      final isCurrent =
                          focusNode.hasFocus && index == currentIndex;
                      return Expanded(
                        child: Container(
                          margin: EdgeInsets.only(
                            right: index == _CodeScreenState.codeLength - 1
                                ? 0
                                : 10,
                          ),
                          decoration: BoxDecoration(
                            color: hasValue
                                ? ext.accentPrimary.withValues(alpha: 0.12)
                                : ext.surfaceRaised,
                            borderRadius: BorderRadius.circular(18),
                            border: Border.all(
                              color: hasValue
                                  ? ext.accentPrimary
                                  : isCurrent
                                  ? ext.accentPrimary.withValues(alpha: 0.45)
                                  : ext.dividerColor,
                              width: hasValue ? 1.6 : 1,
                            ),
                          ),
                          alignment: Alignment.center,
                          child: Text(
                            hasValue ? code[index] : '',
                            style: TextStyle(
                              fontSize: 24,
                              fontWeight: FontWeight.w700,
                              color: ext.textPrimary,
                            ),
                          ),
                        ),
                      );
                    }),
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}
