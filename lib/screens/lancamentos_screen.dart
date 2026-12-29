import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import '../database/db_helper.dart';
import '../models/transacao.dart';

class LancamentosScreen extends StatefulWidget {
  const LancamentosScreen({super.key});

  @override
  State<LancamentosScreen> createState() => _LancamentosScreenState();
}

class _LancamentosScreenState extends State<LancamentosScreen> {
  final DbHelper _db = DbHelper();
  final NumberFormat _moeda = NumberFormat.currency(locale: 'pt_BR', symbol: 'R\$');
  List<Transacao> _lista = [];
  bool _carregando = true;

  @override
  void initState() {
    super.initState();
    _carregar();
  }

  Future<void> _carregar() async {
    setState(() => _carregando = true);
    final dados = await _db.listarTransacoes();
    setState(() {
      _lista = dados;
      _carregando = false;
    });
  }

  void _abrirFormulario() {
    final tituloCtrl = TextEditingController();
    final valorCtrl = TextEditingController();
    String tipo = 'entrada';
    String categoria = 'Trabalho';
    String pagamento = 'Dinheiro';

    final categorias = [
      'Trabalho',
      'Casa',
      'Alimentação',
      'Transporte',
      'Contas Fixas',
      'Saúde',
      'Outros',
    ];
    final pagamentos = ['Dinheiro', 'Pix', 'Cartão'];

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      builder: (ctx) {
        return StatefulBuilder(
          builder: (ctx, setModalState) {
            return Padding(
              padding: EdgeInsets.only(
                left: 20,
                right: 20,
                top: 20,
                bottom: MediaQuery.of(ctx).viewInsets.bottom + 20,
              ),
              child: SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    const Text(
                      'Novo Lançamento',
                      style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold),
                    ),
                    const SizedBox(height: 12),
                    SegmentedButton<String>(
                      segments: const [
                        ButtonSegment(value: 'entrada', label: Text('Entrada'), icon: Icon(Icons.arrow_upward)),
                        ButtonSegment(value: 'saida', label: Text('Saída'), icon: Icon(Icons.arrow_downward)),
                      ],
                      selected: {tipo},
                      onSelectionChanged: (val) => setModalState(() => tipo = val.first),
                    ),
                    const SizedBox(height: 12),
                    TextField(
                      controller: tituloCtrl,
                      decoration: const InputDecoration(
                        labelText: 'Descrição (ex: Serviço, Mercado)',
                        border: OutlineInputBorder(),
                      ),
                    ),
                    const SizedBox(height: 12),
                    TextField(
                      controller: valorCtrl,
                      keyboardType: const TextInputType.numberWithOptions(decimal: true),
                      decoration: const InputDecoration(
                        labelText: 'Valor (R\$)',
                        border: OutlineInputBorder(),
                      ),
                    ),
                    const SizedBox(height: 12),
                    DropdownButtonFormField<String>(
                      value: categoria,
                      decoration: const InputDecoration(labelText: 'Categoria', border: OutlineInputBorder()),
                      items: categorias.map((c) => DropdownMenuItem(value: c, child: Text(c))).toList(),
                      onChanged: (v) => setModalState(() => categoria = v!),
                    ),
                    const SizedBox(height: 12),
                    DropdownButtonFormField<String>(
                      value: pagamento,
                      decoration: const InputDecoration(labelText: 'Forma de Pagamento', border: OutlineInputBorder()),
                      items: pagamentos.map((p) => DropdownMenuItem(value: p, child: Text(p))).toList(),
                      onChanged: (v) => setModalState(() => pagamento = v!),
                    ),
                    const SizedBox(height: 16),
                    ElevatedButton(
                      style: ElevatedButton.styleFrom(
                        backgroundColor: Colors.teal,
                        foregroundColor: Colors.white,
                        padding: const EdgeInsets.symmetric(vertical: 14),
                      ),
                      onPressed: () async {
                        final valor = double.tryParse(valorCtrl.text.replaceAll(',', '.')) ?? 0;
                        if (tituloCtrl.text.trim().isEmpty || valor <= 0) return;

                        final hoje = DateFormat('yyyy-MM-dd').format(DateTime.now());
                        await _db.inserirTransacao(Transacao(
                          titulo: tituloCtrl.text.trim(),
                          valor: valor,
                          tipo: tipo,
                          categoria: categoria,
                          formaPagamento: pagamento,
                          data: hoje,
                        ));

                        if (ctx.mounted) Navigator.pop(ctx);
                        _carregar();
                      },
                      child: const Text('Salvar', style: TextStyle(fontSize: 16)),
                    ),
                  ],
                ),
              ),
            );
          },
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Lançamentos')),
      body: _carregando
          ? const Center(child: CircularProgressIndicator())
          : _lista.isEmpty
              ? const Center(child: Text('Nenhum lançamento ainda.\nToque no + para adicionar.', textAlign: TextAlign.center))
              : ListView.builder(
                  padding: const EdgeInsets.all(12),
                  itemCount: _lista.length,
                  itemBuilder: (ctx, i) {
                    final t = _lista[i];
                    final isEntrada = t.tipo == 'entrada';
                    return Card(
                      child: ListTile(
                        leading: CircleAvatar(
                          backgroundColor: isEntrada ? Colors.green.shade100 : Colors.red.shade100,
                          child: Icon(
                            isEntrada ? Icons.arrow_upward : Icons.arrow_downward,
                            color: isEntrada ? Colors.green : Colors.red,
                          ),
                        ),
                        title: Text(t.titulo, style: const TextStyle(fontWeight: FontWeight.bold)),
                        subtitle: Text('${t.categoria} • ${t.formaPagamento} • ${t.data}'),
                        trailing: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Text(
                              '${isEntrada ? '+' : '-'} ${_moeda.format(t.valor)}',
                              style: TextStyle(
                                fontWeight: FontWeight.bold,
                                color: isEntrada ? Colors.green : Colors.red,
                              ),
                            ),
                            IconButton(
                              icon: const Icon(Icons.delete_outline, color: Colors.grey),
                              onPressed: () async {
                                await _db.excluirTransacao(t.id!);
                                _carregar();
                              },
                            ),
                          ],
                        ),
                      ),
                    );
                  },
                ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: _abrirFormulario,
        icon: const Icon(Icons.add),
        label: const Text('Novo'),
      ),
    );
  }
}