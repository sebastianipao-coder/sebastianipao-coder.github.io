-- App "ordini": fornitori e prodotti con le scorte da raggiungere.
-- Tutti i fornitori ordinano la domenica; alcuni anche il mercoledì.
-- Quanto ordinare = scorta da raggiungere − pezzi che ho (mai sotto zero), calcolato nell'app.
-- I conteggi non vengono salvati: le caselle ripartono vuote a ogni ordine.
-- sede: BO/EP/PE/RU/SB, oppure null = dati di chi ha "tutti i punti vendita".

create table if not exists public.ordini_fornitori (
  id uuid primary key default gen_random_uuid(),
  sede text check (sede in ('BO','EP','PE','RU','SB')),
  nome text not null check (length(trim(nome)) > 0),
  mercoledi boolean not null default false,
  posizione integer not null default 0,
  creato timestamptz not null default now(),
  creato_da uuid default auth.uid(),
  aggiornato timestamptz not null default now()
);

create table if not exists public.ordini_prodotti (
  id uuid primary key default gen_random_uuid(),
  fornitore_id uuid not null references public.ordini_fornitori(id) on delete cascade,
  sede text check (sede in ('BO','EP','PE','RU','SB')),
  nome text not null check (length(trim(nome)) > 0),
  scorta_domenica numeric not null default 0 check (scorta_domenica >= 0),
  scorta_mercoledi numeric not null default 0 check (scorta_mercoledi >= 0),
  posizione integer not null default 0,
  creato timestamptz not null default now(),
  creato_da uuid default auth.uid(),
  aggiornato timestamptz not null default now()
);
create index if not exists ordini_prodotti_fornitore on public.ordini_prodotti (fornitore_id);

-- il prodotto prende sempre la sede del suo fornitore; data di modifica aggiornata dal server
create or replace function private.ordini_prodotto_sede() returns trigger language plpgsql set search_path to '' as $$
begin
  select f.sede into new.sede from public.ordini_fornitori f where f.id = new.fornitore_id;
  new.aggiornato := now();
  return new;
end $$;
drop trigger if exists ordini_prodotto_sede on public.ordini_prodotti;
create trigger ordini_prodotto_sede before insert or update on public.ordini_prodotti
  for each row execute function private.ordini_prodotto_sede();

create or replace function private.ordini_aggiornato() returns trigger language plpgsql set search_path to '' as $$
begin new.aggiornato := now(); return new; end $$;
drop trigger if exists ordini_fornitore_agg on public.ordini_fornitori;
create trigger ordini_fornitore_agg before update on public.ordini_fornitori
  for each row execute function private.ordini_aggiornato();

-- se cambia la sede di un fornitore, i suoi prodotti la seguono
create or replace function private.ordini_fornitore_sede() returns trigger language plpgsql set search_path to '' as $$
begin
  if new.sede is distinct from old.sede then
    update public.ordini_prodotti set sede = new.sede where fornitore_id = new.id;
  end if;
  return new;
end $$;
drop trigger if exists ordini_fornitore_sede on public.ordini_fornitori;
create trigger ordini_fornitore_sede after update on public.ordini_fornitori
  for each row execute function private.ordini_fornitore_sede();

alter table public.ordini_fornitori enable row level security;
alter table public.ordini_prodotti enable row level security;

drop policy if exists ordini_forn_tutto on public.ordini_fornitori;
create policy ordini_forn_tutto on public.ordini_fornitori for all to authenticated
  using (public.hub_puo('ordini') and coalesce(public.pv_ok(sede), false))
  with check (public.hub_puo('ordini') and coalesce(public.pv_ok(sede), false));

drop policy if exists ordini_prod_tutto on public.ordini_prodotti;
create policy ordini_prod_tutto on public.ordini_prodotti for all to authenticated
  using (public.hub_puo('ordini') and coalesce(public.pv_ok(sede), false))
  with check (public.hub_puo('ordini') and coalesce(public.pv_ok(sede), false));

