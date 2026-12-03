import 'package:material_ui/material_ui.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:video_player/video_player.dart';

/// True when [url] points at a video file rather than a photo. Used to decide
/// between an image tile and a play badge in the media grids.
bool isVideoUrl(String url) => RegExp(
      r'\.(mp4|m4v|mov|webm|ogv)(\?|$)',
      caseSensitive: false,
    ).hasMatch(url);

/// Full-screen video playback for a dive video, with the standard controls.
class VideoPlayerScreen extends StatefulWidget {
  const VideoPlayerScreen({super.key, required this.url});

  final String url;

  @override
  State<VideoPlayerScreen> createState() => _VideoPlayerScreenState();
}

class _VideoPlayerScreenState extends State<VideoPlayerScreen> {
  VideoPlayerController? _controller;
  String? _error;

  @override
  void initState() {
    super.initState();
    _open();
  }

  Future<void> _open() async {
    final controller = VideoPlayerController.networkUrl(
      Uri.parse(widget.url),
    );
    _controller = controller;
    try {
      await controller.initialize();
      await controller.play();
      if (mounted) setState(() {});
    } catch (error) {
      // The web player cannot decode every container; say so instead of
      // showing a black rectangle.
      if (mounted) setState(() => _error = '$error');
    }
  }

  @override
  void dispose() {
    _controller?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final controller = _controller;
    return Scaffold(
      backgroundColor: Colors.black,
      appBar: AppBar(
        backgroundColor: Colors.black,
        foregroundColor: Colors.white,
        title: const Text('Video'),
        actions: [
          if (controller != null && controller.value.isInitialized)
            IconButton(
              icon: const Icon(Icons.open_in_new),
              tooltip: 'Open outside the app',
              onPressed: () => launchUrl(
                Uri.parse(widget.url),
                mode: LaunchMode.externalApplication,
              ),
            ),
        ],
      ),
      body: Center(
        child: _error != null
            ? Padding(
                padding: const EdgeInsets.all(24),
                child: Text(
                  'This video could not be played here.\n$_error',
                  textAlign: TextAlign.center,
                  style: const TextStyle(color: Colors.white70),
                ),
              )
            : controller == null || !controller.value.isInitialized
                ? const CircularProgressIndicator()
                : AspectRatio(
                    aspectRatio: controller.value.aspectRatio,
                    child: Stack(
                      alignment: Alignment.center,
                      children: [
                        VideoPlayer(controller),
                        _PlayPause(controller: controller),
                      ],
                    ),
                  ),
      ),
    );
  }
}

class _PlayPause extends StatelessWidget {
  const _PlayPause({required this.controller});

  final VideoPlayerController controller;

  @override
  Widget build(BuildContext context) {
    return IconButton(
      iconSize: 56,
      color: Colors.white,
      icon: Icon(
        controller.value.isPlaying
            ? Icons.pause_circle_filled
            : Icons.play_circle_fill,
      ),
      onPressed: () {
        controller.value.isPlaying ? controller.pause() : controller.play();
      },
    );
  }
}
