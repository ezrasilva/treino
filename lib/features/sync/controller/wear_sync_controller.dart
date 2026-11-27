import 'dart:async';

import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../data/providers.dart';
import '../../settings/controller/rest_controller.dart';

class WearSyncState {
  const WearSyncState({
    this.busy = false,
    this.lastSyncAt,
    this.receivedThisSession = 0,
    this.waiting = 0,
  });

  final bool busy;
  final DateTime? lastSyncAt;

  /// Séries do relógio gravadas desde que o app abriu.
  final int receivedThisSession;

  /// Séries do relógio que ainda esperam (ex.: o exercício foi apagado).
  final int waiting;

  WearSyncState copyWith({
    bool? busy,
    DateTime? lastSyncAt,
    int? receivedThisSession,
    int? waiting,
  }) => WearSyncState(
    busy: busy ?? this.busy,
    lastSyncAt: lastSyncAt ?? this.lastSyncAt,
    receivedThisSession: receivedThisSession ?? this.receivedThisSession,
    waiting: waiting ?? this.waiting,
  );
}

/// Mantém celular e relógio em dia: importa as séries do relógio ao abrir, ao voltar
/// ao app e quando o nativo avisa; e publica o plano (ao abrir e quando ele muda).
class WearSyncController extends Notifier<WearSyncState> {
  Timer? _debounce;
  StreamSubscription<Object?>? _plansSub;
  AppLifecycleListener? _lifecycle;

  @override
  WearSyncState build() {
    ref.read(wearBridgeProvider).listenInboxChanged(() => unawaited(sync()));
    _lifecycle = AppLifecycleListener(onResume: () => unawaited(sync()));

    // Plano mudou (ou é a primeira leitura): publica para o relógio, sem rajada.
    _plansSub = ref
        .read(planRepoProvider)
        .watchAll()
        .listen((_) => _schedulePush());
    // O descanso padrão também vai no plano: mudou nos Ajustes, republica.
    ref.listen(defaultRestProvider, (_, _) => _schedulePush());

    ref.onDispose(() {
      _debounce?.cancel();
      _plansSub?.cancel();
      _lifecycle?.dispose();
    });

    Future.microtask(sync);
    return const WearSyncState();
  }

  void _schedulePush() {
    _debounce?.cancel();
    _debounce = Timer(const Duration(milliseconds: 1500), () async {
      try {
        await ref.read(wearSyncProvider).pushPlans();
      } catch (_) {
        // Sem relógio por perto não é erro: o plano vai na próxima vez.
      }
    });
  }

  Future<void> sync() async {
    if (state.busy) return;
    state = state.copyWith(busy: true);
    try {
      final r = await ref.read(wearSyncProvider).importInbox();
      state = state.copyWith(
        busy: false,
        lastSyncAt: ref.read(clockProvider)(),
        receivedThisSession: state.receivedThisSession + r.imported,
        waiting: r.waiting,
      );
    } catch (_) {
      state = state.copyWith(busy: false);
    }
  }

  /// Botão "Sincronizar agora": importa e republica o plano na hora.
  Future<void> syncNow() async {
    await sync();
    try {
      await ref.read(wearSyncProvider).pushPlans();
    } catch (_) {
      // ver acima
    }
  }
}

final wearSyncControllerProvider =
    NotifierProvider<WearSyncController, WearSyncState>(WearSyncController.new);
