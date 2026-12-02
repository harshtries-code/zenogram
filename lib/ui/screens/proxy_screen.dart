import 'dart:async';

import 'package:flutter/material.dart';
import 'package:zenogram/core/errors/presentable_error.dart';
import 'package:zenogram/core/theme/app_theme.dart';
import 'package:zenogram/ui/common/frosted_app_bar.dart';
import 'package:zenogram/ui/common/glass_sheet.dart';
import 'package:zenogram/features/proxy/application/proxy_controller.dart';
import 'package:zenogram/features/proxy/domain/proxy_entry.dart';

class ProxyScreen extends StatefulWidget {
  const ProxyScreen({super.key});

  @override
  State<ProxyScreen> createState() => _ProxyScreenState();
}

class _ProxyScreenState extends State<ProxyScreen> {
  final ProxyController _controller = ProxyController.instance();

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
          'Proxy',
          style: TextStyle(
            fontSize: 17,
            fontWeight: FontWeight.w700,
            color: ext.textPrimary,
          ),
        ),
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: _controller.isBusy ? null : _openAddSheet,
        backgroundColor: ext.accentPrimary,
        icon: const Icon(Icons.add_rounded),
        label: const Text('Add proxy'),
      ),
      body: AnimatedBuilder(
        animation: _controller,
        builder: (context, _) {
          if (_controller.isLoading && _controller.proxies.isEmpty) {
            return const Center(child: CircularProgressIndicator());
          }
          final error = _controller.lastError;
          return RefreshIndicator(
            onRefresh: _controller.refresh,
            child: ListView(
              padding: const EdgeInsets.fromLTRB(16, 16, 16, 96),
              children: [
                _MasterSwitch(
                  ext: ext,
                  enabled: _controller.hasEnabledProxy,
                  busy: _controller.isBusy,
                  onChanged: _toggleMaster,
                ),
                const SizedBox(height: 12),
                if (error != null) ...[
                  _ErrorBanner(ext: ext, message: presentableError(error)),
                  const SizedBox(height: 12),
                ],
                if (_controller.proxies.isEmpty)
                  _EmptyHint(ext: ext)
                else
                  ..._controller.proxies.map(
                    (proxy) => Padding(
                      padding: const EdgeInsets.only(bottom: 8),
                      child: _ProxyTile(
                        ext: ext,
                        proxy: proxy,
                        busy: _controller.isBusy,
                        pingMs: _controller.pings[proxy.id],
                        pingKnown: _controller.pings.containsKey(proxy.id),
                        pinging: _controller.isPinging(proxy.id),
                        onSelect: () => _controller.enableProxy(proxy.id),
                        onDelete: () => _confirmDelete(proxy),
                        onPing: () => _controller.pingOne(proxy.id),
                      ),
                    ),
                  ),
              ],
            ),
          );
        },
      ),
    );
  }

  Future<void> _toggleMaster(bool enable) async {
    if (enable) {
      final proxies = _controller.proxies;
      if (proxies.isEmpty) {
        await _openAddSheet();
        return;
      }
      var recent = proxies.first;
      for (final proxy in proxies.skip(1)) {
        if (proxy.lastUsedDate > recent.lastUsedDate) {
          recent = proxy;
        }
      }
      await _controller.enableProxy(recent.id);
    } else {
      await _controller.disableAll();
    }
  }

  Future<void> _openAddSheet() async {
    final added = await showGlassSheet<bool>(
      context: context,
      isScrollControlled: true,
      builder: (context) => _AddProxySheet(controller: _controller),
    );
    if (added == true && mounted) {
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(const SnackBar(content: Text('Proxy added.')));
    }
  }

  Future<void> _confirmDelete(ProxyEntry proxy) async {
    final confirmed = await showGlassDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Remove proxy?'),
        content: Text('${proxy.kindLabel} · ${proxy.address}'),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(context).pop(true),
            child: const Text('Remove'),
          ),
        ],
      ),
    );
    if (confirmed == true) {
      await _controller.removeProxy(proxy.id);
    }
  }
}

class _MasterSwitch extends StatelessWidget {
  const _MasterSwitch({
    required this.ext,
    required this.enabled,
    required this.busy,
    required this.onChanged,
  });

