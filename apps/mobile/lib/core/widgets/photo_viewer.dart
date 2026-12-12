import 'package:material_ui/material_ui.dart';

import 'app_network_image.dart';
import 'photo_carousel.dart';

/// Full-screen swipeable photo viewer: the shared viewer for the gallery and
/// the departure album.
class PhotoViewer extends StatefulWidget {
  const PhotoViewer({super.key, required this.urls, required this.initialIndex});

  final List<String> urls;
  final int initialIndex;

  @override
  State<PhotoViewer> createState() => _PhotoViewerState();
}

class _PhotoViewerState extends State<PhotoViewer> {
  late int _index = widget.urls.isEmpty
      ? 0
      : widget.initialIndex.clamp(0, widget.urls.length - 1);

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.black,
      appBar: AppBar(
        backgroundColor: Colors.black,
        foregroundColor: Colors.white,
        title: Text('${_index + 1} / ${widget.urls.length}'),
      ),
      // Real multi-photo lists (album/gallery callers): swipe + dots +
      // circular arrows from PhotoCarousel, pinch-zoom kept per page.
      body: PhotoCarousel(
        urls: widget.urls,
        initialIndex: _index,
        semanticLabel: 'Photo',
        onPageChanged: (i) => setState(() => _index = i),
        itemBuilder: (context, i, url) => InteractiveViewer(
          child: Center(
            child: AppNetworkImage(
              url,
              fit: BoxFit.contain,
              webHtmlElementStrategy: WebHtmlElementStrategy.fallback,
            ),
          ),
        ),
      ),
    );
  }
}
