import 'dart:io';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:qr_flutter/qr_flutter.dart';
import 'package:zenogram/core/errors/presentable_error.dart';
import 'package:zenogram/core/theme/app_theme.dart';
import 'package:zenogram/features/contacts/domain/new_chat_form.dart';
import 'package:zenogram/ui/common/glass_sheet.dart';
import 'package:zenogram/features/profile/application/profile_controller.dart';
import 'package:zenogram/features/profile/domain/profile_info.dart';
import 'package:zenogram/ui/shell/widgets/zenogram_app_bar.dart';

class ProfileScreen extends StatefulWidget {
  const ProfileScreen({super.key});

  @override
  State<ProfileScreen> createState() => _ProfileScreenState();
}

class _ProfileScreenState extends State<ProfileScreen> {
  final ProfileController _controller = ProfileController.instance();

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _controller.refresh();
    });
  }

  @override
  Widget build(BuildContext context) {
    final ext = Theme.of(context).extension<ZThemeExtension>()!;

    return AnimatedBuilder(
      animation: _controller,
      builder: (context, _) {
        final profile = _controller.profile;
        final topPad = MediaQuery.of(context).padding.top + 56;
        return Scaffold(
          backgroundColor: ext.windowBgGrey,
          extendBodyBehindAppBar: true,
          appBar: const ZenogramAppBar(showTransferPill: false),
          body: _controller.isLoading && profile == null
              ? Center(
                  child: CircularProgressIndicator(color: ext.accentPrimary),
                )
              : profile == null
              ? Center(
                  child: Padding(
                    padding: const EdgeInsets.all(24),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          presentableError(
                            _controller.lastError ?? 'Something went wrong.',
                          ),
                          textAlign: TextAlign.center,
                          style: TextStyle(
                            color: ext.textSecondary,
                            fontSize: 14,
                          ),
                        ),
                        const SizedBox(height: 16),
                        FilledButton(
                          onPressed: _controller.refresh,
                          child: const Text('Try again'),
                        ),
                      ],
                    ),
                  ),
                )
              : _ProfileBody(
                  ext: ext,
                  profile: profile,
                  topPad: topPad,
                  busy: _controller.isBusy,
                  onEditName: () => _editName(context, profile),
                  onEditBio: () => _editBio(context, profile),
                  onEditUsername: () => _editUsername(context, profile),
                  onEditBirthday: () => _editBirthday(context, profile),
                  onShareQr: () => _shareQr(context, profile),
                  onPhotoTap: () => _photoSheet(context, profile),
                ),
        );
      },
    );
  }

  Future<void> _editName(BuildContext context, ProfileInfo profile) async {
    final firstController = TextEditingController(text: profile.firstName);
    final lastController = TextEditingController(text: profile.lastName);
    try {
      await _runEditNameDialog(context, firstController, lastController);
    } finally {
      firstController.dispose();
      lastController.dispose();
    }
  }

  Future<void> _runEditNameDialog(
    BuildContext context,
    TextEditingController firstController,
    TextEditingController lastController,
  ) async {
    final saved = await showGlassDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Edit name'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
              controller: firstController,
              autofocus: true,
              maxLength: 64,
              textCapitalization: TextCapitalization.words,
              decoration: const InputDecoration(labelText: 'First name'),
            ),
            TextField(
              controller: lastController,
              maxLength: 64,
              textCapitalization: TextCapitalization.words,
              decoration: const InputDecoration(labelText: 'Last name'),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () {
              if (firstController.text.trim().isEmpty) {
                ScaffoldMessenger.of(dialogContext).showSnackBar(
                  const SnackBar(content: Text('First name is required.')),
                );
                return;
              }
              Navigator.of(dialogContext).pop(true);
            },
            child: const Text('Save'),
          ),
        ],
      ),
    );
    if (saved != true || !context.mounted) {
      return;
    }
    final ok = await _controller.saveName(
      firstController.text,
      lastController.text,
    );
    if (context.mounted && !ok) {
      _showError(context);
    }
  }

  Future<void> _editBio(BuildContext context, ProfileInfo profile) async {
    final bioController = TextEditingController(text: profile.bio);
    try {
      await _runEditBioDialog(context, bioController);
    } finally {
      bioController.dispose();
    }
  }

  Future<void> _runEditBioDialog(
    BuildContext context,
    TextEditingController bioController,
  ) async {
    final saved = await showGlassDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Edit bio'),
        content: TextField(
          controller: bioController,
          autofocus: true,
          maxLength: 255,
          maxLines: 4,
          decoration: const InputDecoration(
            labelText: 'Bio',
            hintText: 'A few words about you',
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(dialogContext).pop(true),
            child: const Text('Save'),
          ),
        ],
      ),
    );
    if (saved != true || !context.mounted) {
      return;
    }
    final ok = await _controller.saveBio(bioController.text);
    if (context.mounted && !ok) {
      _showError(context);
    }
  }

  Future<void> _editUsername(BuildContext context, ProfileInfo profile) async {
    final usernameController = TextEditingController(text: profile.username);
    try {
      final saved = await showGlassDialog<bool>(
        context: context,
        builder: (dialogContext) => AlertDialog(
          title: const Text('Username'),
          content: TextField(
            controller: usernameController,
            autofocus: true,
            maxLength: 32,
            decoration: const InputDecoration(
              labelText: 'Username',
              hintText: '@username',
              prefixText: '@',
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(dialogContext).pop(false),
              child: const Text('Cancel'),
            ),
            FilledButton(
              onPressed: () {
                final error = validateUsername(usernameController.text);
                if (error != null) {
                  ScaffoldMessenger.of(
                    dialogContext,
                  ).showSnackBar(SnackBar(content: Text(error)));
                  return;
                }
                Navigator.of(dialogContext).pop(true);
              },
              child: const Text('Save'),
            ),
          ],
        ),
      );
      if (saved != true || !context.mounted) {
        return;
      }
      final ok = await _controller.saveUsername(
        normalizeUsername(usernameController.text),
      );
      if (context.mounted && !ok) {
        _showError(context);
      }
    } finally {
      usernameController.dispose();
    }
  }

  Future<void> _editBirthday(BuildContext context, ProfileInfo profile) async {
    final birthdate = profile.birthdate;
    if (birthdate != null) {
      final choice = await showGlassDialog<String>(
        context: context,
        builder: (dialogContext) => AlertDialog(
          title: const Text('Birthday'),
          content: Text('Currently ${birthdate.label}.'),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(dialogContext).pop('remove'),
              child: const Text('Remove'),
            ),
            FilledButton(
              onPressed: () => Navigator.of(dialogContext).pop('change'),
              child: const Text('Change'),
            ),
          ],
        ),
      );
      if (choice == 'remove') {
        final ok = await _controller.saveBirthdate(null);
        if (context.mounted && !ok) {
          _showError(context);
        }
        return;
      }
      if (choice != 'change' || !context.mounted) {
        return;
      }
    }
    final now = DateTime.now();
    final picked = await showDatePicker(
      context: context,
      firstDate: DateTime(1900),
      lastDate: DateTime(now.year, now.month, now.day),
    );
    if (picked == null || !context.mounted) {
      return;
    }
    final ok = await _controller.saveBirthdate(
      ProfileBirthdate(day: picked.day, month: picked.month, year: picked.year),
    );
    if (context.mounted && !ok) {
      _showError(context);
    }
  }

  Future<void> _shareQr(BuildContext context, ProfileInfo profile) async {
    final link = profile.shareLink;
    if (link == null) {
      final setNow = await showGlassDialog<bool>(
        context: context,
        builder: (dialogContext) => AlertDialog(
          title: const Text('No username yet'),
          content: const Text('QR sharing needs a public username first.'),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(dialogContext).pop(false),
              child: const Text('Cancel'),
            ),
            FilledButton(
              onPressed: () => Navigator.of(dialogContext).pop(true),
              child: const Text('Set username'),
            ),
          ],
        ),
      );
      if (setNow == true && context.mounted) {
        await _editUsername(context, profile);
      }
      return;
    }
    if (!context.mounted) {
      return;
    }
    await showGlassSheet<void>(
      context: context,
      builder: (sheetContext) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(24, 8, 24, 24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(20),
                ),
                child: QrImageView(data: link, size: 220),
              ),
              const SizedBox(height: 12),
              Text(
                link,
                style: TextStyle(
                  fontSize: 14,
                  color: Theme.of(
                    sheetContext,
                  ).extension<ZThemeExtension>()!.textSecondary,
                ),
              ),
              const SizedBox(height: 12),
              FilledButton.tonalIcon(
                onPressed: () {
                  Clipboard.setData(ClipboardData(text: link));
                  Navigator.of(sheetContext).pop();
                  ScaffoldMessenger.of(
                    context,
                  ).showSnackBar(const SnackBar(content: Text('Link copied.')));
                },
                icon: const Icon(Icons.copy_rounded),
                label: const Text('Copy link'),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Future<void> _photoSheet(BuildContext context, ProfileInfo profile) async {
    final choice = await showGlassSheet<String>(
      context: context,
      showDragHandle: false,
      builder: (sheetContext) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ListTile(
              leading: const Icon(Icons.photo_library_rounded),
              title: const Text('Choose new photo'),
              onTap: () => Navigator.of(sheetContext).pop('pick'),
            ),
            if (profile.photoId != null)
              ListTile(
                leading: const Icon(Icons.delete_outline_rounded),
                title: const Text('Remove photo'),
                onTap: () => Navigator.of(sheetContext).pop('remove'),
              ),
            ListTile(
              leading: const Icon(Icons.close_rounded),
              title: const Text('Cancel'),
              onTap: () => Navigator.of(sheetContext).pop(),
            ),
          ],
        ),
      ),
    );
    if (!context.mounted) {
      return;
    }
    if (choice == 'remove') {
      final ok = await _controller.removePhoto();
      if (context.mounted && !ok) {
        _showError(context);
      }
      return;
    }
    if (choice != 'pick') {
      return;
    }
    final result = await FilePicker.platform.pickFiles(
      type: FileType.image,
      allowMultiple: false,
    );
    final path = result?.files.single.path;
    if (path == null || !context.mounted) {
      return;
    }
    final ok = await _controller.uploadPhoto(path);
    if (context.mounted && !ok) {
      _showError(context);
    }
  }

  void _showError(BuildContext context) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          presentableError(_controller.lastError ?? 'Something went wrong.'),
        ),
      ),
    );
  }
}

