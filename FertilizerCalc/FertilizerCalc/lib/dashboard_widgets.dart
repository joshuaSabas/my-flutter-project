import 'package:flutter/material.dart';
import 'dashboard_logic.dart';
import 'dashboard_helpers.dart';
import 'about_us_screen.dart';

class DashboardWidgets {
  // ============================================
  // BUILD DASHBOARD BODY
  // ============================================
  static Widget buildDashboardBody({
    required BuildContext context,
    required DashboardLogic logic,
    required Animation<double> bounceAnimation,
    required Function(int) onDrawerTap,
  }) {
    return Container(
      color: const Color(0xFFF5F7FA),
      child: SafeArea(
        child: Stack(
          children: [
            SingleChildScrollView(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  buildHeader(context, logic),
                  const SizedBox(height: 16),
                  buildCropSelection(logic),
                  const SizedBox(height: 16),
                  buildSoilSensorConnection(context, logic),
                  const SizedBox(height: 16),
                  buildLiveSoilParameters(context, logic),
                  const SizedBox(height: 16),
                  buildEnvironmentCards(logic),
                  const SizedBox(height: 16),
                  buildRecommendationCard(context, logic),
                  const SizedBox(height: 100),
                ],
              ),
            ),
            buildBluetoothIndicator(logic),
            buildMoistureReminderIcon(context, logic, bounceAnimation),
          ],
        ),
      ),
    );
  }

  // ============================================
  // HEADER
  // ============================================
  static Widget buildHeader(BuildContext context, DashboardLogic logic) {
    return Stack(
      children: [
        Image.asset(
          "images/background.png",
          width: double.infinity,
          height: 160,
          fit: BoxFit.cover,
          errorBuilder: (context, error, stackTrace) {
            return Container(
              height: 160,
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  colors: [Colors.green.shade300, Colors.green.shade700],
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                ),
              ),
            );
          },
        ),
        Container(
          height: 160,
          decoration: BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: [
                Colors.black.withOpacity(0.2),
                Colors.black.withOpacity(0.5),
              ],
            ),
          ),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(20, 20, 20, 20),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Builder(
                builder: (context) {
                  return IconButton(
                    icon: const Icon(Icons.menu, color: Colors.white, size: 28),
                    onPressed: () => Scaffold.of(context).openDrawer(),
                    padding: EdgeInsets.zero,
                    constraints: const BoxConstraints(),
                  );
                },
              ),
              const SizedBox(height: 10),
              Image.asset(
                "images/text.png",
                height: 45,
                errorBuilder: (context, error, stackTrace) {
                  return const Text("FertilizerCalc", style: TextStyle(fontSize: 30, fontWeight: FontWeight.bold, color: Colors.white));
                },
              ),
            ],
          ),
        ),
      ],
    );
  }

  // ============================================
  // 1. CROP SELECTION
  // ============================================
  static Widget buildCropSelection(DashboardLogic logic) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: const [
              Icon(Icons.spa, color: Color(0xFF2E7D32), size: 22),
              SizedBox(width: 8),
              Text("Crop Selection", style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold, color: Color(0xFF1B5E20))),
            ],
          ),
          const SizedBox(height: 12),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              _buildCropCard("Pechay", "images/pechay.png", logic),
              _buildCropCard("Mustard", "images/mustard.png", logic),
              _buildCropCard("Kangkong", "images/kangkong.png", logic),
              _buildCropCard("Lettuce", "images/lettuce.png", logic),
            ],
          ),
        ],
      ),
    );
  }

  static Widget _buildCropCard(String name, String image, DashboardLogic logic) {
    bool isSelected = logic.selectedCrop == name;
    return GestureDetector(
      onTap: () => logic.setSelectedCrop(name),
      child: Container(
        width: 78,
        padding: const EdgeInsets.symmetric(vertical: 10),
        decoration: BoxDecoration(
          color: isSelected ? const Color(0xFFE8F5E9) : Colors.white,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: isSelected ? const Color(0xFF2E7D32) : Colors.grey.shade300, width: isSelected ? 2 : 1),
          boxShadow: [if (isSelected) BoxShadow(color: Colors.green.withOpacity(0.2), blurRadius: 6, offset: const Offset(0, 3))],
        ),
        child: Column(
          children: [
            Stack(
              alignment: Alignment.topRight,
              children: [
                Image.asset(image, height: 40, errorBuilder: (_, __, ___) => const Icon(Icons.eco, size: 40, color: Colors.green)),
                if (isSelected)
                  Container(
                    margin: const EdgeInsets.only(right: 4),
                    decoration: const BoxDecoration(color: Color(0xFF2E7D32), shape: BoxShape.circle),
                    child: const Icon(Icons.check, color: Colors.white, size: 14),
                  ),
              ],
            ),
            const SizedBox(height: 8),
            Text(name, style: TextStyle(fontSize: 10, fontWeight: isSelected ? FontWeight.bold : FontWeight.normal, color: isSelected ? const Color(0xFF1B5E20) : Colors.black87)),
          ],
        ),
      ),
    );
  }

  // ============================================
  // 2. SOIL SENSOR CONNECTION
  // ============================================
  static Widget buildSoilSensorConnection(BuildContext context, DashboardLogic logic) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16),
      child: Container(
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(16), border: Border.all(color: Colors.grey.shade200)),
        child: Row(
          children: [
            Container(
              width: 50, height: 50,
              decoration: const BoxDecoration(color: Color(0xFFE8F5E9), shape: BoxShape.circle),
              child: Center(child: Image.asset("images/sensor_device.png", width: 30, errorBuilder: (_, __, ___) => const Icon(Icons.sensors, color: Colors.green))),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text("Soil Sensor Connection", style: TextStyle(fontSize: 14, fontWeight: FontWeight.bold)),
                  Text(logic.isConnected ? "Connected to your soil sensor" : "Not connected", style: TextStyle(fontSize: 11, color: logic.isConnected ? Colors.green : Colors.grey)),
                ],
              ),
            ),
            ElevatedButton(
              onPressed: logic.isConnected ? logic.disconnect : logic.connectToDevice,
              style: ElevatedButton.styleFrom(
                backgroundColor: logic.isConnected ? Colors.red.shade50 : const Color(0xFF2E7D32),
                foregroundColor: logic.isConnected ? Colors.red : Colors.white,
                elevation: 0,
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
              ),
              child: Text(logic.isConnected ? "Disconnect" : "Connect", style: const TextStyle(fontSize: 12)),
            ),
          ],
        ),
      ),
    );
  }

  // ============================================
  // 3. LIVE SOIL PARAMETERS (With Clickable Dialog)
  // ============================================
  static Widget buildLiveSoilParameters(BuildContext context, DashboardLogic logic) {
    // Get status base sa DashboardHelpers
    int nCode = logic.currentReading != null ? DashboardHelpers.getStatusN(int.tryParse(logic.currentReading!.nitrogen) ?? 0) : -1;
    int pCode = logic.currentReading != null ? DashboardHelpers.getStatusP(int.tryParse(logic.currentReading!.phosphorus) ?? 0) : -1;
    int kCode = logic.currentReading != null ? DashboardHelpers.getStatusK(int.tryParse(logic.currentReading!.potassium) ?? 0) : -1;
    int phCode = logic.currentReading != null ? DashboardHelpers.getStatusPh(double.tryParse(logic.currentReading!.ph) ?? 7.0) : -1;

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16),
      child: Container(
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(16), border: Border.all(color: Colors.grey.shade200)),
        child: Column(
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: const [
                Text("Live Soil Parameters", style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
                Icon(Icons.refresh, color: Colors.grey, size: 20),
              ],
            ),
            const SizedBox(height: 16),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                _buildGaugeCard(context, "Nitrogen (N)", logic.currentReading?.nitrogen ?? '--', "mg/kg", nCode, ''),
                _buildGaugeCard(context, "Phosphorus (P)", logic.currentReading?.phosphorus ?? '--', "mg/kg", pCode, ''),
                _buildGaugeCard(context, "Potassium (K)", logic.currentReading?.potassium ?? '--', "mg/kg", kCode, ''),
                _buildGaugeCard(context, "Soil pH", logic.currentReading?.ph ?? '--', "pH", phCode, 'ph'),
              ],
            ),
          ],
        ),
      ),
    );
  }

  static Widget _buildGaugeCard(BuildContext context, String title, String value, String unit, int statusCode, String type) {
    String statusName = statusCode != -1 ? DashboardHelpers.getStatusName(statusCode, type) : 'No Data';
    Color color = statusCode != -1 ? DashboardHelpers.getStatusColor(statusCode, type) : Colors.grey;

    return Expanded(
      child: GestureDetector(
        onTap: () {
          if (statusCode != -1) _showParameterInfoDialog(context, title, value, unit, statusName, color);
        },
        child: Container(
          margin: const EdgeInsets.symmetric(horizontal: 4),
          padding: const EdgeInsets.all(8),
          decoration: BoxDecoration(color: color.withOpacity(0.05), borderRadius: BorderRadius.circular(12)),
          child: Column(
            children: [
              Text(title, textAlign: TextAlign.center, style: TextStyle(fontSize: 10, fontWeight: FontWeight.bold, color: color)),
              const SizedBox(height: 8),
              Text(value, style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
              Text(unit, style: const TextStyle(fontSize: 9, color: Colors.grey)),
              const SizedBox(height: 6),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                decoration: BoxDecoration(color: color.withOpacity(0.15), borderRadius: BorderRadius.circular(4)),
                child: Text(statusName, style: TextStyle(fontSize: 8, fontWeight: FontWeight.bold, color: color)),
              )
            ],
          ),
        ),
      ),
    );
  }

  // ============================================
  // 4. ENVIRONMENT CARDS (Offline Temp & GPS)
  // ============================================
  static Widget buildEnvironmentCards(DashboardLogic logic) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16),
      child: Row(
        children: [
          Expanded(
            child: Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(16), border: Border.all(color: Colors.grey.shade200)),
              child: Column(
                children: [
                  Row(
                    children: const [
                      Icon(Icons.thermostat, color: Colors.teal, size: 20),
                      SizedBox(width: 4),
                      Text("Temperature", style: TextStyle(fontSize: 11, fontWeight: FontWeight.bold)),
                    ],
                  ),
                  const SizedBox(height: 8),
                  Text(logic.temperature, style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
                  const SizedBox(height: 4),
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                    decoration: BoxDecoration(color: Colors.green.shade100, borderRadius: BorderRadius.circular(10)),
                    child: const Text("Optimal", style: TextStyle(fontSize: 9, color: Colors.green, fontWeight: FontWeight.bold)),
                  )
                ],
              ),
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(16), border: Border.all(color: Colors.grey.shade200)),
              child: Column(
                children: [
                  Row(
                    children: const [
                      Icon(Icons.location_on, color: Colors.red, size: 20),
                      SizedBox(width: 4),
                      Text("GPS Location", style: TextStyle(fontSize: 11, fontWeight: FontWeight.bold)),
                    ],
                  ),
                  const SizedBox(height: 8),
                  Text(logic.gpsLocation, style: const TextStyle(fontSize: 12, fontWeight: FontWeight.bold), maxLines: 1, overflow: TextOverflow.ellipsis),
                  const SizedBox(height: 4),
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                    decoration: BoxDecoration(color: Colors.green.shade100, borderRadius: BorderRadius.circular(10)),
                    child: const Text("Good Area", style: TextStyle(fontSize: 9, color: Colors.green, fontWeight: FontWeight.bold)),
                  )
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  // ============================================
  // 5. RECOMMENDATION CARD (With leaf & fertilizer images)
  // ============================================
  static Widget buildRecommendationCard(BuildContext context, DashboardLogic logic) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16),
      child: Container(
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: Colors.grey.shade200),
          boxShadow: [BoxShadow(color: Colors.grey.shade200, blurRadius: 10, offset: const Offset(0, 4))],
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Container(
                  width: 60, height: 60,
                  decoration: const BoxDecoration(color: Color(0xFFE8F5E9), shape: BoxShape.circle),
                  child: Center(child: Image.asset("images/leaf.png", width: 35, errorBuilder: (_, __, ___) => const Icon(Icons.eco, color: Colors.green))),
                ),
                const SizedBox(width: 14),
                const Expanded(
                  child: Text("Fertilizer\nRecommendation", style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold, height: 1.3)),
                ),
                Image.asset("images/fertilizer.png", width: 50, errorBuilder: (_, __, ___) => const Icon(Icons.science, color: Colors.blue)),
              ],
            ),
            const SizedBox(height: 12),
            Text(
              logic.isConnected && logic.currentReading != null
                  ? "Get personalized fertilizer recommendation based on real-time soil data."
                  : "Connect to your soil sensor and get personalized fertilizer recommendation.",
              style: const TextStyle(fontSize: 12, color: Colors.black54),
            ),
            const SizedBox(height: 16),
            SizedBox(
              width: double.infinity,
              child: ElevatedButton(
                onPressed: (logic.isConnected && logic.currentReading != null)
                    ? () async {
                        await logic.getRecommendation();
                        if (logic.recommendationResult != null && context.mounted) {
                          logic.showRecommendationDialog(logic.recommendationResult!); 
                        }
                      }
                    : null,
                style: ElevatedButton.styleFrom(
                  backgroundColor: const Color(0xFF2E7D32),
                  foregroundColor: Colors.white,
                  disabledBackgroundColor: Colors.grey.shade400,
                  padding: const EdgeInsets.symmetric(vertical: 14),
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(25)),
                ),
                child: logic.isLoading 
                  ? const SizedBox(width: 20, height: 20, child: CircularProgressIndicator(color: Colors.white, strokeWidth: 2))
                  : const Text("Get Recommendation", style: TextStyle(fontWeight: FontWeight.bold)),
              ),
            ),
          ],
        ),
      ),
    );
  }

  // ============================================
  // DIALOGS & INDICATORS
  // ============================================
  static void _showParameterInfoDialog(BuildContext context, String title, String value, String unit, String status, Color color) {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        title: Text(title, style: const TextStyle(fontWeight: FontWeight.bold)),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text("$value $unit", style: TextStyle(fontSize: 28, fontWeight: FontWeight.bold, color: color)),
            const SizedBox(height: 8),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
              decoration: BoxDecoration(color: color.withOpacity(0.15), borderRadius: BorderRadius.circular(10)),
              child: Text(status, style: TextStyle(color: color, fontWeight: FontWeight.bold)),
            ),
            const SizedBox(height: 16),
            const Text("Based on the current reading and the selected crop.", textAlign: TextAlign.center, style: TextStyle(fontSize: 12, color: Colors.grey)),
          ],
        ),
        actions: [TextButton(onPressed: () => Navigator.pop(context), child: const Text("OK"))],
      ),
    );
  }

  static Widget buildBluetoothIndicator(DashboardLogic logic) {
    return Positioned(
      top: 16, right: 16,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
        decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(20), boxShadow: [BoxShadow(color: Colors.black.withOpacity(0.1), blurRadius: 8)]),
        child: Row(
          children: [
            Icon(Icons.bluetooth, size: 16, color: logic.isConnected ? Colors.blue : Colors.grey),
            const SizedBox(width: 4),
            Text(logic.isConnected ? "Connected" : "Disconnected", style: TextStyle(fontSize: 11, fontWeight: FontWeight.bold, color: logic.isConnected ? Colors.blue : Colors.grey)),
          ],
        ),
      ),
    );
  }

  static Widget buildMoistureReminderIcon(BuildContext context, DashboardLogic logic, Animation<double> bounceAnimation) {
    return Positioned(
      bottom: 24, right: 20,
      child: GestureDetector(
        onTap: logic.showMoistureReminderDialog,
        child: AnimatedBuilder(
          animation: bounceAnimation,
          builder: (context, child) {
            return Transform.translate(
              offset: Offset(0, -bounceAnimation.value * 12),
              child: Container(
                width: 60, height: 60,
                decoration: BoxDecoration(
                  gradient: const LinearGradient(colors: [Color(0xFF1565C0), Color(0xFF42A5F5)], begin: Alignment.topLeft, end: Alignment.bottomRight),
                  shape: BoxShape.circle,
                  boxShadow: [BoxShadow(color: Colors.blue.shade300.withOpacity(0.5), blurRadius: 20, spreadRadius: 4, offset: const Offset(0, 8))],
                ),
                child: const Icon(Icons.water_drop, color: Colors.white, size: 30),
              ),
            );
          },
        ),
      ),
    );
  }
}
