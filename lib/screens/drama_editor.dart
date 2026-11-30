import 'dart:io';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';

import '../services/api.dart';
import '../theme.dart';
import '../widgets/cover.dart';
import 'home.dart' show genres;

class DramaEditorScreen extends StatefulWidget {
  final Map<String, dynamic>? drama;
  const DramaEditorScreen({super.key, this.drama});

  @override
  State<DramaEditorScreen> createState() => _DramaEditorScreenState();
}

class _DramaEditorScreenState extends State<DramaEditorScreen> {
  final _title = TextEditingController();
  final _desc = TextEditingController();
  String? _genre;
  Map<String, dynamic>? _d;
  List<Map<String, dynamic>> _eps = [];
  bool _busy = false;
  String? _progress;

  bool get _editable => _d == null || ['draft', 'rejected', 'pending'].contains(_d!['status']);

  @override
  void initState() {
    super.initState();
    _d = widget.drama;
    if (_d != null) {
      _title.text = '${_d!['title']}';
      _desc.text = '${_d!['description'] ?? ''}';
      _genre = _d!['genre'] as String?;
      _loadEps();
    }
  }

  Future<void> _loadEps() async {
    final r = await sb.from('episodes').select().eq('drama_id', _d!['id']).order('number');
    if (mounted) setState(() => _eps = List<Map<String, dynamic>>.from(r));
  }

