import 'package:foto_sync_mobile/media/folder_selection.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:test/test.dart';

void main() {
  test('saving an unchanged selection does not request a rescan', () async {
    SharedPreferences.setMockInitialValues({
      'selectedAlbumIds': ['camera'],
    });
    final prefs = await SharedPreferences.getInstance();
    final store = FolderSelectionStore(prefs);

    expect(await store.save(['camera']), isFalse);
    expect(await store.save(['instagram']), isTrue);
    expect(store.load(), ['instagram']);
  });
}
