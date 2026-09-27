// Google OAuth access token for the Apps Script web app (ADR-0006).

import 'package:google_sign_in/google_sign_in.dart';

import 'api.dart';

/// Source of the `Authorization: Bearer` token; faked in tests.
abstract interface class TokenProvider {
  /// Throws [ApiAuthRequired] when a sign-in or consent screen is needed and [interactive] is false.
  Future<String> token({bool interactive = false});
}

/// Scopes of the script plus the `drive` scope the web app needs (ADR-0006).
const googleScopes = [
  'https://www.googleapis.com/auth/spreadsheets',
  'https://www.googleapis.com/auth/drive',
  'https://www.googleapis.com/auth/userinfo.email',
];

/// iOS OAuth client ID via `--dart-define`; empty → `GIDClientID` from Info.plist (Secrets.xcconfig).
const googleIosClientId = String.fromEnvironment('GOOGLE_IOS_CLIENT_ID');

class GoogleTokenProvider implements TokenProvider {
  Future<void>? _init;
  GoogleSignInAccount? _user;

  @override
  Future<String> token({bool interactive = false}) async {
    final gsi = GoogleSignIn.instance;
    try {
      await (_init ??= gsi.initialize(clientId: googleIosClientId.isEmpty ? null : googleIosClientId));
      _user ??= await gsi.attemptLightweightAuthentication();
      if (_user == null) {
        if (!interactive) throw ApiAuthRequired();
        _user = await gsi.authenticate(scopeHint: googleScopes);
      }
      final client = _user!.authorizationClient;
      final authz = await client.authorizationForScopes(googleScopes) ??
          (interactive ? await client.authorizeScopes(googleScopes) : null);
      if (authz == null) throw ApiAuthRequired();
      return authz.accessToken;
    } on GoogleSignInException {
      // Cancelled, misconfigured client ID, no network during sign-in: all end up on «Войти в Google».
      throw ApiAuthRequired();
    }
  }
}
