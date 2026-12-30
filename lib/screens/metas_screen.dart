import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import '../database/db_helper.dart';
import '../models/meta.dart';
import '../utils/formatadores.dart';

class MetasScreen extends StatefulWidget {
  const MetasScreen({super.key});

  @override
  State<MetasScreen> createState() => _MetasScreenState();
}

class _MetasScreenState extends State<MetasScreen> {
  final DbHelper _db = DbHelper();
  List<Meta> _metas = [];
  bool _carregando = true;

  @override
  void initState() {
    super.initState();
    _carregar();
  }

  Future<void> _carregar() async {
    setState(() => _carregando = true);
    final dados = await _db.listarMetas();
    setState(() {
      _metas = dados;
      _carregando = false;
    });
  }

  int _mesesRestantes(String prazo) {
    try {
      final partes = prazo.split('-').map(int.parse).toList();
      final agora = DateTime.now();
      return (partes[0] - agora.year) * 12 + (partes[1] - agora.month) + 1;
    } catch (_) {
      return 0;
    }
  }

  void _abrirFormulario({Meta? existente}) {
    final nomeCtrl = TextEditingController(text: existente?.nome ?? '');
    final objetivoCtrl = TextEditingController(
      text: existente != null ? existente.valorObjetivo.toStringAsFixed(2).replaceAll('.', ',') : '',
    );
    String? prazoSelecionado = existente?.prazo;

    showDialog(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDialogState) => AlertDialog(
          title: Text(existente == null ? 'Nova Meta / Poupança' : 'Editar Meta'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(
                controller: nomeCtrl,
                decoration: const InputDecoration(labelText: 'Nome da Meta (ex: Reserva)'),
              ),
              TextField(
                controller: objetivoCtrl,
                keyboardType: const TextInputType.numberWithOptions(decimal: true),
                decoration: const InputDecoration(labelText: 'Valor Objetivo (R\$)'),
              ),
              const SizedBox(height: 12),
              Row(
                children: [
                  Expanded(
                    child: Text(
                      prazoSelecionado == null
                          ? 'Sem prazo definido'
                          : 'Prazo: ${prazoSelecionado!.split('-').reversed.join('/')}',
                    ),
                  ),
                  TextButton(
                    onPressed: () async {
                      final escolhida = await showDatePicker(
                        context: ctx,
                        initialDate: DateTime.now(),
                        firstDate: DateTime.now(),
                        lastDate: DateTime(2035),
                      );
                      if (escolhida != null) {
                        setDialogState(() {
                          prazoSelecionado = DateFormat('yyyy-MM').format(escolhida);
                        });
                      }
                    },
                    child: Text(prazoSelecionado == null ? 'Escolher mês' : 'Alterar'),
                  ),
                  if (prazoSelecionado != null)
                    IconButton(
                      icon: const Icon(Icons.close, size: 18),
                      onPressed: () => setDialogState(() => prazoSelecionado = null),
                    ),
                ],
              ),
            ],
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Cancelar')),
            ElevatedButton(
              onPressed: () async {
                final objetivo = Formatadores.lerValor(objetivoCtrl.text);
                if (nomeCtrl.text.trim().isEmpty || objetivo == null) {
                  ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(content: Text('Preencha o nome e um valor objetivo válido.')),
                  );
                  return;
                }

                final meta = Meta(
                  id: existente?.id,
                  nome: nomeCtrl.text.trim(),
                  valorObjetivo: objetivo,
                  valorAtual: existente?.valorAtual ?? 0.0,
                  prazo: prazoSelecionado,
                );

                if (existente == null) {
                  await _db.inserirMeta(meta);
                } else {
                  await _db.atualizarMeta(meta);
                }

                if (ctx.mounted) Navigator.pop(ctx);
                _carregar();
              },
              child: const Text('Salvar'),
            ),
          ],
        ),
      ),
    );
  }

  void _abrirMovimentarValor(Meta meta, {required bool isGuardar}) {
    final valorCtrl = TextEditingController();

    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text('${isGuardar ? 'Guardar em' : 'Retirar de'} "${meta.nome}"'),
        content: TextField(
          controller: valorCtrl,
          autofocus: true,
          keyboardType: const TextInputType.numberWithOptions(decimal: true),
          decoration: InputDecoration(
            labelText: isGuardar ? 'Quanto deseja guardar? (R\$)' : 'Quanto deseja retirar? (R\$)',
          ),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Cancelar')),
          ElevatedButton(
            onPressed: () async {
              final valor = Formatadores.lerValor(valorCtrl.text);
              if (valor == null) {
                ScaffoldMessenger.of(context).showSnackBar(
                  const SnackBar(content: Text('Informe um valor válido maior que zero.')),
                );
                return;
              }

              await _db.movimentarValorMeta(meta.id!, isGuardar ? valor : -valor);
              if (ctx.mounted) Navigator.pop(ctx);
              _carregar();
            },
            child: Text(isGuardar ? 'Guardar' : 'Retirar'),
          ),
        ],
      ),
    );
  }

  Future<void> _confirmarExclusao(Meta m) async {
    final confirmar = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Apagar meta?'),
        content: Text('Deseja apagar "${m.nome}"?'),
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
      await _db.excluirMeta(m.id!);
      _carregar();
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Metas e Poupança')),
      body: _carregando
          ? const Center(child: CircularProgressIndicator())
          : _metas.isEmpty
              ? const Center(
                  child: Text(
                    'Nenhuma meta criada ainda.\nToque no + para começar.',
                    textAlign: TextAlign.center,
                  ),
                )
              : ListView.builder(
                  padding: const EdgeInsets.all(12),
                  itemCount: _metas.length,
                  itemBuilder: (ctx, i) {
                    final m = _metas[i];
                    final progresso = (m.valorAtual / m.valorObjetivo).clamp(0.0, 1.0);
                    final concluida = m.valorAtual >= m.valorObjetivo;
                    final falta = (m.valorObjetivo - m.valorAtual).clamp(0.0, double.infinity);

                    String textoPrazo = '';
                    bool prazoVencido = false;
                    if (m.prazo != null && !concluida) {
                      final meses = _mesesRestantes(m.prazo!);
                      if (meses <= 0) {
                        prazoVencido = true;
                        textoPrazo = 'Prazo vencido! Toque para escolher outro.';
                      } else {
                        final porMes = falta / meses;
                        textoPrazo = 'Guardar ${Formatadores.moeda(porMes)}/mês ($meses meses restantes)';
                      }
                    }

                    return Card(
                      child: InkWell(
                        onTap: () => _abrirFormulario(existente: m),
                        child: Padding(
                          padding: const EdgeInsets.all(16),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(
                                children: [
                                  Expanded(
                                    child: Text(
                                      m.nome,
                                      style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
                                    ),
                                  ),
                                  IconButton(
                                    icon: const Icon(Icons.delete_outline, color: Colors.grey),
                                    onPressed: () => _confirmarExclusao(m),
                                  ),
                                ],
                              ),
                              const SizedBox(height: 4),
                              Text(
                                '${Formatadores.moeda(m.valorAtual)} de ${Formatadores.moeda(m.valorObjetivo)} • Falta ${Formatadores.moeda(falta)}',
                                style: TextStyle(color: Colors.grey.shade700),
                              ),
                              if (textoPrazo.isNotEmpty) ...[
                                const SizedBox(height: 4),
                                Text(
                                  textoPrazo,
                                  style: TextStyle(
                                    color: prazoVencido ? Colors.red : Colors.teal.shade700,
                                    fontWeight: FontWeight.w500,
                                  ),
                                ),
                              ],
                              const SizedBox(height: 10),
                              LinearProgressIndicator(
                                value: progresso,
                                minHeight: 10,
                                borderRadius: BorderRadius.circular(5),
                                color: concluida ? Colors.green : Colors.teal,
                                backgroundColor: Colors.grey.shade200,
                              ),
                              const SizedBox(height: 12),
                              Row(
                                mainAxisAlignment: MainAxisAlignment.end,
                                children: [
                                  if (m.valorAtual > 0)
                                    TextButton.icon(
                                      onPressed: () => _abrirMovimentarValor(m, isGuardar: false),
                                      icon: const Icon(Icons.remove),
                                      label: const Text('Retirar'),
                                    ),
                                  const SizedBox(width: 8),
                                  ElevatedButton.icon(
                                    onPressed: () => _abrirMovimentarValor(m, isGuardar: true),
                                    icon: const Icon(Icons.add),
                                    label: const Text('Guardar'),
                                  ),
                                ],
                              ),
                            ],
                          ),
                        ),
                      ),
                    );
                  },
                ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => _abrirFormulario(),
        icon: const Icon(Icons.add),
        label: const Text('Nova Meta'),
      ),
    );
  }
}