import 'package:flutter_test/flutter_test.dart';
import 'package:kalix/core/event_bus.dart';

void main() {
  test('s’abonner en boucle n’accumule pas de contrôleurs', () async {
    final bus = EventBus();
    for (var i = 0; i < 200; i++) {
      final sub = bus.on<int>('x').listen((_) {});
      await sub.cancel();
    }
    expect(bus.openChannels, 1);
    final got = <int>[];
    bus.on<int>('x').listen(got.add);
    bus.emit('x', 3);
    await Future<void>.delayed(Duration.zero);
    expect(got, [3]);
    bus.dispose();
  });
}
