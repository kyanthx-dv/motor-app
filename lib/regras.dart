import 'package:flutter/material.dart';

import 'config.dart';
import 'icones.dart';
import 'lingua.dart';
import 'nuvem.dart';
import 'pecas.dart';
import 'tema.dart';

/// As regras da Veyra. Ao mudar um texto daqui, mude [versaoRegras] em nuvem.dart: todos voltam a aceitar.
const regras = [
  ('Ter 13 anos ou mais', 'Se ainda não tem, espere mais um pouco.'),
  ('Publique só o que pode', 'O que é seu, ou o que tem licença para usar.'),
  ('Dê os créditos', 'Se usar algo de alguém que pede créditos, diga de quem é.'),
  ('Respeite as pessoas', 'Nada de conteúdo sexual, ódio, ameaças, assédio, violência real ou incentivo a alguém se machucar.'),
  ('Não engane ninguém', 'Sem golpes, contas falsas ou links perigosos.'),
  ('Proteja os dados pessoais', 'Não publique endereço, telefone, senhas ou documentos, nem seus nem dos outros.'),
  ('Scripts limpos', 'Um script não pode roubar dados nem estragar jogos ou aparelhos.'),
  ('O que você cria é seu', 'Você só nos deixa mostrar isso dentro da Veyra.'),
  ('Viu algo errado? Denuncie', 'Podemos remover conteúdo, suspender ou banir. Você pode contestar em Ajuda.'),
];

const termos = [
  ('O que é a Veyra', 'Uma app para criar jogos 2D e desenhos, publicar e falar com outras pessoas. Ainda está em construção: pode falhar, mudar ou ficar parada por algum tempo.'),
  ('A sua conta', 'Você precisa ter 13 anos ou mais. Se for menor de idade, peça a um responsável para ler isto com você. Guarde bem a sua senha: o que for feito com a sua conta é da sua responsabilidade.'),
  ('O que você publica', 'Continua sendo seu. Ao publicar, você nos autoriza a guardar e mostrar esse conteúdo dentro da Veyra, sem pagamento, até você o apagar. Um jogo só pode ser copiado e mudado por outras pessoas se você deixar usá-lo como modelo; os que já o copiaram continuam com ele, e o seu nome aparece neles. Não o vendemos nem o usamos para treinar inteligência artificial.'),
  ('O que não é permitido', 'Está nas regras. Se forem quebradas, podemos remover o conteúdo, suspender ou fechar a conta. Se achar que erramos, conteste em Configurações, Ajuda.'),
  ('Direitos autorais', 'Se alguém publicou algo seu sem autorização, denuncie esse conteúdo e escolha "Copiou o meu trabalho".'),
  ('Plumas', 'São a moeda da Veyra e só servem dentro dela. Nesta versão não se compram, não se vendem e não se trocam por dinheiro: vêm dos eventos da Veyra e das doações. Doar não se desfaz, e a Veyra fica com 10%. Podemos retirar plumas conseguidas com contas falsas ou truques. Quando houver compras, estes termos mudam e você terá de aceitar outra vez.'),
  ('Sair', 'Pode apagar a conta quando quiser, em Configurações, Os seus dados.'),
  ('Mudanças', 'Se mudarmos algo importante, a app mostra os textos novos e pede para os aceitar.'),
];

