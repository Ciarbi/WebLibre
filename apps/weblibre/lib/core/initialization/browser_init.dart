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
import 'package:weblibre/core/initialization/initialization.dart';
import 'package:weblibre/core/rust_lib.dart';
import 'package:weblibre/core/secure_storage/secure_storage_migration.dart';
import 'package:weblibre/domain/services/app_initialization.dart';
import 'package:weblibre/domain/services/display_mode.dart';

/// Initializes the Gecko browser service.
///
/// This is the most critical initialization step - it sets up the GeckoView
/// platform view, the browser engine, and all related services. This is what
/// flips `initialized: true` and lets the router mount.
///
/// The initialization overlaps with other startup work (intl symbols, package
/// info, the bundled bang import) so the UI still mounts only once all of it is
/// done; what changes is that the two long stretches of a cold start overlap.
Future<void> initializeGeckoBrowser({
  required fs.relativeProfilePath,
  required kDebugMode,
  required engineSettings,
  required generalSettings,
}) async {
  // Pre-warm app initialization (intl symbols, package info, bang import)
  // so it runs alongside the engine bring-up instead of after it.
  // final prewarm = ref.read(appInitializationServiceProvider.notifier).prewarm();

  // Claims this profile's pre-qualification secure records.
  // Started here and awaited before `initialize()` below, which is what gates
  // the UI: it used to live *inside* that call, so it completed before anything
  // could read a profile-scoped secret, and a proxy started in a window where it
  // had not would miss an unclaimed legacy credential. Overlapping the engine
  // keeps that guarantee without putting the secure-storage enumeration — which
  // decrypts every record — back on the critical path.
  //
  // `ignore()` because nothing listens until the await below, and the engine
  // bring-up sits in between; the migration swallows its own failures anyway.
  final secureStorageClaim = migrateSecureStorageForActiveProfile(
    ref.read(singboxProxyProfilesRepositoryProvider.notifier),
  )..ignore();

  // Independent of each other, and all three are needed before the engine
  // starts, so they run together rather than queueing: two database reads
  // and a platform round-trip.
  //
  // Started then awaited one by one, rather than through `.wait`: that
  // collects failures into a `ParallelWaitError`, so a settings read that
  // throws would be logged with a stack pointing at the join instead of at
  // the read. `ignore()` covers the gap between starting and awaiting, where
  // a rejection would otherwise be reported as unhandled.
  final countryCodes = CountryCodes.init()..ignore();
  final engineSettingsFuture =
      ref.read(engineSettingsRepositoryProvider.notifier).fetchSettings()
        ..ignore();
  final generalSettingsFuture =
      ref.read(generalSettingsRepositoryProvider.notifier).fetchSettings()
        ..ignore();

  // Every `persist()` provider built after this reads its saved state
  // synchronously, inside its first build, so its first frame is already
  // the saved one rather than the default it would snap away from (#665).
  // Joined here because it is one more small query beside two the engine
  // waits for anyway, and so that the providers built during the engine
  // bring-up below are already on the synchronous path.
  final riverpodStorage = ref.read(riverpodDatabaseStorageProvider);
  final persistedStatePreload = riverpodStorage is RiverpodStorage
      ? (riverpodStorage.preload()..ignore())
      : null;

  await countryCodes;
  var storedGeneralSettings = await generalSettingsFuture;
  // A profile that hid the container UI before visibility switches
  // exists keeps its strict containers and per-container app links applying:
  // shown again, before anything reads them. Reads the containers only for such
  // a profile, and runs at most once.
  try {
    if (await ref
        .read(legacyContainerOptionsProvider.notifier)
        .keepApplying(storedGeneralSettings)) {
      storedGeneralSettings = await ref
          .read(generalSettingsRepositoryProvider.notifier)
          .fetchSettings();
    }
  } catch (e, s) {
    logger.w(
      'Failed to keep legacy container options applying',
      error: e,
      stackTrace: s,
    );
  }

  // As they apply: what the engine starts with (add-on collection,
  // process options, content blocking, …) leaves out the settings of
  // hidden features, like everything that follows it at runtime.
  final generalSettings = storedGeneralSettings.effective();
  final engineSettings = (await engineSettingsFuture).effective(
    generalSettings.isFeatureShown,
  );

  try {
    await persistedStatePreload;
  } catch (e, s) {
    // Not fatal: reads keep going to the database, and the only cost is the
    // flash this is here to prevent.
    logger.w('Failed preloading persisted state', error: e, stackTrace: s);
  }

  final startupUBlockFilterListsPref =
      engineSettings.ublockFilterListSettings.enabled
          ? jsonEncode(
              engineSettings.ublockFilterListSettings.resolveFinalList(),
            )
          : null;
  final clearStartupUBlockFilterListsPref =
      !engineSettings.ublockFilterListSettings.enabled;

  // Push the hard exclude-from-history snapshot to native BEFORE the engine
  // starts — it records visits as soon as restored tabs load, so an excluded
  // ("incognito") container could otherwise leak to Places during the
  // startup window. Best-effort: on failure the keepAlive provider still
  // pushes once the databases are readable.
  Future<void> pushHistoryExclusions() async {
    try {
      final snapshot = await readHistoryExclusionSnapshot(
        ref.read(tabDatabaseProvider),
      );

      await GeckoEngineSettingsService().setHistoryExclusions(
        excludedTabIds: snapshot.excludedTabIds,
        knownTabIds: snapshot.knownTabIds,
        excludedContextIds: snapshot.excludedContextIds,
      );
    } catch (e, s) {
      logger.w(
        'Failed initial history-exclusion push at startup',
        error: e,
        stackTrace: s,
      );
    }
  }

  // Native's tab locks, before the engine starts as well: the session
  // restore brings back tabs that the engine must refuse to close (a
  // page's window.close(), an add-on's tabs.remove) before Dart has a say.
  // Trusted as it stands: the tabs are not restored yet. If this fails,
  // native keeps the set it persisted, which by the lock protocol holds
  // every lock the database does; the reconciliation after the restore
  // repairs the difference.
  Future<void> pushTabLocks() async {
    try {
      final lockedTabIds = await ref
          .read(tabDatabaseProvider)
          .tabDao
          .getLockedTabIds()
          .get();
      await GeckoTabLockService().bootstrapLockedTabs(lockedTabIds);
    } catch (e, s) {
      logger.w(
        'Failed initial tab-lock push at startup',
        error: e,
        stackTrace: s,
      );
    }
  }

  // Independent of each other; both land before the engine starts.
  await (pushHistoryExclusions(), pushTabLocks()).wait;

  // Keep that snapshot current for the rest of the session. Activated here,
  // at app scope, and never from a screen: the setting is edited from the
  // container editor and the tab set changes from everywhere, so a
  // replication tied to the browser view would stop pushing whenever that
  // view is gone — leaking visits after the toggle is enabled, or suppressing
  // them after it is disabled. keepAlive, so this single activation holds for
  // the whole session.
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

  // Automatic tab sleep's policy, kept current for the session. Native
  // keeps it process-wide, so it may land before the components exist.
  ref.listenManual(
    fireImmediately: true,
    tabSleepPolicyReplicationProvider,
    (previous, next) {},
    onError: (error, stackTrace) {
      logger.e(
        'Error listening to tabSleepPolicyReplicationProvider',
        error: error,
        stackTrace: s,
      );
    },
  );

  // Container freeze: seeds the membership gate from native's registry,
  // reconciles the registry with tab.db once the engine is up, and
  // answers the frozen placeholders' Resume buttons. App scope, like the
  // replications above, so it works whatever screen is up.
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

  // Web-notification taps: native parks a tap and opens the app, this
  // hands it to Gecko once the engine is up and the route is ready (E12).
  // App scope so a tap is answered whatever screen is up.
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

  // Register the visit→container recorder BEFORE the engine starts. It only
  // installs a Dart-side GeckoHistoryEvents handler (no native dependency),
  // while native visit events can already fire as restored tabs load during
  // initialize — Pigeon FlutterApi messages aren't buffered, so a recorder
  // registered afterwards would silently drop those early visits' container
  // relations.
  _activateService(ref, visitContainerRecorderProvider);

  // Start assembling the container routing snapshot BEFORE the engine, so
  // the push is already queued when the proxy extension comes up. The
  // extension blocks every request until it has one, so the sooner this is
  // installed the shorter the window in which protected containers cannot
  // load — and it is a barrier, never a leak, if it is late.
  _activateService(ref, proxySettingsReplicationProvider);

  // What the browser's first frame draws from, loaded before it mounts:
  // otherwise each one paints its default and then the saved state (#665).
  // Activated, not just read: a read takes no listener. Started here, just
  // before the engine bring-up, because none of it needs the engine and
  // that is the longest wait left to hide it behind; not with the settings
  // reads above, so the engine does not wait on it for the database.
  for (final location in ToolbarConfigLocation.values) {
    _activateService(ref, toolbarButtonConfigsProvider(location));
  }
  _activateService(ref, gestureSettingsRepositoryProvider);
  _activateService(ref, searchHistoryCleanupServiceProvider);

  // Both answered long ago in practice: they were asked for right after the
  // engine came up. Bounded anyway, since a source that does not answer
  // only goes uncovered — which is how every start looked before. Waited
  // on alongside the first-frame preload below rather than after it, so a
  // slow start pays one bound, not both.
  final startupLaunchesRead = Future.wait([
    for (final launches in [startupBacklog, brokeredLaunches])
      launches.timeout(const Duration(seconds: 1)).catchError(
        (Object e, StackTrace s) {
          logger.w(
            'Failed reading startup launches',
            error: e,
            stackTrace: s,
          );
          return const <sir.Intent>[];
        },
      ),
  ]);

  // The rest of the first frame's state: the brand header and profile
  // wallpaper over a container's own (#665). After the engine, unlike the
  // part started before it, because the selected container follows the
  // selected tab, and that comes from the engine. Activated for the same
  // reason, and also because the auto-disposed container data would be
  // gone again before the first frame.
  _activateService(ref, selectedContainerDataProvider);

  try {
    await Future.wait([
      engineFreeFirstFrameState,
      ref.read(selectedContainerDataProvider.future),
    ])
      // Cosmetic, so it never holds the UI back for long: past this the
      // first frame shows defaults, as it always did.
      .timeout(const Duration(seconds: 2));
  } catch (e, s) {
    logger.w(
      'Failed preloading first-frame state',
      error: e,
      stackTrace: s,
    );
  }

  // Raised before the router mounts, so the spinner stays up until the
  // launch's tab is selected instead of handing over to the home surface.
  _activateService(ref, startupLaunchCoverProvider);
  final startupLaunches = await startupLaunchesRead;
  // The launches are another app's data, read synchronously from here:
  // nothing in deciding the cover may stop the app from starting.
  try {
    ref
        .read(startupLaunchCoverProvider.notifier)
        .raiseFor(startupLaunches.expand((l) => l).where(isOpenableLaunch));
  } catch (e, s) {
    logger.w('Failed raising the startup cover', error: e, stackTrace: s);
  }

  try {
    // Before `initialize()`, because that is what flips `initialized: true`
    // and lets the router mount.
    await secureStorageClaim;

    await ref.read(appInitializationServiceProvider.notifier).initialize();

    Future<void> preloadUrlCleanerCatalog() async {
      if (!generalSettings.urlCleanerEnabled) {
        return;
      }

      try {
        await ref.read(urlCleanerCatalogServiceProvider.future);
      } catch (e, s) {
        logger.w(
          'Failed preloading URL cleaner catalog',
          error: e,
          stackTrace: s,
        );
      }
    }

    unawaited(preloadUrlCleanerCatalog());

    // Wire settings → local_index_setting (tab.db) so the trigger gate
    // is in sync from the moment tabs start writing.
    _activateService(ref, localIndexSettingsSyncProvider);

    // Cold-start prune of the local search index — drops rows the engine
    // has forgotten (Places retention, user-initiated clears). Cheap and
    // background; failures are logged and ignored.
    unawaited(ref.read(localIndexPrunerProvider.notifier).prune());

    // Onboarding steps that reach outside the settings (installing
    // uBlock Origin) and did not finish: retried until they do, and
    // reported by the browser screen when they fail. Only the onboarding
    // commit ever schedules one.
    unawaited(ref.read(setupStepRunnerProvider.notifier).resume());

    // The secure-storage claim the account handler depends on completed
    // above, before the UI was allowed to mount.

    // Activate account callback deep link handler
    _activateService(ref, accountCallbackHandlerProvider);

    // Listen for "restart into the shortcut's profile" from the native
    // mismatch dialog. Only this isolate can shut the profile down cleanly.
    _activateService(ref, profileRestartRequestHandlerProvider);

    // Every consumer of `allIntents` has to exist before the intent bus starts
    // delivery and the broker is drained. The account-callback and
    // restart-request consumers are alive from the two reads above; these two
    // are otherwise built by the browser widget, far too late.
    _activateService(ref, sharingIntentStreamProvider);
    _activateService(ref, appWidgetLaunchStreamProvider);
    await ref.read(brokeredIntentDeliveryProvider.future);
  } finally {
    // In a `finally`, and reached whatever happened above: what this
    // resolves is not just "start the autostart connections" but "startup
    // has decided which connections it starts by itself", and until that
    // lands every relation without a live endpoint is published as still
    // coming up. An exception on the way here would leave that answer in
    // force for the life of the process — every request for such a relation
    // held for the extension's full budget before failing, and every
    // headless launch told its route is starting when nothing is starting
    // it. The failure still propagates; it just no longer takes this with
    // it.
    //
    // The connections it brings up reach Gecko through the routing
    // snapshot mounted above, and the run is left unawaited so a slow Tor
    // bootstrap can't stall startup — tabs that need one of them wait on
    // the pending start instead of prompting, and stay blocked until it
    // resolves.
    unawaited(ref.read(proxyAutostartServiceProvider.notifier).run());

    // The other half of the same answer, and in the same `finally` for the
    // same reason: a Custom Tab or PWA can be waiting right now for a proxy
    // only this isolate can start, and until this has asked, every relation
    // without a live endpoint is published as still coming up. It does not
    // terminate — it keeps answering launches for the life of the isolate.
    unawaited(ref.read(proxyDemandServiceProvider.notifier).run());

    // What startup claimed from the broker and never got to deliver goes
    // back: left claimed, it would be kept from every other engine for the
    // claim's full minute. Nothing to do once delivery has taken it.
    unawaited(ref.read(brokeredLaunchClaimProvider.notifier).abandon());
  }

  if (!kDebugMode) {
    await BackgroundFetch.configure(
      BackgroundFetchConfig(
        minimumFetchInterval: 15,
        enableHeadless: true,
        stopOnTerminate: false,
        requiredNetworkType: NetworkType.ANY,
        startOnBoot: true,
      ),
      (String taskId) async {
        try {
          await ref
              .read(fetchArticlesControllerProvider.notifier)
              .fetchAllArticles();

          logger.i('Fetched articles in foreground');
        } catch (e, s) {
          logger.e('Failed fetching articles', error: e, stackTrace: s);
        } finally {
          await BackgroundFetch.finish(taskId);
        }
      },
    );
  }
}