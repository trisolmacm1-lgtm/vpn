// // main.dart
// import 'package:flutter/material.dart';
// import 'package:provider/provider.dart';
// import 'vpn_provider.dart';
// import 'screens/home_screen.dart';

// void main() {
//   runApp(const MyApp());
// }

// class MyApp extends StatelessWidget {
//   const MyApp({Key? key}) : super(key: key);

//   @override
//   Widget build(BuildContext context) {
//     return ChangeNotifierProvider(
//       create: (_) => VpnProvider(),
//       child: MaterialApp(
//         title: 'VPN Gate',
//         debugShowCheckedModeBanner: false,
//         theme: ThemeData(
//           primarySwatch: Colors.blue,
//           useMaterial3: true,
//           scaffoldBackgroundColor: const Color(0xFFF5F5F5),
//         ),
//         home: const HomeScreen(),
//       ),
//     );
//   }
// }

// // ============================================================
// // models/vpn_server.dart
// // ============================================================
// class VpnServer {
//   final String id;
//   final String hostName;
//   final String ip;
//   final String countryLong;
//   final String countryShort;
//   final String city;
//   final int ping;
//   final int speed;
//   final int uptime;
//   final String openVpnConfig;
//   final int score;
//   final int numVpnSessions;

//   VpnServer({
//     required this.id,
//     required this.hostName,
//     required this.ip,
//     required this.countryLong,
//     required this.countryShort,
//     required this.city,
//     required this.ping,
//     required this.speed,
//     required this.uptime,
//     required this.openVpnConfig,
//     required this.score,
//     required this.numVpnSessions,
//   });

//   int get signalStrength {
//     if (ping < 50) return 100;
//     if (ping < 100) return 80;
//     if (ping < 150) return 60;
//     if (ping < 200) return 40;
//     return 20;
//   }

//   Color get signalColor {
//     if (signalStrength >= 80) return Colors.green;
//     if (signalStrength >= 60) return Colors.orange;
//     return Colors.red;
//   }

//   String get displayName => '$countryLong#${id.split('#').last}';
  
//   factory VpnServer.fromCsv(List<String> row) {
//     return VpnServer(
//       id: row[0],
//       hostName: row[0],
//       ip: row[1],
//       score: int.tryParse(row[2]) ?? 0,
//       ping: int.tryParse(row[3]) ?? 0,
//       speed: int.tryParse(row[4]) ?? 0,
//       countryLong: row[5],
//       countryShort: row[6],
//       numVpnSessions: int.tryParse(row[7]) ?? 0,
//       uptime: int.tryParse(row[8]) ?? 0,
//       city: row[9],
//       openVpnConfig: row[14],
//     );
//   }
// }

// // ============================================================
// // models/country_group.dart
// // ============================================================
// class CountryGroup {
//   final String countryName;
//   final String countryCode;
//   final List<VpnServer> servers;
//   bool isExpanded;

//   CountryGroup({
//     required this.countryName,
//     required this.countryCode,
//     required this.servers,
//     this.isExpanded = false,
//   });

//   String get flagEmoji {
//     final Map<String, String> flags = {
//       'IT': '🇮🇹',
//       'NL': '🇳🇱',
//       'DE': '🇩🇪',
//       'US': '🇺🇸',
//       'JP': '🇯🇵',
//       'KR': '🇰🇷',
//       'GB': '🇬🇧',
//       'FR': '🇫🇷',
//       'CA': '🇨🇦',
//       'AU': '🇦🇺',
//     };
//     return flags[countryCode] ?? '🌍';
//   }
// }

// // ============================================================
// // vpn_provider.dart
// // ============================================================
// import 'dart:async';
// import 'package:flutter/foundation.dart';
// import 'package:http/http.dart' as http;
// import 'models/vpn_server.dart';
// import 'models/country_group.dart';
// import 'services/vpn_service.dart';

// enum VpnStatus { disconnected, connecting, connected }

// class VpnProvider with ChangeNotifier {
//   final VpnService _vpnService = VpnService();
  
