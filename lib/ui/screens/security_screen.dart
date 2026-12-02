import 'dart:async';

import 'package:flutter/material.dart';
import 'package:zenogram/ui/common/frosted_app_bar.dart';
import 'package:zenogram/ui/common/glass_sheet.dart';
import 'package:zenogram/core/errors/presentable_error.dart';
import 'package:zenogram/core/theme/app_theme.dart';
import 'package:zenogram/features/security/application/security_controller.dart';
import 'package:zenogram/features/security/domain/password_state_info.dart';

class SecurityScreen extends StatefulWidget {
  const SecurityScreen({super.key});

  @override
  State<SecurityScreen> createState() => _SecurityScreenState();
}

class _SecurityScreenState extends State<SecurityScreen> {
  final SecurityController _controller = SecurityController.instance();

  @override
  void initState() {
    super.initState();
    unawaited(_controller.refresh());
  }

  @override
  Widget build(BuildContext context) {
    final ext = Theme.of(context).extension<ZThemeExtension>()!;
    return Scaffold(
      backgroundColor: ext.windowBgGrey,
      appBar: FrostedAppBar(
        title: Text(
          'Two-Step Verification',
          style: TextStyle(
            fontSize: 17,
            fontWeight: FontWeight.w700,
            color: ext.textPrimary,
          ),
        ),
      ),
      body: AnimatedBuilder(
        animation: _controller,
        builder: (context, _) {
          if (_controller.isLoading && _controller.state == null) {
            return const Center(child: CircularProgressIndicator());
          }
          final error = _controller.lastError;
          final state = _controller.state;
          if (state == null) {
            return Center(
              child: Padding(
                padding: const EdgeInsets.all(24),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(
                      Icons.lock_outline_rounded,
                      size: 48,
                      color: ext.textSecondary,
                    ),
                    const SizedBox(height: 12),
                    Text(
                      error == null
                          ? 'Could not load verification state.'
                          : presentableError(error),
                      textAlign: TextAlign.center,
                      style: TextStyle(color: ext.textSecondary, fontSize: 14),
                    ),
                    const SizedBox(height: 12),
                    FilledButton(
                      onPressed: _controller.refresh,
                      child: const Text('Retry'),
                    ),
                  ],
                ),
              ),
            );
          }
          return ListView(
            padding: const EdgeInsets.fromLTRB(16, 16, 16, 32),
            children: [
              _StatusCard(ext: ext, state: state),
              const SizedBox(height: 12),
              if (!state.hasPassword)
                FilledButton.icon(
                  onPressed: _controller.isBusy
                      ? null
                      : () => _openPasswordDialog(hasPassword: false),
                  icon: const Icon(Icons.add_rounded),
                  label: const Text('Set password'),
                )
              else ...[
                FilledButton.tonalIcon(
                  onPressed: _controller.isBusy
                      ? null
                      : () => _openPasswordDialog(hasPassword: true),
                  icon: const Icon(Icons.edit_rounded),
                  label: const Text('Change password'),
                ),
                const SizedBox(height: 8),
                OutlinedButton.icon(
                  onPressed: _controller.isBusy ? null : _openRemoveDialog,
                  icon: Icon(
                    Icons.delete_outline_rounded,
                    color: ext.accentDanger,
                  ),
                  label: Text(
                    'Remove password',
                    style: TextStyle(color: ext.accentDanger),
                  ),
                ),
                const SizedBox(height: 16),
                _RecoverySection(
                  ext: ext,
                  state: state,
                  busy: _controller.isBusy,
                  onSetEmail: _openRecoveryEmailDialog,
                  onEnterCode: _openRecoveryCodeDialog,
                  onCancelVerification: _cancelRecoveryVerification,
                ),
              ],
            ],
          );
        },
      ),
    );
  }

  Future<void> _openPasswordDialog({required bool hasPassword}) async {
    final saved = await showGlassDialog<bool>(
      context: context,
      builder: (context) =>
          _PasswordDialog(controller: _controller, hasPassword: hasPassword),
    );
    if (saved == true && mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            hasPassword ? 'Password updated.' : 'Password enabled.',
          ),
        ),
      );
    }
  }

  Future<void> _openRecoveryEmailDialog() async {
    final started = await showGlassDialog<bool>(
      context: context,
      builder: (context) => _RecoveryEmailDialog(controller: _controller),
    );
    if (started == true && mounted) {
      final pattern =
          _controller.state?.pendingRecoveryEmailPattern ?? 'your email';
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Confirmation code sent to $pattern.')),
      );
      await _openRecoveryCodeDialog();
    }
  }

  Future<void> _openRecoveryCodeDialog() async {
    final confirmed = await showGlassDialog<bool>(
      context: context,
      builder: (context) => _RecoveryCodeDialog(controller: _controller),
    );
    if (confirmed == true && mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Recovery email confirmed.')),
      );
    }
  }

  Future<void> _cancelRecoveryVerification() async {
    final cancelled = await _controller.cancelRecoveryEmail();
    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            cancelled
                ? 'Email verification cancelled.'
                : presentableError(
                    _controller.lastError ?? 'Something went wrong.',
                  ),
          ),
        ),
      );
    }
  }

  Future<void> _openRemoveDialog() async {
    final removed = await showGlassDialog<bool>(
      context: context,
      builder: (context) => _RemovePasswordDialog(controller: _controller),
    );
    if (removed == true && mounted) {
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(const SnackBar(content: Text('Password removed.')));
    }
  }
}

