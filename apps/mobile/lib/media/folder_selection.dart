import 'package:shared_preferences/shared_preferences.dart';

class FolderSelectionStore {
  static const _key = 'selectedAlbumIds';
  final SharedPreferences prefs;
  FolderSelectionStore(this.prefs);

  /// Null means "not configured yet" (first run) -> default to DCIM.
  List<String>? load() => prefs.getStringList(_key);

  Future<void> save(List<String> ids) async {
    await prefs.setStringList(_key, ids);
  }

  bool isFirstRun() => !prefs.containsKey(_key);
}
