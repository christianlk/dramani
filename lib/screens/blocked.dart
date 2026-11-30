import 'package:flutter/material.dart';

import '../services/api.dart';

class BlockedScreen extends StatelessWidget {
  final String message;
  const BlockedScreen({super.key, required this.message});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(28),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              const Icon(Icons.phonelink_lock, size: 72, color: Colors.white70),
              const SizedBox(height: 20),
              const Text('Accès bloqué', style: TextStyle(fontSize: 24, fontWeight: FontWeight.bold)),
              const SizedBox(height: 12),
              Text(message, textAlign: TextAlign.center, style: const TextStyle(fontSize: 16, height: 1.4)),
              const SizedBox(height: 32),
              ElevatedButton(onPressed: () => sb.auth.signOut(), child: const Text('Se déconnecter')),
            ],
          ),
        ),
      ),
    );
  }
}
