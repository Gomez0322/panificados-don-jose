import 'package:go_router/go_router.dart';

import '../../presentation/pages/cart_page.dart';
import '../../presentation/pages/home_page.dart';
import '../../presentation/pages/products_page.dart';
import '../../presentation/pages/product_detail_page.dart';
import '../../presentation/pages/login_page.dart';
import '../../presentation/pages/register_page.dart';
import '../../presentation/pages/password_reset_page.dart';
import '../../presentation/pages/order_confirmation_page.dart';
import '../../presentation/pages/checkout_result_page.dart';
import '../../presentation/pages/payment_page.dart';
import '../../presentation/pages/order_completed_page.dart';
import '../../presentation/pages/my_orders_page.dart';
import '../../presentation/pages/delivery_tracking_page.dart';
import '../../presentation/pages/admin_dashboard_page.dart';
import '../../presentation/pages/admin_products_page.dart';
import '../../presentation/pages/admin_categories_page.dart';
import '../../presentation/pages/admin_orders_page.dart';
import '../../presentation/pages/admin_clients_page.dart';
import '../../presentation/pages/admin_stock_page.dart';
import '../../presentation/pages/support_chat_page.dart';
import '../../app/di/service_locator.dart';
import '../../presentation/services/auth_service.dart';

final appRouter = GoRouter(
  initialLocation: '/',
  redirect: (context, state) {
    if (state.matchedLocation.startsWith('/admin') &&
        !getIt<AuthService>().isAdministrator) {
      return '/login?redirect=${Uri.encodeComponent(state.matchedLocation)}';
    }
    return null;
  },
  routes: [
    GoRoute(path: '/', builder: (context, state) => const HomePage()),
    GoRoute(
      path: '/soporte',
      builder: (context, state) => const SupportChatPage(),
    ),
    GoRoute(
      path: '/login',
      builder: (context, state) =>
          LoginPage(redirect: state.uri.queryParameters['redirect']),
    ),
    GoRoute(
      path: '/registro',
      builder: (context, state) => RegisterPage(
        redirect: state.uri.queryParameters['redirect'],
        migrating: state.uri.queryParameters['modo'] == 'migrar',
      ),
    ),
    GoRoute(
      path: '/recuperar-contrasena',
      builder: (context, state) => const PasswordResetPage(),
    ),
    GoRoute(
      path: '/productos',
      builder: (context, state) => ProductsPage(
        initialCategoryId: state.uri.queryParameters['categoria'],
      ),
    ),
    GoRoute(
      path: '/productos/:id',
      builder: (context, state) =>
          ProductDetailPage(productId: state.pathParameters['id']!),
    ),
    GoRoute(path: '/carrito', builder: (context, state) => const CartPage()),
    GoRoute(
      path: '/confirmar-pedido',
      builder: (context, state) => const OrderConfirmationPage(),
    ),
    GoRoute(
      path: '/pago',
      builder: (context, state) =>
          PaymentPage(orderId: state.uri.queryParameters['pedidoId'] ?? ''),
    ),
    // Retorno desde Mercado Pago. go_router ignora el host de un esquema propio
    // (donjose://checkout/result llega como `/result`); `/checkout/result`
    // cubre además los App Links https.
    for (final path in const ['/result', '/checkout/result'])
      GoRoute(
        path: path,
        builder: (context, state) => CheckoutResultPage(
          orderId: state.uri.queryParameters['orderId'] ?? '',
          result: state.uri.queryParameters['result'] ?? '',
        ),
      ),
    GoRoute(
      path: '/pedido-realizado',
      builder: (context, state) => OrderCompletedPage(
        orderId: state.uri.queryParameters['pedidoId'] ?? '',
      ),
    ),
    GoRoute(
      path: '/mis-pedidos',
      builder: (context, state) => const MyOrdersPage(),
    ),
    GoRoute(
      path: '/mis-pedidos/:id/seguimiento',
      builder: (context, state) =>
          DeliveryTrackingPage(orderId: state.pathParameters['id']!),
    ),
    GoRoute(
      path: '/admin',
      builder: (context, state) => const AdminDashboardPage(),
    ),
    GoRoute(
      path: '/admin/productos',
      builder: (context, state) => const AdminProductsPage(),
    ),
    GoRoute(
      path: '/admin/categorias',
      builder: (context, state) => const AdminCategoriesPage(),
    ),
    GoRoute(
      path: '/admin/pedidos',
      builder: (context, state) => const AdminOrdersPage(),
    ),
    GoRoute(
      path: '/admin/clientes',
      builder: (context, state) => const AdminClientsPage(),
    ),
    GoRoute(
      path: '/admin/stock',
      builder: (context, state) => const AdminStockPage(),
    ),
  ],
);
