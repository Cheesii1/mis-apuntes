import 'dart:async';

import 'package:flutter_hooks/flutter_hooks.dart';
import 'package:material_symbols_icons/symbols.dart';
import 'package:material_ui/material_ui.dart';
import 'package:saber/components/canvas/hud/canvas_gesture_lock_btn.dart';
import 'package:saber/components/canvas/hud/canvas_zoom_indicator.dart';
import 'package:saber/data/extensions/matrix4_extensions.dart';
import 'package:saber/i18n/strings.g.dart';

class CanvasHud extends HookWidget {
  const new({
    super.key,
    required this.transformationController,
    required this.zoomLock,
    required this.setZoomLock,
    required this.resetZoom,
    required this.singleFingerPanLock,
    required this.setSingleFingerPanLock,
    required this.axisAlignedPanLock,
    required this.setAxisAlignedPanLock,
    this.showZoom = true,
  });

  final TransformationController transformationController;
  final bool zoomLock;
  final ValueChanged<bool> setZoomLock;
  final VoidCallback? resetZoom;
  final bool singleFingerPanLock;
  final ValueChanged<bool> setSingleFingerPanLock;
  final bool axisAlignedPanLock;
  final ValueChanged<bool> setAxisAlignedPanLock;

  /// Whether the zoom and its lock are offered here, or somewhere else.
  final bool showZoom;

  @override
  Widget build(BuildContext context) {
    /// The opacity of the HUD
    final opacity = useState(0.0);

    /// A timer to set the opacity to 0 after inactivity
    final hideTimer = useRef<Timer?>(null);
    // whichever timer is running when the page is left
    useEffect(
      () =>
          () => hideTimer.value?.cancel(),
      const [],
    );

    void onTransform() {
      opacity.value = 1;
      hideTimer.value?.cancel();
      hideTimer.value = Timer(
        const Duration(seconds: 5),
        () => opacity.value = 0,
      );
    }

    useOnListenableChange(transformationController, onTransform);

    return IgnorePointer(
      ignoring: opacity.value < 0.5,
      child: AnimatedOpacity(
        opacity: opacity.value,
        duration: const Duration(milliseconds: 200),
        child: Stack(
          children: [
            if (showZoom)
              Positioned(
                top: 1,
                left: 1,
                child: CanvasGestureLockBtn(
                  lock: zoomLock,
                  setLock: setZoomLock,
                  icon: zoomLock
                      ? Symbols.lock_rounded
                      : Symbols.lock_open_rounded,
                  tooltip: zoomLock
                      ? t.editor.hud.unlockZoom
                      : t.editor.hud.lockZoom,
                ),
              ),
            Positioned(
              top: 49,
              left: 1,
              child: CanvasGestureLockBtn(
                lock: singleFingerPanLock,
                setLock: setSingleFingerPanLock,
                icon: singleFingerPanLock
                    ? Symbols.pinch_rounded
                    : Symbols.swipe_up_rounded,
                tooltip: singleFingerPanLock
                    ? t.editor.hud.unlockSingleFingerPan
                    : t.editor.hud.lockSingleFingerPan,
              ),
            ),
            Positioned(
              top: 97,
              left: 1,
              child: CanvasGestureLockBtn(
                lock: axisAlignedPanLock,
                setLock: setAxisAlignedPanLock,
                tooltip: axisAlignedPanLock
                    ? t.editor.hud.unlockAxisAlignedPan
                    : t.editor.hud.lockAxisAlignedPan,
                child: AnimatedRotation(
                  duration: const Duration(milliseconds: 200),
                  turns: axisAlignedPanLock ? 0 : 1 / 8,
                  child: const Icon(Symbols.drag_pan_rounded),
                ),
              ),
            ),
            if (showZoom)
              Positioned(
                top: 5,
                right: 5,
                child: AnimatedBuilder(
                  animation: transformationController,
                  builder: (context, _) => CanvasZoomIndicator(
                    scale: transformationController.value.approxScale,
                    resetZoom: resetZoom,
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}