class _StatusCard extends StatelessWidget {
  const _StatusCard({required this.ext, required this.state});

  final ZThemeExtension ext;
  final PasswordStateInfo state;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: ext.sectionBg,
        borderRadius: BorderRadius.circular(14),
      ),
      child: Row(
        children: [
          Container(
            width: 44,
            height: 44,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: (state.hasPassword ? ext.accentSuccess : ext.textSecondary)
                  .withValues(alpha: 0.15),
            ),
            child: Icon(
              state.hasPassword ? Icons.lock_rounded : Icons.lock_open_rounded,
              color: state.hasPassword ? ext.accentSuccess : ext.textSecondary,
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  state.hasPassword ? 'Enabled' : 'Disabled',
                  style: TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.w700,
                    color: ext.textPrimary,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  state.hasPassword
                      ? 'Recovery email: ${state.hasRecoveryEmailAddress ? 'set' : 'not set'}'
                      : 'Add a password to protect your account on new devices.',
                  style: TextStyle(fontSize: 13, color: ext.textSecondary),
                ),
                if (state.hasPassword && state.hint.isNotEmpty)
                  Text(
                    'Hint: ${state.hint}',
                    style: TextStyle(fontSize: 13, color: ext.textSecondary),
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _RecoverySection extends StatelessWidget {
  const _RecoverySection({
    required this.ext,
    required this.state,
    required this.busy,
    required this.onSetEmail,
    required this.onEnterCode,
    required this.onCancelVerification,
  });

  final ZThemeExtension ext;
  final PasswordStateInfo state;
  final bool busy;
  final VoidCallback onSetEmail;
  final VoidCallback onEnterCode;
  final VoidCallback onCancelVerification;

  @override
  Widget build(BuildContext context) {
    final pattern = state.pendingRecoveryEmailPattern;
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: ext.sectionBg,
        borderRadius: BorderRadius.circular(14),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Recovery email',
            style: TextStyle(
              fontSize: 15,
              fontWeight: FontWeight.w700,
              color: ext.textPrimary,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            pattern != null
                ? 'Code sent to $pattern. Enter it to finish.'
                : state.hasRecoveryEmailAddress
                ? 'A recovery email is set. Change it any time.'
                : 'No recovery email. Add one so you can reset a '
                      'forgotten password.',
            style: TextStyle(fontSize: 13, color: ext.textSecondary),
          ),
          const SizedBox(height: 12),
          if (pattern != null) ...[
            FilledButton.icon(
              onPressed: busy ? null : onEnterCode,
              icon: const Icon(Icons.mark_email_read_rounded),
              label: const Text('Enter code'),
            ),
            const SizedBox(height: 8),
            TextButton(
              onPressed: busy ? null : onCancelVerification,
              child: const Text('Cancel verification'),
            ),
          ] else
            FilledButton.tonalIcon(
              onPressed: busy ? null : onSetEmail,
              icon: const Icon(Icons.email_rounded),
              label: Text(
                state.hasRecoveryEmailAddress
                    ? 'Change recovery email'
                    : 'Set recovery email',
              ),
            ),
        ],
      ),
    );
  }
}

