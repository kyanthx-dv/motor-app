# E-mails da Veyra

Supabase, Authentication, Emails, "Confirm sign up". Só se editam depois de ligar um serviço próprio (SMTP).

- Assunto: `{{ .Token }}: o seu código da Veyra`
- Corpo: `confirmar.html`. A língua vem de `lingua`, que a app manda ao criar a conta; sem ela, português.

A app pede o código em `entrar.dart` (`Nuvem.confirmarEmail`). Enquanto o e-mail for o do Supabase vem um link, que também serve.
