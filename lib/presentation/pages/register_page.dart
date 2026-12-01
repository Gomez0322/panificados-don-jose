import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';
import 'package:don_jose/presentation/widgets/bakery_loading_indicator.dart';

import '../cubits/auth/auth_cubit.dart';
import '../cubits/auth/auth_state.dart';
import '../services/auth_service.dart';
import 'login_page.dart';

class RegisterPage extends StatefulWidget {
  const RegisterPage({this.redirect, this.migrating = false, super.key});

  final String? redirect;
  final bool migrating;

  @override
  State<RegisterPage> createState() => _RegisterPageState();
}

class _RegisterPageState extends State<RegisterPage> {
  final _formKey = GlobalKey<FormState>();
  final _nameController = TextEditingController();
  final _emailController = TextEditingController();
  final _passwordController = TextEditingController();
  bool _obscurePassword = true;

  @override
  void dispose() {
    _nameController.dispose();
    _emailController.dispose();
    _passwordController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return BlocConsumer<AuthCubit, AuthState>(
      listener: (context, state) {
        if (state.isAuthenticated) {
          context.go(widget.redirect ?? '/');
        } else if (state.status == AuthStatus.failure ||
            state.status == AuthStatus.emailVerificationRequired) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text(state.errorMessage ?? 'No se pudo crear la cuenta'),
            ),
          );
        }
      },
      builder: (context, authState) => AuthScaffold(
        title: widget.migrating ? 'Migrá tu cuenta' : 'Creá tu cuenta',
        subtitle: widget.migrating
            ? 'Verificá tu correo y elegí una contraseña nueva para conservar tus datos.'
            : 'Guardá tus datos y hacé tu pedido más rápido.',
        child: Form(
          key: _formKey,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (!widget.migrating) ...[
                TextFormField(
                  controller: _nameController,
                  textCapitalization: TextCapitalization.words,
                  decoration: const InputDecoration(
                    labelText: 'Nombre',
                    prefixIcon: Icon(Icons.person_outline),
                  ),
                  validator: (value) => value == null || value.trim().isEmpty
                      ? 'Ingresá tu nombre'
                      : null,
                ),
                const SizedBox(height: 14),
              ],
              TextFormField(
                controller: _emailController,
                keyboardType: TextInputType.emailAddress,
                decoration: const InputDecoration(
                  labelText: 'Email',
                  prefixIcon: Icon(Icons.email_outlined),
                ),
                validator: (value) =>
                    value == null || !esEmailGmailValido(value)
                    ? 'Usá un email válido terminado en @gmail.com'
                    : null,
              ),
              const SizedBox(height: 14),
              TextFormField(
                controller: _passwordController,
                obscureText: _obscurePassword,
                decoration: InputDecoration(
                  labelText: widget.migrating
                      ? 'Nueva contraseña'
                      : 'Contraseña',
                  prefixIcon: const Icon(Icons.lock_outline),
                  suffixIcon: IconButton(
                    onPressed: () =>
                        setState(() => _obscurePassword = !_obscurePassword),
                    tooltip: 'Mostrar contraseña',
                    icon: Icon(
                      _obscurePassword
                          ? Icons.visibility_outlined
                          : Icons.visibility_off_outlined,
                    ),
                  ),
                ),
                validator: (value) => value == null || value.length < 6
                    ? 'Usá al menos 6 caracteres'
                    : null,
              ),
              const SizedBox(height: 24),
              FilledButton(
                onPressed: authState.isLoading ? null : _register,
                style: FilledButton.styleFrom(
                  backgroundColor: const Color(0xFFB9573F),
                  padding: const EdgeInsets.symmetric(vertical: 15),
                ),
                child: authState.isLoading
                    ? const BakeryLoadingIndicator(
                        size: 18,
                        color: Colors.white,
                        label: null,
                        compact: true,
                      )
                    : Text(
                        widget.migrating
                            ? 'Verificar y migrar cuenta'
                            : 'Crear cuenta',
                      ),
              ),
              const SizedBox(height: 14),
              TextButton(
                onPressed: () => context.go(
                  '/login?redirect=${Uri.encodeComponent(widget.redirect ?? '/')}',
                ),
                child: const Text('Ya tengo una cuenta'),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Future<void> _register() async {
    if (!_formKey.currentState!.validate()) return;
    if (widget.migrating) {
      await context.read<AuthCubit>().migrateExistingAccount(
        email: _emailController.text.trim(),
        newPassword: _passwordController.text,
      );
      return;
    }
    await context.read<AuthCubit>().register(
      nombre: _nameController.text.trim(),
      email: _emailController.text.trim(),
      password: _passwordController.text,
    );
  }
}
