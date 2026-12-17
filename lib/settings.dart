// The two server addresses, remembered on the phone.

import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

class ServerSettings {
  ServerSettings({required this.local, required this.cloud});

  static const _localKey = 'backend1';
  static const _cloudKey = 'backend2';
  static const defaultLocal = 'http://192.168.1.10:5000';
  static const defaultCloud = 'http://VM-IP:8000';

  String local;
  String cloud;

  static Future<ServerSettings> load() async {
    final prefs = await SharedPreferences.getInstance();
    return ServerSettings(
      local: prefs.getString(_localKey) ?? defaultLocal,
      cloud: prefs.getString(_cloudKey) ?? defaultCloud,
    );
  }

  Future<void> save() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_localKey, local);
    await prefs.setString(_cloudKey, cloud);
  }
}

/// Dialog to edit both addresses. Returns true when saved.
Future<bool> editServers(BuildContext context, ServerSettings settings) async {
  final local = TextEditingController(text: settings.local);
  final cloud = TextEditingController(text: settings.cloud);
  final saved = await showDialog<bool>(
    context: context,
    builder: (context) => AlertDialog(
      title: const Text('Servers'),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          TextField(
            controller: local,
            keyboardType: TextInputType.url,
            decoration: const InputDecoration(
              labelText: 'Backend 1 - laptop (same Wi-Fi)',
              hintText: 'http://192.168.x.x:5000',
            ),
          ),
          const SizedBox(height: 12),
          TextField(
            controller: cloud,
            keyboardType: TextInputType.url,
            decoration: const InputDecoration(
              labelText: 'Backend 2 - cloud VM',
              hintText: 'http://<vm-ip>:8000',
            ),
          ),
        ],
      ),
      actions: [
        TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('Cancel')),
        FilledButton(onPressed: () => Navigator.pop(context, true), child: const Text('Save')),
      ],
    ),
  );
  if (saved == true) {
    settings.local = local.text.trim();
    settings.cloud = cloud.text.trim();
    await settings.save();
  }
  return saved == true;
}
