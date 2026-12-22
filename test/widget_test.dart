import 'package:flutter_test/flutter_test.dart';
import 'package:hot_pursuit/models.dart';

void main() {
  test('zone shrinks linearly and then stays at its smallest radius', () {
    final z = Zone.fromJson({
      'lat': 52.5, 'lng': 13.4, 'startRadius': 500, 'endRadius': 100, 'startsAt': 1000, 'smallestAt': 2000,
    });
    expect(z.radiusAt(0), 500);
    expect(z.radiusAt(1500), 300);
    expect(z.radiusAt(2000), 100);
    expect(z.radiusAt(9000), 100);
  });

  test('config from a server without the modes uses the defaults', () {
    final c = Config.fromJson({'roleMode': 'random', 'hunters': 1});
    expect(c.fortnite, false);
    expect(c.powerups, false);
    expect(c.zoneLat, null);
    expect([c.zoneEndPercent, c.powerupChance, c.powerupRange], [20, 15, 300]);
  });

  test('distances are readable', () {
    expect(fmtDist(99.6), '100 m');
    expect(fmtDist(1250), '1.25 km');
  });
}