  void _snack(String m) => ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(m)));

  Future<void> _save() async {
    if (_title.text.trim().length < 2) return _snack('Donnez un titre au drama.');
    setState(() => _busy = true);
    try {
      final data = {'title': _title.text.trim(), 'description': _desc.text.trim(), 'genre': _genre};
      if (_d == null) {
        _d = await sb
            .from('dramas')
            .insert({...data, 'creator_id': sb.auth.currentUser!.id, 'status': 'draft'})
            .select()
            .single();
      } else {
        final status = _d!['status'] == 'rejected' ? 'draft' : _d!['status'];
        _d = await sb.from('dramas').update({...data, 'status': status}).eq('id', _d!['id']).select().single();
      }
      _snack('Enregistré');
      setState(() {});
    } catch (e) {
      _snack(frenchError(e));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _pickCover() async {
    if (_d == null) await _save();
    if (_d == null) return;
    final f = await FilePicker.platform.pickFiles(type: FileType.image);
    final path = f?.files.single.path;
    if (path == null) return;
    setState(() => _busy = true);
    try {
      final ext = path.split('.').last.toLowerCase();
      final key = '${sb.auth.currentUser!.id}/${_d!['id']}_${DateTime.now().millisecondsSinceEpoch}.$ext';
      await sb.storage.from('covers').upload(key, File(path));
      final url = sb.storage.from('covers').getPublicUrl(key);
      _d = await sb.from('dramas').update({'cover_url': url}).eq('id', _d!['id']).select().single();
      setState(() {});
    } catch (e) {
      _snack('Image refusée (JPG/PNG, 5 Mo max).');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _addEpisode() async {
    if (_d == null) await _save();
    if (_d == null) return;
    final f = await FilePicker.platform.pickFiles(type: FileType.video);
    final file = f?.files.single;
    if (file?.path == null) return;
    if (file!.size > 50 * 1024 * 1024) return _snack('Vidéo trop lourde : 50 Mo maximum par épisode.');
    final number = _eps.isEmpty ? 1 : (_eps.last['number'] as int) + 1;
    setState(() {
      _busy = true;
      _progress = 'Envoi de l\'épisode $number…';
    });
    try {
      final ext = file.path!.split('.').last.toLowerCase();
      final key = '${sb.auth.currentUser!.id}/${_d!['id']}/ep${number}_${DateTime.now().millisecondsSinceEpoch}.$ext';
      await sb.storage.from('videos').upload(key, File(file.path!));
      await sb.from('episodes').insert({'drama_id': _d!['id'], 'number': number, 'title': 'Épisode $number', 'video_path': key});
      await _loadEps();
      _snack('Épisode $number ajouté');
    } catch (e) {
      _snack('Échec de l\'envoi (MP4, 50 Mo max). Vérifiez votre connexion.');
    } finally {
      if (mounted) setState(() {
        _busy = false;
        _progress = null;
      });
    }
  }

  Future<void> _deleteEpisode(Map<String, dynamic> ep) async {
    try {
      await sb.from('episodes').delete().eq('id', ep['id']);
      await sb.storage.from('videos').remove([ep['video_path'] as String]);
      await _loadEps();
    } catch (e) {
      _snack(frenchError(e));
    }
  }

  Future<void> _submit() async {
    await _save();
    try {
      await Api.submitDrama(_d!['id'] as String);
      _snack('Envoyé en validation. Vous serez publié après vérification.');
      if (mounted) Navigator.pop(context);
    } catch (e) {
      _snack(frenchError(e));
    }
  }

  @override
  Widget build(BuildContext context) {
    final free = _eps.isEmpty ? 0 : (_eps.length * 0.2).ceil().clamp(1, _eps.length);
    return Scaffold(
      appBar: AppBar(title: Text(_d == null ? 'Nouveau drama' : 'Modifier le drama')),
      body: AbsorbPointer(
        absorbing: _busy,
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
              GestureDetector(
                onTap: _pickCover,
                child: SizedBox(width: 100, height: 150, child: Cover(url: _d?['cover_url'] as String?)),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(children: [
                  TextField(controller: _title, decoration: const InputDecoration(hintText: 'Titre')),
                  const SizedBox(height: 8),
                  DropdownButtonFormField<String>(
                    initialValue: _genre,
                    hint: const Text('Genre'),
                    items: [for (final g in genres) DropdownMenuItem(value: g, child: Text(g))],
                    onChanged: (v) => setState(() => _genre = v),
                  ),
                  TextButton(onPressed: _pickCover, child: const Text('Choisir l\'affiche')),
                ]),
              ),
            ]),
            const SizedBox(height: 10),
            TextField(controller: _desc, maxLines: 4, decoration: const InputDecoration(hintText: 'Résumé du drama')),
            const SizedBox(height: 10),
            OutlinedButton(onPressed: _save, child: const Text('Enregistrer')),
            const SizedBox(height: 20),
            Text('Épisodes (${_eps.length}) · $free gratuit(s) automatiquement',
                style: const TextStyle(fontSize: 17, fontWeight: FontWeight.bold)),
            const Text('Les 20 % premiers épisodes sont gratuits, les autres réservés aux abonnés.',
                style: TextStyle(color: AppColors.muted)),
            for (final e in _eps)
              ListTile(
                leading: CircleAvatar(child: Text('${e['number']}')),
                title: Text('${e['title']}'),
                subtitle: Text((e['number'] as int) <= free ? 'Gratuit' : 'Abonnés'),
                trailing: e == _eps.last && _editable
                    ? IconButton(icon: const Icon(Icons.delete_outline), onPressed: () => _deleteEpisode(e))
                    : null,
              ),
            if (_progress != null) Padding(padding: const EdgeInsets.all(12), child: Text(_progress!)),
            if (_busy) const LinearProgressIndicator(),
            const SizedBox(height: 10),
            ElevatedButton.icon(onPressed: _addEpisode, icon: const Icon(Icons.upload), label: const Text('Ajouter un épisode (vidéo)')),
            const SizedBox(height: 10),
            if (_d != null && ['draft', 'rejected'].contains(_d!['status']))
              OutlinedButton(onPressed: _submit, child: const Text('Envoyer en validation')),
            if (_d?['status'] == 'pending')
              const Text('En cours de validation par l\'équipe DRAMANI.', textAlign: TextAlign.center),
          ],
        ),
      ),
    );
  }
}
