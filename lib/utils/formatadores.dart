import 'package:intl/intl.dart';

class Formatadores {
  static final NumberFormat _moeda =
      NumberFormat.currency(locale: 'pt_BR', symbol: 'R\$');

  static String moeda(double valor) {
    return _moeda.format(valor);
  }

  /// Lê valores como "1.500,00", "1.500", "50,5" ou "50.50".
  /// Retorna null se o texto for inválido ou menor/igual a zero.
  static double? lerValor(String texto) {
    final limpo = texto.trim().replaceAll('R\$', '').replaceAll(' ', '');
    if (limpo.isEmpty) return null;

    String normalizado = limpo;

    if (limpo.contains(',')) {
      // Tem vírgula: os pontos são separadores de milhar (ex: 1.500,00 -> 1500.00)
      normalizado = limpo.replaceAll('.', '').replaceAll(',', '.');
    } else if (limpo.contains('.')) {
      // Só tem ponto: se tiver exatamente 3 dígitos após o último ponto (ex: 1.500),
      // tratamos como milhar; caso contrário, como decimal (ex: 50.50).
      final partes = limpo.split('.');
      if (partes.length > 1 && partes.last.length == 3 && partes.last != '000' ||
          (partes.length == 2 && partes[1].length == 3)) {
        normalizado = limpo.replaceAll('.', '');
      }
    }

    final valor = double.tryParse(normalizado);
    if (valor == null || valor <= 0) return null;
    return valor;
  }

  /// Converte '2026-12-29' em 'Hoje', 'Ontem' ou '29/12'
  static String dataAmigavel(String dataIso) {
    try {
      final data = DateTime.parse(dataIso);
      final agora = DateTime.now();
      final hoje = DateTime(agora.year, agora.month, agora.day);
      final ontem = hoje.subtract(const Duration(days: 1));
      final dataComparacao = DateTime(data.year, data.month, data.day);

      if (dataComparacao == hoje) return 'Hoje';
      if (dataComparacao == ontem) return 'Ontem';
      return DateFormat('dd/MM').format(data);
    } catch (_) {
      return dataIso;
    }
  }
}