class _ProfileBody extends StatelessWidget {
  const _ProfileBody({
    required this.ext,
    required this.profile,
    required this.topPad,
    required this.busy,
    required this.onEditName,
    required this.onEditBio,
    required this.onEditUsername,
    required this.onEditBirthday,
    required this.onShareQr,
    required this.onPhotoTap,
  });

  final ZThemeExtension ext;
  final ProfileInfo profile;
  final double topPad;
  final bool busy;
  final VoidCallback onEditName;
  final VoidCallback onEditBio;
  final VoidCallback onEditUsername;
  final VoidCallback onEditBirthday;
  final VoidCallback onShareQr;
  final VoidCallback onPhotoTap;

  @override
  Widget build(BuildContext context) {
    final username = profile.username;
    return ListView(
      padding: EdgeInsets.only(top: topPad, bottom: 90),
      children: [
        Padding(
          padding: const EdgeInsets.symmetric(vertical: 28),
          child: Column(
            children: [
              GestureDetector(
                onTap: busy ? null : onPhotoTap,
                child: Stack(
                  alignment: Alignment.center,
                  children: [
                    _Avatar(ext: ext, profile: profile),
                    Positioned(
                      right: 0,
                      bottom: 0,
                      child: Container(
                        padding: const EdgeInsets.all(8),
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          color: ext.accentPrimary,
                        ),
                        child: const Icon(
                          Icons.camera_alt_rounded,
                          color: Colors.white,
                          size: 18,
                        ),
                      ),
                    ),
                    if (busy)
                      Container(
                        width: 96,
                        height: 96,
                        decoration: const BoxDecoration(
                          shape: BoxShape.circle,
                          color: Colors.black45,
                        ),
                        child: const Center(
                          child: SizedBox(
                            width: 28,
                            height: 28,
                            child: CircularProgressIndicator(
                              color: Colors.white,
                              strokeWidth: 3,
                            ),
                          ),
                        ),
                      ),
                  ],
                ),
              ),
              const SizedBox(height: 12),
              Text(
                profile.displayName,
                style: TextStyle(
                  fontSize: 20,
                  fontWeight: FontWeight.w700,
                  color: ext.textPrimary,
                  letterSpacing: -0.3,
                ),
              ),
              if (username.isNotEmpty) ...[
                const SizedBox(height: 4),
                Text(
                  '@$username',
                  style: TextStyle(fontSize: 13, color: ext.textSecondary),
                ),
              ],
            ],
          ),
        ),
        _Row(
          ext: ext,
          icon: Icons.person_outline_rounded,
          title: 'Name',
          value: profile.displayName,
          onTap: busy ? null : onEditName,
        ),
        _Row(
          ext: ext,
          icon: Icons.alternate_email_rounded,
          title: 'Username',
          value: username.isEmpty ? 'Set a username' : '@$username',
          dimmed: username.isEmpty,
          onTap: busy ? null : onEditUsername,
          onLongPress: username.isEmpty
              ? null
              : () {
                  Clipboard.setData(ClipboardData(text: '@$username'));
                  ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(content: Text('Username copied.')),
                  );
                },
        ),
        _Row(
          ext: ext,
          icon: Icons.info_outline_rounded,
          title: 'Bio',
          value: profile.bio.isEmpty
              ? 'Add a few words about you'
              : profile.bio,
          dimmed: profile.bio.isEmpty,
          onTap: busy ? null : onEditBio,
        ),
        _Row(
          ext: ext,
          icon: Icons.cake_rounded,
          title: 'Birthday',
          value: profile.birthdate?.label ?? 'Add your birthday',
          dimmed: profile.birthdate == null,
          onTap: busy ? null : onEditBirthday,
        ),
        _Row(
          ext: ext,
          icon: Icons.qr_code_rounded,
          title: 'Share via QR',
          value: username.isEmpty ? 'Needs a username' : 't.me/$username',
          dimmed: username.isEmpty,
          onTap: busy ? null : onShareQr,
        ),
      ],
    );
  }
}