//   List<CountryGroup> _countryGroups = [];
//   List<CountryGroup> get countryGroups => _countryGroups;

//   VpnStatus _status = VpnStatus.disconnected;
//   VpnStatus get status => _status;

//   VpnServer? _connectedServer;
//   VpnServer? get connectedServer => _connectedServer;

//   bool _isLoading = false;
//   bool get isLoading => _isLoading;

//   String? _errorMessage;
//   String? get errorMessage => _errorMessage;

//   String? _statusMessage;
//   String? get statusMessage => _statusMessage;

//   Timer? _connectionTimer;
//   int _connectionSeconds = 0;
//   int get connectionSeconds => _connectionSeconds;

//   double _uploadMB = 0;
//   double _downloadMB = 0;
//   double get uploadMB => _uploadMB;
//   double get downloadMB => _downloadMB;

//   String get connectionDuration {
//     final hours = _connectionSeconds ~/ 3600;
//     final minutes = (_connectionSeconds % 3600) ~/ 60;
//     final seconds = _connectionSeconds % 60;
//     return '${hours.toString().padLeft(2, '0')}:${minutes.toString().padLeft(2, '0')}:${seconds.toString().padLeft(2, '0')}';
//   }

//   StreamSubscription? _stateSubscription;
//   StreamSubscription? _statusSubscription;
//   StreamSubscription? _byteSubscription;

//   VpnProvider() {
//     _vpnService.initialize();
//     _setupVpnListeners();
//     fetchServers();
//   }

//   void _setupVpnListeners() {
//     // Listen to VPN state changes
//     _stateSubscription = _vpnService.stateStream.listen((state) {
//       print('🔄 VPN State changed: ${state.name}');
      
//       switch (state) {
//         case VpnConnectionState.connecting:
//         case VpnConnectionState.authenticating:
//         case VpnConnectionState.reconnecting:
//         case VpnConnectionState.waitConnection:
//           _status = VpnStatus.connecting;
//           break;
//         case VpnConnectionState.connected:
//           _status = VpnStatus.connected;
//           _connectionSeconds = 0;
//           _startConnectionTimer();
//           break;
//         case VpnConnectionState.disconnected:
//         case VpnConnectionState.disconnecting:
//         case VpnConnectionState.error:
//         case VpnConnectionState.denied:
//         case VpnConnectionState.noConnection:
//           _status = VpnStatus.disconnected;
//           _connectedServer = null;
//           _stopConnectionTimer();
//           _uploadMB = 0;
//           _downloadMB = 0;
//           break;
//       }
      
//       notifyListeners();
//     });

//     // Listen to VPN status messages
//     _statusSubscription = _vpnService.statusStream.listen((message) {
//       _statusMessage = message;
//       notifyListeners();
//     });

//     // Listen to byte count
//     _byteSubscription = _vpnService.byteStream.listen((byteCount) {
//       _uploadMB = byteCount.bytesOutMB;
//       _downloadMB = byteCount.bytesInMB;
//       notifyListeners();
//     });
//   }

//   Future<void> fetchServers() async {
//     _isLoading = true;
//     _errorMessage = null;
//     notifyListeners();

//     try {
//       print('🔄 Fetching VPN servers...');
//       final response = await http.get(
//         Uri.parse('https://www.vpngate.net/api/iphone/'),
//       ).timeout(const Duration(seconds: 30));

//       if (response.statusCode == 200) {
//         final lines = response.body.split('\n');
//         final servers = <VpnServer>[];

//         // Skip first 2 lines (headers) and last line (empty)
//         for (int i = 2; i < lines.length; i++) {
//           if (lines[i].trim().isEmpty) continue;
          
//           final row = lines[i].split(',');
//           if (row.length >= 15) {
//             try {
//               servers.add(VpnServer.fromCsv(row));
//             } catch (e) {
//               print('Error parsing server: $e');
//             }
//           }
//         }

//         // Group servers by country
//         final Map<String, List<VpnServer>> groupedServers = {};
//         for (var server in servers) {
//           if (!groupedServers.containsKey(server.countryShort)) {
//             groupedServers[server.countryShort] = [];
//           }
//           groupedServers[server.countryShort]!.add(server);
//         }

