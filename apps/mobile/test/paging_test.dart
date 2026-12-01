import 'package:benthyo/core/utils/paging.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('shouldLoadNextPage', () {
    test('asks for the next page at the end of a full page', () {
      expect(
        shouldLoadNextPage(
          loaded: 50,
          pages: 1,
          pageSize: 50,
          extentAfter: 120,
        ),
        isTrue,
      );
    });

    test('waits while the last page is still landing', () {
      expect(
        shouldLoadNextPage(
          loaded: 50,
          pages: 2,
          pageSize: 50,
          extentAfter: 0,
        ),
        isFalse,
      );
    });

    test('stays quiet away from the end', () {
      expect(
        shouldLoadNextPage(
          loaded: 50,
          pages: 1,
          pageSize: 50,
          extentAfter: 800,
        ),
        isFalse,
      );
    });

    test('stops at the page cap', () {
      expect(
        shouldLoadNextPage(
          loaded: 50,
          pages: 40,
          pageSize: 50,
          extentAfter: 0,
          maxPages: 40,
        ),
        isFalse,
      );
    });
  });
}