grant select, insert, update, delete on public.ordini_fornitori, public.ordini_prodotti to authenticated;

-- "ordini" tra le app ammesse (Permessi) e tra quelle che gli amministratori hanno sempre
create or replace function public.hub_imposta(p_user uuid, p_approvato boolean, p_apps text[], p_sede text, p_ruolo_garage text default null)
 returns void language plpgsql security definer set search_path to '' as $function$
declare v_apps text[]; v_admin boolean;
begin
  if not public.hub_is_admin() then raise exception 'non autorizzato'; end if;
  if p_user = auth.uid() and not p_approvato then raise exception 'non puoi togliere l''accesso a te stesso'; end if;
  if p_sede is not null and p_sede not in ('BO','EP','PE','RU','SB') then raise exception 'punto vendita non valido'; end if;
  select coalesce(admin, false) into v_admin from private.hub_permessi where user_id = p_user;
  if coalesce(v_admin, false) then p_sede := null; p_ruolo_garage := 'admin'; end if;
  select coalesce(array_agg(distinct a), '{}') into v_apps from unnest(coalesce(p_apps, '{}')) a where a in ('garage','prenotazioni','giornate','budget','creme','ordini');
  if not p_approvato then v_apps := '{}'; end if;
  insert into private.hub_permessi (user_id, approvato, apps, sede, aggiornato) values (p_user, p_approvato, v_apps, p_sede, now())
  on conflict (user_id) do update set approvato = excluded.approvato, apps = excluded.apps, sede = excluded.sede, aggiornato = now();
  perform private.allinea_garage(p_user, 'garage' = any(v_apps), p_sede, p_ruolo_garage);
end $function$;

create or replace function public.hub_io() returns jsonb language sql stable security definer set search_path to '' as $function$
  select jsonb_build_object(
    'email', (select email from auth.users where id = auth.uid()),
    'approvato', coalesce(p.approvato, false) or m.user_id is not null,
    'admin', coalesce(p.admin and p.approvato, false),
    'sede', coalesce(p.sede, m.sede),
    'apps', (select coalesce(array_agg(distinct a), '{}') from unnest(
              case when coalesce(p.approvato, false) then case when p.admin then array['prenotazioni','giornate','budget','creme','ordini'] else p.apps end else '{}'::text[] end
              || case when m.user_id is not null then array['garage'] else '{}'::text[] end) a
              where a <> 'garage' or m.user_id is not null),
    'garage', case when m.user_id is null then null else jsonb_build_object('ruolo', m.ruolo, 'sede', m.sede) end)
  from (select auth.uid() as uid) x
  left join private.hub_permessi p on p.user_id = x.uid
  left join public.membri m on m.user_id = x.uid
  where x.uid is not null;
$function$;

-- Fornitori di partenza (sede null = "tutti i punti vendita")
insert into public.ordini_fornitori (sede, nome, mercoledi, posizione, creato_da)
select null, v.nome, v.mer, v.pos, null from (values
  ('Roger food/casaro', true, 1), ('Fabry frutta', true, 2), ('Granopuro', true, 3),
  ('Granopuro bibite', false, 4), ('Laura catering', false, 5), ('Gamba', false, 6)) v(nome, mer, pos)
where not exists (select 1 from public.ordini_fornitori);

-- Unità di ogni prodotto (pz, coppie, conf., cartoni...): scorta, conteggio e ordine sono nella stessa unità
alter table public.ordini_prodotti add column if not exists unita text not null default 'pz' check (length(trim(unita)) between 1 and 20);

-- Nota libera per prodotto (es. "il cartone è da 5 sacchi"), mostrata in Ordine, Riepilogo e Prodotti
alter table public.ordini_prodotti add column if not exists nota text check (nota is null or length(nota) <= 200);

-- "Va bene a 0": il prodotto resta a 0 apposta e non compare tra quelli da sistemare
alter table public.ordini_prodotti add column if not exists controllato boolean not null default false;
