import 'package:flutter_test/flutter_test.dart';
import 'package:benthyo/core/widgets/video_player_screen.dart';
import 'package:benthyo/features/uploads/uploads_repository.dart';

void main() {
  group('isVideoUrl', () {
    test('recognises the video containers the app uploads', () {
      expect(isVideoUrl('https://x.r2.dev/a.mp4'), isTrue);
      expect(isVideoUrl('https://x.r2.dev/a.MOV'), isTrue);
      expect(isVideoUrl('https://x.r2.dev/a.webm'), isTrue);
      expect(isVideoUrl('https://x.r2.dev/a.mp4?sig=1'), isTrue);
    });

    test('leaves photos and names containing "mp4" alone', () {
      expect(isVideoUrl('https://x.r2.dev/a.jpg'), isFalse);
      expect(isVideoUrl('https://x.r2.dev/mp4/a.png'), isFalse);
      expect(isVideoUrl('https://x.r2.dev/photo.png?f=.mp4x'), isFalse);
    });
  });

  group('contentTypeForPath', () {
    test('maps the photo and video extensions the pickers produce', () {
      expect(contentTypeForPath('IMG_1.PNG'), 'image/png');
      expect(contentTypeForPath('clip.mov'), 'video/quicktime');
      expect(contentTypeForPath('clip.mp4'), 'video/mp4');
      expect(contentTypeForPath('clip.webm'), 'video/webm');
      expect(contentTypeForPath('no-extension'), 'image/jpeg');
    });
  });
}
