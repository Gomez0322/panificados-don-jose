import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';

import '../cubits/auth/auth_cubit.dart';
import '../cubits/auth/auth_state.dart';
import '../services/auth_service.dart';
import 'login_page.dart';

class PasswordResetPage extends StatefulWidget {
  const PasswordResetPage({super.key});

  @override
  State<PasswordResetPage> createState() => _PasswordResetPageState();
}

class _PasswordResetPageState extends State<PasswordResetPage> {
  final _formKey = GlobalKey<FormState>();
  final _emailController = TextEditingController();

  @override
  void dispose() {
    _emailController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return BlocBuilder<AuthCubit, AuthState>(
      builder: (context, state) => AuthScaffold(
        title: 'Recuperar contraseña',
        subtitle: 'Te enviaremos instrucciones para cambiarla.',
        child: Form(
          key: _formKey,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              TextFormField(
                controller: _emailController,
                keyboardType: TextInputType.emailAddress,
                decoration: const InputDecoration(
                  labelText: 'Email',
                  prefixIcon: Icon(Icons.email_outlined),
                ),
                validator: (value) {
                  if (value == null || value.trim().isEmpty) {
                    return 'Ingresá tu email';
                  }
                  if (!esEmailGmailValido(value)) {
                    return 'Usá un email válido terminado en @gmail.com';
                  }
                  return null;
                },
              ),
              if (state.status == AuthStatus.passwordResetSent) ...[
                const SizedBox(height: 16),
                Text(
                  state.errorMessage!,
                  style: const TextStyle(color: Color(0xFF3A8D68)),
                ),
              ],
              if (state.status == AuthStatus.failure) ...[
                const SizedBox(height: 16),
                Text(
                  state.errorMessage!,
                  style: const TextStyle(color: Color(0xFFB84343)),
                ),
              ],
              const SizedBox(height: 22),
              FilledButton(
                onPressed: state.isLoading ? null : _submit,
                style: FilledButton.styleFrom(
                  backgroundColor: const Color(0xFFB9573F),
                  padding: const EdgeInsets.symmetric(vertical: 15),
                ),
                child: Text(
                  state.isLoading ? 'Enviando...' : 'Enviar instrucciones',
                ),
              ),
              TextButton(
                onPressed: () => context.go('/login'),
                child: const Text('Volver al inicio de sesión'),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Future<void> _submit() async {
    if (!_formKey.currentState!.validate()) return;
    await context.read<AuthCubit>().requestPasswordReset(
      email: _emailController.text,
    );
  }
}
