/// On-disk copy of the dive-site catalogue.
///
/// Mobile and desktop keep a real cache; the web build has no file system, so
/// it reads the catalogue live through the no-op implementation.
library;

export 'site_catalog_cache_web.dart'
    if (dart.library.io) 'site_catalog_cache_io.dart';
