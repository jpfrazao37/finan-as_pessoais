import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import '../database/db_helper.dart';
import '../models/transacao.dart';
import '../utils/formatadores.dart';

class LancamentosScreen extends StatefulWidget {
  const LancamentosScreen({super.key});

  @override
  State<LancamentosScreen> createState() => _LancamentosScreenState();
}

class _LancamentosScreenState extends State<LancamentosScreen> {
  final DbHelper _db = DbHelper();
  List<Transacao> _lista = [];
  bool _carregando = true;
  DateTime _mesSelecionado = DateTime(DateTime.now().year, DateTime.now().month);
  String get _mesAnoFiltro => DateFormat('yyyy-MM').format(_mesSelecionado);

  @override
  void initState() {
    super.initState();
    _carregar();
  }

  Future<void> _carregar() async {
    setState(() => _carregando = true);
    final todos = await _db.listarTransacoes();
    final dados = todos.where((t) => t.data.startsWith(_mesAnoFiltro)).toList();
    setState(() {
      _lista = dados;
      _carregando = false;
    });
  }

  Future<void> _confirmarExclusao(Transacao t) async {
    final confirmar = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Apagar lançamento?'),
        content: Text('Deseja realmente apagar "${t.titulo}" (${Formatadores.moeda(t.valor)})?'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancelar')),
          ElevatedButton(
            style: ElevatedButton.styleFrom(backgroundColor: Colors.red, foregroundColor: Colors.white),
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Apagar'),
          ),
        ],
      ),
    );

    if (confirmar == true) {
      await _db.excluirTransacao(t.id!);
      _carregar();
    }
  }

  void _abrirFormulario({Transacao? existente}) {
    final tituloCtrl = TextEditingController(text: existente?.titulo ?? '');
    final valorCtrl = TextEditingController(
      text: existente != null ? existente.valor.toStringAsFixed(2).replaceAll('.', ',') : '',
    );
    String tipo = existente?.tipo ?? 'saida';
    String categoria = existente?.categoria ?? 'Trabalho';
    String pagamento = existente?.formaPagamento ?? 'Dinheiro';
    DateTime dataSelecionada = existente != null
        ? (DateTime.tryParse(existente.data) ?? DateTime.now())
        : DateTime.now();

    final categorias = [
      'Trabalho',
      'Casa',
      'Alimentação',
      'Transporte',
      'Contas Fixas',
      'Saúde',
      'Outros',
    ];
    if (!categorias.contains(categoria)) categoria = 'Outros';

    final pagamentos = ['Dinheiro', 'Pix', 'Cartão'];
    if (!pagamentos.contains(pagamento)) pagamento = 'Dinheiro';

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
                    Text(
                      existente == null ? 'Novo Lançamento' : 'Editar Lançamento',
                      style: const TextStyle(fontSize: 20, fontWeight: FontWeight.bold),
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
                      decoration: InputDecoration(
                        labelText: tipo == 'entrada' ? 'De onde veio? (ex: Corrida, Corte)' : 'Com o que gastou? (ex: Mercado)',
                        border: const OutlineInputBorder(),
                      ),
                    ),
                    const SizedBox(height: 12),
                    TextField(
                      controller: valorCtrl,
                      keyboardType: const TextInputType.numberWithOptions(decimal: true),
                      decoration: const InputDecoration(
                        labelText: 'Valor (R\$)',
                        hintText: 'Ex: 50,00 ou 1.500,00',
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
                    const SizedBox(height: 12),
                    Row(
                      children: [
                        Text('Data: ${DateFormat('dd/MM/yyyy').format(dataSelecionada)}'),
                        const Spacer(),
                        TextButton(
                          onPressed: () => setModalState(() => dataSelecionada = DateTime.now()),
                          child: const Text('Hoje'),
                        ),
                        TextButton(
                          onPressed: () => setModalState(
                            () => dataSelecionada = DateTime.now().subtract(const Duration(days: 1)),
                          ),
                          child: const Text('Ontem'),
                        ),
                        IconButton(
                          icon: const Icon(Icons.calendar_today),
                          onPressed: () async {
                            final escolhida = await showDatePicker(
                              context: ctx,
                              initialDate: dataSelecionada,
                              firstDate: DateTime(2020),
                              lastDate: DateTime(2030),
                            );
                            if (escolhida != null) {
                              setModalState(() => dataSelecionada = escolhida);
                            }
                          },
                        ),
                      ],
                    ),
                    const SizedBox(height: 16),
                    ElevatedButton(
                      style: ElevatedButton.styleFrom(
                        backgroundColor: Colors.teal,
                        foregroundColor: Colors.white,
                        padding: const EdgeInsets.symmetric(vertical: 14),
                      ),
                      onPressed: () async {
                        final valor = Formatadores.lerValor(valorCtrl.text);
                        if (tituloCtrl.text.trim().isEmpty || valor == null) {
                          ScaffoldMessenger.of(context).showSnackBar(
                            const SnackBar(content: Text('Preencha a descrição e um valor válido maior que zero.')),
                          );
                          return;
                        }

                        final dataIso = DateFormat('yyyy-MM-dd').format(dataSelecionada);
                        final item = Transacao(
                          id: existente?.id,
                          titulo: tituloCtrl.text.trim(),
                          valor: valor,
                          tipo: tipo,
                          categoria: categoria,
                          formaPagamento: pagamento,
                          data: dataIso,
                        );

                        if (existente == null) {
                          await _db.inserirTransacao(item);
                        } else {
                          await _db.atualizarTransacao(item);
                        }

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
      appBar: AppBar(
        title: const Text('Lançamentos'),
        bottom: PreferredSize(
          preferredSize: const Size.fromHeight(48),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              IconButton(
                icon: const Icon(Icons.chevron_left),
                onPressed: () {
                  setState(() {
                    _mesSelecionado = DateTime(_mesSelecionado.year, _mesSelecionado.month - 1);
                  });
                  _carregar();
                },
              ),
              Text(
                DateFormat('MM/yyyy').format(_mesSelecionado),
                style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
              ),
              IconButton(
                icon: const Icon(Icons.chevron_right),
                onPressed: () {
                  setState(() {
                    _mesSelecionado = DateTime(_mesSelecionado.year, _mesSelecionado.month + 1);
                  });
                  _carregar();
                },
              ),
            ],
          ),
        ),
      ),
      body: _carregando
          ? const Center(child: CircularProgressIndicator())
          : _lista.isEmpty
              ? const Center(
                  child: Text('Nenhum lançamento neste mês', textAlign: TextAlign.center),
                )
              : ListView.builder(
                  padding: const EdgeInsets.all(12),
                  itemCount: _lista.length,
                  itemBuilder: (ctx, i) {
                    final t = _lista[i];
                    final isEntrada = t.tipo == 'entrada';
                    return Card(
                      child: ListTile(
                        onTap: () => _abrirFormulario(existente: t),
                        leading: CircleAvatar(
                          backgroundColor: isEntrada ? Colors.green.shade100 : Colors.red.shade100,
                          child: Icon(
                            isEntrada ? Icons.arrow_upward : Icons.arrow_downward,
                            color: isEntrada ? Colors.green : Colors.red,
                          ),
                        ),
                        title: Text(t.titulo, style: const TextStyle(fontWeight: FontWeight.bold)),
                        subtitle: Text('${t.categoria} • ${t.formaPagamento} • ${Formatadores.dataAmigavel(t.data)}'),
                        trailing: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Text(
                              '${isEntrada ? '+' : '-'} ${Formatadores.moeda(t.valor)}',
                              style: TextStyle(
                                fontWeight: FontWeight.bold,
                                color: isEntrada ? Colors.green : Colors.red,
                              ),
                            ),
                            IconButton(
                              icon: const Icon(Icons.delete_outline, color: Colors.grey),
                              onPressed: () => _confirmarExclusao(t),
                            ),
                          ],
                        ),
                      ),
                    );
                  },
                ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => _abrirFormulario(),
        icon: const Icon(Icons.add),
        label: const Text('Novo'),
      ),
    );
  }
}