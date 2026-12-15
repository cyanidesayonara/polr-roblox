# Why promising Roblox games fail, and how creators playtest and use analytics to avoid it

Research date: December 2026. Evidence labels: **[DATA]** means measured numbers from Roblox or a dataset. **[STAFF]** means official Roblox guidance. **[ANECDOTE]** means one creator's experience or forum opinion. **[THIRD-PARTY]** means a commercial blog or analyst with unverified claims. Sources from before 2024 are flagged as OLD.

## Common failure modes for good-idea Roblox games (small teams, party/minigame)

### Takeaway
The failures that come up most are: no clear reason to stay past the first minutes (weak onboarding and unclear goals), "looks like every other game" packaging, games that need several players to be fun but have thin servers, poor performance or mobile/controls problems, and rushing a thin core loop. Under the 2026 discovery algorithm these show up as weak D1, play-through and co-play signals, so the game gets little organic traffic. Most of this evidence is creator anecdote; Roblox's own posts give the metrics view but almost no failure case studies.

### Cited Findings
- **Discovery depends on behaviour metrics, so early weakness compounds [STAFF, Jun 15 2026].** Roblox's discovery algorithm now uses a 28-day retention view (D1, D2–7, D8–28 signals) instead of 7 days. The old "qualified play-through rate" is now three signals: play-through behaviour, session quality and spend. Co-play (bringing friends) is a separate signal. The system aims not to favour games that "win a quick click but don't offer deeper substance." Signal weights are shown in the Creator Analytics dashboard. — [Roblox Newsroom, J. Ciancutti, 15 Jun 2026](https://about.roblox.com/newsroom/2026/06/optimizing-discovery-great-games-reach-millions-players-roblox)
- **The signals Roblox staff list [STAFF via interview, Apr 2026].** Nick Tornow (Roblox SVP) named qualified playthrough, D1 retention, D7 retention, 7-day playtime, payer conversion, ARPPU and intentional co-play. Past a threshold, extra playtime stops helping discovery. WonderWorks CEO Zach Letter: "As long as we're in the 90th percentile across all those metrics, we know we're going to have a hit." The article also says most experiences still fail. — [Deconstructor of Fun, A. Yazıcı, 6 Apr 2026](https://www.deconstructoroffun.com/blog/how-to-build-a-real-business-on-roblox-in-2026)
- **Needs several players to be fun, but servers are thin (key risk for party games) [ANECDOTE, Feb 2025].** A creator said their earlier PvP game needed "atleast 2 players, with average 8 for it to be more fun," and solo play was hard. Their RNG game's lobbies rarely went over 4 players. Replies blamed sameness ("barely different than an ordinary clicker game"), a wordy tutorial, weak polish, and roughly 5-minute sessions. Ad spend was $35. — [DevForum thread, 15–16 Feb 2025](https://devforum.roblox.com/t/reasons-my-game-flopped-is-it-impossible-without-bigger-advertisement/3477521)
- **PvP game with no solo content, unclear controls, poor mobile focus [ANECDOTE, Jul 2025].** A slap-battle-style game "sat at 2-3 players every few hours" with "almost no returning players." Reviewers could not "figure out how to dodge or use my special ability." Other problems: no sprint, shift-lock not built in, few sounds, dull UI, and nothing to do alone. One commenter said to focus on mobile because "80% of players are mobile" (unverified). — [DevForum thread, 22–23 Jul 2025](https://devforum.roblox.com/t/game-failed-and-i-need-advice-on-how-to-do-better/3829173)
- **Lag and hit-registration problems [ANECDOTE, Nov 2025].** A solo-built wave shooter got about 200 visits. A tester said "the game is so laggy it's unplayable" and "99% of my gun shots do not register," and noted high network usage. Other replies cited no tutorial, a confusing start for young players, "make thumbnails that attract the algorithm," and "Test your game on Console and Mobile." — [DevForum thread, 22–28 Nov 2025](https://devforum.roblox.com/t/i-released-my-new-game-but-it-was-a-flop-why/4089941)
- **A rushed game that needed a minimum player count [ANECDOTE, 2025, search snippet only].** One poster made "the game i would play myself," and it flopped because it needed a minimum number of players and was finished "in less than a month." Another thread mentions "terrible performance on low-end devices." Burnout posts describe "comparing myself to other developers who found greater success" as a trap. — [DevForum: Should I stop developing roblox games? (2025)](https://devforum.roblox.com/t/should-i-stop-developing-roblox-games/3918310); [DevForum: Why is my game underperforming? (2025)](https://devforum.roblox.com/t/why-is-my-game-underperforming/3959096). These were read from search snippets, not opened in full.
- **Empty servers make social games feel dead [ANECDOTE, older].** A social-game developer said that with fewer than about 40 players in a server it "often feels empty" and people leave. — [DevForum: Can't maintain players in game](https://devforum.roblox.com/t/cant-maintain-players-in-game/1726822?page=2) (likely 2022, OLD; search snippet only)
- **Being technically better is not enough [ANECDOTE/opinion, Mar 2026].** The algorithm "rewards behavioral efficiency." Advice: make the core loop explainable in one sentence, let players start within seconds, reward them right away, and build anticipation (events, leaderboards). No data given. — [DevForum, kalidrios, 2 Mar 2026](https://devforum.roblox.com/t/why-your-technically-superior-game-isn%E2%80%99t-succeeding-on-roblox-and-why-the-algorithm-ignores-it/4461606)
- **Scope and pace [STAFF/industry, Apr 2026].** WonderWorks shipped SpongeBob Tower Defense in six weeks with four people, then made 52 weekly updates in a row. The suggested model is to launch in 5–8 weeks with a solid core loop, then iterate weekly. Porting games from other platforms has "rarely worked." — [Deconstructor of Fun, 6 Apr 2026](https://www.deconstructoroffun.com/blog/how-to-build-a-real-business-on-roblox-in-2026)
- **Update cadence [STAFF, Roblox docs, undated live page].** If sustainable, release "minor content updates every 1–2 weeks and major system updates every 2–3 months," and plan a 6–12 month roadmap. — [Roblox Creator Docs: Recommended strategies](https://create.roblox.com/docs/get-started/strategies)
- **Ads do not fix a weak game [STAFF + ANECDOTE].** Roblox docs say Sponsored Ads are "great at getting users into games but aren't as good at targeting specific users." They advise spending earned Robux, not bought Robux. — [Roblox docs: strategies](https://create.roblox.com/docs/get-started/strategies). The Apr 2026 interview says paid ads are for bootstrapping or for re-boosting after big updates, and are not the main growth driver. On-platform ads cost "less than a penny per user." — [Deconstructor of Fun](https://www.deconstructoroffun.com/blog/how-to-build-a-real-business-on-roblox-in-2026)
- **A spike of featured traffic can hurt metrics [ANECDOTE, OLD Jul 2019].** Dungeon Life launched with about 15-minute sessions and 10% retention. After a Roblox feature, rating fell to 65%, retention to 5%, and sessions to under 10 minutes. The team concluded their games "would have had to do at least a hundred times better" to be profitable. — [Game Developer, J. Fristrom, 18 Jul 2019](https://gamedeveloper.com/business/my-roblox-years-dungeon-life-and-new-product-science)
- **Live-ops regressions at scale [STAFF case, Aug 2026].** Uplift Games (Adopt Me!) gave a friend-based currency reward, which led to friend-request spam and more private servers. A summer event's fish were marked as scenery, which caused too much backdrop repainting; rising crash and frame-rate metrics exposed it. — [Roblox Newsroom, J. Meenan, 24 Aug 2026](https://about.roblox.com/newsroom/2026/08/optimize-testing-live-updates-roblox-analytics-experimentation-platform)

### Inferences
- For a party/minigame game, the "needs N players to be fun" trap is the top structural risk. The game needs a fun solo or 2-player state (bots, solo minigames, warm-up activities in the lobby) and server-fill settings that concentrate players.
- Co-play is now an explicit discovery signal (Jun 2026). That favours party games if friends actually join together, so invite and party-join flows are worth funnelling.
- Most named failure causes (unclear controls, no tutorial, lag, mobile) would show up as a large early drop in an onboarding funnel. That makes them cheap to detect before scaling ads.

### Gaps
- I found no sourced 2024–2026 postmortems that specifically cover copycats cloning a game, a badly timed launch (e.g., against a big update), or over-reliance on ads with numbers. The evidence here is forum opinion only.
- I found no verified Roblox figure for the mobile share of players. The "80%" in one thread is an unverified commenter claim.
- I found no Reddit r/robloxgamedev postmortems with clear dates. The search tools returned DevForum results only.

## Testing before launch (private/closed tests, Studio tools, soft launch)

### Takeaway
Roblox officially describes four test stages: small private playtests, limited-time public tests, closed group betas and open betas. Studio can simulate several clients, mobile devices and bad networks locally. All of these stay inside Roblox, which suits a project that cannot send player data off-platform. A common view, though unproven, is to keep early tests private so weak early metrics don't become the game's discovery record.

### Cited Findings
- **Roblox's four official test approaches [STAFF, live docs].**
  - Small-group playtests (access for chosen users only) to test whether players "understand how to play and find the game fun."
  - Limited-time public test (release, then take down) to get organic D1 and session length.
  - Closed group beta (any member of your Roblox Group) for long-term retention and monetization feedback, which needs an existing community.
  - Open beta with a "Beta" tag, which in practice is the same as a release.
  - Iterate "until your KPIs are in line with your target."
  — [Roblox docs: Recommended strategies](https://create.roblox.com/docs/get-started/strategies)
- **Studio test tools [STAFF, live docs].**
  - Server & Clients: "Usually 1–2 clients is sufficient, although you can simulate up to eight."
  - Team Test for collaborators (one session at a time).
  - Device Simulator for screen size, pixel density and touch input, plus a Controller Emulator.
  - Network Simulator adds latency, jitter and packet loss to mimic Wi-Fi and mobile, and is recommended for testing Server Authority and UnreliableRemoteEvents.
  — [Roblox docs: Studio testing modes](https://create.roblox.com/docs/studio/testing-modes)
- **Keep testing private until ready [THIRD-PARTY, undated, promotional].** The article argues that public testing before the game is ready feeds weak signals to the algorithm. It recommends private servers or unlisted invite links first, comparing private-test D1 and session length with genre norms, and launching only when the core is solid. It gives no data and promotes its own tool. — [RoWatcher](https://rowatcher.com/news/public-playtesting-is-quietly-killing-your-discoverability)
- **Watch new players, not only the numbers [STAFF, Jul 2024].** When diagnosing funnel drop-offs, "Playtest with new players to validate hypotheses." — [DevForum staff post, BreakfastCandy, 12 Jul 2024](https://devforum.roblox.com/t/improving-onboarding-through-funnel-events/3064458)
- **Cheap prototypes launched to the public [ANECDOTE, OLD 2019].** Prototypes took about 2 weeks, had no monetization, and were run on public ads (about $0.02 per click then) to pick winners by retention instead of by gut. In-game feedback was logged as analytics events, which found that slow movement was a top complaint. — [Game Developer, Fristrom, 2019](https://gamedeveloper.com/business/my-roblox-years-dungeon-life-and-new-product-science). Note: that team sent feedback to Google Analytics, which our project cannot do. The same idea works with AnalyticsService custom events.
- **Pre-release testing done badly [ANECDOTE, Nov 2025].** In the shooter thread above, the dev had only 5 group testers, and serious lag and hit-registration bugs reached release. — [DevForum, Nov 2025](https://devforum.roblox.com/t/i-released-my-new-game-but-it-was-a-flop-why/4089941)

### Inferences
- A setup that suits a small team and keeps all data on Roblox:
  1. Studio multi-client tests (up to 8) plus Network Simulator and Device Simulator, for desync and mobile controls.
  2. Group-only place or private servers with a few new players, watched live.
  3. A limited-time public test with a small sponsored-ad budget once the funnel is instrumented, to read D1 and funnel drop-offs.
  4. Iterate, then scale.
- Experiments need about 500+ DAU (see below), so pre-launch decisions have to rely on funnels and observation, not A/B tests.

### Gaps
- I found no official Roblox guidance on automated or bot-driven playtests, or on recording sessions. No sourced 2024–2026 creator write-up on test bots for small teams was found.
- I found no hard data showing that a public soft launch harms long-term discovery. Roblox has not said so; only third-party opinion has.

## Roblox Analytics 2025–2026: what exists and what creators watch

### Takeaway
Roblox analytics now include Engagement, Retention, Monetization and Acquisition dashboards with similar-experience benchmarks (50th–90th percentile, needs 100+ DAU) and retention by acquisition source. Server-side AnalyticsService adds onboarding, recurring and custom funnels, economy events and custom events. Configs and Experiments became available to all creators in Nov 2025 (recommended at 500+ DAU). Segments, performance alerts and harm detection were added in Aug 2026. Creators mainly watch D1/D7, play-through/session quality, conversion/ARPPU and co-play against benchmark percentiles.

### Cited Findings
- **AnalyticsService [STAFF, live docs].**
  - It tracks progression, economy, funnels and custom events. `LogOnboardingFunnelStepEvent` is for one-time funnels; recurring funnels start when step 1 is logged. Repeated steps are ignored by the funnel but count toward rate limits.
  - Events can be sent only from the server, in published games, and not from Studio.
  - Limits: 10 funnels, 100 steps per funnel, 100 custom event names, 3 custom fields. Global rate limit is about 120 + 20×CCU per minute. Charts take about 24 h; the View Events tool confirms tracking right away.
  — [Roblox docs: Funnel events](https://create.roblox.com/docs/production/analytics/funnel-events); [Event types](https://create.roblox.com/docs/production/analytics/event-types); [Custom events](https://create.roblox.com/docs/production/analytics/custom-events). Search snippets suggest limits may vary between doc versions; check the live pages.
- **Funnel and economy events launch thread [STAFF, about Jul 2024; exact date not verified].** — [DevForum: Analytics: Track funnel and economy events to grow your experience faster](https://devforum.roblox.com/t/analytics-track-funnel-and-economy-events-to-grow-your-experience-faster/3060398)
- **Benchmarks [STAFF].** Analytics pages show similar-experience benchmarks as 50th–90th percentile bands. Example: D1 band of 12.4%–24.1%. Genre or all-experience benchmarks are used as fallback. Scorecards need 100+ DAU. Roblox says benchmarks are not a direct discovery signal. There is a Benchmarks Cloud API. — [Roblox docs: Analytics](https://create.roblox.com/docs/production/analytics); [Benchmarks API](https://create.roblox.com/docs/cloud/guides/analytics/benchmarks)
- **Retention by acquisition source and choosing a benchmark set [STAFF, 2025].** D1, D7 and D30 split by acquisition source on the Overview and Retention pages. — [DevForum announcement](https://devforum.roblox.com/t/analytics-view-retention-by-acquisition-source-and-select-your-benchmark-set/4010157). The exact date is not verified; the thread ID suggests about Oct 2025.
- **Configs and Experiments open to everyone [STAFF, 6 Nov 2025].**
  - Configs change values or flags without restarting servers (live within 5 min, or a 15-minute rollout).
  - Experiments are in-game or matchmaking A/B tests on retention, engagement and monetization. Metrics show after 24–48 h. Run at least two weeks.
  - Games "under 500 daily active users" likely need to grow first.
  - Limits: 1,000 configs, 10 in-game plus 1 matchmaking experiment at a time.
  - A player is enrolled when GetValue is called. Ignore early swings caused by novelty.
  — [DevForum, 6 Nov 2025](https://devforum.roblox.com/t/live-now-use-configs-and-experiments-to-grow-your-game-faster/4051385)
- **Experiments docs [STAFF].** Tests run 14–60 days. "When in doubt, we recommend simple 50/50 experiments of one variant and one control." — [Roblox docs: Experiments](https://create.roblox.com/docs/production/experiments)
- **Thumbnail testing uses personalization, not A/B testing [STAFF, late 2024 / mid 2025].** It uses a multi-arm bandit that finds winning thumbnails "in hours" for each user group and keeps testing others. A later update keeps most traffic on the existing winner while testing up to 4 new thumbnails. Advice: test several new thumbnails with each major update, then leave them alone. — [DevForum: Personalize your thumbnails](https://devforum.roblox.com/t/live-now-personalize-your-thumbnails-to-attract-more-users/3257233); [DevForum: Personalization remembers winners](https://devforum.roblox.com/t/thumbnail-personalization-now-remembers-your-existing-winning-thumbnails/3793665)
- **Aug 2026 additions [STAFF, 24 Aug 2026].**
  - Segments: in-game activity, engagement level, tenure, platform spend.
  - Performance monitoring: crash rate, memory, CPU, FPS by version, plus real-time alerts.
  - Experiments targeted at segments, and early harm detection that alerts if playtime, ARPU or conversion drops below a threshold.
  - Conditional configs and staging-to-production "publish as."
  - Advice: compare D1 with D30 to tell onboarding problems apart from a lack of deep content.
  — [Roblox Newsroom, 24 Aug 2026](https://about.roblox.com/newsroom/2026/08/optimize-testing-live-updates-roblox-analytics-experimentation-platform)
- **KPIs Roblox suggests by stage [STAFF].** For organic social growth: D1 and average playtime per user. For sustained growth: D7/D30, conversion and ARPPU. — [Roblox docs: strategies](https://create.roblox.com/docs/get-started/strategies)
- **What top studios watch [STAFF/industry, Apr 2026].** The seven discovery signals plus a 90th-percentile target (Letter, WonderWorks). — [Deconstructor of Fun](https://www.deconstructoroffun.com/blog/how-to-build-a-real-business-on-roblox-in-2026)
- **External retention benchmarks [DATA, GameAnalytics, updated 24 Aug 2026; 2025 data, GA-integrated high-traffic games only].** Median D1/D7 by average session length:
  - 0–3 min: 4.31% / 0.41%
  - 7–12 min: 7.91% / 0.90%
  - 13–18 min: 10.24% / 1.20%
  - 19–24 min: 11.46% / 1.61%
  - 25+ min: 10.76% / 1.82%

  The 98th-percentile D1 in the 19–24 min bucket is 32.30%. Median platform session fell from 7.63 min (2023) to 6.62 min (2025). The 90th-percentile sessions per day rose from 4.5 to 6.0, which suggests return frequency is the 2025 shift. No genre (party/minigame) split is given. — [GameAnalytics 2025 Roblox report](https://www.gameanalytics.com/cn/reports/2025-roblox-report)
- **Another external median [THIRD-PARTY, unverified].** A blog dated Dec 2026 gives D1 median about 10.3% and D7 about 1.6%, and warns that Roblox's D7 is a day-N measure, not rolling retention. — [earnaldo.com](https://earnaldo.com/blog/roblox-day-1-day-7-retention)

### Inferences
- A small new game will often fall below the 100 DAU benchmark minimum and the 500 DAU guidance for experiments. Early on, funnels plus custom events are the main tools. Thumbnail personalization and Experiments become useful after the first traction.
- Because GameAnalytics data ties short sessions to low D1, minigame games with very short rounds should measure session length across several rounds, not per round. They should design so a player stays for several rounds.

### Gaps
- I found no public figures on which dashboard widgets creators actually look at, beyond staff and studio statements.
- I found no genre-specific (party/minigame) retention benchmarks; GameAnalytics does not split by genre.

## Funnel design for onboarding and round completion; fixes that moved D1/D7

### Takeaway
Roblox staff guidance: instrument the first few minutes as a one-time onboarding funnel, fix the largest early drop first, check the guess by watching new players, and compare D1 with similar-experience benchmarks. Published examples rarely give before/after D1 numbers.

### Cited Findings
- **The Plant example [STAFF, 12 Jul 2024].** The onboarding funnel went from 100% in the farm to 29.52% planting a seed (about 70% never planted), and under 3% reached "Return to Farm." Bugs were ruled out. The fix was an icon over the pots showing seeds could be planted, which the post calls effective but gives no new numbers for. — [DevForum, BreakfastCandy](https://devforum.roblox.com/t/improving-onboarding-through-funnel-events/3064458)
- **Process [STAFF, same post].**
  1. Find drops larger than expected.
  2. Diagnose the cause: boredom, confusion, frustration, bugs or edge cases.
  3. Prioritise fixes that are high impact, cheap and reusable. Fixing drop-offs comes before adding content.
  4. Watch the funnel; gains should show "within a few days."
  An Oct 15 2024 reply says there is no universal good completion rate. Fix the biggest and earliest drops first. If D1 is at benchmark, more funnel work matters less. — [same thread](https://devforum.roblox.com/t/improving-onboarding-through-funnel-events/3064458)
- **A worked example funnel (fictional "Feline Fishing Fun") [STAFF].** Steps: spawn, equip rod, catch first fish, sell fish, upgrade rod, catch shark. Fixes for each drop: quest text, minimap or in-world arrows, moving the shop, price displays, and balancing spawn or escape rates. — [same thread](https://devforum.roblox.com/t/improving-onboarding-through-funnel-events/3064458)
- **Feedback-driven fix [ANECDOTE, OLD 2019].** Restoring normal movement speed "noticeably improved engagement" but was not enough to save the game. — [Fristrom 2019](https://gamedeveloper.com/business/my-roblox-years-dungeon-life-and-new-product-science)
- **Small fixes moving KPIs [ANECDOTE, older, search snippet].** One developer said problems with a small feature were very noticeable in feedback, and some KPIs went up after fixing it. — [DevForum: Why did my game fail?](https://devforum.roblox.com/t/why-did-my-game-fail/3042271) (about 2024, snippet only)

### Inferences
- A suggested party-game onboarding funnel: join, first input, enter queue or lobby game, first round start, first round finish, second round start, third round finish.
- A suggested recurring funnel per round: round start, objective understood (first scoring action), round finish, next-round opt-in. Add custom-field breakdowns by minigame ID and platform (3 fields maximum) to find which minigames lose players, especially on mobile.
- Wait time before the first round is likely a top drop point in thin servers. Log "seconds waited before first round" as a custom event.

### Gaps
- I found no published 2024–2026 Roblox case with a measured D1/D7 change from a specific onboarding fix.

## How small teams with limited playtime structure testing

### Takeaway
The sourced material favours short build cycles (launch in weeks, update weekly), Studio local simulation, small private playtests watched live, and server-side telemetry. There is little sourced guidance on bots or automated tests for Roblox.

### Cited Findings
- WonderWorks: 4 people, 6 weeks to launch, then weekly updates. Many successful studios have 10–15 people; WonderWorks went from 90 to 13 people with better results. — [Deconstructor of Fun, Apr 2026](https://www.deconstructoroffun.com/blog/how-to-build-a-real-business-on-roblox-in-2026)
- Studio multi-client (up to 8), Device Simulator and Network Simulator. — [Roblox docs: testing modes](https://create.roblox.com/docs/studio/testing-modes)
- Configs let you tune values live without restarting servers. Harm-detection alerts catch regressions after a release. — [DevForum, Nov 2025](https://devforum.roblox.com/t/live-now-use-configs-and-experiments-to-grow-your-game-faster/4051385); [Roblox Newsroom, Aug 2026](https://about.roblox.com/newsroom/2026/08/optimize-testing-live-updates-roblox-analytics-experimentation-platform)
- Performance monitoring by version (crash, memory, CPU, FPS) catches problems like the Adopt Me! scenery-repaint bug. — [Roblox Newsroom, Aug 2026](https://about.roblox.com/newsroom/2026/08/optimize-testing-live-updates-roblox-analytics-experimentation-platform)

### Inferences
- With little human playtime available, server-run bot players (NPCs that fill minigame slots) do two jobs: an automated smoke test of round logic in Studio multi-client runs, and the fix for the "needs N players" failure mode in live servers.

### Gaps
- I found no sourced creator write-ups (2024–2026) on automated testing frameworks or recorded-session review for Roblox.

## Role of community (groups, YouTubers): when it helps or hurts

### Takeaway
Community helps most after the core loop works: group betas, Discord feedback and YouTuber coverage boost a game with good metrics. Without that, promotion brings players who bounce, and buggy games get skipped by creators.

### Cited Findings
- Closed group betas need an existing community and suit long-term retention and monetization feedback. — [Roblox docs: strategies](https://create.roblox.com/docs/get-started/strategies)
- Influencers find games after the algorithm gives them traction. Studios support creators with early update access and free game passes. Weekly updates give creators new material. — [Deconstructor of Fun, Apr 2026](https://www.deconstructoroffun.com/blog/how-to-build-a-real-business-on-roblox-in-2026)
- A popular YouTuber reportedly skipped a game because it was "a buggy mess" [ANECDOTE, date unclear]. — [DevForum: Why did my game fail?](https://devforum.roblox.com/t/why-did-my-game-fail/2724261) (likely late 2023, OLD; snippet only)
- Social media is described as a weak lever without an existing following, and Reddit as "extremely unforgiving" for promotion. — [DevForum: Liftoff – A Case Study](https://devforum.roblox.com/t/liftoff-a-case-study/468266) (about 2020, OLD; snippet only)
- A large outside push can bring the wrong audience. Dungeon Life's metrics dropped after it was featured. — [Fristrom 2019, OLD](https://gamedeveloper.com/business/my-roblox-years-dungeon-life-and-new-product-science)
- A design incentive can backfire through the community. Adopt Me!'s friend-currency reward caused friend-request spam. — [Roblox Newsroom, Aug 2026](https://about.roblox.com/newsroom/2026/08/optimize-testing-live-updates-roblox-analytics-experimentation-platform)

### Inferences
- Use a Roblox Group (on-platform) as the tester pool and beta channel, so the no-off-Roblox-data rule is kept. Delay outreach to YouTubers until D1 is near the similar-experience median and the game is stable on mobile.

### Gaps
- I found no 2024–2026 data on how much YouTuber coverage changes retention or discovery for small games.
- I found no Naavik piece on this topic; Naavik's Roblox content found was about predicting hits and podcasts, and was not fetched.