class _RecoveryEmailDialog extends StatefulWidget {
  const _RecoveryEmailDialog({required this.controller});

  final SecurityController controller;

  @override
  State<_RecoveryEmailDialog> createState() => _RecoveryEmailDialogState();
}

class _RecoveryEmailDialogState extends State<_RecoveryEmailDialog> {
  final _passwordController = TextEditingController();
  final _emailController = TextEditingController();

  String? _error;
  bool _saving = false;

  @override
  void dispose() {
    _passwordController.dispose();
    _emailController.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (_passwordController.text.isEmpty) {
      setState(() => _error = 'Enter your current password.');
      return;
    }
    final email = _emailController.text.trim();
    if (!_looksLikeEmail(email)) {
      setState(() => _error = 'Enter a valid email address.');
      return;
    }
    setState(() {
      _error = null;
      _saving = true;
    });
    final started = await widget.controller.startRecoveryEmail(
      password: _passwordController.text,
      email: email,
    );
    if (!mounted) {
      return;
    }
    if (started) {
      Navigator.of(context).pop(true);
      return;
    }
    setState(() {
      _error = widget.controller.lastError == null
          ? 'Could not send a confirmation code.'
          : presentableError(widget.controller.lastError!);
      _saving = false;
    });
  }

  bool _looksLikeEmail(String value) {
    final parts = value.split('@');
    return parts.length == 2 &&
        parts.first.isNotEmpty &&
        parts.last.contains('.') &&
        !parts.last.startsWith('.') &&
        !parts.last.endsWith('.');
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('Recovery email'),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          TextField(
            controller: _passwordController,
            decoration: const InputDecoration(
              labelText: 'Current password',
              border: OutlineInputBorder(),
            ),
            obscureText: true,
            textInputAction: TextInputAction.next,
          ),
          const SizedBox(height: 10),
          TextField(
            controller: _emailController,
            decoration: const InputDecoration(
              labelText: 'Email address',
              border: OutlineInputBorder(),
            ),
            keyboardType: TextInputType.emailAddress,
            textInputAction: TextInputAction.done,
          ),
          if (_error != null)
            Padding(
              padding: const EdgeInsets.only(top: 8),
              child: Text(
                _error!,
                style: TextStyle(
                  color: Theme.of(context).colorScheme.error,
                  fontSize: 13,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
        ],
      ),
      actions: [
        TextButton(
          onPressed: _saving ? null : () => Navigator.of(context).pop(false),
          child: const Text('Cancel'),
        ),
        FilledButton(
          onPressed: _saving ? null : _submit,
          child: Text(_saving ? 'Sending…' : 'Send code'),
        ),
      ],
    );
  }
}

class _RecoveryCodeDialog extends StatefulWidget {
  const _RecoveryCodeDialog({required this.controller});

  final SecurityController controller;

  @override
  State<_RecoveryCodeDialog> createState() => _RecoveryCodeDialogState();
}

class _RecoveryCodeDialogState extends State<_RecoveryCodeDialog> {
  final _codeController = TextEditingController();

