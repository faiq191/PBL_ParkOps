import 'package:flutter_test/flutter_test.dart';
import 'package:pbl_parkops/features/parking/data/camera_feeds.dart';

void main() {
  test('configures all selectable camera feeds', () {
    expect(cameraFeeds.map((feed) => feed.id), [
      'opentopia-17916',
      'opentopia-17921',
      'youtube-1vhtYFrjxBw',
      'youtube-_1PfF1v9GJc',
    ]);
    expect(cameraFeeds.map((feed) => feed.pageUri.host), [
      'www.opentopia.com',
      'www.opentopia.com',
      'www.youtube.com',
      'www.youtube.com',
    ]);
  });

  test('every feed has a unique id and a titled page', () {
    final ids = cameraFeeds.map((feed) => feed.id).toList();

    expect(ids.toSet().length, ids.length);
    for (final feed in cameraFeeds) {
      expect(feed.title.trim(), isNotEmpty);
      expect(feed.pageUri.scheme, anyOf('http', 'https'));
    }
  });
}
