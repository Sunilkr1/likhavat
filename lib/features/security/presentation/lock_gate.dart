import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:local_auth/local_auth.dart';
import 'package:material_ui/material_ui.dart';

import '../../settings/application/settings_controller.dart';

/// Asks for fingerprint, face or the tablet's own PIN/pattern.
Future<bool> authenticateUser(String reason) async {
  try {
    return await LocalAuthentication().authenticate(
      localizedReason: reason,
      persistAcrossBackgrounding: true,
    );
  } on Exception catch (error) {
    debugPrint('Authentication unavailable: $error');
    return false;
  }
}

/// Covers the app until the user unlocks it. The app stays mounted beneath,
/// so an open editor keeps its state.
class LockGate extends ConsumerStatefulWidget {
  const LockGate({required this.child, super.key});
  final Widget child;

  @override
  ConsumerState<LockGate> createState() => _LockGateState();
}

class _LockGateState extends ConsumerState<LockGate> {
  /// Short trips to the share sheet or file picker do not lock the app.
  static const _grace = Duration(seconds: 30);

  late bool _locked = ref.read(settingsProvider).appLock;
  late final AppLifecycleListener _lifecycle;
  DateTime? _hiddenAt;
  bool _authenticating = false;

  @override
  void initState() {
    super.initState();
    _lifecycle = AppLifecycleListener(
      onHide: () => _hiddenAt = DateTime.now(),
      onShow: _onShow,
    );
    if (_locked) {
      WidgetsBinding.instance.addPostFrameCallback((_) => _unlock());
    }
  }

  void _onShow() {
    final hiddenAt = _hiddenAt;
    _hiddenAt = null;
    if (_authenticating || hiddenAt == null) return;
    if (!ref.read(settingsProvider).appLock) return;
    if (!_locked && DateTime.now().difference(hiddenAt) < _grace) return;
    setState(() => _locked = true);
    _unlock();
  }

  Future<void> _unlock() async {
    if (_authenticating) return;
    _authenticating = true;
    try {
      // If the screen lock was removed from the tablet (which itself needs the
      // old PIN) nothing could ever unlock the app, so let the owner in.
      final supported = await LocalAuthentication().isDeviceSupported();
      final ok = !supported || await authenticateUser('Unlock your notes');
      if (ok && mounted) setState(() => _locked = false);
    } finally {
      _authenticating = false;
    }
  }

  @override
  void dispose() {
    _lifecycle.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Stack(
    children: [
      Offstage(
        offstage: _locked,
        child: ExcludeFocus(excluding: _locked, child: widget.child),
      ),
      if (_locked)
        Material(
          child: Center(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Icon(Icons.lock_outline, size: 56),
                const SizedBox(height: 16),
                Text(
                  'Likhavat is locked',
                  style: Theme.of(context).textTheme.titleLarge,
                ),
                const SizedBox(height: 24),
                FilledButton(onPressed: _unlock, child: const Text('Unlock')),
              ],
            ),
          ),
        ),
    ],
  );
}
