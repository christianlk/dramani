import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:webview_flutter/webview_flutter.dart';
import 'package:webview_windows/webview_windows.dart' as win;

import '../services/api.dart';

/// Kkiapay widget (k.js) inside a webview. The subscription is only granted after the server
/// re-checks the transaction with Kkiapay (pay function), never on the word of the app.
class PayWebView extends StatefulWidget {
  final String paymentId;
  final int amount;
  final String publicKey;
  final bool sandbox;
  const PayWebView({super.key, required this.paymentId, required this.amount, required this.publicKey, required this.sandbox});

  @override
  State<PayWebView> createState() => _PayWebViewState();
}

class _PayWebViewState extends State<PayWebView> {
  WebViewController? _mobile;
  win.WebviewController? _windows;
  StreamSubscription? _winSub;
  Timer? _poll;
  bool _verifying = false;
  bool _done = false;
  String _status = 'Ouverture du paiement sécurisé…';

  String get _html => '''
<!doctype html><html><head><meta name="viewport" content="width=device-width,initial-scale=1">
<style>body{background:#0B0B12;color:#fff;font-family:sans-serif;text-align:center;padding:40px 16px}
button{background:#E5304A;color:#fff;border:0;border-radius:12px;padding:14px 22px;font-size:16px}</style></head>
<body><h2>DRAMANI</h2><p>${widget.amount} FCFA</p><button onclick="pay()">Payer</button>
<script src="https://cdn.kkiapay.me/k.js"></script>
<script>
function send(o){var s=JSON.stringify(o);
  if(window.DramaniPay){DramaniPay.postMessage(s);}
  else if(window.chrome&&window.chrome.webview){window.chrome.webview.postMessage(s);}}
function pay(){openKkiapayWidget({amount:${widget.amount},key:"${widget.publicKey}",sandbox:${widget.sandbox},
  partnerId:"${widget.paymentId}",position:"center",theme:"#E5304A"});}
addSuccessListener(function(r){send({type:"success",transactionId:r.transactionId});});
addFailedListener(function(r){send({type:"failed"});});
setTimeout(pay,600);
</script></body></html>''';

  @override
  void initState() {
    super.initState();
    if (Platform.isWindows) {
      _initWindows();
    } else {
      _mobile = WebViewController()
        ..setJavaScriptMode(JavaScriptMode.unrestricted)
        ..setBackgroundColor(const Color(0xFF0B0B12))
        ..addJavaScriptChannel('DramaniPay', onMessageReceived: (m) => _onMessage(m.message))
        ..loadHtmlString(_html, baseUrl: 'https://dramani.app/');
    }
    // Safety net: the webhook may confirm the payment even if the callback is lost.
    _poll = Timer.periodic(const Duration(seconds: 6), (_) => _checkStatus());
  }

  Future<void> _initWindows() async {
    final c = win.WebviewController();
    await c.initialize();
    _winSub = c.webMessage.listen((m) => _onMessage(m is String ? m : jsonEncode(m)));
    await c.loadStringContent(_html);
    if (mounted) setState(() => _windows = c);
  }

  Future<void> _onMessage(String raw) async {
    Map<String, dynamic> m;
    try {
      m = (jsonDecode(raw) as Map).cast<String, dynamic>();
    } catch (_) {
      return;
    }
    if (m['type'] == 'success') {
      await _verify('${m['transactionId']}');
    } else if (m['type'] == 'failed') {
      if (mounted) setState(() => _status = 'Paiement échoué ou annulé. Vous pouvez réessayer.');
    }
  }

  Future<void> _verify(String tx) async {
    if (_verifying) return;
    setState(() {
      _verifying = true;
      _status = 'Vérification du paiement…';
    });
    for (var attempt = 0; attempt < 5; attempt++) {
      try {
        await Api.verifyPayment(widget.paymentId, tx);
        _finish();
        return;
      } catch (e) {
        if (attempt == 4 && mounted) setState(() => _status = frenchError(e));
        await Future.delayed(const Duration(seconds: 3));
      }
    }
    _verifying = false;
  }

  void _finish() {
    if (_done || !mounted) return;
    _done = true;
    _poll?.cancel();
    Navigator.pop(context, true);
  }

  Future<void> _checkStatus() async {
    if (_verifying || _done) return;
    try {
      if (await Api.paymentStatus(widget.paymentId) == 'success') _finish();
    } catch (_) {}
  }

  @override
  void dispose() {
    _poll?.cancel();
    _winSub?.cancel();
    _windows?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Paiement')),
      body: Column(children: [
        Padding(padding: const EdgeInsets.all(8), child: Text(_status, textAlign: TextAlign.center)),
        Expanded(
          child: _mobile != null
              ? WebViewWidget(controller: _mobile!)
              : _windows != null
                  ? win.Webview(_windows!)
                  : const Center(child: CircularProgressIndicator()),
        ),
      ]),
    );
  }
}
