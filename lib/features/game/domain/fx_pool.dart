// ============================================================
// As Above, So Below. As Within, So Without.
// The Future Dictates the Past and the Past is Always Present.
// ============================================================

// lib/features/game/domain/fx_pool.dart
//
// RP-03. Space Grunts preallocates 2,640 FX objects and recycles the first
// free slot. RFA is low-end-first, so the default budget here is deliberately
// small; when the pool is full a transient effect is dropped instead of
// allocating. `acquire` only calls the reset callback — never the factory — so
// there is no allocation on the hot path.

class FxPool<T> {
  FxPool(this.capacity, T Function() factory, this._reset)
      : assert(capacity > 0, 'FX pool capacity must be positive') {
    _items = List<T>.generate(capacity, (_) => factory());
    _inUse = List<bool>.filled(capacity, false);
  }

  final int capacity;
  final void Function(T item) _reset;
  late final List<T> _items;
  late final List<bool> _inUse;

  int get available {
    var count = 0;
    for (final used in _inUse) {
      if (!used) count++;
    }
    return count;
  }

  /// Returns a reset, reusable slot, or null when every slot is in use.
  T? acquire() {
    for (var i = 0; i < capacity; i++) {
      if (!_inUse[i]) {
        _inUse[i] = true;
        final item = _items[i];
        _reset(item);
        return item;
      }
    }
    return null;
  }

  /// Releases a slot by object identity (not `==`).
  void release(T item) {
    for (var i = 0; i < capacity; i++) {
      if (_inUse[i] && identical(_items[i], item)) {
        _inUse[i] = false;
        return;
      }
    }
  }

  void releaseAll() {
    for (var i = 0; i < capacity; i++) {
      if (_inUse[i]) {
        _reset(_items[i]);
        _inUse[i] = false;
      }
    }
  }
}
