import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:qr_flutter/qr_flutter.dart';

import '../../l10n/app_localizations.dart';

import '../../models/identity.dart';
import '../../qr/qr_pairing_service.dart';
import '../../services/identity_service.dart';

class QrShowScreen extends StatelessWidget {
  const QrShowScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: Text(AppLocalizations.of(context).myQrTitle)),
      body: FutureBuilder<Identity?>(
        future: context.read<IdentityService>().load(),
        builder: (ctx, snap) {
          if (!snap.hasData) return const Center(child: CircularProgressIndicator());
          final self = snap.data!;
          final payload = context.read<QrPairingService>().encodeIdentity(self);
          return Center(
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                QrImageView(data: payload, size: 260),
                const SizedBox(height: 16),
                Text(self.displayName, style: const TextStyle(fontSize: 18)),
                const SizedBox(height: 8),
                Text(AppLocalizations.of(context).showQrSubtitle),
              ],
            ),
          );
        },
      ),
    );
  }
}