  final ZThemeExtension ext;
  final bool enabled;
  final bool busy;
  final ValueChanged<bool> onChanged;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
      decoration: BoxDecoration(
        color: ext.sectionBg,
        borderRadius: BorderRadius.circular(14),
      ),
      child: Row(
        children: [
          Icon(Icons.vpn_lock_rounded, color: ext.accentPrimary),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Use proxy',
                  style: TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w600,
                    color: ext.textPrimary,
                  ),
                ),
                Text(
                  enabled
                      ? 'Telegram traffic is routed through a proxy.'
                      : 'Connect directly without a proxy.',
                  style: TextStyle(fontSize: 13, color: ext.textSecondary),
                ),
              ],
            ),
          ),
          Switch.adaptive(
            value: enabled,
            activeThumbColor: ext.accentPrimary,
            onChanged: busy ? null : onChanged,
          ),
        ],
      ),
    );
  }
}

class _ErrorBanner extends StatelessWidget {
  const _ErrorBanner({required this.ext, required this.message});

  final ZThemeExtension ext;
  final String message;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: ext.accentDanger.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(14),
      ),
      child: Text(
        message,
        style: TextStyle(
          color: ext.accentDanger,
          fontSize: 13,
          fontWeight: FontWeight.w600,
        ),
      ),
    );
  }
}

class _EmptyHint extends StatelessWidget {
  const _EmptyHint({required this.ext});

  final ZThemeExtension ext;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: ext.sectionBg,
        borderRadius: BorderRadius.circular(14),
      ),
      child: Text(
        'No proxies yet. Add one to route Telegram through '
        'SOCKS5, HTTP, or MTProto.',
        textAlign: TextAlign.center,
        style: TextStyle(color: ext.textSecondary, fontSize: 14, height: 1.4),
      ),
    );
  }
}

class _ProxyTile extends StatelessWidget {
  const _ProxyTile({
    required this.ext,
    required this.proxy,
    required this.busy,
    required this.pingMs,
    required this.pingKnown,
    required this.pinging,
    required this.onSelect,
    required this.onDelete,
    required this.onPing,
  });

  final ZThemeExtension ext;
  final ProxyEntry proxy;
  final bool busy;
  final int? pingMs;
  final bool pingKnown;
  final bool pinging;
  final VoidCallback onSelect;
  final VoidCallback onDelete;
  final VoidCallback onPing;

  @override
  Widget build(BuildContext context) {
    final baseSubtitle = proxy.username.isEmpty
        ? proxy.kindLabel
        : '${proxy.kindLabel} · ${proxy.username}';
    return Container(
      decoration: BoxDecoration(
        color: ext.sectionBg,
        borderRadius: BorderRadius.circular(14),
      ),
      child: ListTile(
        onTap: busy || proxy.isEnabled ? null : onSelect,
        leading: RadioGroup<bool>(
          groupValue: proxy.isEnabled,
          onChanged: (_) => onSelect(),
          child: Radio<bool>(
            value: true,
            activeColor: ext.accentPrimary,
            enabled: !busy && !proxy.isEnabled,
          ),
        ),
        title: Text(
          proxy.address,
          style: TextStyle(
            fontSize: 15,
            fontWeight: FontWeight.w600,
            color: ext.textPrimary,
          ),
        ),
        subtitle: Text(
          pinging
              ? '$baseSubtitle · pinging…'
              : pingKnown
              ? '$baseSubtitle · ${formatPing(pingMs)}'
              : baseSubtitle,
          style: TextStyle(fontSize: 13, color: ext.textSecondary),
        ),
        trailing: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            IconButton(
              onPressed: busy || pinging ? null : onPing,
              icon: Icon(Icons.network_ping_rounded, color: ext.textSecondary),
              tooltip: 'Ping proxy',
            ),
            IconButton(
              onPressed: busy ? null : onDelete,
              icon: Icon(Icons.delete_outline_rounded, color: ext.accentDanger),
              tooltip: 'Remove proxy',
            ),
          ],
        ),
      ),
    );
  }
}

class _AddProxySheet extends StatefulWidget {
  const _AddProxySheet({required this.controller});

  final ProxyController controller;

  @override
  State<_AddProxySheet> createState() => _AddProxySheetState();
}

class _AddProxySheetState extends State<_AddProxySheet> {
  final _serverController = TextEditingController();
  final _portController = TextEditingController();
  final _usernameController = TextEditingController();
  final _passwordController = TextEditingController();
  final _secretController = TextEditingController();

