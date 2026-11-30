import 'package:flutter/material.dart';

import '../services/api.dart';
import '../theme.dart';
import '../widgets/cover.dart';
import 'paywall.dart';
import 'player.dart';

class DramaDetailScreen extends StatefulWidget {
  final Map<String, dynamic> drama;
  const DramaDetailScreen({super.key, required this.drama});

  @override
  State<DramaDetailScreen> createState() => _DramaDetailScreenState();
}

class _DramaDetailScreenState extends State<DramaDetailScreen> {
  late Future<List<Map<String, dynamic>>> _eps;
  bool _active = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  void _load() {
    _eps = Api.episodes(widget.drama['id'] as String);
    Api.access().then((a) {
      if (mounted) setState(() => _active = a['active'] == true);
    }).catchError((_) {});
  }

  Future<void> _open(List<Map<String, dynamic>> eps, int index) async {
    final ep = eps[index];
    if (ep['is_free'] != true && !_active) {
      final paid = await Navigator.push<bool>(context, MaterialPageRoute(builder: (_) => const PaywallScreen()));
      if (paid == true) setState(_load);
      return;
    }
    await Navigator.push(context,
        MaterialPageRoute(builder: (_) => PlayerScreen(drama: widget.drama, episodes: eps, index: index)));
    setState(_load);
  }

  @override
  Widget build(BuildContext context) {
    final d = widget.drama;
    return Scaffold(
      appBar: AppBar(title: Text('${d['title']}')),
      body: FutureBuilder<List<Map<String, dynamic>>>(
        future: _eps,
        builder: (context, snap) {
          final eps = snap.data ?? [];
          return ListView(
            padding: const EdgeInsets.all(16),
            children: [
              Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                SizedBox(width: 120, height: 180, child: Cover(url: d['cover_url'] as String?)),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Text('${d['title']}', style: const TextStyle(fontSize: 20, fontWeight: FontWeight.bold)),
                    const SizedBox(height: 6),
                    if (d['genre'] != null) Text('${d['genre']}', style: const TextStyle(color: AppColors.gold)),
                    const SizedBox(height: 6),
                    Text('${eps.length} épisodes · ${eps.where((e) => e['is_free'] == true).length} gratuits',
                        style: const TextStyle(color: AppColors.muted)),
                    const SizedBox(height: 12),
                    if (eps.isNotEmpty)
                      ElevatedButton.icon(
                          onPressed: () => _open(eps, 0), icon: const Icon(Icons.play_arrow), label: const Text('Regarder')),
                  ]),
                ),
              ]),
              const SizedBox(height: 16),
              if ((d['description'] ?? '').toString().isNotEmpty)
                Text('${d['description']}', style: const TextStyle(height: 1.4)),
              const SizedBox(height: 16),
              if (snap.connectionState != ConnectionState.done) const Center(child: CircularProgressIndicator()),
              for (var i = 0; i < eps.length; i++)
                Card(
                  child: ListTile(
                    leading: CircleAvatar(backgroundColor: AppColors.bg, child: Text('${eps[i]['number']}')),
                    title: Text((eps[i]['title'] ?? '').toString().isEmpty ? 'Épisode ${eps[i]['number']}' : '${eps[i]['title']}'),
                    subtitle: Text(eps[i]['is_free'] == true ? 'Gratuit' : (_active ? 'Inclus dans votre abonnement' : 'Abonnés')),
                    trailing: Icon(eps[i]['is_free'] == true || _active ? Icons.play_circle_fill : Icons.lock,
                        color: eps[i]['is_free'] == true || _active ? AppColors.primary : AppColors.muted),
                    onTap: () => _open(eps, i),
                  ),
                ),
            ],
          );
        },
      ),
    );
  }
}