//         // Create country groups
//         _countryGroups = groupedServers.entries.map((entry) {
//           final servers = entry.value;
//           servers.sort((a, b) => a.ping.compareTo(b.ping));
          
//           return CountryGroup(
//             countryName: servers.first.countryLong,
//             countryCode: entry.key,
//             servers: servers,
//           );
//         }).toList();

//         // Sort by country name
//         _countryGroups.sort((a, b) => a.countryName.compareTo(b.countryName));

//         print('✅ Loaded ${servers.length} servers from ${_countryGroups.length} countries');
//       } else {
//         _errorMessage = 'Failed to load servers: ${response.statusCode}';
//       }
//     } catch (e) {
//       _errorMessage = 'Error: $e';
//       print('❌ Error fetching servers: $e');
//     } finally {
//       _isLoading = false;
//       notifyListeners();
//     }
//   }

//   void toggleCountryExpansion(int index) {
//     _countryGroups[index].isExpanded = !_countryGroups[index].isExpanded;
//     notifyListeners();
//   }

//   Future<void> connectToServer(VpnServer server) async {
//     if (_status == VpnStatus.connecting) return;

//     _status = VpnStatus.connecting;
//     _connectedServer = server;
//     notifyListeners();

//     // Simulate connection delay
//     await Future.delayed(const Duration(seconds: 2));

//     // In a real app, you would use OpenVPN plugin here
//     // Example: await OpenVPN.connect(server.openVpnConfig);

//     _status = VpnStatus.connected;
//     _connectionSeconds = 0;
//     _startConnectionTimer();
//     notifyListeners();

//     print('✅ Connected to ${server.displayName}');
//   }

//   Future<void> disconnect() async {
//     if (_status == VpnStatus.disconnected) return;

//     _status = VpnStatus.disconnected;
//     _connectedServer = null;
//     _stopConnectionTimer();
//     notifyListeners();

//     print('🔌 Disconnected');
//   }

//   void _startConnectionTimer() {
//     _connectionTimer?.cancel();
//     _connectionTimer = Timer.periodic(const Duration(seconds: 1), (_) {
//       _connectionSeconds++;
//       notifyListeners();
//     });
//   }

//   void _stopConnectionTimer() {
//     _connectionTimer?.cancel();
//     _connectionSeconds = 0;
//   }

//   @override
//   void dispose() {
//     _connectionTimer?.cancel();
//     super.dispose();
//   }
// }

// // ============================================================
// // screens/home_screen.dart
// // ============================================================
// import 'package:flutter/material.dart';
// import 'package:provider/provider.dart';
// import '../vpn_provider.dart';
// import '../widgets/vpn_status_card.dart';
// import '../widgets/country_list_item.dart';

// class HomeScreen extends StatelessWidget {
//   const HomeScreen({Key? key}) : super(key: key);

//   @override
//   Widget build(BuildContext context) {
//     return Scaffold(
//       appBar: AppBar(
//         title: const Text('VPN Gate'),
//         actions: [
//           Consumer<VpnProvider>(
//             builder: (context, provider, _) {
//               return IconButton(
//                 icon: provider.isLoading
//                     ? const SizedBox(
//                         width: 20,
//                         height: 20,
//                         child: CircularProgressIndicator(strokeWidth: 2),
//                       )
//                     : const Icon(Icons.refresh),
//                 onPressed: provider.isLoading ? null : provider.fetchServers,
//               );
//             },
//           ),
//         ],
//       ),
//       body: Consumer<VpnProvider>(
//         builder: (context, provider, _) {
//           if (provider.isLoading && provider.countryGroups.isEmpty) {
//             return const Center(
//               child: Column(
//                 mainAxisAlignment: MainAxisAlignment.center,
//                 children: [
//                   CircularProgressIndicator(),
//                   SizedBox(height: 16),
//                   Text('Loading VPN servers...'),
//                 ],
//               ),
//             );
//           }

