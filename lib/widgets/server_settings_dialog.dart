import 'package:flutter/material.dart';
import '../state/app_state.dart';
import '../theme/sumutgo_theme.dart';
import 'blur_gate_box.dart';

Future<void> showServerSettingsDialog(BuildContext context, SumutGoState appState) async {
  await showDialog<void>(
    context: context,
    builder: (ctx) => _ServerSettingsDialog(appState: appState),
  );
}

class _ServerSettingsDialog extends StatefulWidget {
  final SumutGoState appState;

  const _ServerSettingsDialog({required this.appState});

  @override
  State<_ServerSettingsDialog> createState() => _ServerSettingsDialogState();
}

class _ServerSettingsDialogState extends State<_ServerSettingsDialog> {
  late final TextEditingController urlCtrl;
  bool testing = false;

  @override
  void initState() {
    super.initState();
    urlCtrl = TextEditingController(text: widget.appState.apiBaseUrl);
  }

  @override
  void dispose() {
    urlCtrl.dispose();
    super.dispose();
  }

  Future<void> _saveAndSync() async {
    setState(() => testing = true);
    await widget.appState.setApiBaseUrl(urlCtrl.text.trim());
    if (!mounted) return;
    setState(() => testing = false);
    if (!widget.appState.isOfflineFallback) {
      Navigator.of(context).pop();
      showSumutToast(context, 'Terhubung ke API SumutGO! Katalog disinkronkan.');
    } else if (widget.appState.isServerReachable && widget.appState.requiresAuthForSync) {
      Navigator.of(context).pop();
      showSumutToast(
        context,
        'Server API terhubung! Silakan Masuk untuk menyinkronkan data live.',
        tone: 'info',
      );
    } else {
      showSumutToast(
        context,
        'Server tidak merespons. Menggunakan data seed lokal.',
        tone: 'info',
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      backgroundColor: Colors.white,
      surfaceTintColor: Colors.white,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
      title: const Text(
        'Pengaturan Server API v1',
        style: TextStyle(fontSize: 17, fontWeight: FontWeight.w800, color: SumutColors.ink),
      ),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            !widget.appState.isOfflineFallback
                ? 'Status saat ini: Terhubung ke Server API Live'
                : (widget.appState.isServerReachable && widget.appState.requiresAuthForSync)
                    ? 'Status saat ini: Server Terhubung (Masuk untuk data live)'
                    : 'Status saat ini: Mode Fallback Lokal (Server belum terhubung)',
            style: TextStyle(
              fontSize: 11.5,
              fontWeight: FontWeight.w700,
              color: !widget.appState.isOfflineFallback
                  ? SumutColors.emeraldText
                  : (widget.appState.isServerReachable && widget.appState.requiresAuthForSync)
                      ? SumutColors.lokale
                      : SumutColors.amberText,
            ),
          ),
          const SizedBox(height: 12),
          TextField(
            controller: urlCtrl,
            decoration: const InputDecoration(
              labelText: 'Base URL REST API v1',
              hintText: 'http://10.0.2.2:8080/api/v1',
            ),
          ),
          const SizedBox(height: 10),
          Wrap(
            spacing: 6,
            runSpacing: 6,
            children: [
              ActionChip(
                label: const Text('Lokal (localhost:8080)', style: TextStyle(fontSize: 11)),
                onPressed: () => urlCtrl.text = 'http://localhost:8080/api/v1',
              ),
              ActionChip(
                label: const Text('Emulator (10.0.2.2:8080)', style: TextStyle(fontSize: 11)),
                onPressed: () => urlCtrl.text = 'http://10.0.2.2:8080/api/v1',
              ),
              ActionChip(
                label: const Text('Produksi (Render)', style: TextStyle(fontSize: 11)),
                onPressed: () => urlCtrl.text = 'https://sumutgo-tourguides.onrender.com/api/v1',
              ),
            ],
          ),
        ],
      ),
      actions: [
        TextButton(onPressed: () => Navigator.of(context).pop(), child: const Text('Tutup')),
        ElevatedButton(
          onPressed: testing ? null : _saveAndSync,
          child: Text(testing ? 'Menguji...' : 'Simpan & Sinkronkan'),
        ),
      ],
    );
  }
}
