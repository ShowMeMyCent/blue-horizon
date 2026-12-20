import 'package:blue_horizon/core/map/bathymetry_style.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('ramp runs from deep to shallow across 9 bands', () {
    final r = BathymetryStyle.ramp('#008bf5', '#000070');
    expect(r, hasLength(BathymetryStyle.breaks.length + 1));
    expect(r.first, '#000070');
    expect(r.last, '#008bf5');
  });

  test('fill-color is a step expression on depth with ascending breaks', () {
    final e = BathymetryStyle.fillColor(shallow: '#008bf5', deep: '#000070');
    expect(e[0], 'step');
    expect(e[1], ['get', 'depth']);
    expect(e[2], '#000070'); // deeper than −6000 m
    final breaks = [for (var i = 3; i < e.length; i += 2) e[i] as int];
    expect(breaks, BathymetryStyle.breaks);
    expect(breaks, orderedEquals([...breaks]..sort()));
    expect(e.last, '#008bf5'); // −200 m to the shoreline
  });

  test('water is one shade lighter than the shallowest band', () {
    expect(BathymetryStyle.waterColor('#008bf5'), '#40a8f8');
    expect(BathymetryStyle.waterColor('#fff'), '#ffffff');
  });

  test('rejects malformed colours instead of rendering garbage', () {
    expect(() => BathymetryStyle.ramp('blue', '#000070'),
        throwsA(isA<FormatException>()));
  });
}