//           if (provider.errorMessage != null && provider.countryGroups.isEmpty) {
//             return Center(
//               child: Column(
//                 mainAxisAlignment: MainAxisAlignment.center,
//                 children: [
//                   const Icon(Icons.error_outline, size: 64, color: Colors.red),
//                   const SizedBox(height: 16),
//                   Text(provider.errorMessage!),
//                   const SizedBox(height: 16),
//                   ElevatedButton(
//                     onPressed: provider.fetchServers,
//                     child: const Text('Retry'),
//                   ),
//                 ],
//               ),
//             );
//           }

//           return Column(
//             children: [
//               const VpnStatusCard(),
//               Expanded(
//                 child: ListView.builder(
//                   itemCount: provider.countryGroups.length,
//                   itemBuilder: (context, index) {
//                     return CountryListItem(
//                       countryGroup: provider.countryGroups[index],
//                       index: index,
//                     );
//                   },
//                 ),
//               ),
//             ],
//           );
//         },
//       ),
//     );
//   }
// }

// // ============================================================
// // widgets/vpn_status_card.dart
// // ============================================================
// import 'package:flutter/material.dart';
// import 'package:provider/provider.dart';
// import '../vpn_provider.dart';

// class VpnStatusCard extends StatelessWidget {
//   const VpnStatusCard({Key? key}) : super(key: key);

//   @override
//   Widget build(BuildContext context) {
//     return Consumer<VpnProvider>(
//       builder: (context, provider, _) {
//         final isConnected = provider.status == VpnStatus.connected;
//         final isConnecting = provider.status == VpnStatus.connecting;

