import 'dart:async';
import 'dart:io';

import 'package:connectivity_plus/connectivity_plus.dart';

import '../../core/logging/boot_logger.dart';

class NetworkStatusSnapshot {
  const NetworkStatusSnapshot({
    required this.transports,
    required this.hasInternetReachability,
    required this.checkedAt,
  });

  final List<ConnectivityResult> transports;
  final bool hasInternetReachability;
  final DateTime checkedAt;

  bool get isConnected =>
      transports.any((item) => item != ConnectivityResult.none);

  String get label {
    if (!isConnected) return 'Offline';
    final names = transports
        .where((item) => item != ConnectivityResult.none)
        .map((item) => item.name)
        .join(' + ');
    return hasInternetReachability ? '$names (Online)' : '$names (Local only)';
  }
}

/// Monitors network interface transitions and verifies actual DNS/socket reachability.
class ConnectivityService {
  ConnectivityService({required BootLogger logger}) : _logger = logger;

  final BootLogger _logger;
  final Connectivity _connectivity = Connectivity();
  final StreamController<NetworkStatusSnapshot> _controller =
      StreamController<NetworkStatusSnapshot>.broadcast();

  StreamSubscription<List<ConnectivityResult>>? _subscription;
  NetworkStatusSnapshot _latest = NetworkStatusSnapshot(
    transports: const <ConnectivityResult>[ConnectivityResult.none],
    hasInternetReachability: false,
    checkedAt: DateTime.fromMillisecondsSinceEpoch(0),
  );

  Stream<NetworkStatusSnapshot> get stream => _controller.stream;
  NetworkStatusSnapshot get latest => _latest;

  Future<void> initialize() async {
    await refresh();
    _subscription = _connectivity.onConnectivityChanged.listen((results) async {
      await _updateSnapshot(results);
    });
  }

  Future<NetworkStatusSnapshot> refresh() async {
    final results = await _connectivity.checkConnectivity();
    return _updateSnapshot(results);
  }

  Future<NetworkStatusSnapshot> _updateSnapshot(
    List<ConnectivityResult> results,
  ) async {
    final bool hasInterface =
        results.any((r) => r != ConnectivityResult.none);
    final bool reachable = hasInterface ? await _probeReachability() : false;

    _latest = NetworkStatusSnapshot(
      transports: results,
      hasInternetReachability: reachable,
      checkedAt: DateTime.now().toUtc(),
    );

    if (!_controller.isClosed) {
      _controller.add(_latest);
    }

    _logger.log('Connectivity', 'Network status: ${_latest.label}');
    return _latest;
  }

  Future<bool> _probeReachability() async {
    try {
      final result = await InternetAddress.lookup('dns.google')
          .timeout(const Duration(seconds: 3));
      return result.isNotEmpty && result.first.rawAddress.isNotEmpty;
    } catch (_) {
      return false;
    }
  }

  Future<void> dispose() async {
    await _subscription?.cancel();
    await _controller.close();
  }
}
