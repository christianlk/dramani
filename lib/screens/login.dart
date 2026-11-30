import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:url_launcher/url_launcher.dart';

import '../config.dart';
import '../services/api.dart';
import '../theme.dart';

class LoginScreen extends StatefulWidget {
  const LoginScreen({super.key});

  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen> {
  final _email = TextEditingController();
  final _code = TextEditingController();
  final _ref = TextEditingController();
  bool _busy = false;
  bool _codeSent = false;
  Set<String> _providers = {};

  @override
  void initState() {
    super.initState();
    _loadProviders();
  }

  /// Only show the sign-in buttons that are switched on in Supabase.
  Future<void> _loadProviders() async {
    try {
      final client = HttpClient();
      final req = await client.getUrl(Uri.parse('${AppConfig.supabaseUrl}/auth/v1/settings'));
      req.headers.set('apikey', AppConfig.supabaseAnonKey);
      final res = await req.close();
      final body = jsonDecode(await res.transform(utf8.decoder).join()) as Map;
      final ext = (body['external'] as Map?) ?? {};
      if (mounted) {
        setState(() => _providers = {for (final e in ext.entries) if (e.value == true) '${e.key}'});
      }
      client.close();
    } catch (_) {}
  }

  Future<void> _saveRef() async {
    if (_ref.text.trim().isNotEmpty) await Api.savePendingReferral(_ref.text);
  }

  Future<void> _oauth(OAuthProvider p) async {
    await _saveRef();
    setState(() => _busy = true);
    try {
      await sb.auth.signInWithOAuth(
        p,
        redirectTo: AppConfig.authRedirect,
        authScreenLaunchMode: LaunchMode.externalApplication,
        scopes: p == OAuthProvider.azure ? 'email openid profile' : null,
      );
    } catch (e) {
      _snack(frenchError(e));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _sendCode() async {
    final email = _email.text.trim().toLowerCase();
    if (!AppConfig.emailAllowed(email)) {
      _snack('Seules les adresses Gmail, Yahoo, Outlook/Hotmail et iCloud sont acceptées.');
      return;
    }
    await _saveRef();
    setState(() => _busy = true);
    try {
      await sb.auth.signInWithOtp(email: email, emailRedirectTo: AppConfig.authRedirect);
      setState(() => _codeSent = true);
      _snack('Code à 6 chiffres envoyé à $email. Vérifiez aussi les spams.');
    } catch (e) {
      _snack(e is AuthException && e.message.contains('rate') ? 'Trop de demandes. Patientez une minute.' : frenchError(e));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _verify() async {
    setState(() => _busy = true);
    try {
      await sb.auth.verifyOTP(type: OtpType.email, email: _email.text.trim().toLowerCase(), token: _code.text.trim());
    } catch (e) {
      _snack('Code incorrect ou expiré.');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  void _snack(String m) => ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(m)));

  Widget _providerButton(String label, IconData icon, OAuthProvider p) => Padding(
        padding: const EdgeInsets.only(bottom: 10),
        child: OutlinedButton.icon(onPressed: _busy ? null : () => _oauth(p), icon: Icon(icon), label: Text(label)),
      );

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 460),
            child: ListView(
              padding: const EdgeInsets.all(24),
              shrinkWrap: true,
              children: [
                Image.asset('assets/logo.png', height: 96),
                const SizedBox(height: 8),
                const Text('Les dramas africains qui vous tiennent en haleine',
                    textAlign: TextAlign.center, style: TextStyle(color: AppColors.muted)),
                const SizedBox(height: 28),
                if (_providers.contains('google'))
                  _providerButton('Continuer avec Google / Gmail', Icons.g_mobiledata, OAuthProvider.google),
                if (_providers.contains('apple')) _providerButton('Continuer avec Apple', Icons.apple, OAuthProvider.apple),
                if (_providers.contains('azure'))
                  _providerButton('Continuer avec Outlook / Hotmail', Icons.mail_outline, OAuthProvider.azure),
                if (_providers.any((p) => ['google', 'apple', 'azure'].contains(p))) ...[
                  const SizedBox(height: 14),
                  const Row(children: [
                    Expanded(child: Divider()),
                    Padding(padding: EdgeInsets.symmetric(horizontal: 8), child: Text('ou par code email')),
                    Expanded(child: Divider()),
                  ]),
                ] else
                  const Padding(
                    padding: EdgeInsets.only(bottom: 4),
                    child: Text('Connexion par code email', textAlign: TextAlign.center,
                        style: TextStyle(fontWeight: FontWeight.w600)),
                  ),
                const SizedBox(height: 14),
                TextField(
                  controller: _email,
                  enabled: !_codeSent,
                  keyboardType: TextInputType.emailAddress,
                  decoration: const InputDecoration(hintText: 'Gmail, Yahoo, Outlook ou iCloud'),
                ),
                const SizedBox(height: 10),
                if (_codeSent) ...[
                  TextField(
                    controller: _code,
                    keyboardType: TextInputType.number,
                    maxLength: 8,
                    decoration: const InputDecoration(hintText: 'Code reçu par email'),
                  ),
                  ElevatedButton(onPressed: _busy ? null : _verify, child: const Text('Valider le code')),
                  TextButton(
                      onPressed: _busy ? null : () => setState(() => _codeSent = false),
                      child: const Text('Changer d\'adresse')),
                ] else
                  ElevatedButton(onPressed: _busy ? null : _sendCode, child: const Text('Recevoir un code')),
                const SizedBox(height: 22),
                TextField(
                  controller: _ref,
                  textCapitalization: TextCapitalization.characters,
                  decoration: const InputDecoration(
                      hintText: 'Code d\'invitation (facultatif)', prefixIcon: Icon(Icons.card_giftcard)),
                ),
                const SizedBox(height: 6),
                const Text('Invité par un proche ? Entrez son code : 1 semaine offerte à vous deux.',
                    style: TextStyle(color: AppColors.muted, fontSize: 12)),
                if (_busy) const Padding(padding: EdgeInsets.all(16), child: Center(child: CircularProgressIndicator())),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
