class ContaFixa {
  final int? id;
  final String nome;
  final double valor;
  final int diaVencimento;
  final bool pagaNoMes; // Não vai para a tabela fixa; é calculado na hora!

  ContaFixa({
    this.id,
    required this.nome,
    required this.valor,
    required this.diaVencimento,
    this.pagaNoMes = false,
  });

  Map<String, dynamic> toMap() {
    return {
      'id': id,
      'nome': nome,
      'valor': valor,
      'dia_vencimento': diaVencimento,
    };
  }

  factory ContaFixa.fromMap(Map<String, dynamic> map, {bool pagaNoMes = false}) {
    return ContaFixa(
      id: map['id'],
      nome: map['nome'],
      valor: map['valor'],
      diaVencimento: map['dia_vencimento'],
      pagaNoMes: pagaNoMes,
    );
  }
}