-- Roda play-along: catálogo, faixas, alunos e acesso pago (Hotmart)

-- Gêneros
create table public.generos (
  id          smallint generated always as identity primary key,
  nome        text not null unique,
  cor         text not null default '#888888',
  ordem       smallint not null default 0
);
insert into public.generos (nome, cor, ordem) values
  ('Choro','#d23f2b',1),('Samba','#0b7f81',2),('Bossa Nova','#3a6fd8',3),('Baião','#e08a00',4),
  ('Forró','#a0632a',5),('Xote','#2f8f3a',6),('Frevo','#e0679a',7),('Maxixe','#6a4fc9',8),
  ('Samba-canção','#1f5f8b',9),('MPB','#7a7a2a',10),('Outro','#888888',99);

-- Músicas
create table public.musicas (
  id          uuid primary key default gen_random_uuid(),
  titulo      text not null,
  autor       text,
  genero_id   smallint not null references public.generos(id),
  bpm         smallint check (bpm between 30 and 300),
  tom         text,
  gratuita    boolean not null default false,  -- aberta a quem não assina (amostra)
  publicada   boolean not null default false,  -- rascunho até você publicar
  criada_em   timestamptz not null default now()
);
create index on public.musicas (genero_id) where publicada;

-- Faixas (uma por instrumento); o áudio fica no bucket privado "faixas"
create table public.faixas (
  id          uuid primary key default gen_random_uuid(),
  musica_id   uuid not null references public.musicas(id) on delete cascade,
  instrumento text not null,
  arquivo     text not null,                   -- caminho no bucket: <musica_id>/<instrumento>.webm
  ordem       smallint not null default 0
);
create index on public.faixas (musica_id);

-- Administradores (você)
create table public.admins (
  user_id uuid primary key references auth.users(id) on delete cascade
);

-- Acesso vendido pelo Hotmart, por e-mail (o aluno pode comprar antes de criar a conta)
create table public.assinaturas (
  email         text primary key,
  status        text not null,                 -- ativa | cancelada | reembolsada | atrasada
  produto       text,
  transacao     text,
  valida_ate    timestamptz,                   -- null = sem data de fim
  atualizada_em timestamptz not null default now()
);

-- Registro bruto dos avisos do Hotmart (para auditoria)
create table public.hotmart_eventos (
  id          bigint generated always as identity primary key,
  evento      text,
  email       text,
  payload     jsonb not null,
  recebido_em timestamptz not null default now()
);

-- Funções de permissão
create or replace function public.e_admin() returns boolean
language sql stable security definer set search_path = public as $$
  select exists (select 1 from admins where user_id = auth.uid())
$$;

create or replace function public.tem_acesso() returns boolean
language sql stable security definer set search_path = public as $$
  select e_admin() or exists (
    select 1 from assinaturas a
    where a.email = lower(auth.jwt() ->> 'email')
      and a.status = 'ativa'
      and (a.valida_ate is null or a.valida_ate > now())
  )
$$;

-- Segurança por linha
alter table public.generos         enable row level security;
alter table public.musicas         enable row level security;
alter table public.faixas          enable row level security;
alter table public.admins          enable row level security;
alter table public.assinaturas     enable row level security;
alter table public.hotmart_eventos enable row level security;

-- Catálogo visível a todos (inclusive sem login), para a vitrine
create policy "generos: leitura"  on public.generos for select using (true);
create policy "musicas: leitura"  on public.musicas for select using (publicada or e_admin());
create policy "faixas: leitura"   on public.faixas  for select using (
  exists (select 1 from musicas m where m.id = musica_id and (m.publicada or e_admin())));

-- Só o admin edita
create policy "generos: admin" on public.generos for all using (e_admin()) with check (e_admin());
create policy "musicas: admin" on public.musicas for all using (e_admin()) with check (e_admin());
create policy "faixas: admin"  on public.faixas  for all using (e_admin()) with check (e_admin());

-- Cada aluno vê só a própria assinatura; o admin vê todas
create policy "assinaturas: propria" on public.assinaturas for select
  using (email = lower(auth.jwt() ->> 'email') or e_admin());
create policy "admins: proprio" on public.admins for select using (user_id = auth.uid());
create policy "eventos: admin" on public.hotmart_eventos for select using (e_admin());

-- Armazenamento: bucket privado; o ÁUDIO só sai para quem tem acesso
-- (ou para músicas marcadas como gratuitas)
insert into storage.buckets (id, name, public) values ('faixas','faixas', false)
  on conflict (id) do nothing;

create policy "faixas: ouvir" on storage.objects for select using (
  bucket_id = 'faixas' and (
    public.tem_acesso() or exists (
      select 1 from public.musicas m
      where m.id::text = (storage.foldername(name))[1] and m.publicada and m.gratuita)));
create policy "faixas: admin envia"   on storage.objects for insert with check (bucket_id = 'faixas' and public.e_admin());
create policy "faixas: admin altera"  on storage.objects for update using (bucket_id = 'faixas' and public.e_admin());
create policy "faixas: admin apaga"   on storage.objects for delete using (bucket_id = 'faixas' and public.e_admin());
