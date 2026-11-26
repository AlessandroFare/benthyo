import 'package:benthyo/features/dive_logs/paper_logbook_providers.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('reads the paper counters off the diver', () {
    final paper = PaperLogbook.fromJson({
      'prior_dive_count': 412,
      'prior_bottom_time_minutes': 12000,
    });

    expect(paper.priorDives, 412);
    expect(paper.priorBottomTimeMinutes, 12000);
    expect(paper.isEmpty, isFalse);
  });

  test('a diver with no paper logbook is empty', () {
    expect(PaperLogbook.fromJson(const {}).isEmpty, isTrue);
    expect(PaperLogbook.empty.isEmpty, isTrue);
  });
}
