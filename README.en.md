# Outage 3.1 → Telegram

[Українською](README.md)

Checks the DTEK Kyiv-oblast schedule for queue 3.1 every 15 minutes and sends to Telegram:

- **Schedule**: one message per day: a new day (🆕 tomorrow), a change (✏️, with "· було …" next to each changed outage), possible outages only (🟡). A photo (the DTEK table) goes with the first message.
- **Morning digest** ☀️ "Графік на сьогодні" at the first run after `DIGEST_HOUR` (default 07:00), unless a message with the same schedule went out in the last 3 hours.
- **Reminder** before each outage, including ones that run past midnight: a fallback here. If another notifier of yours sends it 45 min before, this bot sends its own only when that one is silent (its healthchecks.io badge is `down` or can't be read). Needs the secret `NAS_BADGE_URL`: the JSON badge link of that check. Without it the reminder is off.
- Messages between 23:00 and 07:00 arrive **silently** (no sound).
- **Alert if the data source breaks** (no updates for 3+ hours, DTEK's site blocks the parser, or the data has no schedule for the queue) and a follow-up when it recovers. Silence never means "no changes" while the data is broken.
- **Calendar** `outage.ics`: outages appear as events in iPhone/Mac Calendar, with an alarm 30 minutes before. History is kept for 2 weeks.

## Calendar subscription
URL: `webcal://raw.githubusercontent.com/mxtymoshyk/outage-kyiv-oblast-3-1/data/outage.ics`
(the older address with `/main/` works too)

- **iPhone:** Settings → Apps → Calendar → Calendar Accounts → Add Account → Other → Add Subscribed Calendar → paste the URL → Next → turn **off** "Remove Alerts" → Save.
- **Mac:** Calendar → File → New Calendar Subscription → URL → Location **iCloud** (it then shows up on iPhone too) → Auto-refresh: every 15 minutes → uncheck Alerts under Remove.

Data: [outage-data-ua](https://github.com/Baskerville42/outage-data-ua), a mirror of dtek-krem.com.ua that updates every few minutes. **If the mirror breaks** (stale, empty, or unreachable), the bot reads dtek-krem.com.ua itself with a headless browser (Playwright with the Chrome that GitHub's runners already have; takes up to a minute). The message then says "ДТЕК (напряму з сайту)" and comes with the bot's own picture.

## Setup
1. Telegram: @BotFather → `/newbot` → token.
2. Send the bot a message, then open `https://api.telegram.org/bot<TOKEN>/getUpdates` and copy `chat.id`.
3. Repo → Settings → Secrets and variables → Actions: add `TG_TOKEN` and `TG_CHAT_ID`. For several recipients, separate the IDs with commas: `123456789,987654321`. Each person must press Start in the bot first.
4. Actions → "Outage schedule → Telegram" → Run workflow.
5. Optional dead-man's switch: create a check on healthchecks.io (period 15 min, grace 20 min) and add its ping URL as the secret `HC_PING_URL`. Every run pings it (`/fail` when the run fails), so you hear when runs stop or break.

## Settings (`env:` in `.github/workflows/outage.yml`)
| Variable | Default | What it does |
|---|---|---|
| `GROUP` | `GPV3.1` | Queue |
| `REMIND_MIN` | `60` | How many minutes before an outage to send the reminder (`0` = off) |
| `MONITOR_BADGE_URL` (secret `NAS_BADGE_URL`) | empty | healthchecks.io JSON badge of the other notifier: the reminder goes out only when it's `down` (empty = always) |
| `QUIET` | `23-7` | Hours when messages arrive without sound (empty = always with sound) |

## Branches
- `main`: the code. `state.json` and `outage.ics` here are copies that change only with the schedule, for readers of the older addresses.
- `data`: the bot's current `state.json` and `outage.ics`, one commit that every run replaces (`state_sync.sh`).

## Legend
Image: `gpv-3-1-emergency.png` from the same mirror commit as the data (day table + legend). If the mirror drops this image, the bot draws its own from the data (`fonts/`: IBM Plex Sans, OFL), and only after that falls back to the mirror's full table.

## Tests
`python3 -m unittest discover -s tests -v`: the main scenarios (new day, change, possible outages only, manual run, reminders including past midnight, data-source alerts, failed delivery, calendar). They run in Actions before every check.