  ProxyKind _kind = ProxyKind.mtproto;
  bool _enableNow = true;
  String? _formError;
  bool _saving = false;

  @override
  void dispose() {
    _serverController.dispose();
    _portController.dispose();
    _usernameController.dispose();
    _passwordController.dispose();
    _secretController.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    final port = int.tryParse(_portController.text.trim());
    if (port == null) {
      setState(() => _formError = 'Enter a numeric port.');
      return;
    }
    setState(() {
      _formError = null;
      _saving = true;
    });
    final added = await widget.controller.addProxy(
      server: _serverController.text,
      port: port,
      kind: _kind,
      enable: _enableNow,
      username: _usernameController.text,
      password: _passwordController.text,
      secret: _secretController.text,
    );
    if (!mounted) {
      return;
    }
    if (added) {
      Navigator.of(context).pop(true);
      return;
    }
    setState(() {
      _formError = widget.controller.lastError == null
          ? 'Could not add this proxy.'
          : presentableError(widget.controller.lastError!);
      _saving = false;
    });
  }

  @override
  Widget build(BuildContext context) {
    final ext = Theme.of(context).extension<ZThemeExtension>()!;
    final bottomInset = MediaQuery.of(context).viewInsets.bottom;
    return SafeArea(
      child: SingleChildScrollView(
        padding: EdgeInsets.fromLTRB(20, 8, 20, bottomInset + 20),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              'Add proxy',
              style: TextStyle(
                fontSize: 18,
                fontWeight: FontWeight.w700,
                color: ext.textPrimary,
              ),
            ),
            const SizedBox(height: 12),
            SegmentedButton<ProxyKind>(
              segments: const [
                ButtonSegment(value: ProxyKind.mtproto, label: Text('MTProto')),
                ButtonSegment(value: ProxyKind.socks5, label: Text('SOCKS5')),
                ButtonSegment(value: ProxyKind.http, label: Text('HTTP')),
              ],
              selected: {_kind},
              onSelectionChanged: (selection) {
                setState(() {
                  _kind = selection.first;
                  _formError = null;
                });
              },
            ),
            const SizedBox(height: 12),
            TextField(
              controller: _serverController,
              decoration: const InputDecoration(
                labelText: 'Server',
                hintText: 'proxy.example.com',
                border: OutlineInputBorder(),
              ),
              keyboardType: TextInputType.url,
              textInputAction: TextInputAction.next,
            ),
            const SizedBox(height: 10),
            TextField(
              controller: _portController,
              decoration: InputDecoration(
                labelText: 'Port',
                hintText: _kind == ProxyKind.mtproto ? '443' : '1080',
                border: const OutlineInputBorder(),
              ),
              keyboardType: TextInputType.number,
              textInputAction: TextInputAction.next,
            ),
            const SizedBox(height: 10),
            if (_kind == ProxyKind.mtproto)
              TextField(
                controller: _secretController,
                decoration: const InputDecoration(
                  labelText: 'Secret',
                  border: OutlineInputBorder(),
                ),
                textInputAction: TextInputAction.done,
              )
            else ...[
              TextField(
                controller: _usernameController,
                decoration: const InputDecoration(
                  labelText: 'Username (optional)',
                  border: OutlineInputBorder(),
                ),
                textInputAction: TextInputAction.next,
              ),
              const SizedBox(height: 10),
              TextField(
                controller: _passwordController,
                decoration: const InputDecoration(
                  labelText: 'Password (optional)',
                  border: OutlineInputBorder(),
                ),
                obscureText: true,
                textInputAction: TextInputAction.done,
              ),
            ],
            CheckboxListTile(
              value: _enableNow,
              onChanged: (value) => setState(() => _enableNow = value ?? true),
              title: const Text('Enable immediately'),
              contentPadding: EdgeInsets.zero,
              controlAffinity: ListTileControlAffinity.leading,
            ),
            if (_formError != null)
              Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: Text(
                  _formError!,
                  style: TextStyle(
                    color: ext.accentDanger,
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
            FilledButton(
              onPressed: _saving ? null : _submit,
              child: Text(_saving ? 'Adding…' : 'Add proxy'),
            ),
          ],
        ),
      ),
    );
  }
}
