import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:uffmobileplus/app/utils/color_pallete.dart';

import '../../data/models/sugestoes_cardapio.dart';

/// Estilo dos campos do formulário do cardápio (fundo escuro do app).
InputDecoration cardapioInputDecoration({
  required String label,
  String? hint,
  Widget? suffixIcon,
}) {
  OutlineInputBorder borda(Color cor, [double largura = 1]) =>
      OutlineInputBorder(
        borderRadius: BorderRadius.circular(14),
        borderSide: BorderSide(color: cor, width: largura),
      );
  return InputDecoration(
    labelText: label,
    hintText: hint,
    filled: true,
    fillColor: Colors.white.withValues(alpha: 0.08),
    labelStyle: TextStyle(color: AppColors.lightBlue()),
    floatingLabelStyle: TextStyle(color: AppColors.lightBlue()),
    hintStyle: TextStyle(color: Colors.white.withValues(alpha: 0.45)),
    counterStyle: TextStyle(color: Colors.white.withValues(alpha: 0.55)),
    errorStyle: TextStyle(color: Colors.red.shade200),
    suffixIcon: suffixIcon,
    contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
    enabledBorder: borda(Colors.white.withValues(alpha: 0.15)),
    focusedBorder: borda(AppColors.lightBlue(), 1.5),
    errorBorder: borda(Colors.red.shade200),
    focusedErrorBorder: borda(Colors.red.shade200, 1.5),
  );
}

const TextStyle cardapioInputTextStyle =
    TextStyle(color: Colors.white, fontSize: 16);

/// Campo de um prato com autocompletar a partir de [sugestoes]. Se o campo
/// tem ingredientes ([ingredientes] não nulo), mostra o campo de
/// ingredientes logo abaixo e o preenche ao escolher um prato sugerido.
///
/// Os textos vivem só nos controllers recebidos: reconstruir o widget nunca
/// apaga o que foi digitado.
class CardapioCampoPrato extends StatefulWidget {
  final CampoPrato campo;
  final String label;
  final TextEditingController prato;
  final TextEditingController? ingredientes;
  final SugestoesCardapio sugestoes;
  final bool obrigatorio;

  const CardapioCampoPrato({
    super.key,
    required this.campo,
    required this.label,
    required this.prato,
    required this.sugestoes,
    this.ingredientes,
    this.obrigatorio = true,
  });

  @override
  State<CardapioCampoPrato> createState() => _CardapioCampoPratoState();
}

class _CardapioCampoPratoState extends State<CardapioCampoPrato> {
  final FocusNode _foco = FocusNode();

  @override
  void dispose() {
    _foco.dispose();
    super.dispose();
  }

  void _escolheu(String prato) {
    final ingr = widget.ingredientes;
    if (ingr == null) return;
    final sugerido = widget.sugestoes.ingredientesDe(widget.campo, prato);
    if (sugerido != null) ingr.text = sugerido;
  }

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          RawAutocomplete<String>(
            // Recomeça quando as sugestões chegam do servidor: o
            // RawAutocomplete só recalcula as opções quando o texto muda, e
            // a lista do campo vazio (ao tocar) já teria sido calculada sem
            // elas.
            key: ObjectKey(widget.sugestoes),
            textEditingController: widget.prato,
            focusNode: _foco,
            optionsBuilder: (valor) =>
                widget.sugestoes.filtrar(widget.campo, valor.text),
            onSelected: _escolheu,
            fieldViewBuilder: (context, controller, foco, onSubmit) =>
                TextFormField(
              controller: controller,
              focusNode: foco,
              maxLength: 96,
              textCapitalization: TextCapitalization.sentences,
              style: cardapioInputTextStyle,
              cursorColor: AppColors.lightBlue(),
              decoration: cardapioInputDecoration(
                label: widget.label,
                hint: 'digite_ou_escolha_sugestao'.tr,
              ),
              onFieldSubmitted: (_) => onSubmit(),
              validator: (valor) {
                if (!widget.obrigatorio) return null;
                if (valor == null || valor.trim().isEmpty) {
                  return 'preencha_este_campo'.tr;
                }
                return null;
              },
            ),
            optionsViewBuilder: (context, onSelected, opcoes) => Align(
              alignment: Alignment.topLeft,
              child: Material(
                color: AppColors.darkBlue(),
                elevation: 8,
                borderRadius: BorderRadius.circular(14),
                clipBehavior: Clip.antiAlias,
                child: ConstrainedBox(
                  constraints: BoxConstraints(
                    maxHeight: 260,
                    maxWidth: MediaQuery.of(context).size.width - 32,
                  ),
                  child: ListView(
                    padding: EdgeInsets.zero,
                    shrinkWrap: true,
                    children: [
                      for (final opcao in opcoes)
                        ListTile(
                          dense: true,
                          leading: Icon(Icons.history,
                              size: 18, color: AppColors.lightBlue()),
                          title: Text(opcao,
                              style: const TextStyle(color: Colors.white)),
                          subtitle: widget.ingredientes == null
                              ? null
                              : _ingredientesResumo(opcao),
                          onTap: () => onSelected(opcao),
                        ),
                    ],
                  ),
                ),
              ),
            ),
          ),
          if (widget.ingredientes != null) ...[
            const SizedBox(height: 6),
            TextFormField(
              controller: widget.ingredientes,
              minLines: 1,
              maxLines: 4,
              maxLength: 252,
              textCapitalization: TextCapitalization.sentences,
              style: cardapioInputTextStyle.copyWith(fontSize: 14),
              cursorColor: AppColors.lightBlue(),
              decoration: cardapioInputDecoration(
                label: 'ingredientes_opcional'.tr,
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget? _ingredientesResumo(String prato) {
    final texto = widget.sugestoes.ingredientesDe(widget.campo, prato);
    if (texto == null) return null;
    return Text(
      texto,
      maxLines: 1,
      overflow: TextOverflow.ellipsis,
      style: TextStyle(color: Colors.white.withValues(alpha: 0.6)),
    );
  }
}