  String? _error;
  bool _saving = false;
  bool _resending = false;

  @override
  void dispose() {
    _codeController.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (_codeController.text.trim().isEmpty) {
      setState(() => _error = 'Enter the confirmation code.');
      return;
    }
    setState(() {
      _error = null;
      _saving = true;
    });
    final confirmed = await widget.controller.confirmRecoveryEmail(
      _codeController.text,
    );
    if (!mounted) {
      return;
    }
    if (confirmed) {
      Navigator.of(context).pop(true);
      return;
    }
    setState(() {
      _error = widget.controller.lastError == null
          ? 'That code did not work.'
          : presentableError(widget.controller.lastError!);
      _saving = false;
    });
  }

  Future<void> _resend() async {
    setState(() {
      _error = null;
      _resending = true;
    });
    final resent = await widget.controller.resendRecoveryEmailCode();
    if (!mounted) {
      return;
    }
    setState(() {
      _resending = false;
      if (!resent) {
        _error = widget.controller.lastError == null
            ? 'Could not resend the code.'
            : presentableError(widget.controller.lastError!);
      }
    });
    if (resent && mounted) {
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(const SnackBar(content: Text('Code resent.')));
    }
  }

  @override
  Widget build(BuildContext context) {
    final pattern =
        widget.controller.state?.pendingRecoveryEmailPattern ?? 'your email';
    final length = widget.controller.state?.pendingRecoveryCodeLength ?? 0;
    return AlertDialog(
      title: const Text('Confirm email'),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text('Enter the code sent to $pattern.'),
          const SizedBox(height: 12),
          TextField(
            controller: _codeController,
            decoration: const InputDecoration(
              labelText: 'Confirmation code',
              border: OutlineInputBorder(),
            ),
            keyboardType: TextInputType.number,
            maxLength: length > 0 ? length : null,
            textInputAction: TextInputAction.done,
          ),
          if (_error != null)
            Padding(
              padding: const EdgeInsets.only(top: 8),
              child: Text(
                _error!,
                style: TextStyle(
                  color: Theme.of(context).colorScheme.error,
                  fontSize: 13,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
        ],
      ),
      actions: [
        TextButton(
          onPressed: (_saving || _resending)
              ? null
              : () => Navigator.of(context).pop(false),
          child: const Text('Later'),
        ),
        TextButton(
          onPressed: (_saving || _resending) ? null : _resend,
          child: Text(_resending ? 'Resending…' : 'Resend'),
        ),
        FilledButton(
          onPressed: (_saving || _resending) ? null : _submit,
          child: Text(_saving ? 'Checking…' : 'Confirm'),
        ),
      ],
    );
  }
}

class _PasswordDialog extends StatefulWidget {
  const _PasswordDialog({required this.controller, required this.hasPassword});

  final SecurityController controller;
  final bool hasPassword;

  @override
  State<_PasswordDialog> createState() => _PasswordDialogState();
}

class _PasswordDialogState extends State<_PasswordDialog> {
  final _oldController = TextEditingController();
  final _newController = TextEditingController();
  final _confirmController = TextEditingController();
  final _hintController = TextEditingController();

  String? _error;
  bool _saving = false;

