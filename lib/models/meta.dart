class Meta {
  final int? id;
  final String nome;
  final double valorObjetivo;
  final double valorAtual;
  final String? prazo;

  Meta({
    this.id,
    required this.nome,
    required this.valorObjetivo,
    this.valorAtual = 0.0,
    this.prazo,
  });

  Map<String, dynamic> toMap() {
    return {
      'id': id,
      'nome': nome,
      'valor_objetivo': valorObjetivo,
      'valor_atual': valorAtual,
      'prazo': prazo,
    };
  }

  factory Meta.fromMap(Map<String, dynamic> map) {
    return Meta(
      id: map['id'],
      nome: map['nome'],
      valorObjetivo: map['valor_objetivo'],
      valorAtual: map['valor_atual'],
      prazo: map['prazo'],
    );
  }
}