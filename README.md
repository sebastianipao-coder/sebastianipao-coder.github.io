# Le mie app

Schermata iniziale con tutte le app: https://sebastianipao-coder.github.io/

Aggiungila alla schermata Home dell'iPhone (Safari → Condividi → Aggiungi alla schermata Home) e da lì apri Garage, Prenotazioni, Giornate, Budget, Creme e Ordini.
Ogni app aperta da qui mostra in alto il pulsante "‹ App" per tornare indietro (file `hub-back.js`).
Si entra con lo stesso account di Garage. Chi si registra resta "in attesa" finché un amministratore
non lo accetta dalla sezione **Permessi** e sceglie le app (Garage con ruolo/punto vendita, Prenotazioni, Giornate, Budget, Creme, Ordini).
Budget, Giornate e Creme controllano il permesso anche sul database; Prenotazioni usa ancora il suo codice comune.
Tabelle e funzioni: `permessi.sql`.

## Punti vendita e dati
Ogni persona ha un punto vendita (BO, EP, PE, RU, SB) oppure "tutti". Con un punto vendita è gestore:
in ogni app vede e modifica solo i dati di quel punto vendita (regola sul database: `pv_ok(sede)`).
Le modifiche non si sovrascrivono: si salvano solo i campi cambiati, i check aggiungono problemi senza
cancellare quelli degli altri, km e date possono solo andare avanti, il magazzino si scarica per differenza.
Vedi `punti_vendita.sql`.

## Creme
App `creme` (repo sebastianipao-coder/creme): chi ha "tutti i punti vendita" lavora come magazzino centrale
(produzione, consegne, storni), il gestore vede solo il suo punto vendita (richieste, conteggi, scarti).
Database e aggiornamento di `hub_imposta`/`hub_io`: `creme.sql` nel repo dell'app.

## Ordini
App `ordini` (cartella `ordini/` di questo repo): fornitori e prodotti con la scorta da raggiungere per
l'ordine della domenica (tutti i fornitori) e del mercoledì (solo chi ha l'interruttore attivo).
Scrivi quanti pezzi hai e l'app ti dice quanti ordinarne per fornitore (scorta − pezzi, mai sotto zero).
I conteggi non vengono salvati. Database: `ordini/ordini.sql`.
