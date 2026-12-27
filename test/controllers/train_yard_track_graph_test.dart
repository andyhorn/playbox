import 'package:flutter_test/flutter_test.dart';
import 'package:playbox/controllers/train_yard_tuning.dart';

void main() {
  group('TrainTrackGraph main line', () {
    test('preserves stadium geometry, speed and hit-radius tuning', () {
      const graph = TrainYardTuning.trackGraph;
      expect(graph.mainLoop.center, const Offset(683, 555));
      expect(graph.mainLoop.rx, 460);
      expect(graph.mainLoop.ry, 235);
      expect(graph.perimeter, closeTo(2376.5485, 0.001));
      expect(TrainYardTuning.baseTrainSpeed, 155);
      expect(TrainYardTuning.paradeSpeedMultiplier, 1.85);
      expect(TrainYardTuning.engineHitRadius, 92);
      expect(TrainYardTuning.carHitRadius, 78);
      expect(TrainYardTuning.sidingHitRadius, 98);
      expect(TrainYardTuning.switchHitRadius, greaterThanOrEqualTo(98));
      expect(TrainYardTuning.firstCarSpacing, 132);
      expect(TrainYardTuning.carSpacing, 114);
    });

    test('main sampling matches the existing loop at a known point', () {
      final sample = TrainYardTuning.trackGraph.sampleMain(120);
      expect(sample.position, const Offset(578, 320));
      expect(sample.tangent, const Offset(1, 0));
      expect(sample.normal, const Offset(0, -1));
      expect(sample.facingRight, isTrue);
    });
  });

  group('junctions', () {
    test('are in clockwise travel order tunnel, station, barn, bush', () {
      final distances = TrainSiding.values
          .map((s) => TrainYardTuning.trackGraph.junctionDistance(s))
          .toList();
      // Cyclic order starting from tunnel: each next junction is ahead of
      // the previous one (wrapping past the perimeter once).
      final ahead = <double>[];
      for (var i = 0; i < distances.length; i++) {
        final current = distances[i];
        final next = distances[(i + 1) % distances.length];
        ahead.add((next - current) % TrainYardTuning.trackGraph.perimeter);
      }
      expect(
        ahead.every((d) => d > 0 && d < TrainYardTuning.trackGraph.perimeter),
        isTrue,
      );
      expect(
        distances[0],
        greaterThan(distances[1]),
      ); // tunnel is last in raw arc order
      expect(TrainSiding.values, [
        TrainSiding.tunnel,
        TrainSiding.station,
        TrainSiding.barn,
        TrainSiding.bush,
      ]);
    });

    test('junction positions lie on the main loop at their arc distances', () {
      // Independently computed from the stadium geometry (bend angle -> point).
      const expected = {
        TrainSiding.tunnel: Offset(291.8299, 388.8299),
        TrainSiding.station: Offset(1074.1701, 388.8299),
        TrainSiding.barn: Offset(1074.1701, 721.1701),
        TrainSiding.bush: Offset(291.8299, 721.1701),
      };
      for (final entry in expected.entries) {
        final graph = TrainYardTuning.trackGraph;
        final junction = graph.junctionPosition(entry.key);
        expect(
          junction.dx,
          closeTo(entry.value.dx, 0.01),
          reason: '${entry.key} dx',
        );
        expect(
          junction.dy,
          closeTo(entry.value.dy, 0.01),
          reason: '${entry.key} dy',
        );
        // Continuity: spur start (offset 0) is exactly the main-line sample.
        final atJunction = graph.sampleMain(graph.junctionDistance(entry.key));
        expect(
          atJunction.position,
          closeToOffset(junction),
          reason: '${entry.key} continuity',
        );
        final spurStart = graph.sampleSpur(entry.key, 0);
        expect(
          spurStart.position,
          closeToOffset(junction),
          reason: '${entry.key} spur start',
        );
      }
    });
  });

  group('spurs', () {
    test('end at the existing prop positions and spur outward', () {
      const expectedStops = {
        TrainSiding.tunnel: Offset(255, 290),
        TrainSiding.station: Offset(1100, 285),
        TrainSiding.barn: Offset(1110, 815),
        TrainSiding.bush: Offset(255, 820),
      };
      final graph = TrainYardTuning.trackGraph;
      for (final entry in expectedStops.entries) {
        final stop = graph.sampleSpur(entry.key, graph.spurLength(entry.key));
        expect(
          stop.position,
          closeToOffset(entry.value),
          reason: '${entry.key} stop',
        );
        expect(graph.spurStopPosition(entry.key), entry.value);
        final junction = graph.junctionPosition(entry.key);
        // Top spurs go north (up), bottom spurs go south (down).
        if (entry.value.dy < 555) {
          expect(
            stop.position.dy,
            lessThan(junction.dy),
            reason: '${entry.key} north',
          );
        } else {
          expect(
            stop.position.dy,
            greaterThan(junction.dy),
            reason: '${entry.key} south',
          );
        }
      }
    });

    test('spur sampling is exact arc-length with unit tangent/normal', () {
      final graph = TrainYardTuning.trackGraph;
      for (final siding in TrainSiding.values) {
        final spur = graph.spur(siding);
        expect(spur.length, greaterThan(0));
        expect(spur.tangent.distance, closeTo(1.0, 1e-9));
        expect(spur.normal.distance, closeTo(1.0, 1e-9));
        // Normal is perpendicular to tangent.
        expect(
          spur.tangent.dx * spur.normal.dx + spur.tangent.dy * spur.normal.dy,
          closeTo(0, 1e-9),
        );
        // Midpoint is halfway in arc length along the straight spur.
        final mid = graph.sampleSpur(siding, spur.length / 2);
        expect(
          mid.position,
          closeToOffset(
            Offset(
              (spur.junctionPosition.dx + spur.stopPosition.dx) / 2,
              (spur.junctionPosition.dy + spur.stopPosition.dy) / 2,
            ),
          ),
        );
        expect(mid.tangent, spur.tangent);
        expect(mid.normal, spur.normal);
        expect(mid.facingRight, spur.tangent.dx >= 0);
        expect(
          mid.tiltAngle,
          closeTo(
            (mid.facingRight ? 1.0 : -1.0) * spur.tangent.dy * 0.22,
            1e-9,
          ),
        );
        // Unit speed: 10 units along the spur moves exactly 10 units.
        final a = graph.sampleSpur(siding, 20);
        final b = graph.sampleSpur(siding, 30);
        expect((b.position - a.position).distance, closeTo(10, 1e-6));
      }
    });

    test('spur samples clamp at the stop rather than overshooting', () {
      final graph = TrainYardTuning.trackGraph;
      final atStop = graph.sampleSpur(TrainSiding.tunnel, 10000);
      expect(atStop.position, closeToOffset(const Offset(255, 290)));
    });
  });

  group('car trailing across a junction', () {
    test(
      'car behind an engine on a spur is on the main line past the junction',
      () {
        const graph = TrainYardTuning.trackGraph;
        // Engine 50 units into the tunnel spur; first car trails 132 behind,
        // i.e. 82 units behind the junction on the main line.
        final engine = TrainTrackLocation.spur(TrainSiding.tunnel, 50);
        final car = graph.locationBehind(
          engine,
          TrainYardTuning.firstCarSpacing,
        );
        expect(
          car,
          TrainTrackLocation.main(
            graph.junctionDistance(TrainSiding.tunnel) - 82,
          ),
        );
        final carSample = graph.sampleAtLocation(car);
        final mainSample = graph.sampleMain(
          graph.junctionDistance(TrainSiding.tunnel) - 82,
        );
        expect(carSample.position, mainSample.position);
        expect(carSample.tangent, mainSample.tangent);
      },
    );

    test(
      'car behind an engine on a spur stays on the spur when close enough',
      () {
        const graph = TrainYardTuning.trackGraph;
        final engine = TrainTrackLocation.spur(TrainSiding.barn, 80);
        final car = graph.locationBehind(engine, 30);
        expect(car, TrainTrackLocation.spur(TrainSiding.barn, 50));
        expect(
          graph.sampleAtLocation(car).position,
          graph.sampleSpur(TrainSiding.barn, 50).position,
        );
      },
    );

    test('car behind an engine on the main line stays on the main line', () {
      const graph = TrainYardTuning.trackGraph;
      final engine = TrainTrackLocation.main(500);
      final car = graph.locationBehind(engine, TrainYardTuning.firstCarSpacing);
      expect(car, TrainTrackLocation.main(368));
      expect(
        graph.sampleBehind(engine, TrainYardTuning.firstCarSpacing).position,
        graph.sampleMain(368).position,
      );
    });

    test('car trailing wraps around the main-line seam', () {
      const graph = TrainYardTuning.trackGraph;
      final car = graph.locationBehind(TrainTrackLocation.main(40), 132);
      expect(car, TrainTrackLocation.main(graph.perimeter - 92));
    });

    test('exiting car trails at a higher spur offset toward the stop', () {
      const graph = TrainYardTuning.trackGraph;
      final engine = TrainTrackLocation.spur(TrainSiding.barn, 50);
      final car = graph.locationBehind(engine, 30, exiting: true);
      expect(car, TrainTrackLocation.spur(TrainSiding.barn, 80));
      expect(
        graph.sampleAtLocation(car).position,
        graph.sampleSpur(TrainSiding.barn, 80).position,
      );
    });

    test(
      'exiting car past the stop trails onto the main line behind the junction',
      () {
        const graph = TrainYardTuning.trackGraph;
        final length = graph.spurLength(TrainSiding.tunnel);
        final engine = TrainTrackLocation.spur(TrainSiding.tunnel, 90);
        final car = graph.locationBehind(engine, 30, exiting: true);
        expect(
          car,
          TrainTrackLocation.main(
            graph.junctionDistance(TrainSiding.tunnel) - (120 - length),
          ),
        );
      },
    );

    test(
      'exiting car on the main line re-enters the spur behind the junction',
      () {
        const graph = TrainYardTuning.trackGraph;
        final junction = graph.junctionDistance(TrainSiding.barn);
        final engine = TrainTrackLocation.main(junction + 10);
        final car = graph.locationBehind(engine, 40, exiting: true);
        expect(car, TrainTrackLocation.spur(TrainSiding.barn, 30));
      },
    );

    test('second car trails a further carSpacing behind the first', () {
      const graph = TrainYardTuning.trackGraph;
      final engine = TrainTrackLocation.spur(TrainSiding.station, 60);
      final first = graph.locationBehind(
        engine,
        TrainYardTuning.firstCarSpacing,
      );
      final second = graph.locationBehind(
        engine,
        TrainYardTuning.firstCarSpacing + TrainYardTuning.carSpacing,
      );
      // First car: 72 behind junction on main; second: 186 behind junction.
      expect(
        first,
        TrainTrackLocation.main(
          graph.junctionDistance(TrainSiding.station) - 72,
        ),
      );
      expect(
        second,
        TrainTrackLocation.main(
          graph.junctionDistance(TrainSiding.station) - 186,
        ),
      );
    });
  });
}

Matcher closeToOffset(Offset expected) => predicate<Offset>(
  (actual) => (actual - expected).distance < 1e-5,
  'Offset within 1e-5 of $expected',
);
