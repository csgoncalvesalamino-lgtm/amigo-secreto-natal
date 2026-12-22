# Amigo Secreto de Natal

Aplicativo web simples para criar grupos, gerar links individuais e realizar sorteio secreto.

## Arquivos
- `index.html`: interface e JavaScript do aplicativo.
- `supabase.sql`: tabelas e funções seguras do banco de dados.

## 1. Criar o banco no Supabase
1. Crie um projeto em https://supabase.com/.
2. Abra **SQL Editor**.
3. Cole e execute todo o conteúdo de `supabase.sql`.
4. Em **Project Settings > API**, copie a **Project URL** e a chave **anon/public**.

## 2. Configurar o aplicativo
Abra `index.html` e substitua:
- `COLE_AQUI_A_URL_DO_SUPABASE` pela Project URL.
- `COLE_AQUI_A_CHAVE_ANON_PUBLICA` pela chave anon/public.

A chave anon/public pode estar no frontend; nunca coloque a `service_role` key no HTML.

## 3. Testar
Abra `index.html` em um navegador com internet. Crie um grupo com pelo menos 3 participantes. O app mostrará:
- um código privado do organizador;
- um link individual por participante.

Guarde o código de organizador. Envie cada link somente ao participante correspondente. Clique em **Realizar sorteio secreto**. Cada participante abre o próprio link para ver quem tirou.

## 4. Publicar e compartilhar
Publique `index.html` em um serviço de hospedagem estática, como Vercel (https://vercel.com/) ou Netlify (https://www.netlify.com/). Depois de publicado, os links individuais serão criados usando o endereço público do aplicativo.

## Segurança e limitações
- O banco não permite leitura direta das tabelas pelo navegador; os resultados são entregues por uma função que valida um token individual.
- O código do organizador é secreto e permite realizar o sorteio uma única vez.
- Não compartilhe o código do organizador.
- O link individual funciona como uma credencial: quem tiver o link poderá ver aquele resultado. Envie-o em particular.
- O protótipo não tem login, recuperação de links nem painel para editar/apagar grupos.
- Antes de usar com dados reais, revise as políticas e funções do projeto e teste com um grupo fictício.
