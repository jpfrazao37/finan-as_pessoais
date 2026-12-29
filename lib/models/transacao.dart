class Transacao {
  final int? id;
  final String titulo;
  final double valor;
  final String tipo; // 'entrada' ou 'saida'
  final String categoria;
  final String formaPagamento; // 'Dinheiro', 'Pix', 'Cartão'
  final String data; // formato 'YYYY-MM-DD'

  Transacao({
    this.id,
    required this.titulo,
    required this.valor,
    required this.tipo,
    required this.categoria,
    required this.formaPagamento,
    required this.data,
  });

  // Converte para salvar no SQLite
  Map<String, dynamic> toMap() {
    return {
      'id': id,
      'titulo': titulo,
      'valor': valor,
      'tipo': tipo,
      'categoria': categoria,
      'forma_pagamento': formaPagamento,
      'data': data,
    };
  }

  // Converte o que veio do SQLite para usar no app
  factory Transacao.fromMap(Map<String, dynamic> map) {
    return Transacao(
      id: map['id'],
      titulo: map['titulo'],
      valor: map['valor'],
      tipo: map['tipo'],
      categoria: map['categoria'],
      formaPagamento: map['forma_pagamento'],
      data: map['data'],
    );
  }
}