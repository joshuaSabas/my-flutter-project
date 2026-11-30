import 'dart:async';
import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:url_launcher/url_launcher.dart';
import 'bluetooth/bluetooth_dialog.dart';
import 'bluetooth/bluetooth_permission.dart';
import 'bluetooth/bluetooth_service.dart';
import 'database/database_helper.dart';
import 'directions_screen.dart';
import 'models/sensor_reading.dart';
import 'random_forest_service.dart';
import 'dashboard_helpers.dart';

class DashboardLogic extends ChangeNotifier with WidgetsBindingObserver {
  final BuildContext context;
  DashboardLogic({required this.context});

  late BluetoothService _bluetoothService;
  final RandomForestService _rfService = RandomForestService();
  SensorReading? _currentReading;
  bool _isConnected = false;
  bool _isLoading = false;
  bool _isScanning = false;
  bool _isListening = false;
  bool _isReconnecting = false; // BAGONG FLAG
  bool _rfLoaded = false;
  String _errorMessage = '';
  String _deviceName = '';
  Map<String, dynamic>? _recommendationResult;
  StreamSubscription<List<int>>? _sensorSubscription;

  // CALLBACK para i-refresh ang History screen pag na-save
  VoidCallback? onHistorySaved;

  bool get isConnected => _isConnected;
  bool get isLoading => _isLoading;
  bool get isScanning => _isScanning;
  bool get isReconnecting => _isReconnecting;
  String get errorMessage => _errorMessage;
  String get deviceName => _deviceName;
  SensorReading? get currentReading => _currentReading;
  Map<String, dynamic>? get recommendationResult => _recommendationResult;
  bool get rfLoaded => _rfLoaded;

  // ============================================
  // INIT STATE
  // ============================================
  void initState() {
    WidgetsBinding.instance.addObserver(this);
    _bluetoothService = BluetoothService();
    _checkBluetoothStatus();
    _restoreState();
    _loadRandomForest();
  }

  Future<void> _loadRandomForest() async {
    await _rfService.loadModel();
    _rfLoaded = _rfService.isLoaded;
    notifyListeners();
  }

