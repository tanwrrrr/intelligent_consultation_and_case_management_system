import 'dart:async';
import 'dart:io';
import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';
import '../constants/api_constants.dart';

/// Silent background auto-discovery service for physical Android devices on local Wi-Fi.
///
/// When the PC's Wi-Fi IP changes (due to DHCP router reassignment), this service
/// automatically probes the local network in the background, locates the Flask server,
/// updates [ApiConstants], and persists the newly discovered IP to SharedPreferences.
/// Completely invisible to the user — no popups, no buttons, no UI required.
class BackendDiscoveryService {
  static const String _prefsKey = 'auto_discovered_backend_ip';
  static bool _isDiscovering = false;
  static DateTime? _lastDiscoveryTime;

  /// Fast health check on a specific candidate IP address.
  static Future<bool> testIp(String ip, {Duration timeout = const Duration(milliseconds: 700)}) async {
    try {
      final uri = Uri.parse('http://$ip:5000/api/health');
      final client = http.Client();
      try {
        final response = await client.get(uri).timeout(timeout);
        if (response.statusCode == 200) {
          final body = response.body.toLowerCase();
          if (body.contains('consultation') || body.contains('service') || body.contains('database')) {
            return true;
          }
        }
      } finally {
        client.close();
      }
    } catch (_) {}
    return false;
  }

  /// Probes current IP; if unreachable, scans local subnet in the background and updates active IP.
  static Future<String?> probeOrDiscover({bool force = false}) async {
    if (kIsWeb) return null; // Web uses Uri.base.host dynamically
    if (_isDiscovering) return null;

    // Rate-limit full subnet scans to avoid spamming the local Wi-Fi network
    if (!force && _lastDiscoveryTime != null &&
        DateTime.now().difference(_lastDiscoveryTime!) < const Duration(seconds: 15)) {
      return null;
    }

    _isDiscovering = true;
    _lastDiscoveryTime = DateTime.now();

    try {
      final currentIp = ApiConstants.activeIp;

      // 1. Check if currently active IP is already alive and responding
      final isCurrentAlive = await testIp(currentIp, timeout: const Duration(milliseconds: 900));
      if (isCurrentAlive) {
        _isDiscovering = false;
        return currentIp;
      }

      debugPrint('[BackendDiscovery] Active IP ($currentIp:5000) not responding. Scanning local network...');

      // 2. Collect candidate subnets from network interfaces
      final candidateIps = await _generateCandidateIps();

      // 3. Concurrently probe candidates in small batches for low latency
      const int batchSize = 15;
      for (int i = 0; i < candidateIps.length; i += batchSize) {
        final end = (i + batchSize < candidateIps.length) ? i + batchSize : candidateIps.length;
        final batch = candidateIps.sublist(i, end);

        final futures = batch.map((ip) async {
          final ok = await testIp(ip, timeout: const Duration(milliseconds: 650));
          return ok ? ip : null;
        });

        final results = await Future.wait(futures);
        final found = results.firstWhere((ip) => ip != null, orElse: () => null);

        if (found != null) {
          debugPrint('[BackendDiscovery] Successfully located backend at: http://$found:5000');
          ApiConstants.setActiveIp(found);

          try {
            final prefs = await SharedPreferences.getInstance();
            await prefs.setString(_prefsKey, found);
          } catch (_) {}

          _isDiscovering = false;
          return found;
        }
      }
    } catch (e) {
      debugPrint('[BackendDiscovery] Error during silent auto-discovery: $e');
    } finally {
      _isDiscovering = false;
    }

    return null;
  }

  /// Builds a prioritized list of IPs to probe, prioritizing likely DHCP assignments.
  static Future<List<String>> _generateCandidateIps() async {
    final Set<String> candidates = {};

    // High-priority known addresses
    final knownIps = [
      ApiConstants.activeIp,
      '192.168.0.110',
      '192.168.1.24',
      '192.168.0.100',
      '192.168.0.101',
      '192.168.0.102',
      '192.168.0.103',
      '192.168.0.104',
      '192.168.0.105',
      '192.168.0.106',
      '192.168.0.107',
      '192.168.0.108',
      '192.168.0.109',
      '192.168.0.111',
      '192.168.0.112',
      '192.168.1.100',
      '192.168.1.101',
      '192.168.1.110',
      '10.0.2.2',
    ];

    for (final ip in knownIps) {
      if (ip.isNotEmpty) candidates.add(ip);
    }

    // Determine device's own local subnet
    String? localSubnet;
    try {
      final interfaces = await NetworkInterface.list(
        includeLoopback: false,
        type: InternetAddressType.IPv4,
      );
      for (final interface in interfaces) {
        for (final addr in interface.addresses) {
          if (!addr.isLoopback && addr.address.contains('.')) {
            final parts = addr.address.split('.');
            if (parts.length == 4) {
              localSubnet = '${parts[0]}.${parts[1]}.${parts[2]}';
              break;
            }
          }
        }
        if (localSubnet != null) break;
      }
    } catch (_) {}

    final subnetsToScan = <String>{};
    if (localSubnet != null) {
      subnetsToScan.add(localSubnet);
    }
    subnetsToScan.add('192.168.0');
    subnetsToScan.add('192.168.1');

    for (final subnet in subnetsToScan) {
      // Prioritize common DHCP ranges (100-150, 2-30)
      for (int host = 100; host <= 150; host++) {
        candidates.add('$subnet.$host');
      }
      for (int host = 2; host <= 30; host++) {
        candidates.add('$subnet.$host');
      }
      // Gateway / lower range
      candidates.add('$subnet.1');
    }

    return candidates.toList();
  }
}

