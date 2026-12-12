/*
 * Copyright (c) 2024-2026 Fabian Freund.
 *
 * This file is part of WebLibre
 * (see https://weblibre.eu).
 *
 * This program is free software: you can redistribute it and/or modify
 * it under the terms of the GNU Affero General Public License as
 * published by the Free Software Foundation, either version 3 of the
 * License, or (at your option) any later version.
 *
 * This program is distributed in the hope that it will be useful,
 * but WITHOUT ANY WARRANTY; without even the implied warranty of
 * MERCHANTABILITY or FITNESS FOR A PARTICULAR PURPOSE.  See the
 * GNU Affero General Public License for more details.
 *
 * You should have received a copy of the GNU Affero General Public License
 * along with this program. If not, see <http://www.gnu.org/licenses/>.
 */
import 'dart:async';

import 'package:background_fetch/background_fetch.dart';
import 'package:country_codes/country_codes.dart';
import 'package:dynamic_color/dynamic_color.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_hooks/flutter_hooks.dart';
import 'package:flutter_mozilla_components/flutter_mozilla_components.dart'
    show
        GeckoBrowserService,
        GeckoEngineSettingsService,
        GeckoLoggingService,
        GeckoTabLockService,
        LogLevel,
        ProfileLockFlutterApi,
        WebExtensionActionType;
import 'package:home_widget/home_widget.dart';
import 'package:hooks_riverpod/hooks_riverpod.dart';
// `ProviderListenable` — the type `listenManual` accepts — lives here rather
// than in the main barrel; see [_activateService].
import 'package:hooks_riverpod/misc.dart' show ProviderListenable;
import 'package:logger/logger.dart';
import 'package:material_color_utilities/material_color_utilities.dart';
import 'package:nullability/nullability.dart';
import 'package:simple_intent_receiver/simple_intent_receiver.dart' as sir;
import 'package:weblibre/core/design/app_colors.dart';
import 'package:weblibre/core/design/dynamic_color_scheme.dart';
import 'package:weblibre/core/design/window_size_class.dart';
import 'package:weblibre/core/error_observer.dart';
import 'package:weblibre/core/filesystem.dart';
import 'package:weblibre/core/logger.dart';
import 'package:weblibre/core/providers/app_state.dart';
import 'package:weblibre/core/providers/defaults.dart';
import 'package:weblibre/core/providers/router.dart';
import 'package:weblibre/features/account/domain/services/account_callback_handler.dart';
import 'package:weblibre/features/app_widget/domain/services/home_widget.dart';
import 'package:weblibre/features/bangs/domain/services/search_history_cleanup.dart';
import 'package:weblibre/features/geckoview/domain/providers/web_extensions_state.dart';
import 'package:weblibre/features/geckoview/features/browser/domain/providers/intent.dart';
import 'package:weblibre/features/geckoview/features/browser/domain/services/engine_settings_replication.dart';
import 'package:weblibre/features/geckoview/features/browser/domain/services/proxy_settings_replication.dart';
import 'package:weblibre/features/geckoview/features/browser/features/contextual_toolbar/data/providers/toolbar_button_configs.dart';
import 'package:weblibre/features/geckoview/features/browser/features/contextual_toolbar/domain/entities/toolbar_config_location.dart';
import 'package:weblibre/features/geckoview/features/history/domain/services/history_exclusion_replication.dart';
import 'package:weblibre/features/geckoview/features/history/domain/services/visit_container_recorder.dart';
import 'package:weblibre/features/geckoview/features/open_link_tools/domain/services/url_cleaner_catalog_service.dart';
import 'package:weblibre/features/geckoview/features/preferences/data/repositories/preference_observer.dart';
import 'package:weblibre/features/geckoview/features/tabs/data/providers.dart';
import 'package:weblibre/features/geckoview/features/tabs/domain/providers/selected_container.dart';
import 'package:weblibre/features/geckoview/features/tabs/domain/services/container_freeze.dart';
import 'package:weblibre/features/geckoview/features/tabs/domain/services/local_index_pruner.dart';
import 'package:weblibre/features/geckoview/features/tabs/domain/services/local_index_settings_sync.dart';
import 'package:weblibre/features/geckoview/features/tabs/domain/services/tab_sleep_policy_replication.dart';
import 'package:weblibre/features/gestures/domain/repositories/gesture_settings.dart';
import 'package:weblibre/features/intent_gatekeeper/domain/services/native_gatekeeper_replicator.dart';
import 'package:weblibre/features/onboarding/domain/services/setup_steps.dart';
import 'package:weblibre/features/proxy/domain/repositories/singbox_proxy_logs.dart';
import 'package:weblibre/features/proxy/domain/repositories/singbox_proxy_profiles.dart';
import 'package:weblibre/features/proxy/domain/services/proxy_autostart.dart';
import 'package:weblibre/features/proxy/domain/services/proxy_demand.dart';
import 'package:weblibre/features/proxy/domain/services/proxy_health.dart';
import 'package:weblibre/features/proxy/domain/services/proxy_log_level_applier.dart';
import 'package:weblibre/features/proxy/domain/services/singbox_start_retry.dart';
import 'package:weblibre/features/settings/domain/services/legacy_container_options.dart';
import 'package:weblibre/features/share_intent/domain/services/sharing_intent.dart';
import 'package:weblibre/features/sync/domain/repositories/sync.dart';
import 'package:weblibre/features/user/data/database/riverpod_storage.dart';
import 'package:weblibre/features/user/data/providers.dart';
import 'package:weblibre/features/user/domain/providers/profile_auth.dart';
import 'package:weblibre/features/user/domain/repositories/cache.dart';
import 'package:weblibre/features/user/domain/repositories/engine_settings.dart';
import 'package:weblibre/features/user/domain/repositories/general_settings.dart';
import 'package:weblibre/features/user/domain/services/external_window_password_check.dart';
import 'package:weblibre/features/user/domain/services/profile_restart_request.dart';
import 'package:weblibre/features/web_feed/presentation/controllers/fetch_articles.dart';
import 'package:weblibre/features/web_search/domain/controllers/sandbox_capture_controller.dart';
import 'package:weblibre/presentation/hooks/on_initialization.dart';
import 'package:weblibre/presentation/main_app.dart';
import 'package:weblibre/presentation/startup_phase_host.dart';
import 'package:weblibre/presentation/widgets/navigation_bar_protection.dart';
import 'color_fixes.dart';