//         return Container(
//           margin: const EdgeInsets.all(16),
//           padding: const EdgeInsets.all(20),
//           decoration: BoxDecoration(
//             color: Colors.white,
//             borderRadius: BorderRadius.circular(16),
//             boxShadow: [
//               BoxShadow(
//                 color: Colors.black.withOpacity(0.1),
//                 blurRadius: 10,
//                 offset: const Offset(0, 4),
//               ),
//             ],
//           ),
//           child: Column(
//             children: [
//               Row(
//                 mainAxisAlignment: MainAxisAlignment.spaceBetween,
//                 children: [
//                   Column(
//                     crossAxisAlignment: CrossAxisAlignment.start,
//                     children: [
//                       Text(
//                         isConnected
//                             ? 'Connected'
//                             : isConnecting
//                                 ? 'Connecting...'
//                                 : 'Disconnected',
//                         style: TextStyle(
//                           fontSize: 24,
//                           fontWeight: FontWeight.bold,
//                           color: isConnected ? Colors.green : Colors.grey,
//                         ),
//                       ),
//                       if (isConnected && provider.connectedServer != null) ...[
//                         const SizedBox(height: 4),
//                         Text(
//                           provider.connectedServer!.displayName,
//                           style: const TextStyle(
//                             fontSize: 16,
//                             color: Colors.grey,
//                           ),
//                         ),
//                         Text(
//                           provider.connectedServer!.city,
//                           style: const TextStyle(
//                             fontSize: 14,
//                             color: Colors.grey,
//                           ),
//                         ),
//                       ],
//                     ],
//                   ),
//                   Container(
//                     width: 60,
//                     height: 60,
//                     decoration: BoxDecoration(
//                       color: isConnected
//                           ? Colors.green.withOpacity(0.2)
//                           : Colors.grey.withOpacity(0.2),
//                       shape: BoxShape.circle,
//                     ),
//                     child: Icon(
//                       isConnected
//                           ? Icons.vpn_lock
//                           : isConnecting
//                               ? Icons.sync
//                               : Icons.vpn_lock_outlined,
//                       color: isConnected ? Colors.green : Colors.grey,
//                       size: 32,
//                     ),
//                   ),
//                 ],
//               ),
//               if (isConnected) ...[
//                 const SizedBox(height: 16),
//                 Container(
//                   padding: const EdgeInsets.all(12),
//                   decoration: BoxDecoration(
//                     color: Colors.green.withOpacity(0.1),
//                     borderRadius: BorderRadius.circular(8),
//                   ),
//                   child: Row(
//                     mainAxisAlignment: MainAxisAlignment.spaceAround,
//                     children: [
//                       Column(
//                         children: [
//                           const Icon(Icons.timer, color: Colors.green),
//                           const SizedBox(height: 4),
//                           Text(
//                             provider.connectionDuration,
//                             style: const TextStyle(
//                               fontWeight: FontWeight.bold,
//                               fontSize: 16,
//                             ),
//                           ),
//                           const Text(
//                             'Duration',
//                             style: TextStyle(fontSize: 12, color: Colors.grey),
//                           ),
//                         ],
//                       ),
//                       Column(
//                         children: [
//                           const Icon(Icons.arrow_upward, color: Colors.green),
//                           const SizedBox(height: 4),
//                           const Text(
//                             '0 MB',
//                             style: TextStyle(
//                               fontWeight: FontWeight.bold,
//                               fontSize: 16,
//                             ),
//                           ),
//                           const Text(
//                             'Upload',
//                             style: TextStyle(fontSize: 12, color: Colors.grey),
//                           ),
//                         ],
//                       ),
//                       Column(
//                         children: [
//                           const Icon(Icons.arrow_downward, color: Colors.green),
//                           const SizedBox(height: 4),
//                           const Text(
//                             '0 MB',
//                             style: TextStyle(
//                               fontWeight: FontWeight.bold,
//                               fontSize: 16,
//                             ),
//                           ),
//                           const Text(
//                             'Download',
//                             style: TextStyle(fontSize: 12, color: Colors.grey),
//                           ),
//                         ],
//                       ),
//                     ],
//                   ),
//                 ),
//                 const SizedBox(height: 12),
//                 SizedBox(
//                   width: double.infinity,
//                   child: ElevatedButton(
//                     onPressed: provider.disconnect,
//                     style: ElevatedButton.styleFrom(
//                       backgroundColor: Colors.red,
//                       foregroundColor: Colors.white,
//                       padding: const EdgeInsets.symmetric(vertical: 12),
//                       shape: RoundedRectangleBorder(
//                         borderRadius: BorderRadius.circular(8),
//                       ),
//                     ),
//                     child: const Text(
//                       'Disconnect',
//                       style: TextStyle(fontSize: 16),
//                     ),
//                   ),
//                 ),
//               ],
//             ],
//           ),
//         );
//       },
//     );
//   }
// }

// // ============================================================
// // widgets/country_list_item.dart
// // ============================================================
// import 'package:flutter/material.dart';
// import 'package:provider/provider.dart';
// import '../models/country_group.dart';
// import '../vpn_provider.dart';
// import 'server_list_item.dart';

// class CountryListItem extends StatelessWidget {
//   final CountryGroup countryGroup;
//   final int index;

//   const CountryListItem({
//     Key? key,
//     required this.countryGroup,
//     required this.index,
//   }) : super(key: key);