class _Avatar extends StatelessWidget {
  const _Avatar({required this.ext, required this.profile});

  final ZThemeExtension ext;
  final ProfileInfo profile;

  @override
  Widget build(BuildContext context) {
    final photoPath = profile.photoPath;
    if (photoPath != null && photoPath.isNotEmpty) {
      return Container(
        width: 96,
        height: 96,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          image: DecorationImage(
            image: FileImage(File(photoPath)),
            fit: BoxFit.cover,
          ),
        ),
      );
    }
    return Container(
      width: 96,
      height: 96,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        gradient: LinearGradient(
          colors: [ext.accentSecondary, ext.accentPrimary],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
      ),
      child: Center(
        child: Text(
          profile.initials,
          style: const TextStyle(
            color: Colors.white,
            fontSize: 34,
            fontWeight: FontWeight.w700,
          ),
        ),
      ),
    );
  }
}

class _Row extends StatelessWidget {
  const _Row({
    required this.ext,
    required this.icon,
    required this.title,
    required this.value,
    this.dimmed = false,
    this.onTap,
    this.onLongPress,
  });

  final ZThemeExtension ext;
  final IconData icon;
  final String title;
  final String value;
  final bool dimmed;
  final VoidCallback? onTap;
  final VoidCallback? onLongPress;

  @override
  Widget build(BuildContext context) {
    return ListTile(
      leading: Icon(icon, color: ext.accentPrimary),
      title: Text(
        title,
        style: TextStyle(fontSize: 13, color: ext.textSecondary),
      ),
      subtitle: Text(
        value,
        style: TextStyle(
          fontSize: 16,
          color: dimmed ? ext.textSecondary : ext.textPrimary,
        ),
      ),
      trailing: onTap == null
          ? null
          : Icon(Icons.chevron_right_rounded, color: ext.textSecondary),
      onTap: onTap,
      onLongPress: onLongPress,
    );
  }
}
