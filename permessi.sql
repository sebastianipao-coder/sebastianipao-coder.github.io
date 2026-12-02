-- Permessi di "Le mie app" (stesso progetto Supabase di Garage).
-- Chi si registra resta "in attesa" finché un amministratore non lo accetta e sceglie le app.
-- Garage continua a usare la tabella public.membri (amministratore o gestore di un punto vendita).

create table if not exists private.hub_permessi (
  user_id uuid primary key references auth.users(id) on delete cascade,
  approvato boolean not null default false,
  admin boolean not null default false,
  apps text[] not null default '{}',
  aggiornato timestamptz not null default now()
);
revoke all on private.hub_permessi from anon, authenticated;

create or replace function public.hub_is_admin() returns boolean
language sql stable security definer set search_path to '' as $$
  select coalesce((select admin and approvato from private.hub_permessi where user_id = auth.uid()), false);
$$;

-- può usare l'app? (Budget e Giornate lo controllano sul database)
create or replace function public.hub_puo(p_app text) returns boolean
language sql stable security definer set search_path to '' as $$
  select coalesce((select approvato and (admin or p_app = any(apps)) from private.hub_permessi where user_id = auth.uid()), false);
$$;

-- cosa vede l'utente collegato
create or replace function public.hub_io() returns jsonb
language sql stable security definer set search_path to '' as $$
  select jsonb_build_object(
    'email', (select email from auth.users where id = auth.uid()),
    'approvato', coalesce(p.approvato, false) or m.user_id is not null,
    'admin', coalesce(p.admin and p.approvato, false),
    'apps', case when coalesce(p.approvato, false) then
              case when p.admin then array['prenotazioni','giornate','budget'] else p.apps end
            else '{}'::text[] end,
    'garage', case when m.user_id is null then null else jsonb_build_object('ruolo', m.ruolo, 'sede', m.sede) end)
  from (select auth.uid() as uid) x
  left join private.hub_permessi p on p.user_id = x.uid
  left join public.membri m on m.user_id = x.uid
  where x.uid is not null;
$$;

-- elenco persone (solo amministratori)
create or replace function public.hub_lista()
returns table(id uuid, email text, creato timestamptz, ultimo_accesso timestamptz, approvato boolean, admin boolean, apps text[], garage text, sede text)
language plpgsql stable security definer set search_path to '' as $$
begin
  if not public.hub_is_admin() then raise exception 'non autorizzato'; end if;
  return query select u.id, u.email::text, u.created_at, u.last_sign_in_at,
      coalesce(p.approvato, false) or m.user_id is not null, coalesce(p.admin, false), coalesce(p.apps, '{}'), m.ruolo, m.sede
    from auth.users u left join private.hub_permessi p on p.user_id = u.id left join public.membri m on m.user_id = u.id
    order by (coalesce(p.approvato, false) or m.user_id is not null), u.created_at desc;
end $$;

-- accetta / modifica / togli accesso
create or replace function public.hub_imposta(p_user uuid, p_approvato boolean, p_apps text[], p_garage text, p_sede text)
returns void language plpgsql security definer set search_path to '' as $$
declare v_apps text[];
begin
  if not public.hub_is_admin() then raise exception 'non autorizzato'; end if;
  if p_user = auth.uid() and not p_approvato then raise exception 'non puoi togliere l''accesso a te stesso'; end if;
  select coalesce(array_agg(distinct a), '{}') into v_apps from unnest(coalesce(p_apps, '{}')) a where a in ('prenotazioni', 'giornate', 'budget');
  if not p_approvato then v_apps := '{}'; end if;
  insert into private.hub_permessi (user_id, approvato, apps, aggiornato) values (p_user, p_approvato, v_apps, now())
  on conflict (user_id) do update set approvato = excluded.approvato, apps = excluded.apps, aggiornato = now();

  -- Garage
  if not p_approvato then p_garage := 'nessuno'; end if;
  if p_garage is null then return; end if;
  if p_garage not in ('admin', 'gestore', 'nessuno') then raise exception 'ruolo Garage non valido'; end if;
  if p_garage = 'gestore' and coalesce(p_sede, '') not in ('BO', 'EP', 'PE', 'RU', 'SB') then raise exception 'scegli il punto vendita'; end if;
  if p_garage <> 'admin' and (select count(*) from public.membri where ruolo = 'admin' and user_id <> p_user) = 0 then
    raise exception 'Garage deve avere almeno un amministratore';
  end if;
  if p_garage = 'nessuno' then
    delete from public.membri where user_id = p_user;
  else
    insert into public.membri (user_id, ruolo, sede) values (p_user, p_garage, case when p_garage = 'gestore' then p_sede end)
    on conflict (user_id) do update set ruolo = excluded.ruolo, sede = excluded.sede;
    delete from private.utenti_categoria where user_id = p_user;
  end if;
end $$;

revoke all on function public.hub_is_admin(), public.hub_puo(text), public.hub_io(), public.hub_lista(),
  public.hub_imposta(uuid, boolean, text[], text, text) from public, anon;
grant execute on function public.hub_is_admin(), public.hub_puo(text), public.hub_io(), public.hub_lista(),
  public.hub_imposta(uuid, boolean, text[], text, text) to authenticated;

-- Budget e Giornate: dati solo per chi ha il permesso
drop policy if exists app_dati_proprietario on public.app_dati;
create policy app_dati_proprietario on public.app_dati for all to authenticated
  using (user_id = auth.uid() and public.hub_puo(app))
  with check (user_id = auth.uid() and public.hub_puo(app));

-- Garage → Utenti: mostra chi ha Garage e chi non è ancora stato sistemato da "Le mie app"
create or replace function public.utenti_lista()
 returns table(id uuid, email text, ultimo_accesso timestamptz, ruolo text, sede text)
 language plpgsql stable security definer set search_path to '' as $$
begin
  if not public.is_admin() then raise exception 'non autorizzato'; end if;
  return query select u.id, u.email::text, u.last_sign_in_at, coalesce(m.ruolo, c.categoria), m.sede
    from auth.users u left join public.membri m on m.user_id = u.id left join private.utenti_categoria c on c.user_id = u.id
    left join private.hub_permessi p on p.user_id = u.id
    where m.user_id is not null or (p.user_id is null and c.categoria is null)
    order by u.created_at;
end $$;

-- Aggiornamento: l'elenco delle app ammesse ora comprende anche 'creme'
-- (hub_imposta e hub_io aggiornate in creme.sql del repo creme).

-- Aggiornamento: aggiunta anche 'ordini' (hub_imposta e hub_io aggiornate in ordini/ordini.sql).
