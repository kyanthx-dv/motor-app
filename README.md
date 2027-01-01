# Veyra

A plataforma da Veyra: uma só app Flutter para Android e Windows. Conta, comunidade e perfil; os jogos entram a seguir.

- `lib/nuvem.dart`: cliente do Supabase (contas, posts, curtidas, comentários, seguidores, avisos). A segurança está nas regras (RLS) do banco.
- `lib/posts.dart`: os posts em memória. `lib/casca.dart`: moldura (barra lateral no PC, barra de baixo no celular).
- `lib/tema.dart` e `lib/pecas.dart`: cores, letras, botões e animações. `lib/abertura.dart`: abertura.
- `lib/paisagem.dart`: o fundo animado (noite, amanhecer, dia, entardecer). O desenho vem de `ferramentas/paisagem.py`: `python3 ferramentas/paisagem.py assets/paisagem.json`.
- `plataforma/`: ícones. As pastas `android/` e `windows/` são geradas no CI.
- `test/app_test.dart`: testes com um servidor de mentira. `test/fotos_test.dart`: fotos das telas.

Regra: a app não mostra dados inventados. Uma seção só aparece quando funciona.

O CI (`.github/workflows/apk.yml`) entrega `veyra-android`, `veyra-windows` e `telas-da-app`.