  @override
  void dispose() {
    _oldController.dispose();
    _newController.dispose();
    _confirmController.dispose();
    _hintController.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (widget.hasPassword && _oldController.text.isEmpty) {
      setState(() => _error = 'Enter your current password.');
      return;
    }
    if (_newController.text.isEmpty) {
      setState(() => _error = 'Enter a new password.');
      return;
    }
    if (_newController.text != _confirmController.text) {
      setState(() => _error = 'Passwords do not match.');
      return;
    }
    setState(() {
      _error = null;
      _saving = true;
    });
    final saved = await widget.controller.savePassword(
      oldPassword: widget.hasPassword ? _oldController.text : '',
      newPassword: _newController.text,
      hint: _hintController.text.trim(),
    );
    if (!mounted) {
      return;
    }
    if (saved) {
      Navigator.of(context).pop(true);
      return;
    }
    setState(() {
      _error = widget.controller.lastError == null
          ? 'Could not save this password.'
          : presentableError(widget.controller.lastError!);
      _saving = false;
    });
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: Text(widget.hasPassword ? 'Change password' : 'Set password'),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (widget.hasPassword) ...[
              TextField(
                controller: _oldController,
                decoration: const InputDecoration(
                  labelText: 'Current password',
                  border: OutlineInputBorder(),
                ),
                obscureText: true,
                textInputAction: TextInputAction.next,
              ),
              const SizedBox(height: 10),
            ],
            TextField(
              controller: _newController,
              decoration: const InputDecoration(
                labelText: 'New password',
                border: OutlineInputBorder(),
              ),
              obscureText: true,
              textInputAction: TextInputAction.next,
            ),
            const SizedBox(height: 10),
            TextField(
              controller: _confirmController,
              decoration: const InputDecoration(
                labelText: 'Confirm new password',
                border: OutlineInputBorder(),
              ),
              obscureText: true,
              textInputAction: TextInputAction.next,
            ),
            const SizedBox(height: 10),
            TextField(
              controller: _hintController,
              decoration: const InputDecoration(
                labelText: 'Hint (optional)',
                border: OutlineInputBorder(),
              ),
              textInputAction: TextInputAction.done,
            ),
            if (_error != null)
              Padding(
                padding: const EdgeInsets.only(top: 8),
                child: Text(
                  _error!,
                  style: TextStyle(
                    color: Theme.of(context).colorScheme.error,
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: _saving ? null : () => Navigator.of(context).pop(false),
          child: const Text('Cancel'),
        ),
        FilledButton(
          onPressed: _saving ? null : _submit,
          child: Text(_saving ? 'Saving…' : 'Save'),
        ),
      ],
    );
  }
}

class _RemovePasswordDialog extends StatefulWidget {
  const _RemovePasswordDialog({required this.controller});

  final SecurityController controller;

  @override
  State<_RemovePasswordDialog> createState() => _RemovePasswordDialogState();
}

class _RemovePasswordDialogState extends State<_RemovePasswordDialog> {
  final _oldController = TextEditingController();

  String? _error;
  bool _saving = false;

  @override
  void dispose() {
    _oldController.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (_oldController.text.isEmpty) {
      setState(() => _error = 'Enter your current password.');
      return;
    }
    setState(() {
      _error = null;
      _saving = true;
    });
    final removed = await widget.controller.removePassword(_oldController.text);
    if (!mounted) {
      return;
    }
    if (removed) {
      Navigator.of(context).pop(true);
      return;
    }
    setState(() {
      _error = widget.controller.lastError == null
          ? 'Could not remove this password.'
          : presentableError(widget.controller.lastError!);
      _saving = false;
    });
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('Remove password?'),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Text(
            'Two-step verification will be turned off. Enter your '
            'current password to confirm.',
          ),
          const SizedBox(height: 12),
          TextField(
            controller: _oldController,
            decoration: const InputDecoration(
              labelText: 'Current password',
              border: OutlineInputBorder(),
            ),
            obscureText: true,
            textInputAction: TextInputAction.done,
          ),
          if (_error != null)
            Padding(
              padding: const EdgeInsets.only(top: 8),
              child: Text(
                _error!,
                style: TextStyle(
                  color: Theme.of(context).colorScheme.error,
                  fontSize: 13,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
        ],
      ),
      actions: [
        TextButton(
          onPressed: _saving ? null : () => Navigator.of(context).pop(false),
          child: const Text('Cancel'),
        ),
        FilledButton(
          onPressed: _saving ? null : _submit,
          child: Text(_saving ? 'Removing…' : 'Remove'),
        ),
      ],
    );
  }
}
