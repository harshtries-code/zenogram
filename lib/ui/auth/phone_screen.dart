import 'package:country_picker/country_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:zenogram/core/theme/app_theme.dart';
import 'package:zenogram/features/accounts/application/account_session_controller.dart';
import 'package:zenogram/features/auth/application/auth_controller.dart';
import 'package:zenogram/ui/auth/auth_scaffold.dart';

class PhoneScreen extends StatefulWidget {
  const PhoneScreen({super.key});

  @override
  State<PhoneScreen> createState() => _PhoneScreenState();
}

class _PhoneScreenState extends State<PhoneScreen> {
  final TextEditingController _phoneController = TextEditingController();
  final AuthController _auth = AuthController.instance();
  final AccountSessionController _accounts =
      AccountSessionController.instance();
  Country _selectedCountry = CountryParser.parseCountryCode('IN');

  @override
  void dispose() {
    _phoneController.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    var phone = _phoneController.text.trim().replaceAll(RegExp(r'[^0-9]'), '');
    if (phone.isEmpty) {
      return;
    }

    final countryCode = _selectedCountry.phoneCode;
    while (phone.startsWith('00')) {
      phone = phone.substring(2);
    }
    if (phone.startsWith(countryCode) &&
        phone.length > countryCode.length + 4) {
      phone = phone.substring(countryCode.length);
    }

    await _auth.submitPhoneNumber('+$countryCode$phone');
  }

  void _pickCountry() {
    final ext = Theme.of(context).extension<ZThemeExtension>()!;
    final border = OutlineInputBorder(
      borderRadius: BorderRadius.circular(18),
      borderSide: BorderSide.none,
    );

    showCountryPicker(
      context: context,
      showPhoneCode: true,
      useSafeArea: true,
      searchAutofocus: true,
      favorite: const ['IN', 'US', 'GB', 'DE', 'JP'],
      countryListTheme: CountryListThemeData(
        backgroundColor: ext.windowBgGrey,
        bottomSheetHeight: MediaQuery.of(context).size.height * 0.86,
        borderRadius: const BorderRadius.vertical(top: Radius.circular(28)),
        textStyle: TextStyle(
          fontSize: 16,
          color: ext.textPrimary,
          fontWeight: FontWeight.w500,
        ),
        searchTextStyle: TextStyle(fontSize: 16, color: ext.textPrimary),
        inputDecoration: InputDecoration(
          hintText: 'Search country or code',
          hintStyle: TextStyle(color: ext.textSecondary),
          prefixIcon: Icon(Icons.search_rounded, color: ext.textSecondary),
          filled: true,
          fillColor: ext.sectionBg,
          border: border,
          enabledBorder: border,
          focusedBorder: border,
        ),
      ),
      onSelect: (country) => setState(() => _selectedCountry = country),
    );
  }

  Widget? _buildFooter() {
    if (_accounts.sessions.isEmpty && !_accounts.hasPendingAccount) {
      return null;
    }

    return ZenogramAuthCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (_accounts.sessions.isNotEmpty) ...[
            const AuthFieldLabel('Available accounts'),
            const SizedBox(height: 12),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: _accounts.sessions
                  .map(
                    (session) => ActionChip(
                      label: Text(session.displayName),
                      onPressed: () =>
                          _accounts.selectAccount(session.accountId),
                    ),
                  )
                  .toList(growable: false),
            ),
          ],
          if (_accounts.hasPendingAccount) ...[
            if (_accounts.sessions.isNotEmpty) const SizedBox(height: 12),
            OutlinedButton.icon(
              onPressed: _accounts.cancelPendingAccount,
              icon: const Icon(Icons.close_rounded, size: 18),
              label: const Text('Cancel account add'),
            ),
          ],
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: Listenable.merge([_auth, _accounts]),
      builder: (context, _) {
        return ZenogramAuthScaffold(
          title: 'Zenogram',
          subtitle: 'Log in with your Telegram number.',
          footer: _buildFooter(),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              ZenogramAuthCard(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    const AuthFieldLabel('Country or region'),
                    const SizedBox(height: 10),
                    _CountryButton(
                      selectedCountry: _selectedCountry,
                      onTap: _pickCountry,
                    ),
                    const SizedBox(height: 18),
                    const AuthFieldLabel('Phone number'),
                    const SizedBox(height: 10),
                    _PhoneNumberField(
                      controller: _phoneController,
                      countryCode: '+${_selectedCountry.phoneCode}',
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

class _CountryButton extends StatelessWidget {
  const _CountryButton({required this.selectedCountry, required this.onTap});

  final Country selectedCountry;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final ext = Theme.of(context).extension<ZThemeExtension>()!;

    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(18),
      child: Ink(
        height: 58,
        decoration: BoxDecoration(
          color: ext.surfaceRaised,
          borderRadius: BorderRadius.circular(18),
        ),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16),
          child: Row(
            children: [
              Text(
                selectedCountry.flagEmoji,
                style: const TextStyle(fontSize: 22),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Text(
                  selectedCountry.displayNameNoCountryCode,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.w600,
                    color: ext.textPrimary,
                  ),
                ),
              ),
              const SizedBox(width: 12),
              Text(
                '+${selectedCountry.phoneCode}',
                style: TextStyle(
                  fontSize: 15,
                  fontWeight: FontWeight.w600,
                  color: ext.textSecondary,
                ),
              ),
              const SizedBox(width: 8),
              Icon(Icons.keyboard_arrow_down_rounded, color: ext.textSecondary),
            ],
          ),
        ),
      ),
    );
  }
}

class _PhoneNumberField extends StatelessWidget {
  const _PhoneNumberField({
    required this.controller,
    required this.countryCode,
    required this.onChanged,
    required this.onSubmitted,
  });

  final TextEditingController controller;
  final String countryCode;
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
      keyboardType: TextInputType.phone,
      textInputAction: TextInputAction.done,
      autofillHints: const [AutofillHints.telephoneNumber],
      inputFormatters: [
        FilteringTextInputFormatter.allow(RegExp(r'[0-9\s\-()]')),
      ],
      style: TextStyle(
        fontSize: 18,
        fontWeight: FontWeight.w600,
        color: ext.textPrimary,
      ),
      decoration: InputDecoration(
        hintText: 'Phone number',
        hintStyle: TextStyle(color: ext.textSecondary),
        prefixIcon: Padding(
          padding: const EdgeInsets.fromLTRB(16, 16, 10, 16),
          child: Text(
            countryCode,
            style: TextStyle(
              fontSize: 16,
              fontWeight: FontWeight.w700,
              color: ext.textPrimary,
            ),
          ),
        ),
        prefixIconConstraints: const BoxConstraints(minWidth: 0),
        filled: true,
        fillColor: ext.surfaceRaised,
        border: border,
        enabledBorder: border,
        focusedBorder: border,
        isDense: true,
        contentPadding: const EdgeInsets.symmetric(vertical: 18),
      ),
      onChanged: onChanged,
      onSubmitted: onSubmitted,
    );
  }
}
