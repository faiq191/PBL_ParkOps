import 'package:flutter_test/flutter_test.dart';
import 'package:pbl_parkops/features/parking/data/camera_feeds.dart';

void main() {
  test('configures all selectable camera feeds', () {
    expect(cameraFeeds.map((feed) => feed.id), [
      'opentopia-17916',
      'opentopia-17921',
      'insecam-945438',
      'youtube-1vhtYFrjxBw',
      'youtube-_1PfF1v9GJc',
      'youtube-gQUoJ6inXK4',
      'youtube-1bVPiIOim4I',
      'youtube-VnRb8aFDK2M',
      'youtube-ppSuO4c8tQM',
      'youtube-lZrhGLwG0CA',
      'youtube-lczVpbHY-JI',
    ]);
    expect(cameraFeeds.map((feed) => feed.pageUri.host), [
      'www.opentopia.com',
      'www.opentopia.com',
      'www.insecam.org',
      'www.youtube.com',
      'www.youtube.com',
      'www.youtube.com',
      'www.youtube.com',
      'www.youtube.com',
      'www.youtube.com',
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
