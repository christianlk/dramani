import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'device.dart';

final sb = Supabase.instance.client;

class ApiError implements Exception {
  final String code;
  ApiError(this.code);
  @override
  String toString() => code;
}

/// Human-readable French messages for server error codes.
String frenchError(Object e) {
  final code = e is ApiError ? e.code : e.toString();
  const m = {
    'DEVICE_TAKEN': 'Ce téléphone est déjà lié à un autre compte DRAMANI. Un seul compte est autorisé par appareil.',
    'ACCOUNT_ON_OTHER_DEVICE': 'Votre compte est déjà utilisé sur un autre appareil. Un compte ne peut être connecté que sur un seul appareil. Contactez le support pour changer d\'appareil.',
    'DEVICE_NOT_ALLOWED': 'Cet appareil n\'est pas autorisé pour ce compte.',
    'SUBSCRIPTION_REQUIRED': 'Abonnement requis pour regarder cet épisode.',
    'ALREADY_REFERRED': 'Vous avez déjà utilisé un code d\'invitation.',
    'TOO_LATE': 'Le code d\'invitation doit être saisi dans les 3 jours après l\'inscription.',
    'BAD_CODE': 'Code d\'invitation introuvable.',
    'OWN_CODE': 'Vous ne pouvez pas utiliser votre propre code.',
    'SAME_DEVICE': 'Code refusé : même appareil que le parrain.',
    'KYC_REQUIRED': 'Vérification d\'identité requise avant votre premier retrait.',
    'KYC_PENDING': 'Votre vérification d\'identité est en cours d\'examen.',
    'KYC_REJECTED': 'Votre vérification d\'identité a été refusée. Recommencez avec des photos nettes.',
    'WITHDRAWAL_PENDING': 'Vous avez déjà une demande de retrait en cours.',
    'BALANCE_TOO_LOW': 'Solde insuffisant : minimum 5 000 FCFA pour retirer.',
    'BAD_AMOUNT': 'Montant invalide (minimum 5 000 FCFA, maximum votre solde).',
    'BAD_PHONE': 'Numéro de téléphone invalide.',
    'NO_EPISODES': 'Ajoutez au moins un épisode avant d\'envoyer.',
    'PAYMENT_NOT_CONFIGURED': 'Le paiement n\'est pas encore activé. Réessayez plus tard.',
    'NOT_PAID': 'Paiement non confirmé par Kkiapay.',
    'NOT_VERIFIED': 'Paiement introuvable chez Kkiapay. Réessayez dans un instant.',
    'EMAIL_NOT_ALLOWED': 'Seuls Gmail, Yahoo, Outlook/Hotmail et iCloud sont acceptés.',
  };
  for (final k in m.keys) {
    if (code.contains(k)) return m[k]!;
  }
  if (code.contains('Database error saving new user')) return m['EMAIL_NOT_ALLOWED']!;
  if (code.contains('SocketException') || code.contains('Failed host lookup')) {
    return 'Pas de connexion Internet.';
  }
  return 'Une erreur est survenue. Réessayez.';
}

Map<String, dynamic> _map(dynamic r) => (r as Map).cast<String, dynamic>();

void _check(Map<String, dynamic> r) {
  if (r['ok'] != true) throw ApiError('${r['error'] ?? 'ERROR'}');
}

class Api {
  static const _storage = FlutterSecureStorage();

  // ---------- device & referral ----------
  static Future<void> bindDevice() async {
    final r = _map(await sb.rpc('bind_device', params: {'p_hash': await DeviceId.hash(), 'p_platform': DeviceId.platform}));
    _check(r);
  }

  static Future<void> savePendingReferral(String code) =>
      _storage.write(key: 'pending_ref', value: code.trim().toUpperCase());

  static Future<String?> takePendingReferral() async {
    final c = await _storage.read(key: 'pending_ref');
    if (c != null) await _storage.delete(key: 'pending_ref');
    return (c == null || c.isEmpty) ? null : c;
  }

  static Future<int> applyReferral(String code) async {
    final r = _map(await sb.rpc('apply_referral', params: {'p_code': code.trim().toUpperCase()}));
    _check(r);
    return (r['days'] as num?)?.toInt() ?? 7;
  }

  // ---------- profile & access ----------
  static Future<Map<String, dynamic>> profile() async =>
      await sb.from('profiles').select().eq('id', sb.auth.currentUser!.id).single();

  static Future<Map<String, dynamic>> access() async => _map(await sb.rpc('my_access'));

  static Future<void> becomeCreator() async => _check(_map(await sb.rpc('become_creator')));

