import 'package:flutter_test/flutter_test.dart';

import 'package:benthyo/core/settings/units.dart';

void main() {
  const metric = Units(UnitSystem.metric);
  const imperial = Units(UnitSystem.imperial);

  test('depth formats in metres and feet', () {
    expect(metric.depth(18), '18 m');
    expect(imperial.depth(18), '59 ft');
    expect(metric.depthRange(5, 30), '5–30 m');
    expect(imperial.depthRange(5, 30), '16–98 ft');
    // 0 is "entry depth unknown", which the ETL writes instead of null.
    expect(metric.depthRange(0, 30), '30 m');
    expect(imperial.depthRange(0, 22), '72 ft');
  });

  test('picker conversions round-trip without drift', () {
    expect(imperial.displayDepth(24), 79);
    expect(imperial.depthFromDisplay(79), closeTo(24.08, 0.01));
    expect(metric.displayPressure(200), 200);
    expect(imperial.displayPressure(200), 2901);
    expect(imperial.pressureFromDisplay(2901), closeTo(200.02, 0.05));
  });

  test('imperial tank sizes use the AL80 convention', () {
    // 11.33 L at 200 bar is sold as an "AL80".
    expect(imperial.volume(11.33), '80 cu ft');
    expect(imperial.tankFromDisplay(80), closeTo(11.33, 0.02));
    expect(metric.volume(12), '12 L');
  });

  test('temperature, SAC and distance convert', () {
    expect(metric.temperature(18), '18 °C');
    expect(imperial.temperature(18), '64 °F');
    expect(metric.sac(15), '15.0 L/min');
    expect(imperial.sac(15), '0.53 cu ft/min');
    expect(metric.distanceKm(12.4), '12.4 km');
    expect(imperial.distanceKm(12.4), '7.7 mi');
    expect(metric.scaleBar(500), '500 m');
    expect(imperial.scaleBar(500), '1640 ft');
  });
}
