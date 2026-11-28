import 'package:foto_sync_mobile/media/media_observer.dart';
import 'package:test/test.dart';

void main() {
  test('loads assets in bounded pages and processes them in order', () async {
    final ranges = <(int, int)>[];
    final processed = <int>[];

    await forEachAssetPage<int>(
      count: 450,
      pageSize: 200,
      loadPage: (start, end) async {
        ranges.add((start, end));
        return List.generate(end - start, (index) => start + index);
      },
      onAsset: (asset) async => processed.add(asset),
    );

    expect(ranges, [(0, 200), (200, 400), (400, 450)]);
    expect(processed, List.generate(450, (index) => index));
  });
}
