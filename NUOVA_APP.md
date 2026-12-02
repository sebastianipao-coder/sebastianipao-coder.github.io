# Come collegare una nuova app a "Le mie app"

Sito: https://sebastianipao-coder.github.io/ (questo repo). Ogni app vive nello stesso dominio in un suo repo
(es. repo `sebastianipao-coder/garage` → https://sebastianipao-coder.github.io/garage/).
Account e permessi: Supabase, progetto "garage" (ref `jbfuaxwusglfgikjtdqa`).

## 1. Repo e pagina
- Nuovo repo pubblico `sebastianipao-coder/<nome>` con GitHub Pages dal branch main → `/<nome>/`.
- Una pagina `index.html` + `manifest` + icone `icon-180.png`, `icon-192.png`, `icon-512.png`.
- Prima di `</body>`: `<script src="/hub-back.js" defer></script>` (pulsante "‹ App" per tornare indietro).
- Se ha un service worker: scope solo sulla sua cartella e, all'attivazione, cancellare **solo le proprie cache**
  (prefisso tipo `<nome>-v1`), perché tutte le app condividono il dominio.
- Stile Apple, chiaro/scuro automatico, pensato prima per iPhone.

## 2. Login
- supabase-js 2.45.4 con URL e chiave anon del progetto "garage" (stessi di `config.js` di Garage),
  `persistSession: true` e **chiave di sessione predefinita**: così chi è entrato in "Le mie app" è già dentro.
- All'avvio: `rpc("hub_io")` → `{ approvato, admin, sede, apps[], garage }`.
  Se `apps` non contiene l'app → mostrare "Non hai accesso" con il pulsante "‹ App".

## 3. Permessi (database)
- Aggiungere il nome dell'app all'elenco ammesso in `public.hub_imposta`
  (oggi: `'garage','prenotazioni','giornate','budget','creme','ordini'`) e, se serve, in `hub_io` per gli admin.
- In questo repo, `index.html`: aggiungere l'app all'elenco `APPS` (id, nome, desc, url, icona).
  L'interruttore in Permessi compare da solo.
- Regole RLS di ogni tabella della nuova app:
  - `public.hub_puo('<nome>')` → la persona ha l'app;
  - `public.pv_ok(sede)` → può vedere/modificare i dati di quel punto vendita
    (sede null in `hub_permessi` = tutti; altrimenti solo la sua: BO, EP, PE, RU, SB);
  - `public.hub_is_admin()` → amministratore di "Le mie app".
- Dati che il gestore non deve vedere: niente lettura diretta della tabella, ma una funzione
  `security definer` che restituisce solo i campi permessi (come `gestore_dati` in Garage).

## 4. Niente sovrascritture
- Ogni dato porta la sua `sede`.
- Le modifiche mandano **solo i campi cambiati** e il server li unisce (`data = data || patch`).
- Check, movimenti, richieste: **un record nuovo** ogni volta, mai riscrivere quello di un altro.
- Quantità di magazzino: sempre **per differenza** (+/−) dentro una funzione, mai il totale dal telefono.

## 5. Notifiche
- Funzione Supabase `notifiche` (Web Push, gratis). Dall'app: `POST /functions/v1/notifiche`
  con `{ alert: { title, body, url } }` → arriva agli amministratori che hanno attivato la campanella in Garage.

## File utili in questo repo
`permessi.sql`, `punti_vendita.sql`, `officina.sql`, `hub-back.js`, `index.html` (elenco APPS e Permessi).
