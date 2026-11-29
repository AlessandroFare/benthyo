/// Web stand-in for [SiteCatalogCache]: there is no file system, so nothing is
/// cached and every read falls through to the network.
class SiteCatalogCache {
  SiteCatalogCache._();

  static Future<Map<String, dynamic>?> readMapPoints() async => null;

  static Future<void> saveMapPoints(Map<String, dynamic> answer) async {}

  static Future<Map<String, dynamic>?> readSite(String id) async => null;

  static Future<List<Map<String, dynamic>>> readSites(List<String> ids) async =>
      const [];

  static Future<void> saveSites(List<Map<String, dynamic>> rows) async {}

  static Future<Map<String, dynamic>?> readBriefing(String siteId) async =>
      null;

  static Future<void> saveBriefing(
    String siteId,
    Map<String, dynamic> data,
  ) async {}
}
