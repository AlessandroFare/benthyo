/// On-disk copy of the dive-site catalogue: files on mobile and desktop,
/// IndexedDB on the web. The chart paints this copy first and revalidates it
/// against `dive_site_catalog_version()`, so a reload reads locally and only
/// downloads when the catalogue changed.
library;

export 'site_catalog_cache_web.dart'
    if (dart.library.io) 'site_catalog_cache_io.dart';
