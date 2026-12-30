import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:sign_in_with_apple/sign_in_with_apple.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'auth_apple_nonce.dart';
import 'core/supabase_client.dart';

/// Esta copia corre en un iPhone.
bool get restaurantOnIos =>
    !kIsWeb && defaultTargetPlatform == TargetPlatform.iOS;

/// «Ingresar con Apple», solo en iPhone: App Store lo exige junto a Google.
/// Solo abre la sesión; si la cuenta no tiene comercio la rechaza el mismo control
/// que a las de Google y de correo (`merchantAccessOrReject`).
/// Devuelve el aviso para la pantalla de ingreso, o `null` si no hay nada que decir.
Future<String?> restaurantSignInWithApple() async {
  const failed = 'No se pudo iniciar sesión con Apple. Intenta nuevamente.';
  try {
    final rawNonce = expressAppleRawNonce();
    final credential = await SignInWithApple.getAppleIDCredential(
      scopes: const [
        AppleIDAuthorizationScopes.email,
        AppleIDAuthorizationScopes.fullName,
      ],
      nonce: expressAppleNonceHash(rawNonce),
    );
    final idToken = credential.identityToken;
    if (idToken == null || idToken.isEmpty) return failed;
    await supabase.auth.signInWithIdToken(
      provider: OAuthProvider.apple,
      idToken: idToken,
      nonce: rawNonce,
    );
    return null;
  } on SignInWithAppleAuthorizationException catch (e) {
    if (e.code == AuthorizationErrorCode.canceled) return null;
    debugPrint('Inicio con Apple: ${e.code} ${e.message}');
    return failed;
  } catch (e) {
    debugPrint('Inicio con Apple: $e');
    return failed;
  }
}

class RestaurantAppleButton extends StatelessWidget {
  const RestaurantAppleButton({super.key, required this.onPressed});
  final VoidCallback? onPressed;

  @override
  Widget build(BuildContext context) => SignInWithAppleButton(
    text: 'Ingresar con Apple',
    height: 52,
    onPressed: onPressed,
  );
}
