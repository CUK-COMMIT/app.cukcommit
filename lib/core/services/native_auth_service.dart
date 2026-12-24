// import 'dart:convert';
// import 'package:crypto/crypto.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_dotenv/flutter_dotenv.dart';
import 'package:google_sign_in/google_sign_in.dart';
// import 'package:sign_in_with_apple/sign_in_with_apple.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

/// Handles native OS sign-in flows (Google & Apple) and exchanges their
/// ID tokens directly with Supabase Auth — avoiding browser OAuth redirects.
class NativeAuthService {
  NativeAuthService._();

  static GoogleSignIn _createGoogleSignIn() {
    final webClientId = dotenv.env['GOOGLE_WEB_CLIENT_ID']?.trim();
    final iosClientId = dotenv.env['GOOGLE_IOS_CLIENT_ID']?.trim();

    if (webClientId == null || webClientId.isEmpty) {
      throw StateError(
        'GOOGLE_WEB_CLIENT_ID is missing in .env. '
        'Add your Google OAuth Web Client ID to enable native Google Sign-In.',
      );
    }

    return GoogleSignIn(
      clientId: (iosClientId != null && iosClientId.isNotEmpty)
          ? iosClientId
          : null,
      serverClientId: webClientId,
      scopes: const ['email', 'profile'],
    );
  }

  /// Opens the native Google Sign-In sheet and signs into Supabase using
  /// `signInWithIdToken`. Returns `null` if the user cancels.
  static Future<AuthResponse?> signInWithGoogle() async {
    final googleSignIn = _createGoogleSignIn();
    final googleUser = await googleSignIn.signIn();

    if (googleUser == null) {
      return null; // User canceled the sign-in sheet
    }

    final googleAuth = await googleUser.authentication;
    final idToken = googleAuth.idToken;
    final accessToken = googleAuth.accessToken;

    if (idToken == null) {
      throw const AuthException(
        'No ID Token returned by Google Sign-In. '
        'Verify GOOGLE_WEB_CLIENT_ID in .env and Google Cloud Console.',
      );
    }

    return Supabase.instance.client.auth.signInWithIdToken(
      provider: OAuthProvider.google,
      idToken: idToken,
      accessToken: accessToken,
    );
  }

  // Apple Sign-In commented out while building on Linux (requires macOS/Xcode + Apple Developer account)
  // static Future<AuthResponse?> signInWithApple() async {
  //   final rawNonce = Supabase.instance.client.auth.generateRawNonce();
  //   final hashedNonce = sha256.convert(utf8.encode(rawNonce)).toString();
  //
  //   try {
  //     final credential = await SignInWithApple.getAppleIDCredential(
  //       scopes: [
  //         AppleIDAuthorizationScopes.email,
  //         AppleIDAuthorizationScopes.fullName,
  //       ],
  //       nonce: hashedNonce,
  //     );
  //
  //     final idToken = credential.identityToken;
  //     if (idToken == null) {
  //       throw const AuthException(
  //         'No identity token returned by Apple Sign-In.',
  //       );
  //     }
  //
  //     return Supabase.instance.client.auth.signInWithIdToken(
  //       provider: OAuthProvider.apple,
  //       idToken: idToken,
  //       nonce: rawNonce,
  //     );
  //   } on SignInWithAppleAuthorizationException catch (e) {
  //     if (e.code == AuthorizationErrorCode.canceled) {
  //       return null; // User canceled the Apple sheet
  //     }
  //     rethrow;
  //   }
  // }

  /// Clears any cached Google Sign-In session so the account picker appears
  /// cleanly on the next login.
  static Future<void> signOutGoogle() async {
    try {
      final webClientId = dotenv.env['GOOGLE_WEB_CLIENT_ID']?.trim();
      if (webClientId == null || webClientId.isEmpty) return;
      final googleSignIn = _createGoogleSignIn();
      if (await googleSignIn.isSignedIn()) {
        await googleSignIn.signOut();
      }
    } catch (e) {
      debugPrint('NativeAuthService.signOutGoogle skipped: $e');
    }
  }
}
