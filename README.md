# Plataforma de Cursos — HTML + Supabase

## Arquivos
- `index.html`: interface completa, login por e-mail/senha, painel administrativo, cursos, módulos, aulas e área do aluno.
- `schema.sql`: tabelas, gatilho de perfil e políticas de segurança (RLS).

## Instalação
1. Crie um projeto em https://supabase.com.
2. No painel Supabase, abra SQL Editor e execute todo o conteúdo de `schema.sql`.
3. Em Project Settings > API, copie Project URL e a chave `anon`/publishable.
4. Abra `index.html` e substitua:
   - `COLOQUE_SUA_SUPABASE_URL`
   - `COLOQUE_SUA_CHAVE_ANON`
5. Em Authentication > URL Configuration, configure a URL do site publicado e os Redirect URLs.
6. Publique `index.html` em hospedagem estática com HTTPS (Netlify, Vercel ou hospedagem própria).
7. Crie a conta `jvdograujoana@gmail.com` pela tela Criar conta. Essa conta será reconhecida como administradora.
8. Alunos criam conta pela mesma tela. Depois, no painel administrativo > Alunos e acessos, informe o e-mail cadastrado e escolha o curso para liberar.

## Como cadastrar aulas
No painel, abra um curso > Adicionar módulo. No card do módulo, clique em “Aulas / editar”. Para criar aula, digite `N` quando solicitado e informe título, link do YouTube e descrição. O vídeo precisa permitir incorporação pelo YouTube.

## Link do curso
Após salvar o curso, o link é `https://SEU-DOMINIO/caminho/index.html?curso=slug`. Em produção, configure o servidor para servir o mesmo `index.html` nas rotas amigáveis, ou use o link com `?curso=`.

## Segurança
- Nunca publique a chave `service_role`.
- A chave anon é própria para frontend quando RLS está corretamente habilitado.
- A política administrativa valida o e-mail autenticado no servidor/banco.
- A conta de administrador deve usar senha forte e MFA quando disponível.
- Não use apenas `file://` para testar autenticação; sirva o HTML via localhost ou hospedagem HTTPS.

## Limitações desta primeira entrega
- Upload de imagens não está conectado a um bucket; os campos aceitam URLs de imagens hospedadas.
- O gerenciamento de aulas está implementado com diálogos simples para manter o arquivo independente. Pode ser evoluído para formulários visuais.
- A recuperação de senha depende de configurar o redirect no Supabase.
- O player usa incorporação oficial YouTube; vídeos privados, restritos ou com incorporação desativada não tocarão.
- A interface não oferece certificado.
