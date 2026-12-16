/*
 * This Source Code Form is subject to the terms of the Mozilla Public
 * License, v. 2.0. If a copy of the MPL was not distributed with this
 * file, You can obtain one at https://mozilla.org/MPL/2.0/.
 */

import 'package:flutter/material.dart';
import 'package:nullability/nullability.dart';
import 'package:weblibre/features/geckoview/domain/entities/states/web_extension.dart';
import 'package:weblibre/presentation/widgets/safe_raw_image.dart';

class ExtensionBadgeIcon extends StatelessWidget {
  final WebExtensionState state;

  const ExtensionBadgeIcon(this.state, {super.key});

  @override
  Widget build(BuildContext context) {
    final hasBadge = state.badgeText.isNotEmpty;
    // Use the cached extension icon, or fall back to the SafeRawImage's
    // built-in fallback (a blank SizedBox matching the icon dimensions)
    // when no icon is available. This ensures the icon area is never empty.
    final icon = state.icon;

    return Badge(
      isLabelVisible: hasBadge,
      label: hasBadge ? Text(state.badgeText!) : null,
      textColor: state.badgeTextColor,
      backgroundColor: state.badgeBackgroundColor,
      child: RepaintBoundary(
        child: SafeRawImage(image: icon, width: 24, height: 24),
      ),
    );
  }
}