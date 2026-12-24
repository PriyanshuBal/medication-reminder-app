import 'dart:ui';
import 'package:flutter/material.dart';

/// Material 3 window size classes used across the entire app.
enum WindowSizeClass {
  /// Phones in portrait (`width < 600 dp`).
  compact,

  /// Small tablets, unfolded foldables, landscape phones (`600..839 dp`).
  medium,

  /// Tablets, iPad, desktop windows (`width >= 840 dp`).
  expanded,
}

/// Centralized adaptive layout constants & breakpoint helpers.
/// Keep all breakpoint thresholds here — do not scatter raw numbers in widgets.
class AdaptiveBreakpoints {
  AdaptiveBreakpoints._();

  static const double mediumMinWidth = 600.0;
  static const double expandedMinWidth = 840.0;

  static const double formMaxWidth = 640.0;
  static const double listMaxWidth = 640.0;
  static const double dashboardMaxWidth = 960.0;
  static const double dialogMaxWidth = 560.0;

  static const double compactHeightThreshold = 500.0;

  /// Minimum interactive tap target dimensions (44 pt iOS / 48 dp Android).
  static const double minTapTargetAndroid = 48.0;
  static const double minTapTargetIos = 44.0;

  /// Computes [WindowSizeClass] from a given width in logical pixels.
  static WindowSizeClass fromWidth(double width) {
    if (width >= expandedMinWidth) return WindowSizeClass.expanded;
    if (width >= mediumMinWidth) return WindowSizeClass.medium;
    return WindowSizeClass.compact;
  }

  /// Screen-level helper reading `MediaQuery.sizeOf(context).width`.
  static WindowSizeClass windowSizeClassOf(BuildContext context) {
    return fromWidth(MediaQuery.sizeOf(context).width);
  }

  /// Returns `true` for short landscape phone viewports.
  static bool isCompactHeight(BuildContext context) {
    return MediaQuery.sizeOf(context).height < compactHeightThreshold;
  }

  /// Returns the bounds of a vertical hinge or fold if reported by the platform,
  /// or `null` when the screen should be treated as a single pane.
  static Rect? verticalHingeBoundsOf(BuildContext context) {
    final features = MediaQuery.displayFeaturesOf(context);
    for (final feature in features) {
      final isFoldOrHinge = feature.type == DisplayFeatureType.hinge ||
          feature.type == DisplayFeatureType.fold;
      if (isFoldOrHinge && feature.bounds.height >= feature.bounds.width) {
        return feature.bounds;
      }
    }
    return null;
  }
}

/// Top-level convenience helper matching the app's adaptive contract.
WindowSizeClass windowSizeClassOf(BuildContext context) {
  return AdaptiveBreakpoints.windowSizeClassOf(context);
}
