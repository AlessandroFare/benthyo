import 'package:benthyo/features/dive_logs/widgets/dive_profile_chart.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  const profile = [
    DiveProfileSample(timeSec: 0, depthM: 0),
    DiveProfileSample(timeSec: 60, depthM: 30),
    DiveProfileSample(timeSec: 120, depthM: 0),
  ];

  test('places a photo on the curve between two samples', () {
    expect(profileDepthAt(profile, 30), closeTo(15, 0.001));
    expect(profileDepthAt(profile, 90), closeTo(15, 0.001));
  });

  test('holds the first and last depths outside the dive', () {
    expect(profileDepthAt(profile, -10), 0);
    expect(profileDepthAt(profile, 999), 0);
  });

  test('an empty profile reads as zero rather than throwing', () {
    expect(profileDepthAt(const [], 30), 0);
  });
}
