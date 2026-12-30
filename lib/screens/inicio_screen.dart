import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import '../database/db_helper.dart';
import '../utils/formatadores.dart';

class InicioScreen extends StatefulWidget {
  const InicioScreen({super.key});

  @override
  State<InicioScreen> createState() => _InicioScreenState();
}

class _InicioScreenState extends State<InicioScreen> {
  final DbHelper _db = DbHelper();

  double _entradasMes = 0;
  double _saidasMes = 0;
  double _saldoTotal = 0;
  double _totalMetas = 0;
  double _contasPendentes = 0;
  int _qtdContasAtrasadas = 0;
  bool _temContasCadastradas = false;
  bool _carregando = true;

  @override
  void initState() {
    super.initState();
    _carregarResumo();
  }

  Future<void> _carregarResumo() async {
    setState(() => _carregando = true);

    final agora = DateTime.now();
    final mesAno = DateFormat('yyyy-MM').format(agora);

    final transacoes = await _db.listarTransacoes();
    final contas = await _db.listarContasFixasDoMes(mesAno);
    final totalMetas = await _db.totalGuardadoEmMetas();

    double entradasTotal = 0;
    double saidasTotal = 0;
    double entradasMes = 0;
    double saidasMes = 0;

    for (var t in transacoes) {
      if (t.tipo == 'entrada') {
        entradasTotal += t.valor;
        if (t.data.startsWith(mesAno)) entradasMes += t.valor;
      } else {
        saidasTotal += t.valor;
        if (t.data.startsWith(mesAno)) saidasMes += t.valor;
      }
    }

    double pendentes = 0;
    int atrasadas = 0;
    for (var c in contas) {
      if (!c.pagaNoMes) {
        pendentes += c.valor;
        if (c.diaVencimento < agora.day) {
          atrasadas++;
        }
      }
    }

    setState(() {
      _entradasMes = entradasMes;
      _saidasMes = saidasMes;
      _saldoTotal = entradasTotal - saidasTotal;
      _totalMetas = totalMetas;
      _contasPendentes = pendentes;
      _qtdContasAtrasadas = atrasadas;
      _temContasCadastradas = contas.isNotEmpty;
      _carregando = false;
    });
  }

  double get _livreParaGastar => _saldoTotal - _totalMetas;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Resumo Financeiro'),
        actions: [
          IconButton(
            icon: const Icon(Icons.refresh),
            onPressed: _carregarResumo,
            tooltip: 'Atualizar',
          ),
        ],
      ),
      body: _carregando
          ? const Center(child: CircularProgressIndicator())
          : RefreshIndicator(
              onRefresh: _carregarResumo,
              child: ListView(
                padding: const EdgeInsets.all(16),
                children: [
                  // Cartão Principal: Livre para Gastar
                  Card(
                    color: Colors.teal.shade700,
                    child: Padding(
                      padding: const EdgeInsets.all(20),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Text(
                            'Livre para Gastar',
                            style: TextStyle(color: Colors.white70, fontSize: 16),
                          ),
                          const SizedBox(height: 6),
                          Text(
                            Formatadores.moeda(_livreParaGastar),
                            style: const TextStyle(
                              color: Colors.white,
                              fontSize: 32,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                          const SizedBox(height: 10),
                          Text(
                            'Saldo total: ${Formatadores.moeda(_saldoTotal)}  •  Em metas: ${Formatadores.moeda(_totalMetas)}',
                            style: const TextStyle(color: Colors.white70, fontSize: 13),
                          ),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(height: 12),

                  // Entradas e Saídas do Mês
                  Row(
                    children: [
                      Expanded(
                        child: Card(
                          color: Colors.green.shade50,
                          child: Padding(
                            padding: const EdgeInsets.all(16),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                const Text('Entradas (Mês)', style: TextStyle(color: Colors.green)),
                                const SizedBox(height: 6),
                                Text(
                                  Formatadores.moeda(_entradasMes),
                                  style: const TextStyle(
                                    fontSize: 18,
                                    fontWeight: FontWeight.bold,
                                    color: Colors.green,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Card(
                          color: Colors.red.shade50,
                          child: Padding(
                            padding: const EdgeInsets.all(16),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                const Text('Saídas (Mês)', style: TextStyle(color: Colors.red)),
                                const SizedBox(height: 6),
                                Text(
                                  Formatadores.moeda(_saidasMes),
                                  style: const TextStyle(
                                    fontSize: 18,
                                    fontWeight: FontWeight.bold,
                                    color: Colors.red,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 16),

                  if (_qtdContasAtrasadas > 0) ...[
                    Card(
                      color: Colors.red.shade100,
                      child: ListTile(
                        leading: const Icon(Icons.error, color: Colors.red, size: 34),
                        title: Text(
                          '$_qtdContasAtrasadas conta(s) atrasada(s)!',
                          style: const TextStyle(fontWeight: FontWeight.bold, color: Colors.red),
                        ),
                        subtitle: const Text('Confira a aba Contas para regularizar.'),
                      ),
                    ),
                    const SizedBox(height: 8),
                  ],

                  _buildAvisoInteligente(),
                ],
              ),
            ),
    );
  }

  Widget _buildAvisoInteligente() {
    final sobraMes = _entradasMes - _saidasMes;

    if (_contasPendentes > 0) {
      if (_livreParaGastar >= _contasPendentes) {
        return Card(
          color: Colors.green.shade100,
          child: ListTile(
            leading: const Icon(Icons.check_circle, color: Colors.green, size: 36),
            title: const Text('Contas do mês cobertas!', style: TextStyle(fontWeight: FontWeight.bold)),
            subtitle: Text(
              'Você já tem dinheiro livre suficiente para pagar os ${Formatadores.moeda(_contasPendentes)} de contas pendentes.',
            ),
          ),
        );
      } else {
        final falta = _contasPendentes - _livreParaGastar;
        return Card(
          color: Colors.orange.shade100,
          child: ListTile(
            leading: const Icon(Icons.warning_amber_rounded, color: Colors.orange, size: 36),
            title: const Text('Atenção às contas fixas', style: TextStyle(fontWeight: FontWeight.bold)),
            subtitle: Text(
              'Faltam ${Formatadores.moeda(falta)} para cobrir os ${Formatadores.moeda(_contasPendentes)} de contas pendentes neste mês.',
            ),
          ),
        );
      }
    } else if (_temContasCadastradas && sobraMes > 0 && _livreParaGastar > 0) {
      return Card(
        color: Colors.blue.shade50,
        child: ListTile(
          leading: const Icon(Icons.savings, color: Colors.blue, size: 36),
          title: const Text('Sobrou dinheiro este mês!', style: TextStyle(fontWeight: FontWeight.bold)),
          subtitle: Text(
            'Suas contas fixas estão pagas e você teve ${Formatadores.moeda(sobraMes)} de saldo positivo no mês. Que tal guardar uma parte nas Metas?',
          ),
        ),
      );
    }

    return const SizedBox.shrink();
  }
}