import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/di/providers.dart';
import '../../../core/network/api_error.dart';
import '../data/courier_repository.dart';
import '../domain/courier_task.dart';

class CourierState {
  const CourierState({
    this.tasks = const <CourierTask>[],
    this.earnings,
    this.loading = false,
    this.error,
  });

  final List<CourierTask> tasks;
  final CourierEarnings? earnings;
  final bool loading;
  final String? error;
}

/// Кабинет курьера: лента заданий (свои + свободные WAITING), «Принять»
/// и цепочка ASSIGNED → PICKED_UP → DELIVERING → DELIVERED, заработок.
/// После любой мутации лента и заработок перезагружаются (зеркало web-стора).
class CourierController extends StateNotifier<CourierState> {
  CourierController(this.repository) : super(const CourierState());

  final CourierRepository repository;

  Future<void> load() async {
    state = CourierState(
      tasks: state.tasks,
      earnings: state.earnings,
      loading: true,
    );
    try {
      final tasks = await repository.listTasks();
      final earnings = await repository.earnings();
      state = CourierState(tasks: tasks, earnings: earnings);
    } catch (error) {
      state = CourierState(
        tasks: state.tasks,
        earnings: state.earnings,
        error: ApiError.from(error).message,
      );
    }
  }

  /// Принять задание (WAITING → ASSIGNED); 409 — уже taken другим курьером.
  Future<bool> accept(CourierTask task) =>
      _mutate(() => repository.accept(task.deliveryId));

  /// «Дальше»: следующий статус цепочки; WAITING — только через accept.
  Future<bool> advance(CourierTask task) {
    final next = task.status.nextStatus();
    if (next == null) {
      return Future<bool>.value(false);
    }
    return _mutate(() => repository.updateStatus(task.deliveryId, next));
  }

  Future<bool> _mutate(Future<Object?> Function() action) async {
    try {
      await action();
      await load();
      return true;
    } catch (error) {
      final apiError = ApiError.from(error);
      if (apiError.isConflict) {
        // Задание уже занято/изменилось (409) — лента перезагружается,
        // ошибка не показывается (зеркало web-стора accept).
        await load();
        return false;
      }
      state = CourierState(
        tasks: state.tasks,
        earnings: state.earnings,
        error: apiError.message,
      );
      return false;
    }
  }
}

final courierControllerProvider =
    StateNotifierProvider<CourierController, CourierState>((ref) {
  return CourierController(ref.watch(courierRepositoryProvider));
});
