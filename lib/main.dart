import 'dart:async';

import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:url_launcher/url_launcher.dart';

import 'core/runtime_channel.dart';
import 'core/session_closed_guard.dart';
import 'core/supabase_client.dart';
import 'design/express_tokens.dart';
import 'marketplace_merchant_page.dart';
import 'restaurant_account_links.dart';
import 'restaurant_apple_login.dart';
import 'restaurant_application_page.dart';
import 'restaurant_password.dart';
import 'restaurant_portal_flags.dart';
import 'restaurant_push.dart';
import 'restaurant_shell.dart';
import 'restaurant_ui.dart';
import 'services/express_service.dart';

/// App del comercio (Android y iPhone): las mismas pantallas del portal web
/// (https://expressviajes.online/restaurantes/), traídas con tool/sincronizar_portal.py.
Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await Supabase.initialize(
    url: supabaseUrl,
    publishableKey: supabasePublishableKey,
    httpClient: SessionClosedHttpClient(http.Client()),
  );
  runApp(const ExpressRestaurantPortal());
}

class ExpressRestaurantPortal extends StatefulWidget {
  const ExpressRestaurantPortal({super.key});
  @override
  State<ExpressRestaurantPortal> createState() => _RestaurantPortalState();
}

class _RestaurantPortalState extends State<ExpressRestaurantPortal> {
  StreamSubscription<AuthState>? _sub;
  final _navKey = GlobalKey<NavigatorState>();
  final _messengerKey = GlobalKey<ScaffoldMessengerState>();
  bool _loggedIn = supabase.auth.currentSession != null;
  @override
  void initState() {
    super.initState();
    // Sesión cerrada desde el servidor: la app sale sola al ingreso, como la web.
    SessionClosedGuard.instance.attach(
      navigatorKey: _navKey,
      messengerKey: _messengerKey,
      beforeSignOut: const [restaurantPushStop, restaurantPushForget],
      afterSignOut: [
        () async => ExpressRuntimeChannel.resetForSignedOutUser(),
      ],
    );
    _sub = supabase.auth.onAuthStateChange.listen((event) {
      if (mounted)
        setState(() => _loggedIn = supabase.auth.currentSession != null);
      // En iPhone Google se abre dentro de la app: al volver hay que cerrar esa ventana.
      if (event.event == AuthChangeEvent.signedIn && restaurantOnIos) {
        unawaited(closeInAppWebView().catchError((_) {}));
      }
      // Enlace de «¿Olvidaste tu contraseña?»: pide fijar la nueva contraseña.
      if (event.event == AuthChangeEvent.passwordRecovery) {
        WidgetsBinding.instance.addPostFrameCallback((_) {
          final ctx = _navKey.currentContext;
          if (ctx != null && ctx.mounted) {
            showMerchantPasswordDialog(ctx, recovery: true);
          }
        });
      }
    });
  }

