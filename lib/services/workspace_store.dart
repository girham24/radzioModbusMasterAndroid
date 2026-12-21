import 'dart:convert';
import 'package:shared_preferences/shared_preferences.dart';

/// Persists named workspaces (connection settings + poll tabs + row metadata) as JSON.
class WorkspaceStore {
  WorkspaceStore._();

  static const String _storageKey = 'modbus_poll_workspaces_v1';

  static Future<List<String>> listNames() async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString(_storageKey);
    if (raw == null || raw.isEmpty) return const [];
    final map = jsonDecode(raw) as Map<String, dynamic>;
    return map.keys.toList()..sort();
  }

  static Future<void> saveWorkspace(String name, Map<String, dynamic> payload) async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString(_storageKey);
    final map = raw == null || raw.isEmpty
        ? <String, dynamic>{}
        : Map<String, dynamic>.from(jsonDecode(raw) as Map);
    map[name.trim()] = payload;
    await prefs.setString(_storageKey, jsonEncode(map));
  }

  static Future<Map<String, dynamic>?> loadWorkspace(String name) async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString(_storageKey);
    if (raw == null || raw.isEmpty) return null;
    final map = jsonDecode(raw) as Map<String, dynamic>;
    final entry = map[name.trim()];
    if (entry is Map<String, dynamic>) return entry;
    if (entry is Map) return Map<String, dynamic>.from(entry);
    return null;
  }

  static Future<void> deleteWorkspace(String name) async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString(_storageKey);
    if (raw == null || raw.isEmpty) return;
    final map = Map<String, dynamic>.from(jsonDecode(raw) as Map);
    map.remove(name.trim());
    await prefs.setString(_storageKey, jsonEncode(map));
  }
}