/// Rewrites a dark [ColorScheme] to use pure-black ("OLED"/high-contrast) surfaces.
///
/// Only the *base* tones (the scaffold/page background and the lowest
/// containers) become true black for the power saving. The elevated container
/// tones keep meaningful grey steps so cards, sheets and menus stay visibly
/// separated from the black background — Material elevation shadows are
/// invisible on black, so the surface-tint step is the only separation cue and
/// it must stay perceptible. Steps below ~`#12` are imperceptible near black, so
/// the elevated tones climb in larger increments than the default dark scheme.
Color _applyPureBlackSurfaces(ColorScheme scheme) {
  return scheme.copyWith(
    surface: const Color(0xFF000000),
    surfaceDim: const Color(0xFF000000),
    surfaceContainerLowest: const Color(0xFF000000),
    surfaceContainerLow: const Color(0xFF121212),
    surfaceContainer: const Color(0xFF1B1B1B),
    surfaceContainerHigh: const Color(0xFF242424),
    surfaceContainerHighest: const Color(0xFF2E2E2E),
  );
}

bool _hasBrokenSurfaceContainerColors(ColorScheme scheme) {
  return scheme.surfaceContainerLowest == scheme.surface &&
      scheme.surfaceContainerLow == scheme.surface &&
      scheme.surfaceContainer == scheme.surface &&
      scheme.surfaceContainerHigh == scheme.surface &&
      scheme.surfaceContainerHighest == scheme.surface;
}

/// Fixes surface container colors when dynamic_color returns broken values.
Color _fixSurfaceContainerColors(
  ColorScheme scheme,
  TonalPalette neutralPalette,
  Brightness brightness,
) {
  if (brightness == Brightness.light) {
    return scheme.copyWith(
      surfaceContainerLowest: Color(neutralPalette.get(100)),
      surfaceContainerLow: Color(neutralPalette.get(96)),
      surfaceContainer: Color(neutralPalette.get(94)),
      surfaceContainerHigh: Color(neutralPalette.get(92)),
      surfaceContainerHighest: Color(neutralPalette.get(90)),
    );
  } else {
    return scheme.copyWith(
      surfaceContainerLowest: Color(neutralPalette.get(4)),
      surfaceContainerLow: Color(neutralPalette.get(10)),
      surfaceContainer: Color(neutralPalette.get(12)),
      surfaceContainerHigh: Color(neutralPalette.get(17)),
      surfaceContainerHighest: Color(neutralPalette.get(22)),
    );
  }
}