const privacidade = [
  ('O que guardamos no servidor', 'O seu e-mail, o nome de usuário, o que puser no perfil, os posts, os jogos que publica, comentários, curtidas, itens guardados, que jogos abriu e jogou (só para contar visitas), quem segue, quem bloqueou, as denúncias que faz, as suas plumas e a quem doou, as mensagens que troca, quando esteve na app pela última vez, os avisos da Veyra que viu e o que respondeu, as decisões da equipe sobre a sua conta e a data em que aceitou as regras. A senha é guardada codificada: não conseguimos ler.'),
  ('O que fica só no seu aparelho', 'Os desenhos, as cores guardadas, os jogos baixados, o progresso neles e as configurações. Se apagar a app, perdem-se.'),
  ('O que os outros veem', 'O perfil, os posts, os jogos públicos, os comentários, as curtidas, quem segue e quantas plumas doou a cada jogo ou pessoa. Quem se segue um ao outro também vê se está na app, a não ser que você esconda isso em Configurações. O seu saldo, o seu e-mail, os itens guardados na app, os jogos que jogou, os bloqueios e as denúncias não aparecem a outras pessoas.'),
  ('As conversas', 'Só quem está na conversa a vê na app. Não são encriptadas de ponta a ponta: ficam no nosso servidor. A equipe só abre as que alguém denuncia, e recebe então as últimas 20 mensagens. Alguém da equipe pode abrir uma conversa com você sem serem amigos: o cargo aparece sempre, e nunca pede a sua senha.'),
  ('Para que serve', 'Para a app funcionar e para manter as pessoas seguras. Não vendemos dados, não há anúncios nem rastreadores nesta versão.'),
  ('Que empresas recebem os dados', 'O Supabase, que guarda a base de dados e os arquivos e faz o login. Como qualquer servidor, registra por algum tempo o endereço de internet e a hora dos pedidos. Se entrar com Google, Discord ou GitHub, essa empresa também sabe que entrou.'),
  ('Por quanto tempo', 'Até você apagar o conteúdo ou a conta. As denúncias ficam enquanto forem precisas para a segurança, sem o seu nome se apagar a conta, e com uma cópia do que foi denunciado. Se apagar a conta, os comentários e as mensagens que mandou a outros ficam, sem o seu nome nem a sua foto. As cópias de segurança do servidor podem demorar algum tempo a desaparecer.'),
  ('Os seus direitos', 'Em Configurações, Os seus dados, pode ver e copiar o que temos sobre você, e apagar a conta. Para corrigir algo ou fazer uma pergunta, use Pedir ajuda.'),
];

class Textos extends StatelessWidget {
  const Textos(this.nome, this.partes, {super.key});
  final String nome;
  final List<(String, String)> partes;

  @override
  Widget build(BuildContext context) => Pagina(
        nome: nome,
        largura: 680,
        child: ListView(padding: const EdgeInsets.fromLTRB(18, 10, 18, 40), children: [
          for (final (t, x) in partes) ...[
            Semantics(header: true, child: Text(tr(t), style: titulo(18))),
            Padding(padding: const EdgeInsets.only(top: 4, bottom: 20), child: SelectableText(tr(x), style: TextStyle(fontSize: 16, height: 1.5, color: Cores.texto2))),
          ],
          Text(tr('Versão de 31/12/2026'), style: apagado.copyWith(fontSize: 14)),
        ]),
      );
}

void verTermos(BuildContext c) => abrir<void>(c, Textos(tr('Termos de uso'), termos));
void verPrivacidade(BuildContext c) => abrir<void>(c, Textos(tr('Privacidade'), privacidade));

/// As duas ligacoes para os textos completos.
class LerTextos extends StatelessWidget {
  const LerTextos({super.key});

  @override
  Widget build(BuildContext context) => Wrap(alignment: WrapAlignment.center, children: [
        TextButton(onPressed: () => verTermos(context), child: Text(tr('Termos de uso'))),
        TextButton(onPressed: () => verPrivacidade(context), child: Text(tr('Privacidade'))),
      ]);
}

/// As regras. Com [aceitar], fica por cima de tudo ate a pessoa aceitar ou sair da conta.
class Regras extends StatefulWidget {
  const Regras({super.key, this.aceitar = false});
  final bool aceitar;

  @override
  State<Regras> createState() => _RegrasState();
}

class _RegrasState extends State<Regras> {
  bool _li = false, _ocupado = false;

