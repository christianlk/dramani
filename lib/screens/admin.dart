import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';

import '../services/api.dart';
import '../theme.dart';
import '../widgets/cover.dart';

class AdminScreen extends StatefulWidget {
  const AdminScreen({super.key});

  @override
  State<AdminScreen> createState() => _AdminScreenState();
}

class _AdminScreenState extends State<AdminScreen> {
  Map<String, dynamic>? _stats;
  List<Map<String, dynamic>> _dramas = [], _kyc = [], _withdrawals = [];

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      final s = await Api.adminStats();
      final d = await sb.from('dramas').select().eq('status', 'pending').order('created_at');
      final k = await sb.from('kyc_verifications').select().eq('status', 'pending').order('created_at');
      final w = await sb.from('withdrawals').select('*, profiles(email, display_name)').eq('status', 'pending').order('created_at');
      if (mounted) setState(() {
        _stats = s;
        _dramas = List<Map<String, dynamic>>.from(d);
        _kyc = List<Map<String, dynamic>>.from(k);
        _withdrawals = List<Map<String, dynamic>>.from(w);
      });
    } catch (e) {
      _snack(frenchError(e));
    }
  }

  void _snack(String m) {
    if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(m)));
  }

  Future<String?> _ask(String title) async {
    final c = TextEditingController();
    return showDialog<String>(
      context: context,
      builder: (_) => AlertDialog(
        title: Text(title),
        content: TextField(controller: c, decoration: const InputDecoration(hintText: 'Motif')),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context), child: const Text('Annuler')),
          TextButton(onPressed: () => Navigator.pop(context, c.text), child: const Text('OK')),
        ],
      ),
    );
  }

  Future<void> _run(Future<void> Function() f) async {
    try {
      await f();
      await _load();
    } catch (e) {
      _snack(frenchError(e));
    }
  }

  Future<void> _openKyc(String path) async {
    final url = await sb.storage.from('kyc').createSignedUrl(path, 600);
    await launchUrl(Uri.parse(url), mode: LaunchMode.externalApplication);
  }

  Future<void> _previewEpisode(String dramaId) async {
    try {
      final first = await sb.from('episodes').select('id').eq('drama_id', dramaId).order('number').limit(1);
      if (first.isEmpty) return _snack('Aucun épisode');
      // Admins can play every drama through the play function.
      final url = await Api.play(first.first['id'] as String);
      await launchUrl(Uri.parse(url), mode: LaunchMode.externalApplication);
    } catch (e) {
      _snack(frenchError(e));
    }
  }

  @override
  Widget build(BuildContext context) {
    final s = _stats ?? {};
    return DefaultTabController(
      length: 4,
      child: Scaffold(
        appBar: AppBar(
          title: const Text('Administration'),
          bottom: TabBar(isScrollable: true, tabs: [
            const Tab(text: 'Tableau'),
            Tab(text: 'Dramas (${_dramas.length})'),
            Tab(text: 'KYC (${_kyc.length})'),
            Tab(text: 'Retraits (${_withdrawals.length})'),
          ]),
        ),
        body: TabBarView(children: [
          RefreshIndicator(
            onRefresh: _load,
            child: ListView(padding: const EdgeInsets.all(16), children: [
              _stat('Utilisateurs', '${s['users'] ?? '-'}'),
              _stat('Abonnés actifs', '${s['active_subs'] ?? '-'}'),
              _stat('Revenus encaissés', fcfa((s['revenue'] as num?) ?? 0)),
              _stat('Gains versés aux créateurs', fcfa((s['rewards'] as num?) ?? 0)),
              const SizedBox(height: 20),
              OutlinedButton.icon(
                icon: const Icon(Icons.phonelink_erase),
                label: const Text('Libérer l\'appareil d\'un compte (changement de téléphone)'),
                onPressed: () async {
                  final email = await _ask('Email du compte');
                  if (email != null && email.isNotEmpty) {
                    await _run(() => Api.adminResetDevice(email));
                    _snack('Appareil libéré : la personne peut se connecter sur son nouveau téléphone.');
                  }
                },
              ),
            ]),
          ),
          ListView(children: [
            for (final d in _dramas)
              Card(
                child: Column(children: [
                  ListTile(
                    leading: SizedBox(width: 44, height: 60, child: Cover(url: d['cover_url'] as String?, radius: 6)),
                    title: Text('${d['title']}'),
                    subtitle: Text('${d['genre'] ?? ''}\n${d['description'] ?? ''}', maxLines: 3),
                  ),
                  OverflowBar(children: [
                    TextButton(onPressed: () => _previewEpisode(d['id'] as String), child: const Text('Voir ép. 1')),
                    TextButton(
                      onPressed: () async {
                        final r = await _ask('Motif du refus');
                        if (r != null) await _run(() => Api.adminReviewDrama(d['id'] as String, false, r));
                      },
                      child: const Text('Refuser', style: TextStyle(color: AppColors.primary)),
                    ),
                    TextButton(
                        onPressed: () => _run(() => Api.adminReviewDrama(d['id'] as String, true)),
                        child: const Text('Publier')),
                  ]),
                ]),
              ),
          ]),
          ListView(children: [
            for (final k in _kyc)
              Card(
                child: Column(children: [
                  ListTile(title: Text('${k['full_name']}'), subtitle: Text('${k['id_type']} n° ${k['id_number']}')),
                  OverflowBar(children: [
                    TextButton(onPressed: () => _openKyc(k['id_front_path'] as String), child: const Text('Pièce')),
                    TextButton(onPressed: () => _openKyc(k['selfie_path'] as String), child: const Text('Selfie')),
                    TextButton(
                      onPressed: () async {
                        final r = await _ask('Motif du refus');
                        if (r != null) await _run(() => Api.adminReviewKyc(k['id'] as String, false, r));
                      },
                      child: const Text('Refuser', style: TextStyle(color: AppColors.primary)),
                    ),
                    TextButton(onPressed: () => _run(() => Api.adminReviewKyc(k['id'] as String, true)), child: const Text('Valider')),
                  ]),
                ]),
              ),
          ]),
          ListView(children: [
            for (final w in _withdrawals)
              Card(
                child: Column(children: [
                  ListTile(
                    title: Text('${fcfa(w['amount'] as num)} · ${'${w['method']}'.toUpperCase()} ${w['phone']}'),
                    subtitle: Text('${(w['profiles'] as Map?)?['display_name'] ?? ''} · ${(w['profiles'] as Map?)?['email'] ?? ''}'),
                  ),
                  OverflowBar(children: [
                    TextButton(
                      onPressed: () async {
                        final r = await _ask('Motif du refus (le montant est rendu au créateur)');
                        if (r != null) await _run(() => Api.adminProcessWithdrawal(w['id'] as String, false, r));
                      },
                      child: const Text('Refuser', style: TextStyle(color: AppColors.primary)),
                    ),
                    TextButton(
                      onPressed: () => _run(() => Api.adminProcessWithdrawal(w['id'] as String, true)),
                      child: const Text('Marquer payé'),
                    ),
                  ]),
                ]),
              ),
          ]),
        ]),
      ),
    );
  }

  Widget _stat(String label, String value) => Card(
        child: ListTile(title: Text(label), trailing: Text(value, style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold))),
      );
}
