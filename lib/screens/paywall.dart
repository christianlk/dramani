import 'package:flutter/material.dart';

import '../services/api.dart';
import '../theme.dart';
import 'pay_webview.dart';

class PaywallScreen extends StatefulWidget {
  const PaywallScreen({super.key});

  @override
  State<PaywallScreen> createState() => _PaywallScreenState();
}

class _PaywallScreenState extends State<PaywallScreen> {
  bool _busy = false;

  Future<void> _buy(String plan) async {
    setState(() => _busy = true);
    try {
      final p = await Api.createPayment(plan);
      if (!mounted) return;
      final ok = await Navigator.push<bool>(
        context,
        MaterialPageRoute(
          builder: (_) => PayWebView(
            paymentId: p['payment_id'] as String,
            amount: (p['amount'] as num).toInt(),
            publicKey: p['public_key'] as String,
            sandbox: p['sandbox'] == true,
          ),
        ),
      );
      if (ok == true && mounted) {
        ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Paiement confirmé. Bon visionnage !')));
        Navigator.pop(context, true);
      }
    } catch (e) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(frenchError(e))));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Widget _plan(String plan, String title, String price, String sub, {bool best = false}) => Card(
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(16),
          side: BorderSide(color: best ? AppColors.gold : Colors.white12, width: best ? 2 : 1),
        ),
        child: Padding(
          padding: const EdgeInsets.all(18),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Row(children: [
              Text(title, style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
              const Spacer(),
              if (best)
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                  decoration: BoxDecoration(color: AppColors.gold, borderRadius: BorderRadius.circular(8)),
                  child: const Text('Meilleur prix', style: TextStyle(color: Colors.black, fontSize: 12, fontWeight: FontWeight.bold)),
                ),
            ]),
            const SizedBox(height: 6),
            Text(price, style: const TextStyle(fontSize: 28, fontWeight: FontWeight.w900)),
            Text(sub, style: const TextStyle(color: AppColors.muted)),
            const SizedBox(height: 12),
            ElevatedButton(onPressed: _busy ? null : () => _buy(plan), child: const Text('Payer avec Mobile Money / carte')),
          ]),
        ),
      );

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Abonnement')),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          const Text('Débloquez tous les épisodes', style: TextStyle(fontSize: 22, fontWeight: FontWeight.bold)),
          const SizedBox(height: 6),
          const Text('MTN, Moov, Celtiis ou carte bancaire, via Kkiapay. Sans renouvellement automatique.',
              style: TextStyle(color: AppColors.muted)),
          const SizedBox(height: 16),
          _plan('weekly', 'Hebdomadaire', '2 000 FCFA', '7 jours d\'accès illimité'),
          _plan('monthly', 'Mensuel', '4 000 FCFA', '30 jours d\'accès illimité', best: true),
          const SizedBox(height: 12),
          const Text('Astuce : invitez un proche depuis votre profil, vous gagnez chacun 1 semaine gratuite.',
              style: TextStyle(color: AppColors.muted)),
          if (_busy) const Padding(padding: EdgeInsets.all(16), child: Center(child: CircularProgressIndicator())),
        ],
      ),
    );
  }
}
