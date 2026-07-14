import 'package:control_ventas_app/utils/colores.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('iniciales y color son deterministas por nombre', () {
    expect(iniciales('Juan Pérez'), 'JP');
    expect(iniciales('Ana'), 'AN');
    expect(iniciales(''), '?');
    expect(colorPorNombre('Juan'), colorPorNombre('Juan'));
  });
}
