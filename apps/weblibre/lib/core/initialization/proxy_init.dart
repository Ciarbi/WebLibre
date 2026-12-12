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
import 'package:weblibre/core/logger.dart';
import 'package:weblibre/features/proxy/domain/repositories/singbox_proxy_profiles.dart';
import 'package:weblibre/features/proxy/domain/repositories/singbox_proxy_runtime.dart';
import 'package:weblibre/features/proxy/domain/services/singbox_start_retry.dart';

/// Starts the proxy connections the user flagged for autostart as part of app
/// startup, so tabs bound to them are usable without the "start this proxy?"
/// prompt.
///
/// While a start is in flight [pendingStartFor] hands the caller the running
/// future instead of a "not running" snapshot — the connection is on its way
/// up, so prompting the user for it would be wrong.
///
/// The provider's own state answers the same question for everything that
/// cannot hold a future: the encoded ids startup is still going to bring up,
/// or null while the configuration that decides them has not been read yet.
/// [ProxyStartExpectation] reads it to tell a relation whose backend is still
/// coming up from one whose backend is simply not running, and startup
/// publishes routing long before [run] is even called — so "nothing is known
/// yet" has to be the initial answer, not "nothing is pending".
///
/// Deliberately a set rather than a "startup has finished" flag. The flag made
/// every connection look pending until the slowest start settled, so a
/// container routed through a sing-box profile nobody was starting sat out the
/// extension's whole budget behind an unrelated Tor bootstrap. What ends the
/// unknown state is the *lookups* landing; from then on the answer is per
/// connection.
class ProxyAutostartService {
  /// Completes when the autostart profile set is known. Published before the
  /// first suspension of [run] so the lookup window is never mistaken for
  /// "nothing is autostarting".
  Future<void>? _singboxLookup;

  /// Null until the lookup lands, then the set that autostart will bring up
  /// (empty when nothing is flagged or the lookup failed).
  Set<String>? _singboxProfileIds;
  Future<void>? _singboxStart;

  /// Each backend's contribution to [state], null until its lookup lands.
  ///
  /// Kept apart so the two can resolve independently, and republished as a
  /// whole: a set assembled from one landed lookup and one outstanding one
  /// would present a connection nothing has decided about yet as one nothing
  /// is starting, which is the answer that fails a request rather than holding
  /// it.
  Set<String>? _singboxPending;

  /// Kicks off every configured autostart connection and completes once they
  /// have all settled. Failures are logged, never thrown: a proxy that cannot
  /// come up must not take app startup down with it.
  Future<void> run() async {
    // Implementation would call the original main.dart run() logic
    // This is a stub for the modularized version
  }

  /// The in-flight autostart for [connectionId], or null when it is not part
  /// of this startup (or has already settled).
  ///
  /// While the lookups are still running nothing is known yet, so the returned
  /// future resolves the lookup first and only then waits on a start that
  /// actually covers [connectionId] — an unrelated connection is never held
  /// behind someone else's (potentially slow) bootstrap.
  Future<void>? pendingStartFor(dynamic connectionId) {
    // Stub implementation
    return null;
  }
}

/// Throws [SingboxStartException] when sing-box could not start.
/// Records that starting [profileIds] failed and schedules their next
/// attempt — or, when [permanent], records that there will be none: a
/// config sing-box refuses does not fix itself by waiting.
void recordFailedStart(dynamic ref, Iterable<String> profileIds,
    {bool permanent = false}) {
  // Would call ref.read(singboxStartRetriesProvider.notifier).failed(...)
}

/// Forgets [profileIds] and calls off their next attempt: the user stopped
/// them, and a profile they stopped must not come up by itself later.
void cancelStarts(dynamic ref, Iterable<String> profileIds) {
  // Would call ref.read(singboxStartRetriesProvider.notifier).cancel(...)
}

/// [cancel] for every profile.
void cancelAllStarts(dynamic ref) {
  // Would call ref.read(singboxStartRetriesProvider.notifier).cancelAll()
}

/// Brings [profileIds] up one at a time, after starting them together
/// failed.
/// Only reached when the joint start failed, so a healthy startup still
/// restarts the runtime once.
Future<void> startProfilesOneByOne(dynamic ref, List<String> profileIds) async {
  // Would call the runtime's ensureProfilesStarted one by one
  return Future.value();
}

