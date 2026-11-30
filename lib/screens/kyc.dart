import 'dart:io';

import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';

import '../services/api.dart';
import '../theme.dart';

class KycScreen extends StatefulWidget {
  const KycScreen({super.key});

  @override
  State<KycScreen> createState() => _KycScreenState();
}

class _KycScreenState extends State<KycScreen> {
  final _name = TextEditingController();
  final _number = TextEditingController();
  String _type = 'cni';
  XFile? _idPhoto;
  XFile? _selfie;
  bool _busy = false;

  bool get _hasCamera => Platform.isAndroid || Platform.isIOS;

  Future<void> _pick(bool selfie) async {
    final f = await ImagePicker().pickImage(
      source: _hasCamera ? ImageSource.camera : ImageSource.gallery,
      preferredCameraDevice: selfie ? CameraDevice.front : CameraDevice.rear,
      maxWidth: 1600,
      imageQuality: 80,
    );
    if (f == null) return;
    setState(() {
      if (selfie) {
        _selfie = f;
      } else {
        _idPhoto = f;
      }
    });
  }

  Future<void> _send() async {
    if (_name.text.trim().length < 3 || _number.text.trim().length < 4 || _idPhoto == null || _selfie == null) {
      ScaffoldMessenger.of(context)
          .showSnackBar(const SnackBar(content: Text('Remplissez tout et prenez les deux photos.')));
      return;
    }
    setState(() => _busy = true);
    try {
      final uid = sb.auth.currentUser!.id;
      final t = DateTime.now().millisecondsSinceEpoch;
      final idKey = '$uid/id_$t.jpg';
      final selfieKey = '$uid/selfie_$t.jpg';
      await sb.storage.from('kyc').upload(idKey, File(_idPhoto!.path));
      await sb.storage.from('kyc').upload(selfieKey, File(_selfie!.path));
      await sb.from('kyc_verifications').insert({
        'user_id': uid,
        'full_name': _name.text.trim(),
        'id_type': _type,
        'id_number': _number.text.trim(),
        'id_front_path': idKey,
        'selfie_path': selfieKey,
      });
      if (!mounted) return;
      ScaffoldMessenger.of(context)
          .showSnackBar(const SnackBar(content: Text('Documents envoyés. Validation sous 48 h ouvrées.')));
      Navigator.pop(context);
    } catch (e) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(frenchError(e))));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Widget _photo(String label, XFile? f, bool selfie) => Expanded(
        child: GestureDetector(
          onTap: () => _pick(selfie),
          child: Container(
            height: 140,
            margin: const EdgeInsets.all(4),
            decoration: BoxDecoration(color: AppColors.card, borderRadius: BorderRadius.circular(12)),
            child: f == null
                ? Column(mainAxisAlignment: MainAxisAlignment.center, children: [
                    Icon(selfie ? Icons.face : Icons.badge, size: 36),
                    const SizedBox(height: 6),
                    Text(label, textAlign: TextAlign.center),
                  ])
                : ClipRRect(borderRadius: BorderRadius.circular(12), child: Image.file(File(f.path), fit: BoxFit.cover)),
          ),
        ),
      );

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Vérification d\'identité')),
      body: ListView(padding: const EdgeInsets.all(16), children: [
        const Text('Ces informations servent uniquement à sécuriser vos retraits.', style: TextStyle(color: AppColors.muted)),
        const SizedBox(height: 14),
        TextField(controller: _name, decoration: const InputDecoration(labelText: 'Nom et prénoms (comme sur la pièce)')),
        const SizedBox(height: 10),
        DropdownButtonFormField<String>(
          initialValue: _type,
          items: const [
            DropdownMenuItem(value: 'cni', child: Text('Carte d\'identité')),
            DropdownMenuItem(value: 'cip', child: Text('CIP / Certificat d\'identification')),
            DropdownMenuItem(value: 'passeport', child: Text('Passeport')),
            DropdownMenuItem(value: 'permis', child: Text('Permis de conduire')),
          ],
          onChanged: (v) => setState(() => _type = v ?? 'cni'),
        ),
        const SizedBox(height: 10),
        TextField(controller: _number, decoration: const InputDecoration(labelText: 'Numéro de la pièce')),
        const SizedBox(height: 10),
        Row(children: [_photo('Photo de la pièce', _idPhoto, false), _photo('Selfie', _selfie, true)]),
        const SizedBox(height: 16),
        ElevatedButton(onPressed: _busy ? null : _send, child: const Text('Envoyer')),
        if (_busy) const Padding(padding: EdgeInsets.all(12), child: LinearProgressIndicator()),
      ]),
    );
  }
}
