import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:pizzago/app/app.dart';
import 'package:pizzago/data/models/delivery_location.dart';
import 'package:pizzago/data/models/pizza.dart';
import 'package:pizzago/data/repositories/auth_repository.dart';
import 'package:pizzago/data/repositories/menu_repository.dart';
import 'package:pizzago/data/repositories/order_repository.dart';
import 'package:pizzago/data/services/location_service.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _Menu implements MenuRepository {
  @override
  Future<MenuData> fetchMenu() async => const MenuData(
    items: [
      Pizza(id: 'horchata', name: 'Agua de horchata', description: 'Bebida', basePrice: 30, category: PizzaCategory.bebidas),
    ],
    extras: [],
  );
}

/// GPS de prueba: responde con un punto o con el error indicado y anota qué
/// ajustes se abrieron.
class _Gps implements LocationService {
  _Gps({this.error});

  LocationException? error;
  final abiertos = <LocationFix>[];
  int pedidos = 0;

  @override
  Future<DeliveryLocation> current() async {
    pedidos++;
    if (error != null) throw error!;
    return const DeliveryLocation(latitude: 18.6456, longitude: -91.8251, accuracy: 12);
  }

  @override
  Future<bool> openSettings(LocationFix fix) async {
    abiertos.add(fix);
    return true;
  }
}

/// Entra con la cuenta demo, agrega una bebida y abre la pantalla de pago.
Future<void> _abrirPago(WidgetTester tester, LocationService gps) async {
  tester.view.physicalSize = const Size(1080, 2400);
  tester.view.devicePixelRatio = 2.75;
  addTearDown(tester.view.reset);
  SharedPreferences.setMockInitialValues({});
  final prefs = await SharedPreferences.getInstance();
  await tester.pumpWidget(
    PizzaGoApp(
      dependencies: AppDependencies(
        prefs: prefs,
        menuRepository: _Menu(),
        authRepository: LocalAuthRepository(prefs, latency: Duration.zero),
        orderRepository: LocalOrderRepository(prefs, latency: Duration.zero),
        location: gps,
        splashDuration: Duration.zero,
      ),
    ),
  );
  await tester.pumpAndSettle();
  await tester.tap(find.text('Usar cuenta de demostración'));
  await tester.tap(find.text('Iniciar sesión'));
  await tester.pumpAndSettle();
  await tester.tap(find.byTooltip('Agregar al carrito').first);
  await tester.pumpAndSettle();
  await tester.tap(find.text('Ver mi pedido'));
  await tester.pumpAndSettle();
  await tester.tap(find.textContaining('Continuar'));
  await tester.pumpAndSettle();
}

void main() {
  setUpAll(() => initializeDateFormatting('es_MX'));

  testWidgets('la ubicación solo se pide al tocar el botón', (tester) async {
    final gps = _Gps();
    await _abrirPago(tester, gps);
    expect(gps.pedidos, 0);

    await tester.tap(find.text('Usar mi ubicación'));
    await tester.pumpAndSettle();

    expect(gps.pedidos, 1);
    expect(find.text('GPS: 18.64560, -91.82510 (±12 m)'), findsOneWidget);
  });

  testWidgets('con el permiso negado se puede escribir la dirección', (tester) async {
    final gps = _Gps(error: const LocationException('Sin permiso de ubicación. Puedes escribir la dirección a mano.'));
    await _abrirPago(tester, gps);

    await tester.tap(find.text('Usar mi ubicación'));
    await tester.pump();

    expect(find.text('Sin permiso de ubicación. Puedes escribir la dirección a mano.'), findsOneWidget);
    expect(find.text('Ajustes'), findsNothing);
    // El campo de dirección sigue disponible y el pedido se puede hacer.
    expect(find.text('Av. Universidad 100, Col. Centro'), findsOneWidget);
  });

  testWidgets('con el permiso bloqueado el aviso abre los ajustes de la app', (tester) async {
    final gps = _Gps(
      error: const LocationException('El permiso de ubicación está bloqueado.', fix: LocationFix.appSettings),
    );
    await _abrirPago(tester, gps);

    await tester.tap(find.text('Usar mi ubicación'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 500)); // entrada del aviso
    await tester.tap(find.text('Ajustes'));
    await tester.pump();

    expect(gps.abiertos, [LocationFix.appSettings]);

    // De vuelta de Ajustes con el permiso dado, el aviso viejo se quita.
    gps.error = null;
    await tester.tap(find.text('Usar mi ubicación'));
    await tester.pumpAndSettle();
    expect(find.text('El permiso de ubicación está bloqueado.'), findsNothing);
    expect(find.text('GPS: 18.64560, -91.82510 (±12 m)'), findsOneWidget);
  });
}