/// Starts a long-lived service provider **and keeps it reacting**.
///
/// [WidgetRef.read] is not enough, and the difference is invisible until it
/// isn't. Riverpod only recomputes elements that are *active*
/// (`ProviderScheduler._performRefresh` calls `flush()` only
/// `if (element.isActive)`, and `isActive` counts non-paused listeners), and a
/// `read` adds no listener at all. Worse, the inactivity is transitive: an
/// inactive service's own `watch`/`listen` subscriptions are deactivated in
/// turn, so everything upstream of it stops being flushed as well. Such a
/// service builds once and then silently stops seeing changes — no error, no
/// log, a stream that emits into nothing.
///
/// In the full browser that hides, because widgets watch the same upstream
/// providers and reactivate the chain. On the headless Custom Tab / PWA launch
/// path nothing does, which is how a cold start could sit forever with the
/// container routing gate reporting all five inputs unresolved while the
/// identical queries answered in single-digit milliseconds.
///
/// The listener is deliberately empty: the subscription exists to keep the
/// chain active, not to observe it.
void _activateService(WidgetRef ref, ProviderListenable<Object?> provider) {
  ref.listenManual(provider, (previous, next) {});
}

/// Keeps the sandbox capture controller alive for the lifetime of the app
/// so it can react to pigeon events even when no UI subscribes to it.
void keepSandboxCaptureAlive(WidgetRef ref) {
  ref.watch(sandboxCaptureControllerProvider);
}

/// Keeps proxy/Tor log subscriptions active from app start so startup
/// messages reach the ring buffer before the browser view (or logs
/// screen) mounts and would otherwise drop them.
void keepProxyLogsAlive(WidgetRef ref) {
  ref.watch(singboxProxyLogsProvider);
}

/// Apply the configured display refresh rate from app start and keep it in
/// sync with the setting (Flutter defaults to 60Hz otherwise).
void keepDisplayModeApplierAlive(WidgetRef ref) {
  ref.watch(displayModeApplierProvider);
}

/// Watch the proxy log level so changing it restarts a running runtime;
/// sing-box only reads `log.level` from the config it is started with.
void keepProxyLogLevelApplierAlive(WidgetRef ref) {
  ref.watch(proxyLogLevelApplierProvider);
}

/// Keeps that snapshot current for the rest of the session. Activated here,
/// at app scope, and never from a screen: the setting is edited from the
/// container editor and the tab set changes from everywhere, so a
/// replication tied to the browser view would stop pushing whenever that
/// view is gone — leaking visits after the toggle is enabled, or suppressing
/// them after it is disabled. keepAlive, so this single activation holds for
/// the whole session.
void listenHistoryExclusionReplication(WidgetRef ref) {
  ref.listenManual(
    fireImmediately: true,
    historyExclusionReplicationProvider,
    (previous, next) {},
    onError: (error, stackTrace) {
      logger.e(
        'Error listening to historyExclusionReplicationProvider',
        error: error,
        stackTrace: stackTrace,
      );
    },
  );
}

/// Automatic tab sleep's policy, kept current for the session. Native
/// keeps it process-wide, so it may land before the components exist.
void listenTabSleepPolicyReplication(WidgetRef ref) {
  ref.listenManual(
    fireImmediately: true,
    tabSleepPolicyReplicationProvider,
    (previous, next) {},
    onError: (error, stackTrace) {
      logger.e(
        'Error listening to tabSleepPolicyReplicationProvider',
        error: error,
        stackTrace: stackTrace,
      );
    },
  );
}

/// Container freeze: seeds the membership gate from native's registry,
/// reconciles the registry with tab.db once the engine is up, and
/// answers the frozen placeholders' Resume buttons. App scope, like the
/// replications above, so it works whatever screen is up.
void listenContainerFreezeService(WidgetRef ref) {
  ref.listenManual(
    fireImmediately: true,
    containerFreezeServiceProvider,
    (previous, next) {},
    onError: (error, stackTrace) {
      logger.e(
        'Error listening to containerFreezeServiceProvider',
        error: error,
        stackTrace: stackTrace,
      );
    },
  );
}

