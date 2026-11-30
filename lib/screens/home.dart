import 'package:flutter/material.dart';

import '../services/api.dart';
import '../theme.dart';
import '../widgets/cover.dart';
import 'drama_detail.dart';
import 'paywall.dart';
import 'profile.dart';

const genres = ['Romance', 'Famille', 'Trahison', 'Comédie', 'Action', 'Mystère', 'Historique'];

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  String? _genre;
  late Future<List<Map<String, dynamic>>> _dramas;
  Map<String, dynamic>? _access;

  @override
  void initState() {
    super.initState();
    _reload();
  }

  void _reload() {
    _dramas = Api.publishedDramas(genre: _genre);
    Api.access().then((a) {
      if (mounted) setState(() => _access = a);
    }).catchError((_) {});
  }

  @override
  Widget build(BuildContext context) {
    final active = _access?['active'] == true;
    return Scaffold(
      appBar: AppBar(
        title: const Text('DRAMANI', style: TextStyle(fontWeight: FontWeight.w900, letterSpacing: 2, color: AppColors.primary)),
        actions: [
          IconButton(
            icon: const Icon(Icons.person_outline),
            onPressed: () async {
              await Navigator.push(context, MaterialPageRoute(builder: (_) => const ProfileScreen()));
              setState(_reload);
            },
          ),
        ],
      ),
      body: RefreshIndicator(
        onRefresh: () async {
          setState(_reload);
          await _dramas;
        },
        child: CustomScrollView(
          slivers: [
            SliverToBoxAdapter(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(16, 4, 16, 8),
                child: active
                    ? _banner(Icons.verified, 'Abonnement actif jusqu\'au ${_date(_access!['ends_at'])}', AppColors.gold, null)
                    : _banner(Icons.lock_open, '20 % de chaque drama est gratuit. Abonnez-vous pour tout voir !',
                        AppColors.primary, () async {
                        await Navigator.push(context, MaterialPageRoute(builder: (_) => const PaywallScreen()));
                        setState(_reload);
                      }),
              ),
            ),
            SliverToBoxAdapter(
              child: SizedBox(
                height: 44,
                child: ListView(
                  scrollDirection: Axis.horizontal,
                  padding: const EdgeInsets.symmetric(horizontal: 12),
                  children: [
                    _chip(null, 'Tout'),
                    for (final g in genres) _chip(g, g),
                  ],
                ),
              ),
            ),
            FutureBuilder<List<Map<String, dynamic>>>(
              future: _dramas,
              builder: (context, snap) {
                if (snap.connectionState != ConnectionState.done) {
                  return const SliverFillRemaining(child: Center(child: CircularProgressIndicator()));
                }
                if (snap.hasError) {
                  return SliverFillRemaining(child: Center(child: Text(frenchError(snap.error!))));
                }
                final list = snap.data!;
                if (list.isEmpty) {
                  return const SliverFillRemaining(
                      child: Center(child: Text('Aucun drama pour le moment.', style: TextStyle(color: AppColors.muted))));
                }
                return SliverPadding(
                  padding: const EdgeInsets.all(12),
                  sliver: SliverGrid(
                    gridDelegate: const SliverGridDelegateWithMaxCrossAxisExtent(
                        maxCrossAxisExtent: 200, childAspectRatio: 0.58, mainAxisSpacing: 12, crossAxisSpacing: 12),
                    delegate: SliverChildBuilderDelegate(
                      (context, i) => _DramaTile(drama: list[i]),
                      childCount: list.length,
                    ),
                  ),
                );
              },
            ),
          ],
        ),
      ),
    );
  }

  Widget _chip(String? g, String label) => Padding(
        padding: const EdgeInsets.symmetric(horizontal: 4),
        child: ChoiceChip(
          label: Text(label),
          selected: _genre == g,
          onSelected: (_) => setState(() {
            _genre = g;
            _reload();
          }),
        ),
      );

  Widget _banner(IconData icon, String text, Color color, VoidCallback? onTap) => InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(14),
        child: Container(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            color: color.withValues(alpha: 0.15),
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: color.withValues(alpha: 0.5)),
          ),
          child: Row(children: [
            Icon(icon, color: color),
            const SizedBox(width: 10),
            Expanded(child: Text(text)),
            if (onTap != null) const Icon(Icons.chevron_right),
          ]),
        ),
      );
}

String _date(dynamic iso) {
  final d = DateTime.tryParse('$iso')?.toLocal();
  if (d == null) return '';
  return '${d.day.toString().padLeft(2, '0')}/${d.month.toString().padLeft(2, '0')}/${d.year}';
}

class _DramaTile extends StatelessWidget {
  final Map<String, dynamic> drama;
  const _DramaTile({required this.drama});

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => DramaDetailScreen(drama: drama))),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(child: SizedBox(width: double.infinity, child: Cover(url: drama['cover_url'] as String?))),
          const SizedBox(height: 6),
          Text('${drama['title']}', maxLines: 2, overflow: TextOverflow.ellipsis,
              style: const TextStyle(fontWeight: FontWeight.w600)),
          Text('${drama['views'] ?? 0} vues', style: const TextStyle(color: AppColors.muted, fontSize: 12)),
        ],
      ),
    );
  }
}