  @override
  void dispose() {
    SessionClosedGuard.instance.detach();
    _sub?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => MaterialApp(
    navigatorKey: _navKey,
    scaffoldMessengerKey: _messengerKey,
    debugShowCheckedModeBanner: false,
    title: 'Express Aliados',
    // Misma paleta que la app (azul de marca sobre blanco); sin modo oscuro.
    theme: RUi.theme(),
    themeMode: ThemeMode.light,
    home: _loggedIn
        ? const _RestaurantDashboardGate()
        : const RestaurantPortalLogin(),
  );
}

/// Google vuelve a esta página, que abre la app con [aliadosLoginScheme]. Un esquema
/// con «_» no sirve: Supabase lo rechaza (manda a la web de pasajeros) y Dart no lo lee.
const aliadosGoogleReturnUrl = 'https://expressviajes.online/aliados/entrar/';
const aliadosLoginScheme = 'com.expressdelivery.restaurante';

/// La página intermedia solo sabe abrir la app Android: en iPhone Supabase vuelve
/// directo al esquema de la app (debe estar en las Redirect URLs de Auth).
String get aliadosGoogleRedirect => restaurantOnIos
    ? '$aliadosLoginScheme://login-callback/'
    : aliadosGoogleReturnUrl;

/// Aviso para la pantalla de acceso (cuenta rechazada). Se muestra una vez.
String? _loginNotice;
String? _takeLoginNotice() {
  final notice = _loginNotice;
  _loginNotice = null;
  return notice;
}

/// Pantalla de acceso. Antes de entrar no se sabe el tipo de comercio: textos neutros.
class RestaurantPortalLogin extends StatefulWidget {
  const RestaurantPortalLogin({super.key});
  @override
  State<RestaurantPortalLogin> createState() => _RestaurantLoginState();
}

class _RestaurantLoginState extends State<RestaurantPortalLogin> {
  final email = TextEditingController(), password = TextEditingController();
  bool register = false, busy = false, hidePassword = true;
  String? feedback = _takeLoginNotice();
  @override
  void dispose() {
    email.dispose();
    password.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (busy) return;
    if (!email.text.contains('@') || password.text.length < 8) {
      setState(
        () => feedback =
            'Ingresa un correo válido y una contraseña de al menos 8 caracteres.',
      );
      return;
    }
    setState(() {
      busy = true;
      feedback = null;
    });
    try {
      if (register && kMerchantSelfSignupEnabled) {
        // El enlace de confirmación del correo abre /restaurantes/, no la app de pasajeros.
        await supabase.auth.signUp(
          email: email.text.trim(),
          password: password.text,
          emailRedirectTo: 'https://expressviajes.online/restaurantes/',
        );
        if (mounted)
          setState(
            () =>
                feedback = 'Cuenta creada. Verifica tu correo para continuar.',
          );
      } else {
        await supabase.auth.signInWithPassword(
          email: email.text.trim(),
          password: password.text,
        );
      }
    } catch (_) {
      if (mounted)
        setState(
          () => feedback =
              'No se pudo iniciar sesión. Revisa tus datos y el estado de tu cuenta.',
        );
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  Future<void> _forgotPassword() async {
    if (busy) return;
    final mail = email.text.trim();
    if (!mail.contains('@')) {
      setState(() => feedback = 'Escribe tu correo para enviarte el enlace.');
      return;
    }
    setState(() {
      busy = true;
      feedback = null;
    });
    try {
      // El enlace abre el portal web, donde se escribe la contraseña nueva.
      await supabase.auth.resetPasswordForEmail(
        mail,
        redirectTo: 'https://expressviajes.online/restaurantes/',
      );
      if (mounted) {
        setState(
          () => feedback =
              'Si el correo está registrado, te enviamos un enlace para cambiar la contraseña.',
        );
      }
    } catch (_) {
      if (mounted) {
        setState(
          () => feedback = 'No se pudo enviar el enlace. Inténtalo otra vez.',
        );
      }
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  Future<void> _googleLogin() async {
    if (busy) return;
    setState(() {
      busy = true;
      feedback = null;
    });
    try {
      final started = await supabase.auth.signInWithOAuth(
        OAuthProvider.google,
        redirectTo: aliadosGoogleRedirect,
        // Siempre deja elegir la cuenta: si una fue rechazada, se puede entrar con otra.
        queryParams: const {'prompt': 'select_account'},
      );
      if (!started && mounted) {
        setState(
          () => feedback = 'No se pudo abrir Google. Intenta nuevamente.',
        );
      }
    } catch (e) {
      if (mounted) {
        setState(
          () => feedback =
              'No se pudo conectar con Google. Verifica la conexión e inténtalo otra vez.',
        );
      }
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  Future<void> _appleLogin() async {
    if (busy) return;
    setState(() {
      busy = true;
      feedback = null;
    });
    final notice = await restaurantSignInWithApple();
    if (!mounted) return;
    setState(() {
      busy = false;
      feedback = notice;
    });
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    body: Center(
      child: SingleChildScrollView(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 20),
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 440),
          child: Card(
            child: Padding(
              padding: const EdgeInsets.all(26),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  const Icon(
                    Icons.storefront_rounded,
                    size: 54,
                    color: ExpressColors.blue,
                  ),
                  const SizedBox(height: 10),
                  Text(
                    'Express Aliados',
                    textAlign: TextAlign.center,
                    style: Theme.of(context).textTheme.headlineSmall?.copyWith(
                      fontSize: 23,
                      fontWeight: FontWeight.w900,
                    ),
                  ),
                  const SizedBox(height: 6),
                  const Text(
                    'Pedidos, transferencias, productos y liquidaciones',
                    textAlign: TextAlign.center,
                  ),
                  const SizedBox(height: 20),
                  TextField(
                    controller: email,
                    keyboardType: TextInputType.emailAddress,
                    autofillHints: const [AutofillHints.email],
                    decoration: const InputDecoration(
                      labelText: 'Correo electrónico',
                      prefixIcon: Icon(Icons.mail_outline, size: 20),
                    ),
                  ),
                  const SizedBox(height: 14),
                  TextField(
                    controller: password,
                    obscureText: hidePassword,
                    onSubmitted: (_) => _submit(),
                    decoration: InputDecoration(
                      labelText: 'Contraseña',
                      prefixIcon: const Icon(Icons.lock_outline, size: 20),
                      suffixIcon: IconButton(
                        onPressed: () =>
                            setState(() => hidePassword = !hidePassword),
                        icon: Icon(
                          hidePassword
                              ? Icons.visibility
                              : Icons.visibility_off,
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(height: 14),
                  FilledButton.icon(
                    style: FilledButton.styleFrom(
                      minimumSize: const Size.fromHeight(52),
                      textStyle: TextStyle(
                          fontFamily: ExpressType.family, fontSize: 16, fontWeight: FontWeight.w700),
                    ),
                    onPressed: busy ? null : _submit,
                    icon: Icon(register ? Icons.person_add_alt : Icons.login),
                    label: Text(
                      busy
                          ? 'Procesando…'
                          : register
                          ? 'Crear cuenta'
                          : 'Ingresar',
                    ),
                  ),
                  const SizedBox(height: 6),
                  TextButton(
                    onPressed: busy ? null : _forgotPassword,
                    child: const Text('¿Olvidaste tu contraseña?'),
                  ),
                  if (kMerchantGoogleLoginEnabled) ...[
                    const SizedBox(height: 12),
                    OutlinedButton.icon(
                      onPressed: busy ? null : _googleLogin,
                      icon: const Icon(Icons.account_circle_outlined),
                      label: const Text('Ingresar con Google'),
                    ),
                    if (restaurantOnIos) ...[
                      const SizedBox(height: 12),
                      RestaurantAppleButton(onPressed: busy ? null : _appleLogin),
                    ],
                  ],
                  if (kMerchantSelfSignupEnabled) ...[
                    const SizedBox(height: 8),
                    const Text(
                      'Crea una cuenta y envía los datos de tu restaurante. '
                      'Express revisará la solicitud antes de activar el panel.',
                      textAlign: TextAlign.center,
                      style: TextStyle(fontSize: 12),
                    ),
                    TextButton(
                      onPressed: busy
                          ? null
                          : () => setState(() {
                              register = !register;
                              feedback = null;
                            }),
                      child: Text(
                        register
                            ? 'Ya tengo una cuenta'
                            : 'Crear cuenta para mi restaurante',
                      ),
                    ),
                  ],
                  if (feedback != null)
                    Padding(
                      padding: const EdgeInsets.all(7),
                      child: Text(feedback!, textAlign: TextAlign.center),
                    ),
                  const SizedBox(height: 10),
                  const MerchantAccountLinks(),
                ],
              ),
            ),
          ),
        ),
      ),
    ),
  );
}

class _RestaurantDashboardGate extends StatefulWidget {
  const _RestaurantDashboardGate();
  @override
  State<_RestaurantDashboardGate> createState() =>
      _RestaurantDashboardGateState();
}

class _RestaurantDashboardGateState extends State<_RestaurantDashboardGate> {
  final service = ExpressService();
  late Future<Map<String, dynamic>> accessFuture;
  @override
  void initState() {
    super.initState();
    _load();
    restaurantPushOrder.addListener(_openPushOrder);
  }

  @override
  void dispose() {
    restaurantPushOrder.removeListener(_openPushOrder);
    super.dispose();
  }

  /// Se tocó un aviso de mensaje, comprobante o cancelación: abre ese pedido.
  void _openPushOrder() {
    final order = restaurantPushOrder.value;
    if (order == null) return;
    restaurantPushOrder.value = null;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      Navigator.of(context).push(
        MaterialPageRoute<void>(
          builder: (_) =>
              MarketplaceMerchantOrderPage(service: service, orderId: order),
        ),
      );
    });
  }

  void _load() {
    accessFuture = () async {
      // Primero el acceso: una cuenta sin comercio no llega a tocar nada más.
      final access = await merchantAccessOrReject(
        load: service.marketplaceMyMerchantAccess,
        reject: () {
          _loginNotice = kMerchantNoAccessText;
          return _logout();
        },
      );
      if (access.isEmpty && !kMerchantSelfSignupEnabled) {
        return {'access': access, 'application': null};
      }
      // El entorno lo decide la cuenta en el servidor.
      final result = await supabase.rpc('resolve_current_runtime_environment');
      if (result is! Map) throw StateError('No se pudo validar el entorno.');
      final environment = result['environment']?.toString() ?? '';
      if (result['allowed'] != true ||
          (environment != 'preview' && environment != 'production')) {
        throw StateError('Esta cuenta pertenece a otro entorno de Express.');
      }
      ExpressRuntimeChannel.applyResolvedEnvironment(environment);
      if (access.isNotEmpty) {
        unawaited(restaurantPushStart());
        return {'access': access, 'application': null};
      }
      final raw = await supabase.rpc(
        'marketplace_merchant_application_state',
        params: {'p_channel': environment},
      );
      final application = raw is Map
          ? Map<String, dynamic>.from(raw)
          : <String, dynamic>{};
      return {'access': access, 'application': application};
    }();
  }

  Future<void> _logout() async {
    await restaurantPushStop();
    await supabase.auth.signOut(scope: SignOutScope.local);
    ExpressRuntimeChannel.resetForSignedOutUser();
  }

  /// La cuenta ya no existe: se borra además el aviso push guardado en el teléfono.
  Future<void> _accountDeleted() async {
    try {
      await restaurantPushForget();
    } catch (_) {}
    await _logout();
  }

  @override
  Widget build(BuildContext context) => FutureBuilder<Map<String, dynamic>>(
    future: accessFuture,
    builder: (context, snapshot) {
      if (snapshot.connectionState != ConnectionState.done) {
        return const RestaurantPanelSkeleton();
      }
      if (snapshot.hasError || snapshot.data == null) {
        return Scaffold(
          appBar: AppBar(
            title: const Text('Express Aliados'),
            actions: [
              IconButton(onPressed: _logout, icon: const Icon(Icons.logout)),
            ],
          ),
          body: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 440),
              child: Padding(
                padding: const EdgeInsets.all(20),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Icon(Icons.store_outlined, size: 48),
                    const SizedBox(height: 12),
                    const Text(
                      'No se pudo validar el acceso',
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        fontSize: 20,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(height: 6),
                    Text(
                      snapshot.hasError
                          ? snapshot.error.toString()
                          : 'Intenta actualizar el acceso o salir e ingresar nuevamente.',
                      textAlign: TextAlign.center,
                    ),
                    const SizedBox(height: 16),
                    FilledButton.icon(
                      onPressed: () => setState(_load),
                      icon: const Icon(Icons.refresh),
                      label: const Text('Actualizar acceso'),
                    ),
                  ],
                ),
              ),
            ),
          ),
        );
      }
      final data = snapshot.data!;
      final access =
          (data['access'] as List<Map<String, dynamic>>?) ?? const [];
      if (access.isNotEmpty) {
        return RestaurantPortalShell(
          service: service,
          access: access,
          onLogout: _logout,
          onAccountDeleted: _accountDeleted,
        );
      }
      // Rechazada: la sesión ya se cerró y la pantalla de acceso muestra el motivo.
      if (!kMerchantSelfSignupEnabled) {
        return const RestaurantPanelSkeleton();
      }
      final application =
          (data['application'] as Map<String, dynamic>?) ?? const {};
      if (application['status'] == 'pending') {
        return Scaffold(
          appBar: AppBar(
            title: const Text('Express Aliados'),
            actions: [
              IconButton(
                onPressed: () => setState(_load),
                icon: const Icon(Icons.refresh),
              ),
              IconButton(onPressed: _logout, icon: const Icon(Icons.logout)),
            ],
          ),
          body: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 480),
              child: Card(
                margin: const EdgeInsets.all(24),
                child: Padding(
                  padding: const EdgeInsets.all(24),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const Icon(
                        Icons.hourglass_top_rounded,
                        size: 46,
                        color: Color(0xFF2563EB),
                      ),
                      const SizedBox(height: 12),
                      Text(
                        'Solicitud pendiente',
                        style: Theme.of(context).textTheme.titleLarge,
                      ),
                      const SizedBox(height: 8),
                      Text(
                        '“${application['restaurant_name'] ?? 'Restaurante'}” está en revisión. '
                        'El panel se habilitará cuando Admin lo apruebe.',
                        textAlign: TextAlign.center,
                      ),
                      const SizedBox(height: 8),
                      MerchantDeleteAccountButton(onDeleted: _accountDeleted),
                    ],
                  ),
                ),
              ),
            ),
          ),
        );
      }
      return Scaffold(
        appBar: AppBar(
          title: const Text('Express Aliados'),
          actions: [
            IconButton(onPressed: _logout, icon: const Icon(Icons.logout)),
          ],
        ),
        body: RestaurantApplicationPage(
          previous: application.isEmpty ? null : application,
          footer: MerchantDeleteAccountButton(onDeleted: _accountDeleted),
        ),
      );
    },
  );
}