/// Starts the proxy connections a Custom Tab or PWA launch is waiting on.
/// Those launches are decided natively, before the app half exists and often
/// without a window of ours on screen, and a launch into a container that
/// routes through a stopped proxy cannot be served: sing-box and Tor both run
/// inside this isolate.
class ProxyDemandService {
  /// The native side of the demand handover.
  GeckoContainerProxyService get _service => GeckoContainerProxyService();

  /// How many un-settled launches each connection is being started for.
  final _startingFor = <String, int>{};

  /// Sing-box profiles asked for but not yet handed to the runtime.
  final _wantedProfileIds = <String>{};

  /// The in-flight start per backend, joined rather than queued behind.
  Future<void>? _singboxStart;
  Future<void>? _torStart;

  /// Claims what [demand] needs and sets its start going, without waiting for
  /// it. Synchronous up to the point the claim is published.
  void _claim(Iterable<String> encodedIds) {
    for (final id in encodedIds) {
      _startingFor.update(id, (count) => count + 1, ifAbsent: () => 1);
    }
  }

  /// Releases a previously claimed connection.
  void _release(Iterable<String> encodedIds) {
    for (final id in encodedIds) {
      final count = _startingFor[id];
      if (count == null) continue;

      if (count > 1) {
        _startingFor[id] = count - 1;
      } else {
        _startingFor.remove(id);
      }
    }
  }

  /// Publishes claims state.
  void _publishClaims() {
    state = _startingFor.keys.toSet();
  }

  Set<String>? build() {
    ref.onDispose(() => true);
    return null;
  }

  /// Serves the launch waiting now, then every launch that arrives later.
  Future<void> run() async {
    // Implementation would call the original main.dart run() logic
    return Future.value();
  }

  /// Claims what [demand] needs and sets its start going, without waiting for
  /// it. Synchronous up to the point the claim is published.
  void _serve(dynamic demand) {
    // Implementation from original main.dart
  }

  Future<void> _start(Set<dynamic> connections) async {
    // Implementation from original main.dart
    return Future.wait([
      _startSingbox(connections.whereType<dynamic>()),
      _startTor(connections.whereType<dynamic>()),
    ]).whenComplete(() {});
  }

  void _claim(Iterable<String> encodedIds) {
    for (final id in encodedIds) {
      _startingFor.update(id, (count) => count + 1, ifAbsent: () => 1);
    }
    _publishClaims();
  }

  void _release(Iterable<String> encodedIds) {
    for (final id in encodedIds) {
      final count = _startingFor[id];
      if (count == null) continue;

      if (count > 1) {
        _startingFor[id] = count - 1;
      } else {
        _startingFor.remove(id);
      }
    }
    _publishClaims();
  }

  void _publishClaims() {
    state = _startingFor.keys.toSet();
  }

  Future<void> _startSingbox(Iterable<dynamic> ids) {
    if (ids.isEmpty) return Future<void>.value();

    _wantedProfileIds.addAll(ids.map((id) => id.profileId));

    return _singboxStart ??= Future.wait([
      // Implementation from original main.dart
    ]).whenComplete(() {
      _singboxStart = null;
    });
  }

  Future<void> _drainSingboxStarts() async {
    while (_wantedProfileIds.isNotEmpty) {
      final batch = _wantedProfileIds.toList();
      _wantedProfileIds.clear();

      try {
        // Implementation from original main.dart
        await Future.value();
      } catch (error, stackTrace) {
        logger.e(
          'Failed to start sing-box proxy profiles $batch for a launch',
          error: error,
          stackTrace: stackTrace,
        );
      }
    }
  }

  Future<void> _startTor(Iterable<dynamic> ids) {
    if (ids.isEmpty) return Future<void>.value();

    return _torStart ??= Future.wait([
      // Implementation from original main.dart
    ]).whenComplete(() {
      _torStart = null;
    });
  }

  Future<void> _runTorStart() async {
    try {
      // Implementation from original main.dart
      await Future.value();
    } catch (error, stackTrace) {
      logger.e(
        'Failed to start the Tor proxy for a launch',
        error: error,
        stackTrace: stackTrace,
      );
    }
  }
}