import 'package:cupertino_ui/cupertino_ui.dart';
import 'package:flutter_hooks/flutter_hooks.dart';
import 'package:material_ui/material_ui.dart';
import 'package:saber/components/goodnotes/gn_style.dart';
import 'package:saber/components/theming/adaptive_icon.dart';
import 'package:saber/data/nextcloud/saber_syncer.dart';
import 'package:saber/data/prefs.dart';

class const SyncingButton({super.key}) extends HookWidget {
  /// The number of files transferred this session.
  static final filesTransferred = ValueNotifier(0);

  /// Whether to force the button to look tappable (for screenshots).
  @visibleForTesting
  static var debugForceButtonActive = false;

  /// Returns a value between 0-1 representing the progress of the sync,
  /// or null if we're still refreshing.
  double? getPercentage() {
    if (syncer.downloader.isRefreshing) return null;
    return (0.2 + filesTransferred.value) /
        (0.2 + filesTransferred.value + syncer.downloader.numPending);
  }

  void onPressed() {
    assert(stows.loggedIn);

    // Don't refresh if we're already refreshing.
    if (syncer.downloader.isRefreshing) return;

    // Reset progress indicator
    filesTransferred.value = 0;

    syncer.downloader.refresh();
  }

  @override
  Widget build(BuildContext context) {
    useListenable(filesTransferred);

    useStream(syncer.downloader.queueStream);

    final transferredFile = useStream(syncer.downloader.transferStream);
    useMemoized(() {
      // Increment count when a file is transferred
      if (transferredFile.data != null) filesTransferred.value++;
    }, [transferredFile.data]);

    useOnListenableChange(stows.username, () {
      // Reset count when the username changes
      filesTransferred.value = 0;
    });

    final percentage = getPercentage();

    final colors = ColorScheme.of(context);
    final compact = MediaQuery.sizeOf(context).width < 500;
    final size = Size(compact ? 42 : 76, compact ? 42 : GnButton.height);
    final onTap = stows.loggedIn
        ? onPressed
        : (debugForceButtonActive ? () {} : null);

    return IconButton(
      onPressed: onTap,
      style: gnKeyStyle(colors, GnInk.green.of(colors)).copyWith(
        padding: const WidgetStatePropertyAll(.only(bottom: 3)),
        fixedSize: WidgetStatePropertyAll(size),
        minimumSize: WidgetStatePropertyAll(size),
        maximumSize: WidgetStatePropertyAll(size),
        tapTargetSize: .shrinkWrap,
        visualDensity: VisualDensity.standard,
      ),
      icon: Column(
        mainAxisSize: .min,
        children: [
          SizedBox.square(
            dimension: 27,
            child: Stack(
              alignment: .center,
              children: [
                Positioned.fill(
                  child: AnimatedOpacity(
                    opacity: (stows.loggedIn && (percentage ?? 0) < 1) ? 1 : 0,
                    duration: const Duration(milliseconds: 200),
                    child: _AnimatedCircularProgressIndicator(
                      duration: const Duration(milliseconds: 200),
                      percentage: percentage,
                    ),
                  ),
                ),
                const Padding(
                  padding: .all(4),
                  child: AdaptiveIcon(
                    icon: Icons.sync,
                    cupertinoIcon: CupertinoIcons.arrow_2_circlepath,
                    size: 19,
                  ),
                ),
              ],
            ),
          ),
          if (!compact)
            Text(
              'Sincronizar',
              maxLines: 1,
              softWrap: false,
              textScaler: TextScaler.noScaling,
              style: TextStyle(
                color: onTap == null
                    ? colors.onSurface.withValues(alpha: 0.32)
                    : colors.onSurface,
                fontSize: 10,
                height: 1.25,
                fontWeight: .w700,
                letterSpacing: -0.1,
              ),
            ),
        ],
      ),
    );
  }
}

class _AnimatedCircularProgressIndicator extends ImplicitlyAnimatedWidget {
  const new({required super.duration, required this.percentage});

  final double? percentage;

  @override
  ImplicitlyAnimatedWidgetState<ImplicitlyAnimatedWidget> createState() =>
      _AnimatedCircularProgressIndicatorState();
}

class _AnimatedCircularProgressIndicatorState
    extends AnimatedWidgetBaseState<_AnimatedCircularProgressIndicator> {
  Tween<double>? _valueTween;

  @override
  void forEachTween(TweenVisitor<dynamic> visitor) {
    _valueTween = visitor(
      _valueTween,
      widget.percentage ?? 0.0,
      (dynamic value) => Tween<double>(begin: (value ?? 0.0) as double),
    ) as Tween<double>?;
  }

  @override
  Widget build(BuildContext context) {
    double? percentage = _valueTween?.evaluate(animation);
    if (percentage == 0 && widget.percentage == null) {
      percentage = null;
    }
    return CircularProgressIndicator(
      semanticsLabel: 'Syncing progress',
      value: percentage,
    );
  }
}
