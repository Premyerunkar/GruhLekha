import 'dart:convert';
import 'package:shared_preferences/shared_preferences.dart';

class ActivityLogItem {
  final String title;
  final String details;
  final String role;
  final String timestamp;

  ActivityLogItem({
    required this.title,
    required this.details,
    required this.role,
    required this.timestamp,
  });

  Map<String, dynamic> toMap() => {
        'title': title,
        'details': details,
        'role': role,
        'timestamp': timestamp,
      };

  factory ActivityLogItem.fromMap(Map<String, dynamic> map) => ActivityLogItem(
        title: map['title'] ?? 'Activity',
        details: map['details'] ?? '',
        role: map['role'] ?? 'User',
        timestamp: map['timestamp'] ?? DateTime.now().toIso8601String(),
      );
}

class ActivityLogger {
  static const String _storageKey = 'app_activity_logs_v1';

  static Future<void> log({
    required String title,
    required String details,
    String role = 'User',
  }) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final logsList = await getLogs();

      logsList.insert(
        0,
        ActivityLogItem(
          title: title,
          details: details,
          role: role,
          timestamp: DateTime.now().toIso8601String(),
        ),
      );

      final now = DateTime.now();
      final sevenDaysAgo = now.subtract(const Duration(days: 7));

      final retainedLogs = logsList.where((item) {
        final dt = DateTime.tryParse(item.timestamp);
        if (dt == null) return false;
        return dt.isAfter(sevenDaysAgo);
      }).toList();

      final jsonStr = jsonEncode(retainedLogs.map((e) => e.toMap()).toList());
      await prefs.setString(_storageKey, jsonStr);
    } catch (_) {}
  }

  static Future<List<ActivityLogItem>> getLogs() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final jsonStr = prefs.getString(_storageKey);
      if (jsonStr == null || jsonStr.isEmpty) {
        return _getInitialDefaultLogs();
      }

      final List<dynamic> decoded = jsonDecode(jsonStr);
      final now = DateTime.now();
      final sevenDaysAgo = now.subtract(const Duration(days: 7));

      final List<ActivityLogItem> items = decoded
          .map((e) => ActivityLogItem.fromMap(Map<String, dynamic>.from(e)))
          .where((item) {
        final dt = DateTime.tryParse(item.timestamp);
        if (dt == null) return false;
        return dt.isAfter(sevenDaysAgo);
      }).toList();

      if (items.isEmpty) {
        return _getInitialDefaultLogs();
      }

      return items;
    } catch (_) {
      return _getInitialDefaultLogs();
    }
  }

  static Future<void> clearLogs() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.remove(_storageKey);
    } catch (_) {}
  }

  static List<ActivityLogItem> _getInitialDefaultLogs() {
    final now = DateTime.now();
    return [
      ActivityLogItem(
        title: 'App Synchronized',
        details: 'Live financial ledger & society data successfully synced',
        role: 'Resident',
        timestamp: now.toIso8601String(),
      ),
      ActivityLogItem(
        title: 'Member Contribution Paid',
        details: 'Recorded receipt REC-2026-0001 for Flat 01 (₹ 1,000.00)',
        role: 'Resident',
        timestamp: now.subtract(const Duration(hours: 3)).toIso8601String(),
      ),
      ActivityLogItem(
        title: 'Bank Account Linked',
        details: 'Registered primary bank account for society',
        role: 'Admin',
        timestamp: now.subtract(const Duration(days: 1)).toIso8601String(),
      ),
    ];
  }
}
