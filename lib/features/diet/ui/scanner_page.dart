import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:mobile_scanner/mobile_scanner.dart';

import '../../../data/providers.dart';
import '../../../data/repo/barcode_lookup.dart';
import 'manual_meal.dart';
import 'portion_dialog.dart';

/// Lê o código de barras de um produto embalado e lança a refeição.
/// Sem internet e fora do cache (ou produto desconhecido), cai no lançamento manual.
class ScannerPage extends ConsumerStatefulWidget {
  const ScannerPage({super.key});

  @override
  ConsumerState<ScannerPage> createState() => _ScannerPageState();
}

class _ScannerPageState extends ConsumerState<ScannerPage> {
  final _controller = MobileScannerController(
    formats: const [
      BarcodeFormat.ean13,
      BarcodeFormat.ean8,
      BarcodeFormat.upcA,
      BarcodeFormat.upcE,
    ],
    detectionSpeed: DetectionSpeed.noDuplicates,
  );
  bool _busy = false;

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  Future<void> _onDetect(BarcodeCapture capture) async {
    if (_busy) return;
    final code = capture.barcodes
        .map((b) => b.rawValue)
        .whereType<String>()
        .firstOrNull;
    if (code == null) return;

    setState(() => _busy = true);
    await _controller.stop();
    final result = await ref.read(barcodeLookupProvider).lookup(code);
    if (!mounted) return;

    switch (result) {
      case LookupFound(:final food):
        final added = await addFoodAsMeal(context, ref, food);
        if (!mounted) return;
        if (added) {
          Navigator.of(context).pop();
          return;
        }
      case LookupManual(:final reason, :final suggestedName):
        final manual = await showDialog<bool>(
          context: context,
          builder: (ctx) => AlertDialog(
            title: const Text('Lançar manualmente?'),
            content: Text('$reason\nCódigo: $code'),
            actions: [
              TextButton(
                onPressed: () => Navigator.of(ctx).pop(false),
                child: const Text('Escanear outro'),
              ),
              FilledButton(
                onPressed: () => Navigator.of(ctx).pop(true),
                child: const Text('Lançar manual'),
              ),
            ],
          ),
        );
        if (!mounted) return;
        if (manual == true) {
          await addManualMeal(context, ref, name: suggestedName ?? '');
          if (!mounted) return;
          Navigator.of(context).pop();
          return;
        }
    }

    // Cancelou: volta a escanear.
    if (!mounted) return;
    setState(() => _busy = false);
    await _controller.start();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Escanear código de barras')),
      body: Stack(
        children: [
          MobileScanner(
            controller: _controller,
            onDetect: _onDetect,
            errorBuilder: (context, error) => _CameraError(error: error),
          ),
          if (_busy) const Center(child: CircularProgressIndicator()),
          Align(
            alignment: Alignment.bottomCenter,
            child: Padding(
              padding: const EdgeInsets.all(24),
              child: FilledButton.tonal(
                onPressed: () async {
                  await addManualMeal(context, ref);
                  if (context.mounted) Navigator.of(context).pop();
                },
                child: const Text('Lançar manualmente'),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _CameraError extends ConsumerWidget {
  const _CameraError({required this.error});

  final MobileScannerException error;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final denied = error.errorCode == MobileScannerErrorCode.permissionDenied;
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(32),
        child: Text(
          denied
              ? 'Permissão da câmera negada. Libere a câmera nas configurações do '
                    'aparelho ou lance manualmente.'
              : 'Não foi possível usar a câmera. Lance manualmente.',
          textAlign: TextAlign.center,
        ),
      ),
    );
  }
}
