import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/widgets/dialogs.dart';

/// Debounced saving for editor screens. Also saves when the app is hidden and
/// when the editor closes, so there is no Save button to forget.
mixin AutosaveMixin<T extends ConsumerStatefulWidget> on ConsumerState<T> {
  static const _delay = Duration(milliseconds: 600);

  Timer? _timer;
  bool _dirty = false;
  late final AppLifecycleListener _lifecycle;

  /// Must read all widget state before its first `await`: it also runs while
  /// the editor is being disposed.
  Future<void> persist();

  @override
  void initState() {
    super.initState();
    _lifecycle = AppLifecycleListener(onHide: flush);
  }

  void scheduleSave() {
    _dirty = true;
    _timer?.cancel();
    _timer = Timer(_delay, flush);
  }

  Future<void> flush() async {
    _timer?.cancel();
    if (!_dirty) return;
    _dirty = false;
    try {
      await persist();
    } on Exception catch (error) {
      _dirty = true;
      debugPrint('Autosave failed: $error');
      if (mounted) {
        showMessage(context, 'Could not save. Your next edit will retry.');
      }
    }
  }

  /// Call first in `dispose`, before disposing any controller.
  Future<void> closeAutosave() {
    _lifecycle.dispose();
    return flush();
  }
}
