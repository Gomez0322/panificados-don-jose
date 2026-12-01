import 'package:cloud_firestore/cloud_firestore.dart';

typedef Doc = DocumentSnapshot<Map<String, dynamic>>;

Timestamp? aTimestamp(DateTime? fecha) =>
    fecha == null ? null : Timestamp.fromDate(fecha);

DateTime? aFecha(Object? valor) => valor is Timestamp ? valor.toDate() : null;

double aDouble(Object? valor) => valor is num ? valor.toDouble() : 0;

int aInt(Object? valor) => valor is num ? valor.toInt() : 0;

T enumDesdeNombre<T extends Enum>(
  List<T> valores,
  Object? nombre,
  T porDefecto,
) {
  for (final valor in valores) {
    if (valor.name == nombre) return valor;
  }
  return porDefecto;
}

String normalizarEmail(String email) => email.trim().toLowerCase();

int compararTexto(String a, String b) =>
    a.toLowerCase().compareTo(b.toLowerCase());