//   @override
//   Widget build(BuildContext context) {
//     return Container(
//       margin: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
//       decoration: BoxDecoration(
//         color: Colors.white,
//         borderRadius: BorderRadius.circular(12),
//       ),
//       child: Column(
//         children: [
//           InkWell(
//             onTap: () {
//               context.read<VpnProvider>().toggleCountryExpansion(index);
//             },
//             borderRadius: BorderRadius.circular(12),
//             child: Padding(
//               padding: const EdgeInsets.all(16),
//               child: Row(
//                 children: [
//                   Text(
//                     countryGroup.flagEmoji,
//                     style: const TextStyle(fontSize: 32),
//                   ),
//                   const SizedBox(width: 16),
//                   Expanded(
//                     child: Column(
//                       crossAxisAlignment: CrossAxisAlignment.start,
//                       children: [
//                         Text(
//                           countryGroup.countryName,
//                           style: const TextStyle(
//                             fontSize: 18,
//                             fontWeight: FontWeight.bold,
//                           ),
//                         ),
//                         Text(
//                           '${countryGroup.servers.length} Location${countryGroup.servers.length > 1 ? 's' : ''}',
//                           style: const TextStyle(
//                             fontSize: 14,
//                             color: Colors.grey,
//                           ),
//                         ),
//                       ],
//                     ),
//                   ),
//                   Consumer<VpnProvider>(
//                     builder: (context, provider, _) {
//                       final hasConnectedServer = countryGroup.servers.any(
//                         (s) => s.id == provider.connectedServer?.id,
//                       );
//                       return Row(
//                         children: [
//                           if (hasConnectedServer)
//                             Container(
//                               padding: const EdgeInsets.all(8),
//                               decoration: const BoxDecoration(
//                                 color: Colors.green,
//                                 shape: BoxShape.circle,
//                               ),
//                               child: const Icon(
//                                 Icons.power_settings_new,
//                                 color: Colors.white,
//                                 size: 20,
//                               ),
//                             ),
//                           const SizedBox(width: 8),
//                           Icon(
//                             countryGroup.isExpanded
//                                 ? Icons.keyboard_arrow_up
//                                 : Icons.keyboard_arrow_down,
//                             color: Colors.grey,
//                           ),
//                         ],
//                       );
//                     },
//                   ),
//                 ],
//               ),
//             ),
//           ),
//           if (countryGroup.isExpanded)
//             ...countryGroup.servers.map((server) {
//               return ServerListItem(server: server);
//             }).toList(),
//         ],
//       ),
//     );
//   }
// }

// // ============================================================
// // widgets/server_list_item.dart
// // ============================================================
// import 'package:flutter/material.dart';
// import 'package:provider/provider.dart';
// import '../models/vpn_server.dart';
// import '../vpn_provider.dart';

// class ServerListItem extends StatelessWidget {
//   final VpnServer server;

//   const ServerListItem({
//     Key? key,
//     required this.server,
//   }) : super(key: key);

//   @override
//   Widget build(BuildContext context) {
//     return Consumer<VpnProvider>(
//       builder: (context, provider, _) {
//         final isConnected = provider.connectedServer?.id == server.id &&
//             provider.status == VpnStatus.connected;
//         final isConnecting = provider.connectedServer?.id == server.id &&
//             provider.status == VpnStatus.connecting;

//         return Container(
//           decoration: BoxDecoration(
//             color: isConnected ? Colors.green.withOpacity(0.1) : null,
//             border: Border(
//               top: BorderSide(color: Colors.grey.shade200),
//             ),
//           ),
//           child: ListTile(
//             contentPadding: const EdgeInsets.symmetric(
//               horizontal: 24,
//               vertical: 8,
//             ),
//             title: Row(
//               children: [
//                 Expanded(
//                   child: Text(
//                     server.displayName,
//                     style: TextStyle(
//                       fontWeight: isConnected ? FontWeight.bold : FontWeight.normal,
//                     ),
//                   ),
//                 ),
//                 Text(
//                   '${server.signalStrength}%',
//                   style: TextStyle(
//                     color: server.signalColor,
//                     fontWeight: FontWeight.bold,
//                   ),
//                 ),
//                 const SizedBox(width: 8),
//                 Icon(
//                   Icons.wifi,
//                   color: server.signalColor,
//                   size: 20,
//                 ),
//               ],
//             ),
//             subtitle: Text(server.city),
//             trailing: isConnecting
//                 ? const SizedBox(
//                     width: 24,
//                     height: 24,
//                     child: CircularProgressIndicator(strokeWidth: 2),
//                   )
//                 : IconButton(
//                     icon: Icon(
//                       isConnected ? Icons.power_settings_new : Icons.power_settings_new_outlined,
//                       color: isConnected ? Colors.green : Colors.grey,
//                     ),
//                     onPressed: () {
//                       if (isConnected) {
//                         provider.disconnect();
//                       } else {
//                         provider.connectToServer(server);
//                       }
//                     },
//                   ),
//           ),
//         );
//       },
//     );
//   }
// }