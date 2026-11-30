import 'package:flutter/material.dart';

import '../services/api.dart';
import '../theme.dart';
import '../widgets/cover.dart';
import 'drama_editor.dart';
import 'withdraw.dart';

class CreatorStudioScreen extends StatefulWidget {
  const CreatorStudioScreen({super.key});

  @override
  State<CreatorStudioScreen> createState() => _CreatorStudioScreenState();
}

class _CreatorStudioScreenState extends State<CreatorStudioScreen> {
  Map<String, dynamic>? _wallet;
  List<Map<String, dynamic>> _tx = [];
  List<Map<String, dynamic>> _dramas = [];

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      final w = await Api.wallet();
      final t = await Api.walletTransactions();
      final d = await Api.myDramas();
      if (mounted) setState(() {
        _wallet = w;
        _tx = t;
        _dramas = d;
      });
    } catch (e) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(frenchError(e))));
    }
  }

  static const _statusLabel = {
    'draft': 'Brouillon',
    'pending': 'En validation',
    'published': 'Publié',
    'rejected': 'Refusé',
  };

  @override
  Widget build(BuildContext context) {
    final bal = (_wallet?['balance'] as num?) ?? 0;
    return Scaffold(
      appBar: AppBar(title: const Text('Espace créateur')),
      floatingActionButton: FloatingActionButton.extended(
        backgroundColor: AppColors.primary,
        icon: const Icon(Icons.add),
        label: const Text('Nouveau drama'),
        onPressed: () async {
          await Navigator.push(context, MaterialPageRoute(builder: (_) => const DramaEditorScreen()));
          _load();
        },
      ),
      body: RefreshIndicator(
        onRefresh: _load,
        child: ListView(
          padding: const EdgeInsets.fromLTRB(16, 16, 16, 90),
          children: [
            Card(
              child: Padding(
                padding: const EdgeInsets.all(18),
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  const Text('Mon portefeuille', style: TextStyle(color: AppColors.muted)),
                  Text(fcfa(bal), style: const TextStyle(fontSize: 30, fontWeight: FontWeight.w900, color: AppColors.gold)),
                  Text('Total gagné : ${fcfa((_wallet?['total_earned'] as num?) ?? 0)}',
                      style: const TextStyle(color: AppColors.muted)),
                  const SizedBox(height: 12),
                  ElevatedButton(
                    onPressed: bal >= 5000
                        ? () async {
                            await Navigator.push(
                                context, MaterialPageRoute(builder: (_) => WithdrawScreen(balance: bal.toInt())));
                            _load();
                          }
                        : null,
                    child: Text(bal >= 5000 ? 'Demander un retrait' : 'Retrait possible dès 5 000 FCFA'),
                  ),
                ]),
              ),
            ),
            const SizedBox(height: 16),
            const Text('Mes dramas', style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
            if (_dramas.isEmpty)
              const Padding(padding: EdgeInsets.all(12), child: Text('Aucun drama. Créez le premier !')),
            for (final d in _dramas)
              Card(
                child: ListTile(
                  leading: SizedBox(width: 44, height: 60, child: Cover(url: d['cover_url'] as String?, radius: 6)),
                  title: Text('${d['title']}'),
                  subtitle: Text('${_statusLabel[d['status']] ?? d['status']} · ${d['views']} spectateurs'
                      '${d['status'] == 'rejected' && d['reject_reason'] != null ? '\nMotif : ${d['reject_reason']}' : ''}'),
                  trailing: const Icon(Icons.edit),
                  onTap: () async {
                    await Navigator.push(context, MaterialPageRoute(builder: (_) => DramaEditorScreen(drama: d)));
                    _load();
                  },
                ),
              ),
            const SizedBox(height: 16),
            const Text('Historique', style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
            for (final t in _tx)
              ListTile(
                dense: true,
                title: Text('${t['label'] ?? t['kind']}'),
                subtitle: Text('${t['created_at']}'.substring(0, 16).replaceFirst('T', ' ')),
                trailing: Text(
                  '${(t['amount'] as num) > 0 ? '+' : ''}${fcfa(t['amount'] as num)}',
                  style: TextStyle(color: (t['amount'] as num) > 0 ? Colors.greenAccent : AppColors.primary),
                ),
              ),
          ],
        ),
      ),
    );
  }
}
