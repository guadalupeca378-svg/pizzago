import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pizzago/core/theme/app_theme.dart';
import 'package:pizzago/data/models/app_user.dart';
import 'package:pizzago/data/models/pizza_order.dart';
import 'package:pizzago/data/repositories/order_repository.dart';
import 'package:pizzago/features/cart/cart_controller.dart';
import 'package:pizzago/features/cart/widgets/coupon_field.dart';
import 'package:pizzago/features/orders/order_controller.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Cuenta que ya tiene un pedido, así BIENVENIDA ya no le aplica.
class _ConPedido implements OrderRepository {
  @override
  Future<List<PizzaOrder>> fetchOrders(String userId) async => [
    PizzaOrder(
      id: 'PG-PRIMERO',
      userId: userId,
      items: const [],
      subtotal: 207,
      discount: 0,
      deliveryFee: 39,
      total: 246,
      createdAt: DateTime(2026, 11, 28),
      address: 'Av. Universidad 100',
      phone: '5512345678',
      paymentMethod: PaymentMethod.efectivo,
    ),
  ];

  @override
  Future<PizzaOrder> placeOrder(PizzaOrder order) async => order;
}

void main() {
  testWidgets('el aviso del cupón de primera compra se lee completo', (tester) async {
    SharedPreferences.setMockInitialValues({});
    final cart = CartController(await SharedPreferences.getInstance());
    final orders = OrderController(_ConPedido())..bindUser(const AppUser(uid: 'ana', name: 'Ana', email: 'ana@test.com'));
    await tester.pump();

    await tester.pumpWidget(
      MultiProvider(
        providers: [
          ChangeNotifierProvider.value(value: cart),
          ChangeNotifierProvider.value(value: orders),
        ],
        child: MaterialApp(
          theme: AppTheme.light(),
          home: const Scaffold(
            body: Center(child: SizedBox(width: 520, child: CouponField())),
          ),
        ),
      ),
    );

    await tester.enterText(find.byType(TextField), 'BIENVENIDA');
    await tester.tap(find.text('Aplicar'));
    await tester.pumpAndSettle();

    const aviso = 'Ese cupón es solo para tu primer pedido';
    expect(find.text(aviso), findsOneWidget);
    final texto = tester.renderObject<RenderParagraph>(find.text(aviso));
    expect(texto.didExceedMaxLines, isFalse);
    expect(cart.coupon, isNull);
  });
}
