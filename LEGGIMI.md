# Presente – guida all'installazione (versione gratuita)

Presente è un'app per iPhone ispirata a BePresent, per uso personale.
Ha sessioni di focus, XP, streak, missioni giornaliere e una lega settimanale con 19 avversari simulati.
Non blocca le app in modo forzato: con un'automazione di Comandi Rapidi compare ogni volta che apri un'app che vuoi limitare.

Ti serve: un PC Windows, l'iPhone con il cavo, un account GitHub gratuito e il tuo Apple ID normale.

---

## 1. Compila l'app su GitHub (una volta sola, ~10 minuti)

1. Crea un account su github.com, se non ce l'hai.
2. Clicca **New repository**, chiamalo `presente` e scegli **Public**: per i repository pubblici le macchine Mac di GitHub sono gratuite. Nel codice non c'è nulla di personale.
3. Nella pagina del repository clicca **uploading an existing file**. Trascina **tutto il contenuto** della cartella `Presente` (non la cartella stessa), poi **Commit changes**.
   - Controlla che sia stata caricata anche la cartella `.github`. Se manca, vai su **Actions → set up a workflow yourself**, incolla il contenuto di `.github/workflows/build.yml` e salva.
4. Vai sulla scheda **Actions**. La compilazione parte da sola, altrimenti apri «Compila Presente» e clicca **Run workflow**.
5. Dopo circa 5–10 minuti compare la spunta verde. Apri l'esecuzione e scarica **Presente-ipa** in fondo alla pagina: è uno zip che contiene `Presente.ipa`.

Se compare una X rossa, apri il passaggio fallito e copia l'errore: si sistema in fretta.

## 2. Installa l'app sull'iPhone con Sideloadly

1. Sul PC installa **iTunes** e **iCloud** nelle versioni scaricate dal sito Apple, non dal Microsoft Store. Poi installa **Sideloadly** (sideloadly.io).
2. Collega l'iPhone con il cavo e conferma «Autorizza questo computer».
3. Apri Sideloadly, trascina dentro `Presente.ipa`, inserisci il tuo Apple ID e premi **Start**. Se te lo chiede, inserisci la password e il codice di verifica.
4. Sull'iPhone:
   - **Impostazioni → Privacy e sicurezza → Modalità sviluppatore**: attivala. Il telefono si riavvia.
   - **Impostazioni → Generali → VPN e gestione dispositivi**: tocca il tuo Apple ID e scegli **Autorizza**.
5. Apri Presente.

**Limite dell'account gratuito:** l'app scade dopo 7 giorni. Per rinnovarla rifai il passo 3: i dati restano, purché tu non elimini l'app. Sideloadly può anche rinnovarla in automatico via Wi‑Fi se lasci il PC acceso (opzione «Auto-refresh»).

## 3. Collega le app con Comandi Rapidi

Le istruzioni passo passo sono anche dentro l'app: Profilo → Configura Comandi Rapidi.

Per ogni app da limitare (es. Instagram):

1. Comandi Rapidi → **Automazione** → **+** → **App** → scegli Instagram → **È aperta** → **Esegui subito** → Avanti.
2. **Nuovo comando rapido vuoto** e aggiungi queste azioni:
   - **Controlla app** (di Presente), con nome `Instagram`
   - **Se** «Risultato» **è vero**
     - **Intervieni su app** (di Presente), con nome `Instagram`
   - Fine Se
3. Prova ad aprire Instagram: deve comparire Presente con la schermata «Respira».

Se l'azione «Intervieni su app» non compare, usa al suo posto **Apri URL** con `presente://intercept?app=Instagram`.

## Come funziona il gioco

| Azione | XP |
|---|---|
| Blocco rapido completato | +5 ogni 30 minuti |
| Sessione programmata completata | +1 / +10 / +25 (in base alla durata) |
| «Non mi serve» / «Torna al focus» | +2 |
| Missione del giorno completata | +15 |
| Interrompere una sessione | −20 e giornata persa |
| Superare il limite di aperture | −5 e giornata persa |
| Riparare la streak | −100 |

- **Streak:** cresce ogni giorno in cui non interrompi sessioni e non superi i limiti di aperture.
- **Lega:** ogni settimana (lunedì–domenica) sfidi 19 avversari simulati. I primi 5 salgono di lega, gli ultimi 5 scendono. Le leghe sono 10, dal Bronzo al Diamante, e gli avversari diventano più forti a ogni lega.
- **Durante una sessione**, se apri un'app collegata Presente ti propone di tornare al focus. Puoi interrompere la sessione, ma paghi la penalità.

## Struttura del progetto

```
project.yml                  configurazione del progetto (XcodeGen)
.github/workflows/build.yml  compilazione automatica su GitHub
Presente/App                 avvio dell'app
Presente/Model               dati, XP, streak, lega, notifiche
Presente/Views               schermate
Presente/Intents             azioni per Comandi Rapidi
```