  void setBounceController(AnimationController controller, Animation<double> animation) {}

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      _restoreState();
    } else if (state == AppLifecycleState.paused) {
      _saveState();
    }
  }

  // ============================================
  // STATE PRESERVATION
  // ============================================
  Future<void> _restoreState() async {
    try {
      final prefs = await SharedPreferences.getInstance();

      // I-restore LANG ang connection status
      _isConnected = prefs.getBool('dashboard_isConnected') ?? false;
      _deviceName = prefs.getString('dashboard_deviceName') ?? '';
      _isScanning = prefs.getBool('dashboard_isScanning') ?? false;

      // KUNG CONNECTED, i-restore ang reading at recommendation
      if (_isConnected) {
        final reading = prefs.getString('dashboard_last_reading');
        final recommendation = prefs.getString('dashboard_last_recommendation');

        if (reading != null && reading.isNotEmpty) {
          final decoded = jsonDecode(reading);
          if (decoded is Map<String, dynamic>) {
            _currentReading = SensorReading.fromMap(decoded);
          }
        }

        if (recommendation != null && recommendation.isNotEmpty) {
          final decoded = jsonDecode(recommendation);
          if (decoded is Map<String, dynamic>) {
            _recommendationResult = decoded;
          }
        }
      } else {
        // KUNG DISCONNECTED, siguraduhing walang reading
        _currentReading = null;
        _recommendationResult = null;
      }

      notifyListeners();
    } catch (e) {
      debugPrint('Error restoring state: $e');
    }
  }

  Future<void> _saveState() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool('dashboard_isConnected', _isConnected);
    await prefs.setString('dashboard_deviceName', _deviceName);
    await prefs.setBool('dashboard_isScanning', _isScanning);

    // I-SAVE LANG ANG READING KUNG CONNECTED
    if (_isConnected) {
      await prefs.setString(
          'dashboard_last_reading',
          _currentReading == null ? '' : jsonEncode(_currentReading!.toMap()));
      await prefs.setString(
          'dashboard_last_recommendation',
          _recommendationResult == null
              ? ''
              : jsonEncode(_recommendationResult!));
    } else {
      // KUNG DISCONNECTED, I-CLEAR ANG SAVED READING
      await prefs.remove('dashboard_last_reading');
      await prefs.remove('dashboard_last_recommendation');
    }
  }

  Future<void> _clearState() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove('dashboard_isConnected');
    await prefs.remove('dashboard_deviceName');
    await prefs.remove('dashboard_isScanning');
    await prefs.remove('dashboard_last_reading');
    await prefs.remove('dashboard_last_recommendation');
  }

  // ============================================
  // DRAWER
  // ============================================
  void onDrawerTap(int index) {
    if (index == 0) {
      Navigator.pop(context);
      Navigator.push(context,
          MaterialPageRoute(builder: (_) => const DirectionsScreen()));
    }
  }

  // ============================================
  // BLUETOOTH
  // ============================================
  Future<void> _checkBluetoothStatus() async {
    try {
      final enabled = await _bluetoothService.isBluetoothEnabled();
      _isConnected = _bluetoothService.isConnected;
      if (!enabled) {
        _errorMessage = 'Bluetooth is disabled. Please enable Bluetooth.';
      }
      notifyListeners();
    } catch (e) {
      _errorMessage = 'Error checking Bluetooth status: $e';
      notifyListeners();
    }
  }

  Future<void> connectToDevice() async {
    _isLoading = true;
    _errorMessage = '';
    notifyListeners();

    try {
      final isEnabled = await _bluetoothService.isBluetoothEnabled();

      if (!isEnabled) {
        _errorMessage = 'Bluetooth is disabled. Please enable Bluetooth.';
        _isLoading = false;
        notifyListeners();
        _showBluetoothDisabledDialog();
        return;
      }

      if (!await BluetoothPermissions.requestPermissions()) {
        _errorMessage = 'Bluetooth permissions are required';
        _isLoading = false;
        notifyListeners();
        return;
      }

      _isScanning = true;
      notifyListeners();

      final devices = await _bluetoothService.scanDevices();

      _isScanning = false;

      if (devices.isEmpty) {
        _errorMessage = 'No Bluetooth devices found';
        _isLoading = false;
        notifyListeners();
        return;
      }

      final selected = await BluetoothDialog.show(
        context: context,
        devices: devices,
      );

      if (selected == null) {
        _isLoading = false;
        notifyListeners();
        return;
      }

      if (await _bluetoothService.connect(selected)) {
        _isConnected = true;
        _deviceName = selected.name ?? 'Soil Sensor';
        _startListeningForData();
      } else {
        _errorMessage = 'Failed to connect to ${selected.name}';
      }
    } catch (e) {
      _errorMessage = 'Connection error: $e';
    } finally {
      _isLoading = false;
      _isScanning = false;
      notifyListeners();
      await _saveState();
    }
  }

  void _showBluetoothDisabledDialog() {
    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (dialogContext) {
        return AlertDialog(
          shape:
              RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
          title: const Row(
            children: [
              Icon(Icons.bluetooth_disabled, color: Colors.red),
              SizedBox(width: 10),
              Text('Bluetooth Required'),
            ],
          ),
          content: const Text(
            'Bluetooth is not enabled on your device.\n\nPlease turn on Bluetooth first to connect to the soil sensor.',
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialogContext),
              child: const Text('Cancel'),
            ),
            ElevatedButton(
              onPressed: () {
                Navigator.pop(dialogContext);
                connectToDevice();
              },
              style: ElevatedButton.styleFrom(backgroundColor: Colors.green),
              child: const Text('Try Again'),
            ),
          ],
        );
      },
    );
  }

  // ============================================
  // SENSOR DATA
  // ============================================
  void _startListeningForData() {
    if (_isListening || _bluetoothService.connection?.input == null) return;
    _isListening = true;
    _sensorSubscription = _bluetoothService.connection!.input!.listen((data) {
      final reading = _parseSensorData(data);
      if (reading != null) {
        _currentReading = reading;
        _errorMessage = '';
        _saveState();
        notifyListeners();
      }
    }, onError: (error) {
      _isListening = false;
      _errorMessage = 'Error reading data: $error';
      notifyListeners();
      _attemptAutoReconnect();
    }, onDone: () {
      _isListening = false;
      _isConnected = false;
      _deviceName = '';
      _currentReading = null;
      _recommendationResult = null;
      notifyListeners();
      _attemptAutoReconnect();
    });
  }

  // AUTO-RECONNECT HELPER
  Future<void> _attemptAutoReconnect() async {
    if (_isReconnecting) return;
    _isReconnecting = true;

    debugPrint('🔄 Attempting auto-reconnect...');

    // Maghintay ng 3 seconds bago mag-retry
    await Future.delayed(const Duration(seconds: 3));

    // Kung naka-reconnect na (halimbawa: user manually connected), huwag ituloy
    if (_isConnected) {
      _isReconnecting = false;
      return;
    }

    try {
      final success = await _bluetoothService.autoReconnect();

      if (success) {
        debugPrint('✅ Auto-reconnect successful');
        _isConnected = true;
        _deviceName = _bluetoothService.connectedDeviceName ?? 'Soil Sensor';
        _isReconnecting = false;
        _errorMessage = '';
        _startListeningForData();
        notifyListeners();
      } else {
        debugPrint('❌ Auto-reconnect failed');
        _isReconnecting = false;
        _isConnected = false;
        _deviceName = '';
        _currentReading = null;
        _recommendationResult = null;
        notifyListeners();
      }
    } catch (e) {
      debugPrint('❌ Auto-reconnect error: $e');
      _isReconnecting = false;
      _isConnected = false;
      _deviceName = '';
      _currentReading = null;
      _recommendationResult = null;
      notifyListeners();
    }
  }

  SensorReading? _parseSensorData(List<int> data) {
    final message = String.fromCharCodes(data).trim();
    if (message.isEmpty || message.contains('NO_DATA')) return null;

    var n = '--', p = '--', k = '--', ph = '--';

    if (message.contains(':')) {
      for (final raw in message.split(',')) {
        final part = raw.trim();
        if (part.startsWith('N:')) n = part.substring(2).trim();
        if (part.startsWith('P:')) p = part.substring(2).trim();
        if (part.startsWith('K:')) k = part.substring(2).trim();
        if (part.toLowerCase().startsWith('ph:')) {
          ph = part.substring(3).trim();
        }
      }
    } else {
      final parts = message.split(',');
      if (parts.length < 4) return null;
      n = parts[0].trim();
      p = parts[1].trim();
      k = parts[2].trim();
      ph = parts[3].trim();
    }

    final nVal = double.tryParse(n) ?? -1;
    final pVal = double.tryParse(p) ?? -1;
    final kVal = double.tryParse(k) ?? -1;
    final phVal = double.tryParse(ph) ?? -1;

    if (nVal < 0 || nVal > 2000) return null;
    if (pVal < 0 || pVal > 2000) return null;
    if (kVal < 0 || kVal > 2000) return null;
    if (phVal < 0 || phVal > 14) return null;

    return SensorReading(
      nitrogen: n,
      phosphorus: p,
      potassium: k,
      ph: ph,
      timestamp: DateTime.now(),
    );
  }

  // MANUAL DISCONNECT
  Future<void> disconnect() async {
    await _sensorSubscription?.cancel();
    _sensorSubscription = null;
    _isListening = false;
    _isReconnecting = false;

    // MANUAL DISCONNECT — i-clear ang last device para hindi mag-auto-reconnect
    _bluetoothService.disconnect();
    _bluetoothService.clearLastDevice();

    _isConnected = false;
    _deviceName = '';
    _currentReading = null;
    _recommendationResult = null;
    await _clearState();
    notifyListeners();
  }

  Future<void> launchGoogleSearch(String url) async {
    try {
      final uri = Uri.parse(url);
      if (!await launchUrl(uri, mode: LaunchMode.externalApplication)) {
        debugPrint('Could not launch $url');
      }
    } catch (e) {
      debugPrint('Error launching URL: $e');
    }
  }

  // ============================================
  // GET RECOMMENDATION — RANDOM FOREST
  // ============================================
  Future<void> getRecommendation() async {
    if (_currentReading == null) return;

    _isLoading = true;
    notifyListeners();

    try {
      final n = double.tryParse(_currentReading!.nitrogen) ?? 0;
      final p = double.tryParse(_currentReading!.phosphorus) ?? 0;
      final k = double.tryParse(_currentReading!.potassium) ?? 0;
      final ph = double.tryParse(_currentReading!.ph) ?? 0;

      final fertilizerType = _rfService.predict(n: n, p: p, k: k, ph: ph);
      debugPrint('🌲 Random Forest Prediction: "$fertilizerType"');

      final rules = await _loadFertilizerRules();

      final normalizedPrediction = fertilizerType.trim().toLowerCase();

      Map<String, dynamic>? rule;
      try {
        rule = rules.firstWhere(
          (r) =>
              (r['fertilizer'] ?? '').toString().trim().toLowerCase() ==
              normalizedPrediction,
        );
        debugPrint('✅ Exact match found: ${rule['fertilizer']}');
      } catch (e) {
        rule = null;
      }

      if (rule == null) {
        debugPrint('⚠️ No exact match. Finding closest match...');
        for (final r in rules) {
          final ruleName =
              (r['fertilizer'] ?? '').toString().trim().toLowerCase();
          if (ruleName.contains(normalizedPrediction) ||
              normalizedPrediction.contains(ruleName)) {
            rule = r;
            debugPrint('✅ Found closest match: ${r['fertilizer']}');
            break;
          }
        }
      }

      if (rule == null) {
        debugPrint(
            '⚠️ No match found. Using fallback: ${rules.first['fertilizer']}');
        rule = rules.first;
      }

      _recommendationResult = {
        'fertilizer': rule['fertilizer'] ?? fertilizerType,
        'image': rule['image'] ?? '',
        'google_search': rule['google_search'] ?? '',
        'alternative': rule['alternative'] ?? 'N/A',
        'amount': rule['amount'] ?? 'N/A',
        'application_rate': rule['application_rate'] ?? '',
        'mode_of_application': rule['mode_of_application'] ?? '',
        'application_timing': rule['application_timing'] ?? '',
      };

      await _saveState();
      if (context.mounted) {
        showRecommendationDialog(_recommendationResult!);
      }
    } catch (e) {
      _errorMessage = 'Error: $e';
      debugPrint('❌ Error: $e');
    } finally {
      _isLoading = false;
      notifyListeners();
    }
  }

  Future<List<Map<String, dynamic>>> _loadFertilizerRules() async {
    final jsonString =
        await rootBundle.loadString('assets/fertilizer_rules.json');
    final List<dynamic> data = json.decode(jsonString);
    return data.map((e) => Map<String, dynamic>.from(e)).toList();
  }

  // ============================================
  // RECOMMENDATION DIALOG
  // ============================================
  void showRecommendationDialog(Map<String, dynamic> result) {
    final fertilizer = result['fertilizer'] ?? 'Unknown';
    final imageUrl = result['image'] ?? '';
    final googleSearch = result['google_search'] ?? '';
    final alternative = result['alternative'] ?? 'N/A';
    final rawAmount = result['amount'] ?? 'N/A';
    final rawApplicationRate = result['application_rate'] ?? '';
    final modeOfApplication = result['mode_of_application'] ?? '';
    final applicationTiming = result['application_timing'] ?? '';

    const List<double> areaOptions = [1, 5, 10, 20, 50, 100, 500, 1000, 10000];

    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (dialogContext) {
        double selectedAreaSqm = 100.0;
        bool hasSelectedArea = false;

        return StatefulBuilder(
          builder: (context, setStateDialog) {
            final displayAmount = hasSelectedArea
                ? _convertRate(rawAmount, selectedAreaSqm)
                : rawAmount;
            final displayRate = hasSelectedArea
                ? _convertRate(rawApplicationRate, selectedAreaSqm)
                : rawApplicationRate;

            return Dialog(
              shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(28)),
              insetPadding:
                  const EdgeInsets.symmetric(horizontal: 16, vertical: 24),
              child: Container(
                constraints: const BoxConstraints(maxHeight: 760),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(28),
                ),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    // HEADER
                    Padding(
                      padding: const EdgeInsets.fromLTRB(20, 20, 20, 16),
                      child: Row(
                        children: [
                          Container(
                            width: 52,
                            height: 52,
                            decoration: BoxDecoration(
                              color: const Color(0xFF2E7D32),
                              borderRadius: BorderRadius.circular(16),
                              boxShadow: [
                                BoxShadow(
                                  color: Colors.green.withOpacity(0.3),
                                  blurRadius: 10,
                                  offset: const Offset(0, 4),
                                ),
                              ],
                            ),
                            child: const Icon(Icons.eco,
                                color: Colors.white, size: 28),
                          ),
                          const SizedBox(width: 14),
                          const Expanded(
                            child: Text(
                              "Fertilizer\nRecommendation",
                              style: TextStyle(
                                fontSize: 20,
                                fontWeight: FontWeight.bold,
                                color: Color(0xFF1B5E20),
                                height: 1.2,
                              ),
                            ),
                          ),
                          IconButton(
                            onPressed: () => Navigator.pop(dialogContext),
                            icon: Container(
                              padding: const EdgeInsets.all(8),
                              decoration: BoxDecoration(
                                color: Colors.grey.shade200,
                                shape: BoxShape.circle,
                              ),
                              child: const Icon(Icons.close,
                                  size: 20, color: Colors.black54),
                            ),
                          ),
                        ],
                      ),
                    ),

                    // SCROLLABLE CONTENT
                    Expanded(
                      child: SingleChildScrollView(
                        padding: const EdgeInsets.symmetric(horizontal: 20),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            // PLOT SIZE SELECTOR
                            Container(
                              padding: const EdgeInsets.all(14),
                              decoration: BoxDecoration(
                                color: const Color(0xFFF5F7FA),
                                borderRadius: BorderRadius.circular(16),
                                border:
                                    Border.all(color: Colors.grey.shade300),
                              ),
                              child: Row(
                                children: [
                                  Container(
                                    width: 40,
                                    height: 40,
                                    decoration: BoxDecoration(
                                      color: const Color(0xFF2E7D32)
                                          .withOpacity(0.12),
                                      borderRadius: BorderRadius.circular(10),
                                    ),
                                    child: const Icon(
                                      Icons.square_foot,
                                      color: Color(0xFF2E7D32),
                                      size: 20,
                                    ),
                                  ),
                                  const SizedBox(width: 12),
                                  const Expanded(
                                    child: Text(
                                      "Plot Size",
                                      style: TextStyle(
                                        fontSize: 13,
                                        fontWeight: FontWeight.bold,
                                        color: Color(0xFF333333),
                                      ),
                                    ),
                                  ),
                                  DropdownButton<double>(
                                    value: selectedAreaSqm,
                                    underline: const SizedBox.shrink(),
                                    style: const TextStyle(
                                      fontSize: 13,
                                      fontWeight: FontWeight.bold,
                                      color: Color(0xFF2E7D32),
                                    ),
                                    items: areaOptions.map((area) {
                                      final label = area >= 10000
                                          ? '${(area / 10000).toStringAsFixed(0)} ha'
                                          : '${area.toStringAsFixed(0)} sqm';
                                      return DropdownMenuItem<double>(
                                        value: area,
                                        child: Text(label),
                                      );
                                    }).toList(),
                                    onChanged: (value) {
                                      if (value != null) {
                                        setStateDialog(() {
                                          selectedAreaSqm = value;
                                          hasSelectedArea = true;
                                        });
                                      }
                                    },
                                  ),
                                ],
                              ),
                            ),
                            const SizedBox(height: 12),

                            _buildRecommendationCard(
                              label: "RECOMMENDED FERTILIZER",
                              labelColor: const Color(0xFF2E7D32),
                              bgColor: const Color(0xFFE8F5E9),
                              borderColor: const Color(0xFFA5D6A7),
                              iconBgColor: const Color(0xFF2E7D32),
                              icon: Icons.eco,
                              value: fertilizer,
                              onTap: googleSearch.isNotEmpty
                                  ? () => launchGoogleSearch(googleSearch)
                                  : null,
                            ),
                            const SizedBox(height: 12),
                            _buildRecommendationCard(
                              label: "ALTERNATIVE FERTILIZER",
                              labelColor: const Color(0xFFE65100),
                              bgColor: const Color(0xFFFFF3E0),
                              borderColor: const Color(0xFFFFCC80),
                              iconBgColor: const Color(0xFFFB8C00),
                              icon: Icons.shopping_bag,
                              value: alternative,
                              onTap: (alternative != 'N/A' &&
                                      alternative.isNotEmpty)
                                  ? () {
                                      final altSearch =
                                          'https://www.google.com/search?q=${Uri.encodeComponent(alternative + " fertilizer")}&tbm=isch';
                                      launchGoogleSearch(altSearch);
                                    }
                                  : null,
                            ),
                            const SizedBox(height: 12),
                            _buildRecommendationCard(
                              label: "RECOMMENDED AMOUNT",
                              labelColor: const Color(0xFF2E7D32),
                              bgColor: const Color(0xFFE8F5E9),
                              borderColor: const Color(0xFFA5D6A7),
                              iconBgColor: const Color(0xFF2E7D32),
                              icon: Icons.scale,
                              value: displayAmount,
                              showArrow: false,
                            ),
                            const SizedBox(height: 16),
                            Container(
                              padding: const EdgeInsets.all(16),
                              decoration: BoxDecoration(
                                color: const Color(0xFFF5F7FA),
                                borderRadius: BorderRadius.circular(20),
                              ),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  const Text(
                                    "APPLICATION DETAILS",
                                    style: TextStyle(
                                      fontSize: 12,
                                      fontWeight: FontWeight.bold,
                                      color: Color(0xFF555555),
                                      letterSpacing: 0.8,
                                    ),
                                  ),
                                  const SizedBox(height: 14),
                                  _buildAppDetailRow(
                                    icon: Icons.scale,
                                    iconColor: const Color(0xFF2E7D32),
                                    iconBg: const Color(0xFFE8F5E9),
                                    label: "APPLICATION RATE",
                                    labelColor: const Color(0xFF2E7D32),
                                    value: displayRate.isNotEmpty
                                        ? displayRate
                                        : 'N/A',
                                  ),
                                  Divider(
                                      height: 24,
                                      color: Colors.grey.shade300),
                                  _buildAppDetailRow(
                                    icon: Icons.water_drop,
                                    iconColor: const Color(0xFF1565C0),
                                    iconBg: const Color(0xFFE3F2FD),
                                    label: "MODE OF APPLICATION",
                                    labelColor: const Color(0xFF1565C0),
                                    value: modeOfApplication.isNotEmpty
                                        ? modeOfApplication
                                        : 'N/A',
                                  ),
                                  Divider(
                                      height: 24,
                                      color: Colors.grey.shade300),
                                  _buildAppDetailRow(
                                    icon: Icons.calendar_month,
                                    iconColor: const Color(0xFF6A1B9A),
                                    iconBg: const Color(0xFFF3E5F5),
                                    label: "APPLICATION TIMING",
                                    labelColor: const Color(0xFF6A1B9A),
                                    value: applicationTiming.isNotEmpty
                                        ? applicationTiming
                                        : 'N/A',
                                  ),
                                ],
                              ),
                            ),
                            const SizedBox(height: 20),
                          ],
                        ),
                      ),
                    ),

                    // BOTTOM BUTTONS
                    Padding(
                      padding: const EdgeInsets.fromLTRB(20, 0, 20, 20),
                      child: Row(
                        children: [
                          Expanded(
                            child: OutlinedButton.icon(
                              onPressed: () async {
                                if (_currentReading == null ||
                                    _recommendationResult == null) {
                                  return;
                                }
                                try {
                                  final reading = SensorReading(
                                    nitrogen: _currentReading!.nitrogen,
                                    phosphorus: _currentReading!.phosphorus,
                                    potassium: _currentReading!.potassium,
                                    ph: _currentReading!.ph,
                                    timestamp: DateTime.now(),
                                    fertilizerType: fertilizer,
                                    fertilizerImageUrl: imageUrl,
                                    alternativeType: alternative,
                                    recommendedSacks: 0,
                                    amount: displayAmount,
                                    npkAnalysis: '',
                                    googleSearchUrl: googleSearch,
                                    applicationRate: displayRate,
                                    modeOfApplication: modeOfApplication,
                                    applicationTiming: applicationTiming,
                                    plotSize: hasSelectedArea
                                        ? selectedAreaSqm
                                        : null,
                                  );
                                  await DatabaseHelper()
                                      .insertRecommendation(reading);

                                  onHistorySaved?.call();

                                  if (dialogContext.mounted) {
                                    Navigator.pop(dialogContext);
                                  }

                                  if (context.mounted) {
                                    ScaffoldMessenger.of(context)
                                        .showSnackBar(
                                      const SnackBar(
                                        content:
                                            Text('✅ Saved to history!'),
                                        backgroundColor: Colors.green,
                                        duration: Duration(seconds: 2),
                                        behavior: SnackBarBehavior.floating,
                                        margin: EdgeInsets.all(16),
                                      ),
                                    );
                                  }
                                } catch (e) {
                                  debugPrint(
                                      'Error saving to history: $e');
                                }
                              },
                              style: OutlinedButton.styleFrom(
                                foregroundColor: const Color(0xFF2E7D32),
                                side: const BorderSide(
                                    color: Color(0xFF2E7D32), width: 1.5),
                                padding:
                                    const EdgeInsets.symmetric(vertical: 14),
                                shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(30),
                                ),
                              ),
                              icon: const Icon(Icons.bookmark_border,
                                  size: 20),
                              label: const Text(
                                "Save in History",
                                style: TextStyle(
                                    fontSize: 13,
                                    fontWeight: FontWeight.bold),
                              ),
                            ),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: ElevatedButton.icon(
                              onPressed: () => Navigator.pop(dialogContext),
                              style: ElevatedButton.styleFrom(
                                backgroundColor: const Color(0xFF43A047),
                                foregroundColor: Colors.white,
                                padding:
                                    const EdgeInsets.symmetric(vertical: 14),
                                elevation: 4,
                                shadowColor:
                                    Colors.green.withOpacity(0.4),
                                shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(30),
                                ),
                              ),
                              icon: const Icon(Icons.check, size: 20),
                              label: const Text(
                                "Got it",
                                style: TextStyle(
                                    fontSize: 13,
                                    fontWeight: FontWeight.bold),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            );
          },
        );
      },
    );
  }


  // HELPER: Rate conversion (SUPPORTED ANG MULTIPLE FERTILIZERS)
  String _convertRate(String rawRate, double areaSqm) {
    if (rawRate.isEmpty || rawRate == 'N/A') return rawRate;
    if (areaSqm >= 10000) return rawRate; // 1 ha = walang conversion

    final factor = areaSqm / 10000.0;

    // Hahatiin natin base sa comma para mahiwalay ang bawat fertilizer
    // Halimbawa: "Urea: 50-70 kg/ha, Solophos: 40-50 kg/ha"
    List<String> parts = rawRate.split(',');
    List<String> convertedParts = [];

    for (String part in parts) {
      String trimmedPart = part.trim();
      if (trimmedPart.isEmpty) continue;

      // Hanapin ang lahat ng numero sa parteng ito
      final numberPattern = RegExp(r'\d+(?:\.\d+)?');
      final matches = numberPattern.allMatches(trimmedPart).toList();

      if (matches.isEmpty) {
        convertedParts.add(trimmedPart);
        continue;
      }

      String converted = trimmedPart;
      bool useGrams = false;

      // I-replace from last to first para hindi magulo ang index
      for (int i = matches.length - 1; i >= 0; i--) {
        final match = matches[i];
        final originalValue = double.parse(match.group(0)!);
        final convertedValue = originalValue * factor;

        String formattedValue;
        // Logic para maging maganda ang decimals
        if (convertedValue >= 10) {
          formattedValue = convertedValue.toStringAsFixed(0); // Whole number
        } else if (convertedValue >= 1) {
          formattedValue = convertedValue.toStringAsFixed(1); // 1 decimal
        } else if (convertedValue >= 0.01) {
          formattedValue = convertedValue.toStringAsFixed(2); // 2 decimals
        } else {
          final grams = convertedValue * 1000;
          if (grams >= 1) {
            formattedValue = '${grams.toStringAsFixed(0)} g'; // Convert to grams kung masyadong maliit
            useGrams = true;
          } else {
            formattedValue = convertedValue.toStringAsFixed(4);
          }
        }

        converted = converted.replaceRange(match.start, match.end, formattedValue);
      }

      // Linisin ang units
      converted = converted.replaceAll('kg/ha', useGrams ? 'g' : 'kg');
      converted = converted.replaceAll('/ha', '');
      converted = converted.replaceAll('kg', useGrams ? 'g' : 'kg');
      converted = converted.replaceAll('gg', 'g'); // Iwasan ang double 'g'

      convertedParts.add(converted);
    }

    // Pagsamahin ulit lahat ng na-convert
    String finalString = convertedParts.join(', ');
    return '$finalString (for ${areaSqm.toStringAsFixed(0)} sqm)';
  }
  // HELPER: Recommendation card
  Widget _buildRecommendationCard({
    required String label,
    required Color labelColor,
    required Color bgColor,
    required Color borderColor,
    required Color iconBgColor,
    required IconData icon,
    required String value,
    VoidCallback? onTap,
    bool showArrow = true,
  }) {
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: bgColor,
          borderRadius: BorderRadius.circular(20),
          border: Border.all(color: borderColor, width: 1),
        ),
        child: Row(
          children: [
            Container(
              width: 52,
              height: 52,
              decoration: BoxDecoration(
                color: iconBgColor,
                borderRadius: BorderRadius.circular(14),
              ),
              child: Icon(icon, color: Colors.white, size: 26),
            ),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    label,
                    style: TextStyle(
                      fontSize: 10,
                      fontWeight: FontWeight.bold,
                      color: labelColor,
                      letterSpacing: 0.6,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    value,
                    style: const TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.bold,
                      color: Color(0xFF1B5E20),
                      height: 1.3,
                    ),
                  ),
                ],
              ),
            ),
            if (showArrow && onTap != null)
              Icon(Icons.chevron_right, color: labelColor, size: 24),
          ],
        ),
      ),
    );
  }

  // HELPER: App detail row
  Widget _buildAppDetailRow({
    required IconData icon,
    required Color iconColor,
    required Color iconBg,
    required String label,
    required Color labelColor,
    required String value,
  }) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Container(
          width: 44,
          height: 44,
          decoration: BoxDecoration(
            color: iconBg,
            borderRadius: BorderRadius.circular(12),
          ),
          child: Icon(icon, color: iconColor, size: 22),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                label,
                style: TextStyle(
                  fontSize: 10,
                  fontWeight: FontWeight.bold,
                  color: labelColor,
                  letterSpacing: 0.6,
                ),
              ),
              const SizedBox(height: 4),
              Text(
                value,
                style: const TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w500,
                  color: Color(0xFF333333),
                  height: 1.4,
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  // ============================================
  // MOISTURE REMINDER DIALOG
  // ============================================
  void showMoistureReminderDialog() {
    showDialog<void>(
      context: context,
      builder: (dialogContext) {
        return Dialog(
          shape:
              RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
          insetPadding:
              const EdgeInsets.symmetric(horizontal: 24, vertical: 24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: double.infinity,
                padding: const EdgeInsets.fromLTRB(20, 20, 20, 20),
                decoration: const BoxDecoration(
                  color: Color(0xFF1565C0),
                  borderRadius: BorderRadius.only(
                    topLeft: Radius.circular(20),
                    topRight: Radius.circular(20),
                  ),
                ),
                child: Row(
                  children: [
                    Container(
                      width: 44,
                      height: 44,
                      decoration: const BoxDecoration(
                        color: Colors.white,
                        shape: BoxShape.circle,
                      ),
                      child: const Icon(
                        Icons.water_drop,
                        color: Color(0xFF1565C0),
                        size: 24,
                      ),
                    ),
                    const SizedBox(width: 14),
                    const Expanded(
                      child: Text(
                        "Moisture Reminder",
                        style: TextStyle(
                          fontSize: 20,
                          fontWeight: FontWeight.bold,
                          color: Colors.white,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 20, 20, 8),
                child: Column(
                  children: [
                    _buildReminderBox(
                      icon: Icons.water_drop,
                      iconColor: const Color(0xFF1565C0),
                      bgColor: const Color(0xFFE3F2FD),
                      title: "Keep the soil moist,",
                      subtitle: "but not waterlogged.",
                    ),
                    const SizedBox(height: 10),
                    _buildReminderBox(
                      icon: Icons.wb_sunny,
                      iconColor: const Color(0xFF2E7D32),
                      bgColor: const Color(0xFFE8F5E9),
                      title: "Water early morning",
                      subtitle: "or late afternoon.",
                    ),
                    const SizedBox(height: 10),
                    _buildReminderBox(
                      icon: Icons.warning_amber_rounded,
                      iconColor: const Color(0xFFE65100),
                      bgColor: const Color(0xFFFFF3E0),
                      title: "Avoid waterlogging —",
                      subtitle: "it causes root rot.",
                    ),
                  ],
                ),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 12, 20, 20),
                child: Align(
                  alignment: Alignment.centerRight,
                  child: ElevatedButton(
                    onPressed: () => Navigator.of(dialogContext).pop(),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: const Color(0xFF1565C0),
                      foregroundColor: Colors.white,
                      padding: const EdgeInsets.symmetric(
                          horizontal: 32, vertical: 12),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(25),
                      ),
                      elevation: 0,
                    ),
                    child: const Text(
                      "Got it",
                      style: TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ),
                ),
              ),
            ],
          ),
        );
      },
    );
  }

  Widget _buildReminderBox({
    required IconData icon,
    required Color iconColor,
    required Color bgColor,
    required String title,
    required String subtitle,
  }) {
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: bgColor,
        borderRadius: BorderRadius.circular(12),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: 32,
            height: 32,
            decoration: BoxDecoration(
              color: iconColor,
              shape: BoxShape.circle,
            ),
            child: Icon(icon, color: Colors.white, size: 18),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: const TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.bold,
                    color: Colors.black87,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  subtitle,
                  style: const TextStyle(
                    fontSize: 12,
                    color: Colors.black54,
                    height: 1.4,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _sensorSubscription?.cancel();
    if (_bluetoothService.isConnected) _bluetoothService.disconnect();
    super.dispose();
  }
}
