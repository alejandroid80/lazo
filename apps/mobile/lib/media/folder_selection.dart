import 'package:shared_preferences/shared_preferences.dart';

class FolderSelectionStore {
  static const _key = 'selectedAlbumIds';
  final SharedPreferences prefs;
  FolderSelectionStore(this.prefs);

  /// Null means "not configured yet" (first run) -> default to DCIM.
  List<String>? load() => prefs.getStringList(_key);

  Future<bool> save(List<String> ids) async {
    final previous = load();
    final next = ids.toSet();
    final changed =
        previous == null ||
        previous.length != next.length ||
        !previous.toSet().containsAll(next);
    if (changed) {
      await prefs.setStringList(_key, next.toList());
    }
    return changed;
  }

  bool isFirstRun() => !prefs.containsKey(_key);
}
