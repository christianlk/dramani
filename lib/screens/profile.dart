import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:share_plus/share_plus.dart';

import '../config.dart';
import '../services/api.dart';
import '../theme.dart';
import 'admin.dart';
import 'creator_studio.dart';
import 'paywall.dart';

class ProfileScreen extends StatefulWidget {
  const ProfileScreen({super.key});

  @override
  State<ProfileScreen> createState() => _ProfileScreenState();
}

class _ProfileScreenState extends State<ProfileScreen> {
  Map<String, dynamic>? _p;
  Map<String, dynamic>? _a;
  final _code = TextEditingController();

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      final p = await Api.profile();
      final a = await Api.access();
      if (mounted) setState(() {
        _p = p;
        _a = a;
      });
    } catch (e) {
      _snack(frenchError(e));
    }
  }

  void _snack(String m) {
    if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(m)));
  }

  String get _inviteText {
    final code = _p!['referral_code'];
    return 'Je regarde des dramas africains sur DRAMANI 🎬 Rejoins-moi : on gagne chacun 1 semaine d\'abonnement gratuite !\n'
        '${AppConfig.inviteLink('$code')}\nMon code d\'invitation : $code';
  }

  @override
  Widget build(BuildContext context) {
    final p = _p;
    if (p == null) return Scaffold(appBar: AppBar(), body: const Center(child: CircularProgressIndicator()));
    final role = p['role'] as String;
    final active = _a?['active'] == true;
    final canEnterCode = p['referred_by'] == null &&
        DateTime.parse('${p['created_at']}').isAfter(DateTime.now().subtract(const Duration(days: 3)));
    return Scaffold(
      appBar: AppBar(title: const Text('Mon compte')),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          ListTile(
            leading: const CircleAvatar(child: Icon(Icons.person)),
            title: Text('${p['display_name'] ?? ''}'),
            subtitle: Text('${p['email'] ?? ''}'),
          ),
          Card(
            child: ListTile(
              leading: Icon(active ? Icons.verified : Icons.lock, color: active ? AppColors.gold : AppColors.muted),
              title: Text(active ? 'Abonnement actif' : 'Pas d\'abonnement'),
              subtitle: active ? Text('Jusqu\'au ${DateTime.parse('${_a!['ends_at']}').toLocal().toString().substring(0, 16)}') : null,
              trailing: active ? null : const Icon(Icons.chevron_right),
              onTap: active
                  ? null
                  : () async {
                      await Navigator.push(context, MaterialPageRoute(builder: (_) => const PaywallScreen()));
                      _load();
                    },
            ),
          ),
          const SizedBox(height: 12),
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                const Text('Invitez vos proches', style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
                const SizedBox(height: 4),
                const Text('Chaque proche qui s\'inscrit avec votre lien : 1 semaine gratuite pour lui ET pour vous.',
                    style: TextStyle(color: AppColors.muted)),
                const SizedBox(height: 12),
                Row(children: [
                  Text('${p['referral_code']}',
                      style: const TextStyle(fontSize: 26, fontWeight: FontWeight.w900, letterSpacing: 3, color: AppColors.gold)),
                  IconButton(
                    icon: const Icon(Icons.copy),
                    onPressed: () {
                      Clipboard.setData(ClipboardData(text: _inviteText));
                      _snack('Invitation copiée');
                    },
                  ),
                ]),
                ElevatedButton.icon(
                  onPressed: () => Share.share(_inviteText),
                  icon: const Icon(Icons.share),
                  label: const Text('Partager mon lien d\'invitation'),
                ),
              ]),
            ),
          ),
          if (canEnterCode) ...[
            const SizedBox(height: 12),
            Card(
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(children: [
                  TextField(
                    controller: _code,
                    textCapitalization: TextCapitalization.characters,
                    decoration: const InputDecoration(hintText: 'Code d\'un proche qui vous a invité'),
                  ),
                  const SizedBox(height: 8),
                  OutlinedButton(
                    onPressed: () async {
                      try {
                        final d = await Api.applyReferral(_code.text);
                        _snack('$d jours offerts à vous et à votre parrain !');
                        _load();
                      } catch (e) {
                        _snack(frenchError(e));
                      }
                    },
                    child: const Text('Valider le code'),
                  ),
                ]),
              ),
            ),
          ],
          const SizedBox(height: 12),
          if (role == 'viewer')
            OutlinedButton.icon(
              icon: const Icon(Icons.video_call),
              label: const Text('Devenir créateur de dramas'),
              onPressed: () async {
                final ok = await showDialog<bool>(
                  context: context,
                  builder: (_) => AlertDialog(
                    title: const Text('Devenir créateur'),
                    content: const Text(
                        'Publiez vos dramas. 20 % des épisodes sont gratuits, le reste est réservé aux abonnés. '
                        'Vous gagnez 200 FCFA pour chaque nouvel abonné payant qui regarde votre drama en premier. '
                        'Retrait dès 5 000 FCFA, après vérification de votre identité.'),
                    actions: [
                      TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('Annuler')),
                      TextButton(onPressed: () => Navigator.pop(context, true), child: const Text('Accepter')),
                    ],
                  ),
                );
                if (ok == true) {
                  await Api.becomeCreator();
                  await _load();
                }
              },
            )
          else
            ElevatedButton.icon(
              icon: const Icon(Icons.movie_creation),
              label: const Text('Espace créateur'),
              onPressed: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const CreatorStudioScreen())),
            ),
          if (role == 'admin') ...[
            const SizedBox(height: 10),
            OutlinedButton.icon(
              icon: const Icon(Icons.admin_panel_settings),
              label: const Text('Administration'),
              onPressed: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const AdminScreen())),
            ),
          ],
          const SizedBox(height: 24),
          TextButton(
            onPressed: () async {
              await sb.auth.signOut();
              if (mounted) Navigator.popUntil(context, (r) => r.isFirst);
            },
            child: const Text('Se déconnecter', style: TextStyle(color: AppColors.primary)),
          ),
        ],
      ),
    );
  }
}