/// Web-notification taps: native parks a tap and opens the app, this
/// hands it to Gecko once the engine is up and the route is ready (E12).
/// App scope so a tap is answered whatever screen is up.
void listenWebNotificationClickService(WidgetRef ref) {
  ref.listenManual(
    fireImmediately: true,
    webNotificationClickServiceProvider,
    (previous, next) {},
    onError: (error, stackTrace) {
      logger.e(
        'Error listening to webNotificationClickServiceProvider',
        error: error,
        stackTrace: stackTrace,
      );
    },
  );
}

/// Register the visit→container recorder BEFORE the engine starts. It only
/// installs a Dart-side GeckoHistoryEvents handler (no native dependency),
/// while native visit events can already fire as restored tabs load during
/// initialize — Pigeon FlutterApi messages aren't buffered, so a recorder
/// registered afterwards would silently drop those early visits' container
/// relations.
void activateVisitContainerRecorder(WidgetRef ref) {
  _activateService(ref, visitContainerRecorderProvider);
}

/// Start assembling the container routing snapshot BEFORE the engine, so
/// the push is already queued when the proxy extension comes up. The
/// extension blocks every request until it has one, so the sooner this is
/// installed the shorter the window in which protected containers cannot
/// load — and it is a barrier, never a leak, if it is late.
void activateProxySettingsReplication(WidgetRef ref) {
  _activateService(ref, proxySettingsReplicationProvider);
}

/// Replicates the intent policy the native `IntentReceiverActivity` reads
/// to reject intents without launching Flutter. Left to the browser view
/// it stayed stale for any run that never showed it.
void activateGeckoSyncStateService(WidgetRef ref) {
  _activateService(ref, geckoSyncStateServiceProvider);
}

/// What the browser's first frame draws from, loaded before it mounts:
/// otherwise each one paints its default and then the saved state (#665).
/// Activated, not just read: a read takes no listener. Started here, just
/// before the engine bring-up, because none of it needs the engine and
/// that is the longest wait left to hide it behind; not with the settings
/// reads above, so the engine does not wait on it for the database.
void activateToolbarButtonConfigs(WidgetRef ref) {
  for (final location in ToolbarConfigLocation.values) {
    _activateService(ref, toolbarButtonConfigsProvider(location));
  }
}

/// Keeps that snapshot current for the rest of the session. Native
/// keeps it process-wide, so it may land before the components exist.
void activateGestureSettings(WidgetRef ref) {
  _activateService(ref, gestureSettingsRepositoryProvider);
}

/// Arms the "search history limit was reduced" listener; a reduction made
/// while the browser view was gone used to be missed entirely.
void activateSearchHistoryCleanup(WidgetRef ref) {
  _activateService(ref, searchHistoryCleanupServiceProvider);
}

/// Both answered long ago in practice: they were asked for right after the
/// engine came up. Bounded anyway, since a source that does not answer
/// only goes uncovered — which is how every start looked before. Waited
/// on alongside the first-frame preload below rather than after it, so a
/// slow start pays one bound, not both.
Future<void> waitFirstFrameState(
  WidgetRef ref, {
  required Future engineFreeFirstFrameState,
  required Future selectedContainerDataFuture,
}) async {
  try {
    await Future.wait([
      engineFreeFirstFrameState,
      selectedContainerDataFuture,
    ]).timeout(const Duration(seconds: 2));
  } catch (e, s) {
    logger.w(
      'Failed preloading first-frame state',
      error: e,
      stackTrace: s,
    );
  }
}

/// Raised before the router mounts, so the spinner stays up until the
/// launch's tab is selected instead of handing over to the home surface.
void activateStartupLaunchCover(WidgetRef ref) {
  _activateService(ref, startupLaunchCoverProvider);
}

/// Replicates the intent policy the native `IntentReceiverActivity` reads
/// to reject intents without launching Flutter. Left to the browser view
/// it stayed stale for any run that never showed it.
void activateNativeIntentGatekeeper(WidgetRef ref) {
  _activateService(ref, nativeIntentGatekeeperReplicatorProvider);
}

/// Cache repository keeper.
void activateCacheRepository(WidgetRef ref) {
  _activateService(ref, cacheRepositoryProvider);
}

/// Arms the "search history limit was reduced" listener; a reduction made
/// while the browser view was gone used to be missed entirely.
void activateSearchHistoryCleanupService(WidgetRef ref) {
  _activateService(ref, searchHistoryCleanupServiceProvider);
}