# Kibi stats (Cloudflare Worker + D1)

Anonymous usage numbers for the owner's page **halopro.xyz/tama**: how many phones, how long people
play, and each phone's pets, coins, games and purchases. No names, emails or Apple IDs: each phone
is a random install number that changes when someone uses Settings › Delete all my data (which
also deletes that phone's rows here).

## Set it up once (Cloudflare website, as for Jero)

1. **Database.** dash.cloudflare.com › Storage & databases › D1 SQL database › Create. Name it `tama-stats`.
   (The tables create themselves on the first request: nothing to paste.)
2. **Worker.** Workers & Pages › Create › Create Worker. Name it `tama-stats`, Deploy, then **Edit code**:
   replace everything with the contents of `worker.js` and Deploy.
3. **Connect them.** The worker › Settings › Bindings › Add › **D1 database**. Variable name `DB`, pick `tama-stats`.
4. **Password for the page.** Same Settings page › Variables and Secrets › Add › type **Secret**, name `ADMIN_KEY`,
   value: a long password of your own (a password manager makes one). Deploy.
5. Optional: another Secret, `APP_KEY`, any random string, to keep casual noise out (the app sends it).
6. **Copy the worker's address** (like `https://tama-stats.yourname.workers.dev`) and check
   `https://…workers.dev/tama/health` says `{"ok":true}`.
7. **GitHub** (ralphgeb/Bounce › Settings › Secrets and variables › Actions › New repository secret):
   - `TAMA_STATS_URL` = the worker's address (no slash at the end)
   - `TAMA_STATS_KEY` = the same value as `APP_KEY` (skip if you didn't set one)

The next TestFlight build reports in. Until `TAMA_STATS_URL` exists, the app sends nothing.

Open **halopro.xyz/kibi**, paste the worker's address and the `ADMIN_KEY` password once (they stay in
that browser only).

## What a phone sends

At most every 10 minutes while open, and when it goes to the background:
- install number, app version and build, iPhone/iPad model, iOS version, language, region, TestFlight or App Store
- minutes played and app opens per day
- a snapshot: generation and eggs laid, the current pet (species, stage, age, care mistakes, health,
  powers), pets in the album, coins, energy, streak, steps today, games played/won and best scores,
  hats/toys/powers owned, coin packs bought, Kibi Plus on or off, friends, widget added, notifications on

People can turn it off in Settings › Share anonymous stats.

## Play dates

The same worker also passes play dates between phones, so both phones see one:
- `POST /tama/playdate` `{to, card}`: the phone that scanned a friend's code leaves its pet's card
  (name, animal, stage, hat, and its own mailbox code) in the friend's mailbox (`to`, a random code
  in their QR code). At most 30 cards wait per mailbox; anything older than two weeks is deleted.
- `POST /tama/playdate/inbox` `{box}`: a phone picks up its cards; they're deleted as they go.

Play dates need the updated worker (build 111 and later): until it's deployed, only the phone that
scans sees the play date, as before.

## Costs

The free Cloudflare plan (100,000 requests and 5 GB of D1 a day) is far more than this needs.

## Updating the worker

When `worker.js` changes (for example taps per day and each phone's last visit, added in build 108,
and play dates, added in build 111),
open the worker on Cloudflare › **Edit code**, replace everything with the new `worker.js`, and
Deploy. The new tables and columns create themselves on the next request; nothing is lost.
