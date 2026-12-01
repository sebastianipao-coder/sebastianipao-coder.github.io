# Le mie app

Schermata iniziale con tutte le app: https://sebastianipao-coder.github.io/

Aggiungila alla schermata Home dell'iPhone (Safari → Condividi → Aggiungi alla schermata Home) e da lì apri Garage, Prenotazioni, Giornate e Budget.
Ogni app aperta da qui mostra in alto il pulsante "‹ App" per tornare indietro (file `hub-back.js`).
Si entra con lo stesso account di Garage. Chi si registra resta "in attesa" finché un amministratore
non lo accetta dalla sezione **Permessi** e sceglie le app (Garage con ruolo/punto vendita, Prenotazioni, Giornate, Budget).
Budget e Giornate controllano il permesso anche sul database; Prenotazioni usa ancora il suo codice comune.
Tabelle e funzioni: `permessi.sql`.