  // ---------- catalogue ----------
  static Future<List<Map<String, dynamic>>> publishedDramas({String? genre}) async {
    var q = sb.from('dramas').select().eq('status', 'published');
    if (genre != null) q = q.eq('genre', genre);
    return List<Map<String, dynamic>>.from(await q.order('created_at', ascending: false));
  }

  static Future<List<Map<String, dynamic>>> episodes(String dramaId) async => List<Map<String, dynamic>>.from(
      await sb.from('episodes_public').select().eq('drama_id', dramaId).order('number'));

  /// Returns a signed URL, or throws ApiError('SUBSCRIPTION_REQUIRED').
  static Future<String> play(String episodeId) async {
    try {
      final res = await sb.functions.invoke('play',
          body: {'episode_id': episodeId}, headers: {'x-device-hash': await DeviceId.hash()});
      final r = _map(res.data);
      _check(r);
      return r['url'] as String;
    } on FunctionException catch (e) {
      final d = e.details;
      throw ApiError(d is Map ? '${d['error']}' : 'ERROR ${e.status}');
    }
  }

  // ---------- payments ----------
  static Future<Map<String, dynamic>> _pay(Map<String, dynamic> body) async {
    try {
      final r = _map((await sb.functions.invoke('pay', body: body)).data);
      _check(r);
      return r;
    } on FunctionException catch (e) {
      final d = e.details;
      throw ApiError(d is Map ? '${d['error']}' : 'ERROR ${e.status}');
    }
  }

  static Future<Map<String, dynamic>> createPayment(String plan) => _pay({'action': 'create', 'plan': plan});
  static Future<Map<String, dynamic>> verifyPayment(String paymentId, String tx) =>
      _pay({'action': 'verify', 'payment_id': paymentId, 'transaction_id': tx});
  static Future<String> paymentStatus(String paymentId) async =>
      (await _pay({'action': 'status', 'payment_id': paymentId}))['status'] as String;

  // ---------- creator ----------
  static Future<Map<String, dynamic>> wallet() async =>
      await sb.from('wallets').select().eq('user_id', sb.auth.currentUser!.id).single();

  static Future<List<Map<String, dynamic>>> walletTransactions() async => List<Map<String, dynamic>>.from(await sb
      .from('wallet_transactions')
      .select()
      .eq('user_id', sb.auth.currentUser!.id)
      .order('created_at', ascending: false)
      .limit(50));

  static Future<List<Map<String, dynamic>>> myDramas() async => List<Map<String, dynamic>>.from(await sb
      .from('dramas')
      .select()
      .eq('creator_id', sb.auth.currentUser!.id)
      .order('created_at', ascending: false));

  static Future<void> submitDrama(String id) async => _check(_map(await sb.rpc('submit_drama', params: {'p_drama': id})));

  static Future<String?> latestKycStatus() async {
    final r = await sb
        .from('kyc_verifications')
        .select('status')
        .eq('user_id', sb.auth.currentUser!.id)
        .order('created_at', ascending: false)
        .limit(1);
    return r.isEmpty ? null : r.first['status'] as String;
  }

  static Future<void> requestWithdrawal(int amount, String method, String phone) async => _check(_map(await sb
      .rpc('request_withdrawal', params: {'p_amount': amount, 'p_method': method, 'p_phone': phone})));

  // ---------- admin ----------
  static Future<Map<String, dynamic>> adminStats() async => _map(await sb.rpc('admin_stats'));
  static Future<void> adminReviewDrama(String id, bool publish, [String? reason]) async => _check(_map(await sb
      .rpc('admin_review_drama', params: {'p_drama': id, 'p_publish': publish, 'p_reason': reason})));
  static Future<void> adminReviewKyc(String id, bool ok, [String? reason]) async => _check(
      _map(await sb.rpc('admin_review_kyc', params: {'p_kyc': id, 'p_approve': ok, 'p_reason': reason})));
  static Future<void> adminProcessWithdrawal(String id, bool paid, [String? note]) async => _check(_map(
      await sb.rpc('admin_process_withdrawal', params: {'p_id': id, 'p_paid': paid, 'p_note': note})));
  static Future<void> adminResetDevice(String email) async =>
      _check(_map(await sb.rpc('admin_reset_device', params: {'p_email': email})));
}

String fcfa(num n) {
  final neg = n < 0;
  final s = n.toInt().abs().toString();
  final b = StringBuffer();
  for (var i = 0; i < s.length; i++) {
    if (i > 0 && (s.length - i) % 3 == 0) b.write(' ');
    b.write(s[i]);
  }
  return '${neg ? '-' : ''}$b FCFA';
}
