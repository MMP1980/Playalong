# Roda play-along

App de play-along de música brasileira: o músico escolhe a música e o instrumento que vai tocar, e ouve a gravação com esse instrumento silenciado.

- `index.html`: o app inteiro (HTML, CSS e JS, sem etapa de build).
- `vendor/supabase.js`: biblioteca supabase-js 2.120.0, servida junto com o app.
- `demo/`: quatro músicas de demonstração, abertas a todos.
- `supabase/`: banco (migrações), função do webhook do Hotmart e modelos de e-mail.
- `_headers`: cabeçalhos de cache para o Cloudflare.

## Como funciona o acesso

- O catálogo (títulos, gêneros e instrumentos) fica visível para todos.
- O áudio fica no bucket privado `faixas` do Supabase. Só o recebe quem tem compra ativa, a não ser que a música esteja marcada como **gratuita**.
- O login é por e-mail, sem senha. O aluno entra com o **mesmo e-mail da compra no Hotmart**.
- O webhook do Hotmart (`supabase/functions/hotmart-webhook`) grava a compra na tabela `assinaturas`. Uma compra aprovada libera o acesso. Cancelamento, reembolso ou chargeback bloqueia.
- Quem está na tabela `admins` vê o botão **Publicar música**. Ele envia as faixas (convertidas para WebM/Opus) e pode excluir músicas.

## Publicação (Cloudflare)

O app está em **https://playalong.mmagalhaespinto.workers.dev**, publicado como Worker com arquivos estáticos e ligado ao GitHub. Cada push na `main` publica de novo. Não há etapa de build: os arquivos são servidos como estão.

Se o endereço mudar (por exemplo, para um domínio próprio), atualize no Supabase: **Authentication → URL Configuration**, em *Site URL* e *Redirect URLs*.

## Supabase (projeto `czysqcjasoekhukkogwt`, São Paulo)

- **Site URL**: `https://playalong.mmagalhaespinto.workers.dev`. Redirect URLs: `https://playalong.mmagalhaespinto.workers.dev/**` e `http://localhost:8788/**`.
- **Segredo do Hotmart**: em *Edge Functions → Secrets*, crie `HOTMART_HOTTOK` com o hottok mostrado pelo Hotmart. Sem ele, a função recusa todos os avisos.
- **Webhook no Hotmart**: *Ferramentas → Webhook*, versão 2.0.0, URL `https://czysqcjasoekhukkogwt.supabase.co/functions/v1/hotmart-webhook`. Marque os eventos de compra aprovada/completa, cancelada, reembolsada, chargeback, atrasada e cancelamento de assinatura.
- **E-mail (SMTP)**: o envio padrão do Supabase só entrega para os membros da equipe do projeto, com limite de poucos e-mails por hora. Para os alunos, configure um SMTP próprio (Resend, Brevo, Amazon SES…) em *Authentication → Emails → SMTP Settings*. Depois disso, aplique os modelos de `supabase/templates/`: eles trazem o link e também o código de 6 dígitos, útil quando o aluno abre o e-mail em outro aparelho.
- **Admin**: depois de entrar no app uma vez, rode no SQL Editor:
  ```sql
  insert into admins (user_id) select id from auth.users where email = 'seu-email@exemplo.com';
  ```

## Rodar localmente

```bash
python3 -m http.server 8788
```

Abra `http://localhost:8788`.
