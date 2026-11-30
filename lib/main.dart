import 'dart:async';

import 'package:app_links/app_links.dart';
import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'config.dart';
import 'screens/blocked.dart';
import 'screens/home.dart';
import 'screens/login.dart';
import 'screens/splash.dart';
import 'services/api.dart';
import 'theme.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await Supabase.initialize(
    url: AppConfig.supabaseUrl,
    anonKey: AppConfig.supabaseAnonKey,
    // Session is stored on the device and refreshed automatically: users stay signed in until they log out.
    authOptions: const FlutterAuthClientOptions(authFlowType: AuthFlowType.pkce, autoRefreshToken: true),
  );
  runApp(const DramaniApp());
}

class DramaniApp extends StatelessWidget {
  const DramaniApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: AppConfig.appName,
      debugShowCheckedModeBanner: false,
      theme: buildTheme(),
      home: const AuthGate(),
    );
  }
}

/// Decides what to show: login, blocked (device rules) or the app.
class AuthGate extends StatefulWidget {
  const AuthGate({super.key});

  @override
  State<AuthGate> createState() => _AuthGateState();
}

class _AuthGateState extends State<AuthGate> with WidgetsBindingObserver {
  StreamSubscription<AuthState>? _authSub;
  StreamSubscription<Uri>? _linkSub;
  bool _checking = false;
  String? _blocked;
  String? _userId;
  bool _ready = false;
  bool _splashDone = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _listenInviteLinks();
    _authSub = sb.auth.onAuthStateChange.listen((s) => _onSession(s.session));
    _onSession(sb.auth.currentSession);
  }

  void _listenInviteLinks() {
    final links = AppLinks();
    void handle(Uri uri) {
      final code = uri.queryParameters['c'];
      if (uri.host == 'invite' && code != null && code.isNotEmpty) {
        Api.savePendingReferral(code);
        if (mounted && sb.auth.currentSession != null) _applyPendingReferral();
      }
    }

    links.getInitialLink().then((u) {
      if (u != null) handle(u);
    }).catchError((_) {});
    _linkSub = links.uriLinkStream.listen(handle, onError: (_) {});
  }

  Future<void> _onSession(Session? session) async {
    final uid = session?.user.id;
    if (uid == null) {
      setState(() {
        _userId = null;
        _blocked = null;
        _ready = true;
      });
      return;
    }
    if (_checking || (uid == _userId && _blocked == null && _ready)) return;
    _checking = true;
    try {
      await Api.bindDevice();
      setState(() {
        _userId = uid;
        _blocked = null;
        _ready = true;
      });
      await _applyPendingReferral();
    } catch (e) {
      setState(() {
        _userId = uid;
        _blocked = frenchError(e);
        _ready = true;
      });
    } finally {
      _checking = false;
    }
  }

  Future<void> _applyPendingReferral() async {
    final code = await Api.takePendingReferral();
    if (code == null) return;
    try {
      final days = await Api.applyReferral(code);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(
            content: Text('Bienvenue ! $days jours d\'abonnement offerts, à vous et à votre parrain.')));
      }
    } catch (e) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(frenchError(e))));
    }
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    // Re-check the one-device rule each time the app comes back.
    if (state == AppLifecycleState.resumed && sb.auth.currentSession != null && _blocked == null) {
      Api.bindDevice().catchError((Object e) {
        if (e is ApiError && mounted) setState(() => _blocked = frenchError(e));
      });
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _authSub?.cancel();
    _linkSub?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (!_splashDone) return AnimatedSplash(onDone: () => setState(() => _splashDone = true));
    if (!_ready) return const Scaffold(body: Center(child: CircularProgressIndicator()));
    if (sb.auth.currentSession == null) return const LoginScreen();
    if (_blocked != null) return BlockedScreen(message: _blocked!);
    if (_userId == null) return const Scaffold(body: Center(child: CircularProgressIndicator()));
    return const HomeScreen();
  }
}
