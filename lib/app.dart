import 'package:country_picker/country_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:zenogram/core/theme/app_theme.dart';
import 'package:zenogram/core/theme/theme_controller.dart';
import 'package:zenogram/features/auth/application/auth_controller.dart';
import 'package:zenogram/ui/auth/code_screen.dart';
import 'package:zenogram/ui/auth/password_screen.dart';
import 'package:zenogram/ui/auth/phone_screen.dart';
import 'package:zenogram/ui/common/zenogram_state_screen.dart';
import 'package:zenogram/ui/shell/app_shell.dart';

class ZenogramApp extends StatelessWidget {
  const ZenogramApp({super.key});

  @override
  Widget build(BuildContext context) {
    final themeController = ZenogramThemeController.instance;
    final authController = AuthController.instance();

    return AnimatedBuilder(
      animation: Listenable.merge([themeController, authController]),
      builder: (context, _) {
        return MaterialApp(
          title: 'Zenogram',
          debugShowCheckedModeBanner: false,
          supportedLocales: const [Locale('en')],
          localizationsDelegates: const [
            CountryLocalizations.delegate,
            GlobalMaterialLocalizations.delegate,
            GlobalWidgetsLocalizations.delegate,
            GlobalCupertinoLocalizations.delegate,
          ],
          themeMode: themeController.themeMode,
          theme: ZenogramAppTheme.themeData(
            preset: themeController.preset,
            brightness: Brightness.light,
          ),
          darkTheme: ZenogramAppTheme.themeData(
            preset: themeController.preset,
            brightness: Brightness.dark,
          ),
          home: _buildHome(authController),
        );
      },
    );
  }

  Widget _buildHome(AuthController authController) {
    switch (authController.stage) {
      case ZenogramAuthStage.bootstrapping:
        return const ZenogramStateScreen(
          title: 'Zenogram',
          message: 'Getting things ready.',
          showProgress: true,
        );
      case ZenogramAuthStage.configurationMissing:
        return const ZenogramStateScreen(
          title: 'Zenogram is not ready',
          message:
              'Install a configured build to sign in with Telegram on this device.',
        );
      case ZenogramAuthStage.unsupportedPlatform:
        return const ZenogramStateScreen(
          title: 'This device is not supported yet',
          message:
              'Zenogram is currently available on Android while the other platform runtimes are still being wired.',
        );
      case ZenogramAuthStage.loggedOut:
      case ZenogramAuthStage.awaitingPhoneNumber:
        return const PhoneScreen();
      case ZenogramAuthStage.awaitingCode:
        return const CodeScreen();
      case ZenogramAuthStage.awaitingPassword:
        return const PasswordScreen();
      case ZenogramAuthStage.authenticated:
        return const AppShell();
    }
  }
}
