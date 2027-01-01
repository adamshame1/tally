# Claude connector

Tell Claude what you ate, and it appears in the Tally app the next time you open it. It runs on your own free Cloudflare account.

## Set it up once

1. **Make it.** Sign in at [cloudflare.com](https://dash.cloudflare.com/sign-up) (free), then press this button. Connect your GitHub when asked,
   leave the suggested names, and press Create and deploy.

   [![Deploy to Cloudflare](https://deploy.workers.cloudflare.com/button)](https://deploy.workers.cloudflare.com/?url=https://github.com/adamshame1/tally/tree/main/Connector)

2. **Get your private link.** On your iPhone, open the new Worker's address (it ends in `.workers.dev`), tap **Make my private link**, then **Copy link**.
3. **Connect the app.** In Tally, open Settings > Claude connector and tap **Paste**. Then tap **Copy link for Claude**.
4. **Connect Claude.** On [claude.ai](https://claude.ai/customize/connectors), choose Add > Add custom connector. Name it `Tally`, paste the link and add it.
   It needs no sign-in. It then works in the Claude phone app too. The free Claude plan allows one custom connector.
5. **Set up your project.** In Tally, tap **Copy project instructions** and paste them into your nutrition project's instructions in Claude.

The first time Claude logs a food it asks for permission. Choose Always allow so it doesn't ask again.

## Let Claude read Tally

In Tally, turn on Settings > Claude connector > **Let Claude read Tally**. Then ask Claude things like "what can I still eat today?" or "how was my protein this week?".
The last 30 days of foods, goals, steps, calories burned, weight and workouts are kept in your own Cloudflare account. Turning it off deletes them there.

## Update it

Cloudflare made a copy of this folder in your GitHub, called `adam-foods`. Replace its `src/index.js` with [the newest one](src/index.js) and commit:
Cloudflare puts it online by itself, and your private link stays the same. Then start a new chat in Claude. If Claude doesn't see the new tool, remove the connector there and add the same link again.

## Good to know

- Foods wait at Cloudflare until the app collects them, and are deleted from there after that. The app checks when it's opened, or when you pull down on the Day screen.
- Anyone with the private link can add foods to your log, and read the ones still waiting and the diary you share with Claude. Don't post it anywhere. To get a new one, delete the Worker in Cloudflare and set it up again.
- Claude's numbers are estimates, and are marked that way in the log.

`check.mjs` tests it; how to run that is written at the top of the file.
