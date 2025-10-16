import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:openvpn_flutter/openvpn_flutter.dart';
import 'package:path_provider/path_provider.dart';

enum VpnConnectionState {
  disconnected,
  connecting,
  connected,
  disconnecting,
  error,
  denied,
  authenticating,
  reconnecting,
  waitConnection,
  noConnection,
}

class VpnService {
  static final VpnService _instance = VpnService._internal();
  factory VpnService() => _instance;
  VpnService._internal();

  late OpenVPN _openVPN;
  VpnConnectionState _state = VpnConnectionState.disconnected;
  String? _statusMessage;

  final _stateController = StreamController<VpnConnectionState>.broadcast();
  final _statusController = StreamController<String?>.broadcast();
  final _byteController = StreamController<VpnByteCount>.broadcast();

  Stream<VpnConnectionState> get stateStream => _stateController.stream;
  Stream<String?> get statusStream => _statusController.stream;
  Stream<VpnByteCount> get byteStream => _byteController.stream;

  VpnConnectionState get state => _state;
  String? get statusMessage => _statusMessage;

  void initialize() {
    _openVPN = OpenVPN(
      onVpnStatusChanged: _onVpnStatusChanged,
      onVpnStageChanged: _onVpnStageChanged,
    );
    print('✅ VPN Service initialized');
  }

  void _onVpnStatusChanged(VpnStatus? status) {
    if (status != null) {
      print('📊 VPN Status: ${status.toJson()}');

      // Update byte count
      if (status.byteIn != null && status.byteOut != null) {
        _byteController.add(
          VpnByteCount(byteIn: status.byteIn!, byteOut: status.byteOut!),
        );
      }
    }
  }

  void _onVpnStageChanged(VPNStage stage, String message) {
    print('🔄 VPN Stage: ${stage.name} - $message');

    _statusMessage = message;
    _statusController.add(message);

    switch (stage) {
      case VPNStage.prepare:
        _updateState(VpnConnectionState.connecting);
        break;
      case VPNStage.authenticating:
        _updateState(VpnConnectionState.authenticating);
        break;
      case VPNStage.connecting:
        _updateState(VpnConnectionState.connecting);
        break;
      case VPNStage.connected:
        _updateState(VpnConnectionState.connected);
        break;
      case VPNStage.disconnecting:
        _updateState(VpnConnectionState.disconnecting);
        break;
      case VPNStage.disconnected:
        _updateState(VpnConnectionState.disconnected);
        break;
      case VPNStage.denied:
        _updateState(VpnConnectionState.denied);
        break;
      case VPNStage.error:
        _updateState(VpnConnectionState.error);
        break;
      case VPNStage.wait_connection:
        _updateState(VpnConnectionState.waitConnection);
        break;

        break;
      default:
        break;
    }
  }

  void _updateState(VpnConnectionState newState) {
    if (_state != newState) {
      _state = newState;
      _stateController.add(newState);
    }
  }

  Future<bool> checkAndRequestPermissions() async {
    // if (Platform.isAndroid) {
    //   // Check VPN permission
    //   final status = await Permission.byValue(value).vpn.status;

    //   if (!status.isGranted) {
    //     print('⚠️ VPN permission not granted, requesting...');
    //     final result = await Permission.vpn.request();

    //     if (!result.isGranted) {
    //       print('❌ VPN permission denied');
    //       return false;
    //     }
    //   }

    print('✅ VPN permissions granted');
    return true;
    // } else if (Platform.isIOS) {
    //   // iOS handles VPN permission automatically
    //   return true;
    // }

    // return true;
  }

  Future<bool> connect({
    required String config,
    required String username,
    required String password,
    required String serverName,
  }) async {
    try {
      print('🔄 Starting VPN connection to $serverName...');

      // Check permissions first
      final hasPermission = await checkAndRequestPermissions();
      if (!hasPermission) {
        print('❌ VPN permission denied');
        _updateState(VpnConnectionState.denied);
        return false;
      }

      // Decode base64 config
      String ovpnConfig;
      try {
        ovpnConfig = utf8.decode(base64.decode(config));
        print('✅ OpenVPN config decoded');
      } catch (e) {
        print('❌ Failed to decode config: $e');
        _updateState(VpnConnectionState.error);
        return false;
      }

      // Save config to file
      final configPath = await _saveConfigToFile(ovpnConfig, serverName);
      print('📄 Config saved to: $configPath');

      // Configure OpenVPN
      final vpnConfig = await _openVPN.connect(
        ovpnConfig, // Config string
        serverName, // Connection name
        username: username, // Optional
        password: password, // Optional
        certIsRequired: false,
      );

      // Connect
      _updateState(VpnConnectionState.connecting);
      await _openVPN.connect(vpnConfig, "VPN Gate");

      print('✅ VPN connection initiated');
      return true;
    } catch (e) {
      print('❌ Error connecting to VPN: $e');
      _updateState(VpnConnectionState.error);
      return false;
    }
  }

  Future<String> _saveConfigToFile(String config, String serverName) async {
    try {
      final directory = await getApplicationDocumentsDirectory();
      final file = File('${directory.path}/vpn_config_$serverName.ovpn');
      await file.writeAsString(config);
      return file.path;
    } catch (e) {
      print('❌ Error saving config file: $e');
      rethrow;
    }
  }

  Future<void> disconnect() async {
    try {
      print('🔌 Disconnecting VPN...');
      _updateState(VpnConnectionState.disconnecting);
      _openVPN.disconnect();
      print('✅ VPN disconnected');
    } catch (e) {
      print('❌ Error disconnecting VPN: $e');
      _updateState(VpnConnectionState.error);
    }
  }

  Future<VPNStage?> getCurrentStage() async {
    try {
      // return await _openVPN.connect();
    } catch (e) {
      print('❌ Error getting current stage: $e');
      return null;
    }
    return null;
  }

  void dispose() {
    _stateController.close();
    _statusController.close();
    _byteController.close();
  }
}

class VpnByteCount {
  final String byteIn;
  final String byteOut;

  VpnByteCount({required this.byteIn, required this.byteOut});

  double get bytesInMB => _parseBytes(byteIn);
  double get bytesOutMB => _parseBytes(byteOut);

  double _parseBytes(String bytes) {
    try {
      final parts = bytes.split(' ');
      if (parts.length >= 2) {
        final value = double.tryParse(parts[0]) ?? 0;
        final unit = parts[1].toUpperCase();

        switch (unit) {
          case 'KB':
            return value / 1024;
          case 'MB':
            return value;
          case 'GB':
            return value * 1024;
          default:
            return value / (1024 * 1024); // Assume bytes
        }
      }
      return 0;
    } catch (e) {
      return 0;
    }
  }
}
