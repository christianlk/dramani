import 'package:flutter/material.dart';

import '../services/api.dart';
import '../theme.dart';
import 'kyc.dart';

class WithdrawScreen extends StatefulWidget {
  final int balance;
  const WithdrawScreen({super.key, required this.balance});

  @override
  State<WithdrawScreen> createState() => _WithdrawScreenState();
}

class _WithdrawScreenState extends State<WithdrawScreen> {
  final _amount = TextEditingController();
  final _phone = TextEditingController(text: '+229 ');
  String _method = 'mtn';
  String? _kyc;
  bool _loading = true;
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    _amount.text = '${widget.balance}';
    _checkKyc();
  }

  Future<void> _checkKyc() async {
    final k = await Api.latestKycStatus();
    if (mounted) setState(() {
      _kyc = k;
      _loading = false;
    });
  }

  Future<void> _send() async {
    setState(() => _busy = true);
    try {
      await Api.requestWithdrawal(int.tryParse(_amount.text.replaceAll(' ', '')) ?? 0, _method, _phone.text.trim());
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Demande envoyée. Paiement sur votre Mobile Money sous 48 h ouvrées.')));
      Navigator.pop(context);
    } catch (e) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(frenchError(e))));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Retrait')),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : _kyc != 'approved'
              ? _kycBlock()
              : ListView(padding: const EdgeInsets.all(16), children: [
                  Text('Solde disponible : ${fcfa(widget.balance)}', style: const TextStyle(fontSize: 18)),
                  const SizedBox(height: 16),
                  TextField(
                    controller: _amount,
                    keyboardType: TextInputType.number,
                    decoration: const InputDecoration(labelText: 'Montant (min. 5 000 FCFA)'),
                  ),
                  const SizedBox(height: 12),
                  SegmentedButton<String>(
                    segments: const [
                      ButtonSegment(value: 'mtn', label: Text('MTN')),
                      ButtonSegment(value: 'moov', label: Text('Moov')),
                      ButtonSegment(value: 'celtiis', label: Text('Celtiis')),
                    ],
                    selected: {_method},
                    onSelectionChanged: (s) => setState(() => _method = s.first),
                  ),
                  const SizedBox(height: 12),
                  TextField(
                    controller: _phone,
                    keyboardType: TextInputType.phone,
                    decoration: const InputDecoration(labelText: 'Numéro Mobile Money'),
                  ),
                  const SizedBox(height: 20),
                  ElevatedButton(onPressed: _busy ? null : _send, child: const Text('Demander le retrait')),
                ]),
    );
  }

  Widget _kycBlock() {
    final msg = switch (_kyc) {
      'pending' => 'Votre vérification d\'identité est en cours. Vous pourrez retirer dès qu\'elle sera validée.',
      'rejected' => 'Votre vérification a été refusée. Recommencez avec des photos nettes.',
      _ => 'Pour votre premier retrait, vérifiez votre identité (une seule fois).',
    };
    return Padding(
      padding: const EdgeInsets.all(24),
      child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
        const Icon(Icons.badge, size: 64, color: AppColors.gold),
        const SizedBox(height: 16),
        Text(msg, textAlign: TextAlign.center, style: const TextStyle(fontSize: 16)),
        const SizedBox(height: 20),
        if (_kyc != 'pending')
          ElevatedButton(
            onPressed: () async {
              await Navigator.push(context, MaterialPageRoute(builder: (_) => const KycScreen()));
              _checkKyc();
            },
            child: const Text('Vérifier mon identité'),
          ),
      ]),
    );
  }
}