  Future<void> _aceitar() async {
    setState(() => _ocupado = true);
    final deu = await tentar(context, Nuvem.i.aceitarRegras);
    if (!mounted) return;
    setState(() => _ocupado = false);
    if (deu) Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) {
    final lista = [
      for (final (i, (t, x)) in regras.indexed)
        Padding(
          padding: const EdgeInsets.only(bottom: 18),
          child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
            SizedBox(width: 34, child: Text('${i + 1}', style: titulo(22).copyWith(color: Cores.menta))),
            Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [Text(tr(t), style: forte.copyWith(fontSize: 16.5)), const SizedBox(height: 2), Text(tr(x), style: TextStyle(height: 1.4, color: Cores.texto2))])),
          ]),
        ),
    ];
    if (!widget.aceitar) return Pagina(nome: tr('Regras da Veyra'), largura: 680, child: ListView(padding: const EdgeInsets.fromLTRB(18, 14, 18, 40), children: [...lista, const LerTextos()]));
    return PopScope(
      canPop: false,
      child: Scaffold(
        body: SafeArea(
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 600),
              child: Column(children: [
                Expanded(
                  child: ListView(padding: const EdgeInsets.fromLTRB(22, 26, 22, 8), children: [
                    Text(tr('Antes de começar'), style: titulo(29)),
                    Padding(padding: const EdgeInsets.only(top: 4, bottom: 22), child: Text(tr('São 9 regras, para todos estarem bem aqui.'), style: apagado.copyWith(fontSize: 16))),
                    ...lista,
                    const LerTextos(),
                  ]),
                ),
                Container(
                  decoration: BoxDecoration(border: Border(top: BorderSide(color: Cores.linha))),
                  padding: const EdgeInsets.fromLTRB(18, 6, 18, 12),
                  child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                    CheckboxListTile(
                      value: _li,
                      onChanged: (v) => setState(() => _li = v ?? false),
                      controlAffinity: ListTileControlAffinity.leading,
                      contentPadding: EdgeInsets.zero,
                      checkColor: Cores.sobreMenta,
                      title: Text(tr('Tenho 13 anos ou mais. Li e aceito as regras, os termos e a privacidade.')),
                    ),
                    const SizedBox(height: 6),
                    Botao(tr('Aceitar e continuar'), altura: 52, ocupado: _ocupado, aoTocar: _li ? _aceitar : null),
                    const SizedBox(height: 4),
                    TextButton(style: TextButton.styleFrom(foregroundColor: Cores.texto2), onPressed: _ocupado ? null : () => sairDaConta(context), child: Text(tr('Não aceito, sair da conta'))),
                  ]),
                ),
              ]),
            ),
          ),
        ),
      ),
    );
  }
}

/// Linha de uma lista de opcoes, com o icone a esquerda e a seta no fim.
class LinhaMenu extends StatelessWidget {
  const LinhaMenu(this.icone, this.nome, {super.key, this.texto, this.valor, this.fim, this.aoTocar, this.cor, this.margem = 16});
  final String icone, nome;
  final String? texto, valor;
  final Widget? fim;
  final VoidCallback? aoTocar;
  final Color? cor;
  final double margem;

  @override
  Widget build(BuildContext context) {
    final corpo = Container(
      constraints: const BoxConstraints(minHeight: 56),
      padding: EdgeInsets.symmetric(horizontal: margem, vertical: 8),
      child: Row(children: [
        Icone(icone, cor: cor ?? Cores.menta),
        const SizedBox(width: 14),
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
            Text(tr(nome), style: TextStyle(fontWeight: FontWeight.w700, color: cor)),
            if (texto != null) Text(tr(texto!), style: TextStyle(fontSize: 14, color: Cores.texto2)),
          ]),
        ),
        if (valor != null) Padding(padding: const EdgeInsets.only(left: 10), child: Text(valor!, style: TextStyle(fontSize: 14, color: Cores.texto2))),
        if (fim != null) fim! else if (aoTocar != null) Padding(padding: const EdgeInsets.only(left: 8), child: Icone(Ic.seta, tamanho: 20, cor: Cores.texto2)),
      ]),
    );
    return aoTocar == null ? corpo : Toque(aoTocar: aoTocar, child: corpo);
  }
}
