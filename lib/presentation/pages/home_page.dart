import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';

import '../../domain/entities.dart';
import '../cubits/auth/auth_cubit.dart';
import '../cubits/auth/auth_state.dart';
import '../cubits/cart/cart_cubit.dart';
import '../cubits/cart/cart_state.dart';

class HomePage extends StatelessWidget {
  const HomePage({super.key});

  static const _categories = [
    Categoria(id: 'panes', nombre: 'Panes', descripcion: 'Horneados cada día'),
    Categoria(id: 'dulce', nombre: 'Dulce', descripcion: 'Pequeños antojos'),
    Categoria(id: 'salado', nombre: 'Salado', descripcion: 'Para compartir'),
    Categoria(
      id: 'tortas',
      nombre: 'Tortas',
      descripcion: 'Momentos especiales',
    ),
  ];

  // Curated fallback order: no aggregate sales metric is available to Home.
  // Order details are private per customer, so they cannot provide a global
  // popularity ranking here.
  static const _featuredProducts = [
    Producto(
      id: 'pan-masa-madre',
      nombre: 'Pan de masa madre',
      descripcion: 'Corteza crujiente, miga tierna',
      precio: 4.50,
      categoriaId: 'panes',
    ),
    Producto(
      id: 'medialunas',
      nombre: 'Medialunas de manteca',
      descripcion: 'Dulces y recién horneadas',
      precio: 2.80,
      categoriaId: 'dulce',
    ),
    Producto(
      id: 'tarta-frutal',
      nombre: 'Tarta frutal',
      descripcion: 'Crema suave y fruta de estación',
      precio: 7.90,
      categoriaId: 'tortas',
    ),
  ];

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Scaffold(
      backgroundColor: const Color(0xFFF9F5EF),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => context.push('/soporte'),
        tooltip: 'Abrir asistente Stark',
        icon: const Icon(Icons.chat_bubble_outline),
        label: const Text('Stark'),
        backgroundColor: const Color(0xFFB9573F),
        foregroundColor: Colors.white,
      ),
      floatingActionButtonLocation: FloatingActionButtonLocation.endFloat,
      body: SafeArea(
        child: CustomScrollView(
          slivers: [
            SliverToBoxAdapter(child: _constrainContent(_buildHeader(context))),
            SliverToBoxAdapter(child: _constrainContent(_buildHero(context))),
            SliverToBoxAdapter(
              child: _constrainContent(
                _SectionHeading(
                  title: 'Explorá por categoría',
                  actionLabel: 'Ver todo',
                  onAction: () => context.go('/productos'),
                ),
              ),
            ),
            SliverToBoxAdapter(
              child: _constrainContent(_buildCategories(theme)),
            ),
            SliverToBoxAdapter(
              child: _constrainContent(
                _SectionHeading(
                  title: 'Los productos más pedidos de la casa',
                  actionLabel: 'Ver productos',
                  onAction: () => context.go('/productos'),
                ),
              ),
            ),
            SliverToBoxAdapter(
              child: _constrainContent(_buildFeaturedProducts(theme)),
            ),
            SliverToBoxAdapter(child: _buildFooter(context)),
            const SliverToBoxAdapter(child: SizedBox(height: 96)),
          ],
        ),
      ),
    );
  }

  Widget _constrainContent(Widget child) {
    return Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 1200),
        child: child,
      ),
    );
  }

  Widget _buildHeader(BuildContext context) {
    return BlocBuilder<AuthCubit, AuthState>(
      builder: (context, authState) {
        final isAuthenticated = authState.isAuthenticated;
        final isAdministrator = authState.user?.rol == RolUsuario.administrador;
        final accountControl = isAuthenticated
            ? Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 190),
                    child: Text(
                      'Hola, ${authState.user?.nombre ?? ''}',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        color: Color(0xFF30251F),
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                  IconButton(
                    onPressed: () async {
                      await context.read<AuthCubit>().logout();
                      if (context.mounted) context.go('/login');
                    },
                    tooltip: 'Cerrar sesión',
                    icon: const Icon(Icons.logout),
                  ),
                ],
              )
            : TextButton(
                onPressed: () => context.go('/login'),
                style: TextButton.styleFrom(
                  foregroundColor: const Color(0xFFB9573F),
                  padding: const EdgeInsets.symmetric(horizontal: 10),
                ),
                child: const Text('Iniciar sesión', maxLines: 1),
              );

        return Padding(
          padding: const EdgeInsets.fromLTRB(20, 18, 20, 12),
          child: LayoutBuilder(
            builder: (context, constraints) {
              final isCompact = constraints.maxWidth < 620;
              final actions = <Widget>[
                if (!isCompact)
                  _ordersAction(context, isAuthenticated: isAuthenticated),
                if (isAdministrator)
                  IconButton(
                    onPressed: () => context.go('/admin'),
                    tooltip: 'Panel administrativo',
                    style: IconButton.styleFrom(
                      backgroundColor: const Color(0xFF30251F),
                      foregroundColor: const Color(0xFFE6A15C),
                      fixedSize: const Size(48, 48),
                    ),
                    icon: const Icon(Icons.dashboard_outlined),
                  ),
                IconButton(
                  onPressed: () => context.go('/carrito'),
                  tooltip: 'Abrir carrito',
                  style: IconButton.styleFrom(
                    backgroundColor: Colors.white,
                    foregroundColor: const Color(0xFF30251F),
                    fixedSize: const Size(48, 48),
                  ),
                  icon: BlocBuilder<CartCubit, CartState>(
                    builder: (context, state) => Badge(
                      isLabelVisible: state.itemCount > 0,
                      label: Text('${state.itemCount}'),
                      child: const Icon(Icons.shopping_bag_outlined),
                    ),
                  ),
                ),
              ];
              final brand = Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Container(
                    width: 48,
                    height: 48,
                    decoration: BoxDecoration(
                      color: const Color(0xFFB9573F),
                      borderRadius: BorderRadius.circular(16),
                    ),
                    child: const Icon(
                      Icons.bakery_dining,
                      color: Colors.white,
                      size: 26,
                    ),
                  ),
                  const SizedBox(width: 12),
                  const Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'PANIFICADOS',
                          style: TextStyle(
                            color: Color(0xFFB9573F),
                            fontSize: 11,
                            fontWeight: FontWeight.w800,
                            letterSpacing: 1.8,
                          ),
                        ),
                        Text(
                          'Don José',
                          style: TextStyle(
                            color: Color(0xFF30251F),
                            fontSize: 22,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              );

              if (isCompact) {
                return Column(
                  children: [
                    Row(
                      children: [
                        Expanded(child: brand),
                        ...actions,
                      ],
                    ),
                    Wrap(
                      alignment: WrapAlignment.spaceBetween,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      runSpacing: 4,
                      children: [
                        accountControl,
                        _ordersAction(
                          context,
                          isAuthenticated: isAuthenticated,
                        ),
                      ],
                    ),
                  ],
                );
              }

              return Row(
                children: [
                  Expanded(child: brand),
                  accountControl,
                  const SizedBox(width: 12),
                  ...actions,
                ],
              );
            },
          ),
        );
      },
    );
  }

  Widget _ordersAction(BuildContext context, {required bool isAuthenticated}) {
    void onPressed() => context.go(
      isAuthenticated
          ? '/mis-pedidos'
          : '/login?redirect=${Uri.encodeComponent('/mis-pedidos')}',
    );
    return TextButton.icon(
      onPressed: onPressed,
      icon: const Icon(Icons.receipt_long_outlined),
      label: const Text('Mis pedidos'),
      style: TextButton.styleFrom(
        foregroundColor: const Color(0xFF30251F),
        backgroundColor: Colors.white,
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 13),
      ),
    );
  }

  Widget _buildHero(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 12, 20, 28),
      child: Container(
        constraints: const BoxConstraints(minHeight: 235),
        padding: const EdgeInsets.all(24),
        decoration: BoxDecoration(
          color: const Color(0xFF30251F),
          borderRadius: BorderRadius.circular(28),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            const Text(
              'Hecho con tiempo,\ncompartido con ganas.',
              style: TextStyle(
                color: Colors.white,
                fontSize: 28,
                height: 1.08,
                fontWeight: FontWeight.w700,
              ),
            ),
            const SizedBox(height: 12),
            const Text(
              'Panificados frescos para que tu día tenga otro aroma.',
              style: TextStyle(color: Color(0xFFE7D9CB), fontSize: 14),
            ),
            const SizedBox(height: 20),
            FilledButton.icon(
              onPressed: () => context.go('/productos'),
              icon: const Icon(Icons.arrow_forward, size: 18),
              label: const Text('Ver productos'),
              style: FilledButton.styleFrom(
                backgroundColor: const Color(0xFFE6A15C),
                foregroundColor: const Color(0xFF30251F),
                padding: const EdgeInsets.symmetric(
                  horizontal: 18,
                  vertical: 13,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildCategories(ThemeData theme) {
    const icons = [
      Icons.bakery_dining,
      Icons.cake_outlined,
      Icons.lunch_dining,
      Icons.celebration_outlined,
    ];

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 20),
      child: LayoutBuilder(
        builder: (context, constraints) {
          if (constraints.maxWidth >= 720) {
            return SizedBox(
              height: 154,
              child: Row(
                children: [
                  for (var index = 0; index < _categories.length; index++) ...[
                    if (index > 0) const SizedBox(width: 12),
                    Expanded(
                      child: _categoryCard(
                        context,
                        theme,
                        _categories[index],
                        icons[index],
                      ),
                    ),
                  ],
                ],
              ),
            );
          }

          return SizedBox(
            height: 154,
            child: ListView.separated(
              padding: EdgeInsets.zero,
              scrollDirection: Axis.horizontal,
              itemCount: _categories.length,
              separatorBuilder: (context, index) => const SizedBox(width: 12),
              itemBuilder: (context, index) => SizedBox(
                width: 158,
                child: _categoryCard(
                  context,
                  theme,
                  _categories[index],
                  icons[index],
                ),
              ),
            ),
          );
        },
      ),
    );
  }

  Widget _categoryCard(
    BuildContext context,
    ThemeData theme,
    Categoria category,
    IconData icon,
  ) {
    return Material(
      color: Colors.white,
      borderRadius: BorderRadius.circular(18),
      child: InkWell(
        onTap: () => context.go(
          '/productos?categoria=${Uri.encodeComponent(category.id)}',
        ),
        borderRadius: BorderRadius.circular(18),
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Icon(icon, color: const Color(0xFFB9573F), size: 28),
              const Spacer(),
              Text(
                category.nombre,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: theme.textTheme.titleSmall?.copyWith(
                  color: const Color(0xFF30251F),
                  fontWeight: FontWeight.w700,
                ),
              ),
              const SizedBox(height: 3),
              Text(
                category.descripcion ?? '',
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: theme.textTheme.bodySmall?.copyWith(
                  color: const Color(0xFF87766A),
                  fontSize: 11,
                  height: 1.25,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildFeaturedProducts(ThemeData theme) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 0, 20, 34),
      child: LayoutBuilder(
        builder: (context, constraints) {
          if (constraints.maxWidth >= 720) {
            return SizedBox(
              height: 312,
              child: Row(
                children: [
                  for (
                    var index = 0;
                    index < _featuredProducts.length;
                    index++
                  ) ...[
                    if (index > 0) const SizedBox(width: 14),
                    Expanded(
                      child: _featuredProductCard(
                        context,
                        theme,
                        _featuredProducts[index],
                        index,
                      ),
                    ),
                  ],
                ],
              ),
            );
          }

          return SizedBox(
            height: 312,
            child: ListView.separated(
              padding: EdgeInsets.zero,
              scrollDirection: Axis.horizontal,
              itemCount: _featuredProducts.length,
              separatorBuilder: (context, index) => const SizedBox(width: 14),
              itemBuilder: (context, index) => SizedBox(
                width: 250,
                child: _featuredProductCard(
                  context,
                  theme,
                  _featuredProducts[index],
                  index,
                ),
              ),
            ),
          );
        },
      ),
    );
  }

  Widget _featuredProductCard(
    BuildContext context,
    ThemeData theme,
    Producto product,
    int index,
  ) {
    const colors = [Color(0xFFE7B47E), Color(0xFFD5A7A0), Color(0xFFB7C4A0)];
    const icons = [Icons.bakery_dining, Icons.breakfast_dining, Icons.cake];

    return Material(
      color: Colors.white,
      borderRadius: BorderRadius.circular(20),
      child: InkWell(
        onTap: () => context.go('/productos/${product.id}'),
        borderRadius: BorderRadius.circular(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Container(
              height: 132,
              width: double.infinity,
              decoration: BoxDecoration(
                color: colors[index],
                borderRadius: const BorderRadius.vertical(
                  top: Radius.circular(20),
                ),
              ),
              child: Center(
                child: Icon(
                  icons[index],
                  size: 70,
                  color: Colors.white.withValues(alpha: 0.86),
                ),
              ),
            ),
            Expanded(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(14, 12, 14, 14),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      product.nombre,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: theme.textTheme.titleSmall?.copyWith(
                        color: const Color(0xFF30251F),
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      product.descripcion ?? '',
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: const Color(0xFF87766A),
                      ),
                    ),
                    const Spacer(),
                    Text(
                      '\$${product.precio.toStringAsFixed(2)}',
                      style: theme.textTheme.titleMedium?.copyWith(
                        color: const Color(0xFFB9573F),
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildFooter(BuildContext context) {
    final isAuthenticated = context.select<AuthCubit, bool>(
      (cubit) => cubit.state.isAuthenticated,
    );
    final isAdministrator = context.select<AuthCubit, bool>(
      (cubit) => cubit.state.user?.rol == RolUsuario.administrador,
    );

    return Container(
      width: double.infinity,
      color: const Color(0xFF30251F),
      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 30),
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 1120),
          child: LayoutBuilder(
            builder: (context, constraints) {
              final sections = [
                _FooterSection(
                  title: 'Contactos',
                  children: [
                    const Text(
                      '¿Tenés dudas sobre una compra?',
                      style: TextStyle(
                        color: Color(0xFFE7D9CB),
                        fontSize: 13,
                        height: 1.4,
                      ),
                    ),
                    const SizedBox(height: 10),
                    _FooterLink(
                      icon: Icons.receipt_long_outlined,
                      label: 'Consultar mis pedidos',
                      onTap: () => context.go(
                        isAuthenticated
                            ? '/mis-pedidos'
                            : '/login?redirect=${Uri.encodeComponent('/mis-pedidos')}',
                      ),
                    ),
                  ],
                ),
                const _FooterSection(
                  title: 'Información',
                  children: [
                    Text(
                      'En Panificados Don José preparamos productos frescos para compartir cada día.',
                      style: TextStyle(
                        color: Color(0xFFE7D9CB),
                        fontSize: 13,
                        height: 1.5,
                      ),
                    ),
                  ],
                ),
                _FooterSection(
                  title: 'Enlaces',
                  children: [
                    _FooterLink(
                      icon: Icons.home_outlined,
                      label: 'Inicio',
                      onTap: () => context.go('/'),
                    ),
                    _FooterLink(
                      icon: Icons.bakery_dining,
                      label: 'Productos',
                      onTap: () => context.go('/productos'),
                    ),
                    _FooterLink(
                      icon: Icons.shopping_bag_outlined,
                      label: 'Mis pedidos',
                      onTap: () => context.go(
                        isAuthenticated
                            ? '/mis-pedidos'
                            : '/login?redirect=${Uri.encodeComponent('/mis-pedidos')}',
                      ),
                    ),
                    if (isAdministrator)
                      _FooterLink(
                        icon: Icons.dashboard_outlined,
                        label: 'Administración',
                        onTap: () => context.go('/admin'),
                      ),
                  ],
                ),
              ];

              if (constraints.maxWidth < 680) {
                return Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    sections[0],
                    const _FooterDivider(),
                    sections[1],
                    const _FooterDivider(),
                    sections[2],
                  ],
                );
              }

              return Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  for (var index = 0; index < sections.length; index++) ...[
                    if (index > 0) const SizedBox(width: 42),
                    Expanded(child: sections[index]),
                  ],
                ],
              );
            },
          ),
        ),
      ),
    );
  }
}

class _FooterSection extends StatelessWidget {
  const _FooterSection({required this.title, required this.children});

  final String title;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          title,
          style: const TextStyle(
            color: Color(0xFFE6A15C),
            fontSize: 15,
            fontWeight: FontWeight.w800,
          ),
        ),
        const SizedBox(height: 12),
        ...children,
      ],
    );
  }
}

class _FooterLink extends StatelessWidget {
  const _FooterLink({
    required this.icon,
    required this.label,
    required this.onTap,
  });

  final IconData icon;
  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(6),
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 4),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(icon, size: 17, color: const Color(0xFFE7D9CB)),
              const SizedBox(width: 8),
              Text(
                label,
                style: const TextStyle(color: Color(0xFFE7D9CB), fontSize: 13),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _FooterDivider extends StatelessWidget {
  const _FooterDivider();

  @override
  Widget build(BuildContext context) => const Padding(
    padding: EdgeInsets.symmetric(vertical: 20),
    child: Divider(color: Color(0x665F5148)),
  );
}

class _SectionHeading extends StatelessWidget {
  const _SectionHeading({
    required this.title,
    required this.actionLabel,
    required this.onAction,
  });

  final String title;
  final String actionLabel;
  final VoidCallback onAction;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 0, 20, 14),
      child: Row(
        children: [
          Expanded(
            child: Text(
              title,
              style: const TextStyle(
                color: Color(0xFF30251F),
                fontSize: 19,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
          TextButton(
            onPressed: onAction,
            child: Text(
              actionLabel,
              style: const TextStyle(
                color: Color(0xFFB9573F),
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
