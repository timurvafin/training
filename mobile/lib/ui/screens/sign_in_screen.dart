// «Войти в Google» (R-START-11): no sign-in or no consent for the scopes → sign in, then bootstrap again.

import 'package:flutter/cupertino.dart';

import '../../app/controller.dart';
import '../theme.dart';
import 'full_screen.dart';

class SignInScreen extends StatefulWidget {
  const SignInScreen(this.controller, {super.key});
  final AppController controller;

  @override
  State<SignInScreen> createState() => _SignInScreenState();
}

class _SignInScreenState extends State<SignInScreen> {
  bool _busy = false;

  Future<void> _signIn() async {
    setState(() => _busy = true);
    try {
      await widget.controller.signIn();
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) => FullScreen(children: [
        const FullIcon(CupertinoIcons.person_crop_circle_fill, AppColors.accent),
        const FullTitle('Войти в Google'),
        const FullText('Нужен вход, чтобы читать план и записывать тренировки в таблицу.'),
        PrimaryButton(label: 'Войти в Google', onPressed: _busy ? null : _signIn),
      ]);
}
