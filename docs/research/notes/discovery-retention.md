# Roblox Discovery and Retention, 2025-2026: Ranking Signals, Metrics, Benchmarks and Creator Tactics

Research date: December 2026. Labels used: **[ROBLOX]** = official Roblox statement (Creator Docs, staff DevForum post, newsroom). **[ANALYST]** = third-party data. **[FOLKLORE]** = creator anecdote or opinion. Where I give a DevForum date as "approx.", I did not open the post and inferred the date from its topic ID and context.

## 1. What signals do Home "Recommended for You" (RFY) and search use (2025-2026), and what changed in June 2026?

### Takeaway
Since June 15, 2026, RFY has looked at 28 days of data instead of 7. qualified play-through rate (qPTR) was removed and replaced by separate signals. The most heavily weighted signals are now play-through rate (PTR), first-play bounce rate (negative), play days per user (D1 / D2-7 / D8-28) and playtime per user. Secondary signals are intentional co-play days, qualified play sessions, spend days and Robux spent. Every signal is a per-user average, and only users who joined organically from RFY count. An August-September 2026 update increased the weight of games that are strong in both retention and monetization. Roblox does not publish search ranking signals beyond semantic relevance and metadata accuracy.

### Cited Findings
**Timeline of official statements**
- **March 19, 2025 [ROBLOX]:** The 2025 Discovery Roadmap says RFY now "optimizes for long-term user retention by prioritizing organic recommendations". Its signals include "the frequency with which users return to engage, spend, and interact with friends." Roblox also says it is lowering visibility for "misleading titles or thumbnails". Other figures in the post: over 90% of platform traffic starts on Home, and discovery serves more than 10.5B impressions per day, up from 7.5B a year earlier. — [DevForum: Roblox's 2025 Discovery Roadmap (Mar 19, 2025)](https://devforum.roblox.com/t/roblox%E2%80%99s-2025-discovery-roadmap-and-ways-to-reach-and-engage-your-audience/3557533)
- **2025 [ROBLOX]:** qPTR was defined as engaging plays divided by RFY impressions. Its purpose was to separate intentional engagement from accidental clicks and quick bounces. — [DevForum: Boost Your Discovery with the Improved RFY Algorithm and Analytics (2025, approx. Apr)](https://devforum.roblox.com/t/boost-your-discovery-with-the-improved-recommended-for-you-algorithm-and-analytics-for-creators/3587441); [DevForum: Analytics: Recommendations qPTR and Similar Experiences Benchmarks (2024)](https://devforum.roblox.com/t/analytics-recommendations-qualified-play-through-rate-and-similar-experiences-benchmarks/3075185)
- **March 9, 2026 [ROBLOX] (thread updated Mar 26, Apr 2, May 14, Jul 29):**
  - RFY gained a "Deep play through rate" signal, which "identifies the deeper conversion to sustained interest and active participation".
  - A "7-day qualified play sessions" retention signal was added on March 26.
  - Ads are now blended into RFY for all users, and ad-acquired users "should not" affect organic ranking.
  - Today's Picks became "Standout Games", a curated sort for novel games that creators can nominate themselves for.
  — [DevForum: How we are improving Home this year (Mar 9, 2026)](https://devforum.roblox.com/t/how-we-are-improving-home-this-year/4502571)
- **June 15, 2026 [ROBLOX], the main change:**
  - RFY moved from a 7-day to a 28-day view, with retention windows for Day 1, Day 2-7 and Day 8-28.
  - qPTR was removed and replaced with play-through rate (PTR) and first-play bounce rate, so that play-through, session quality and retention are measured separately.
  - The other signals are playtime, play days, qualified play sessions, intentional co-play days, spend days and Robux spent.
  - "Each signal is based on users who organically joined from the Recommended for You sort on Home."
  - Relative signal importance is now shown in Creator Analytics under Acquisition > Home recommendations.
  - Thumbnail personalization will be tested against PTR.
  — [DevForum: RFY Algorithm Improvements That Better Value Long-Term Retention (Jun 15, 2026)](https://devforum.roblox.com/t/recommended-for-you-algorithm-improvements-that-better-value-long-term-retention/4684575)
- **June 15, 2026 [ROBLOX], newsroom post by CGO John Ciancutti:**
  - "Long-term retention was always an important signal in our algorithm."
  - The old 7-day proxies risked favoring "games that win attention with exciting thumbnails but don't deliver long-term value".
  - Creators should "create long-term player value through retention, co-play, and spend".
  - The test results are described only qualitatively ("significantly better"; DAU and engagement increased).
  - The post cites 132M DAU (Q1 2026).
  — [Roblox Newsroom: Optimizing discovery so great games reach millions (Jun 2026)](https://about.roblox.com/newsroom/2026/06/optimizing-discovery-great-games-reach-millions-players-roblox)
- **Current Discovery doc [ROBLOX], undated, live in Dec 2026:**
  - Most important signals: PTR, first-play bounce rate (negative), play days per user and playtime per user.
  - Play days are split into D1, D2-7 and D8-28.
  - First-play bounce is split into under 60 s and 61-180 s.
  - Playtime is capped at 60 min per user, per game, per day.
  - Important signals: intentional co-play days per user, qualified play sessions per user, spend days per user and Robux spent per user.
  - "These recommendation signals are calculated as averages per user, not total values."
  - "Roblox doesn't count the engagement, monetization, or retention of users first acquired from ads, curation, friends, search."
  - Search has moved from exact-match title relevance to semantic, natural-language search. Mismatched metadata and non-unique games reduce search visibility.
  — [Creator Docs: Discovery](https://create.roblox.com/docs/discovery)
- **Discovery FAQ [ROBLOX], undated, current:**
  - "There is no single signal that determines ranking."
  - New games do not have to wait 28 days: "The retrieval stage requires only a very low minimum number of plays from any source."
  - RFY tests games daily on a moving window.
  - "There is no penalty for games that did not perform well at first", and old games can regrow if retention improves.
  - The D1, D2-7 and D8-28 windows are weighed separately and combined.
  - PTR can dip temporarily as impressions rise.
  - Benchmark games "do not impact the recommendation algorithm".
  — [Creator Docs: Discovery FAQ](https://create.roblox.com/docs/discovery-faq)
- **August 6, 2026 [ROBLOX], live for all players from the August 20 update:**
  - "Both long term retention and monetization drive impressions on Roblox." "Games that are strong in both retention and monetization are best positioned to earn more impressions over time."
  - Advice to creators: if retention is low, fix the core gameplay first. If retention is strong, build monetization into progression.
  - Impressions depend on four factors: your own changes, algorithm changes, total Home traffic and seasonality (peaks on Saturdays), and competitors' engagement.
  — [DevForum: Boost Your Discovery by Building Games People Want to Play (Aug 6, 2026)](https://devforum.roblox.com/t/boost-your-discovery-by-building-games-people-want-to-play/4779042)
- **October 12, 2026 [ROBLOX]:** A new measurement pipeline for Home, Search and Charts impressions, clicks and plays. Roblox says it does not change RFY ranking logic. **[FOLKLORE]** Some creators in the thread report that their RFY impressions dropped afterward. — [DevForum: Improved Discovery Measurement in Creator Analytics (Oct 2026)](https://devforum.roblox.com/t/improved-discovery-measurement-in-creator-analytics/4930122)
- **[FOLKLORE]** Creators objected to dropping qPTR. Their concerns:
  - The change hurts short-gameplay games and favors established games.
  - Crashes on low-memory devices raise first-play bounce.
  - There was little advance notice.
  — [DevForum June 2026 thread](https://devforum.roblox.com/t/recommended-for-you-algorithm-improvements-that-better-value-long-term-retention/4684575)

### Inferences
- A party game is judged mainly on four things: whether impressions turn into plays (PTR), whether new players leave in the first 60 or 180 seconds (bounce), whether they come back over 28 days (play days), and per-user playtime, capped at 60 min/day. Long sessions beyond 60 min/day add nothing to the playtime signal.
- Because every signal is a per-user average over RFY-organic users, traffic from ads, friends or influencers will not lift RFY ranking directly. It can only help indirectly, by getting the game through retrieval.
- Co-play and spend are explicitly named, secondary signals. Since August 2026, a game strong in retention but weak in monetization is at a disadvantage.
- The "Deep play-through rate" announced in March 2026 is not listed in the June or current docs. It was probably superseded or folded into PTR/bounce, but this is unconfirmed.

### Gaps
- Roblox gives no numeric weights in text. The relative importance is shown only as a chart image in Creator Analytics.
- I found nothing official on search ranking weights, and nothing on Charts (Top/Trending) beyond "best-performing content".
- I found no independent data on how rankings shifted after June 2026.

## 2. Benchmark values (D1, D7, session time, PTR, bounce)

### Takeaway
Roblox itself names no "good" absolute numbers. Its Creator Analytics shows 50th-90th percentile bands against similar games once a game has 100+ DAU. The best external dataset is GameAnalytics' 2025 Roblox Benchmark Report. Its retention figures are much lower than creator folklore: median D1 is roughly 4-11% depending on session-length bucket, and 95th-98th percentile D1 is roughly 11-32%. For a mid-length (13-18 min) game, top-5% D7 is only about 3%. I found no public benchmarks for PTR or bounce.

### Cited Findings
- **[ROBLOX]** Creator Analytics shows each retention KPI as a 50th-90th percentile band for similar games. The benchmark scorecards need 100+ DAU. — [Creator Docs: Analytics](https://create.roblox.com/docs/production/analytics); [DevForum: New Experience Overview with Insights, Benchmarks (2024)](https://devforum.roblox.com/t/analytics-new-experience-overview-with-insights-benchmarks-realtime/3108840)
- **[ANALYST] GameAnalytics 2025 Roblox Benchmark Report** (data Jan 2023-Jul 2025; game-level 2025; "thousands" of titles with over 1M MAU; page last updated Aug 24, 2026):
  - **Platform-level percentiles (25th / 50th / 75th / 90th / 95th):**
    - Session length: 2.36 / 6.62 / 14.53 / 26.38 / 37.10 min
    - Daily playtime: 6.62 / 16.77 / 34.6 / 64.91 / 93.84 min
    - Sessions per day: 1.38 / 2.02 / 3.5 / 6.0 / 8.0
  - **D1 by session-length bucket (median / 75th / 95th / 98th):**
    - 0-3 min: 4.31 / 7.44 / 10.72 / 12.33%
    - 7-12 min: 7.91 / 9.82 / 13.37 / 15.81%
    - 13-18 min: 10.24 / 12.16 / 15.91 / 20.85%
    - 19-24 min: 11.46 / 13.55 / 23.60 / 32.30%
    - 25+ min: 10.76 / 12.32 / 24.79 / 25.41%
  - **D7 by bucket (same percentiles):**
    - 0-3 min: 0.41 / 1.02 / 2.12 / 3.16%
    - 13-18 min: 1.20 / 1.80 / 3.07 / 4.57%
    - 19-24 min: 1.61 / 2.79 / 7.88 / 8.54%
  - **D30 at the 98th percentile:** about 0.8-3%.
  - The report calls the first two minutes "table stakes".
  - It finds that friend-to-friend play gives stickier sessions.
  - It finds that daily quests, time-gated rewards and idle progression drive return frequency.
  — [GameAnalytics 2025 Roblox Report](https://www.gameanalytics.com/reports/2025-roblox-report); [PDF mirror (Sep 2025)](https://investgame.net/wp-content/uploads/2025/09/2025-Roblox-Benchmark-Report.pdf)
- **[ANALYST]** The search-snippet summary of GameAnalytics gives different headline aggregates: median D1 10.3%, D7 1.6%, D30 0.5%; top 1% D1 22.2%, D7 9.1%, D30 4.7%; median session 9.8 min, top 5% 16.6 min, top 1% 21.1 min. It calls the common "20% D1 good / 40% excellent" rule inflated because it is based on samples of already successful games. **Conflict:** these aggregates differ from the bucketed tables above (e.g., a median session of 6.62 vs 9.8 min). They probably come from different cuts (platform-level vs game-level) or different report versions. Cite the tables with care. — [GameAnalytics report](https://www.gameanalytics.com/reports/2025-roblox-report); [GameDev Reports summary](https://gamedevreports.substack.com/p/gameanalytics-key-roblox-and-roblox); [Earnaldo blog (creator-tools blog, lower reliability)](https://earnaldo.com/blog/roblox-day-1-day-7-retention)
- **[FOLKLORE / ANALYST]** RoWatcher (third party) argues that detecting a 1-percentage-point CTR difference at 95% confidence needs roughly 15-20k impressions per variant. — [RoWatcher: Thumbnail A/B testing data](https://rowatcher.com/news/roblox-thumbnail-a-b-testing-what-the-data-actually-shows)
- **[FOLKLORE]** One creator in an Ads thread reported a 1-2% ad CTR as poor, 7% as a minimum, and 8-12% for their own ads. — [DevForum: Ads Manager RDC Recap (Oct 2, 2026)](https://devforum.roblox.com/t/ads-manager-rdc-recap-earnings-roas-reporting-incrementality/4909790)

### Inferences
- For a short-session party game, the 0-12 min buckets are the realistic comparison: D1 around 13-16% and D7 around 2.5-3.5% would be top-5%. Folklore targets of 20-40% D1 are not realistic baselines.
- Roblox compares a game's per-user signals against competing games, so the in-product similar-games bands matter more than absolute numbers.

### Gaps
- I found no public benchmark for RFY PTR, first-play bounce rate or co-play rate, official or third-party.
- I did not find the exact GameAnalytics publication date. The page says "last updated Aug 24, 2026", and the PDF mirror dates from Sep 2025.

## 3. Thumbnails, icons, titles and A/B testing

### Takeaway
Roblox's thumbnail personalization is a multi-armed bandit, not a classic A/B test. Roblox reported an average +8.5% qPTR lift, and up to +50% for some games (late 2024). Since June 2026 it is tested against PTR. Roblox advises distinct visual concepts, keeping variants live for at least 7 days, and honest metadata, because misleading thumbnails and titles are down-ranked. Gameplay video previews on RFY (from July 29, 2026) showed up to +39% playtime from RFY. I found no built-in icon A/B testing and no official icon data.

### Cited Findings
- **[ROBLOX] (late 2024, approx. Nov):** Thumbnail personalization raised qPTR by 8.5% on average, and up to 50% for some games. It uses a multi-armed bandit: impressions start evenly split, then shift hourly toward the thumbnail with the higher qPTR for each user segment. — [DevForum: [Live now] Personalize your thumbnails](https://devforum.roblox.com/t/live-now-personalize-your-thumbnails-to-attract-more-users/3257233); [Creator Docs: Thumbnails](https://create.roblox.com/docs/production/promotion/thumbnails); [GamesBeat](https://gamesbeat.com/roblox-will-let-game-devs-personalize-thumbnails-to-attract-more-players/)
- **[ROBLOX] (2025):** "5 Tips From Roblox Staff" on thumbnail personalization. A follow-up says personalization "remembers your existing winning thumbnails". — [DevForum: 5 Tips](https://devforum.roblox.com/t/5-tips-from-roblox-staff-to-get-the-most-out-of-thumbnail-personalization/3471689); [DevForum: Remembers winning thumbnails](https://devforum.roblox.com/t/thumbnail-personalization-now-remembers-your-existing-winning-thumbnails/3793665)
- **[ROBLOX] (Mar 19, 2025):** Keep several thumbnail variations active for at least 7 days between changes. Test distinct visual concepts, show new content or gameplay, and expect temporary qPTR dips after Home surges. Visibility is reduced for "misleading titles or thumbnails". — [DevForum 2025 Discovery Roadmap](https://devforum.roblox.com/t/roblox%E2%80%99s-2025-discovery-roadmap-and-ways-to-reach-and-engage-your-audience/3557533)
- **[ROBLOX] (current FAQ):** Near-identical visuals and titles reduce discoverability. "Reusing an existing thumbnail alone shouldn't negatively affect discoverability". Mismatched genre tags cause bounces. — [Discovery FAQ](https://create.roblox.com/docs/discovery-faq)
- **[ROBLOX] (2026):**
  - Video previews in Standout Games gave +47% quality plays and +1.09% playtime.
  - From July 29, 2026, gameplay videos play on RFY tiles on hover (desktop) or pause (mobile). Tests from May to July 2026 showed up to +39% playtime from RFY for games with video.
  - Roblox is "investing in high-quality thumbnails, videos, and metadata that accurately represent your experience".
  — [DevForum: How we are improving Home this year (Mar-Jul 2026)](https://devforum.roblox.com/t/how-we-are-improving-home-this-year/4502571)
- **[ROBLOX] (June 2026):** The old 7-day proxies risked favoring "games that win attention with exciting thumbnails but don't deliver long-term value". This motivated the 28-day change. — [Roblox Newsroom (Jun 2026)](https://about.roblox.com/newsroom/2026/06/optimizing-discovery-great-games-reach-millions-players-roblox)
- **[ROBLOX] (ads):** Switching sponsored tiles to 16:9 improved PTR by up to 40% in the Sponsored sort. — [DevForum: Ads Manager Updates (2025)](https://devforum.roblox.com/t/ads-manager-updates-acquire-new-users-continuous-campaigns-and-more/3862159)
- **[FOLKLORE]** Individual creators report swings:
  - +0.19% qPTR from personalization.
  - Home impressions jumped 70x after a thumbnail change while qPTR fell to 0.03%.
  - Impressions doubled in one hour on Oct 28, 2026 while qPTR halved.
  — [DevForum: 70x impressions](https://devforum.roblox.com/t/home-thumbnail-impressions-jumped-70x-after-changing-thumbnails-qualified-play-through-rate-fell-to-003/4935276); [DevForum: Oct 28 A/B](https://devforum.roblox.com/t/home-thumbnail-ab-test-impressions-doubled-in-one-hour-on-oct-28-halving-qptr/4972812)
- **[FOLKLORE]** Creators have requested icon A/B testing. As of the threads I found, personalization covers thumbnails only. — [DevForum: Icon A/B Testing](https://devforum.roblox.com/t/icon-ab-testing/3274267)

### Inferences
- Thumbnails should show honest party-game gameplay with multiple players, ideally with a gameplay video, rather than clickbait. Since June 2026, clicks that bounce within 60 s count directly against the game.
- Use 3 or more genuinely different concepts and leave them running for at least 7 days. Small games may never get enough impressions for statistically meaningful per-variant results.

### Gaps
- I found no official icon or title test data and no title best-practice numbers.
- The exact date of the +8.5% figure was not confirmed (approx. Nov 2024).

## 4. First-time user experience: speed to gameplay, tutorials, late-join, server fill, friends

### Takeaway
Roblox's docs say new players "decide their interest... within minutes" and recommend contextual tutorials over text. Since June 2026, the bounce signal measures exits in the first 0-60 s and 61-180 s, so getting a new player into play almost immediately is now directly tied to ranking. The New User First Session Retention chart is the tool to diagnose this.

### Cited Findings
- **[ROBLOX]** Onboarding (FTUE) is "the first few minutes of gameplay". "New players typically decide their interest in a game within minutes." Show value quickly through progression, social motivators, and starter items or currency. Limit drop-off between funnel steps, and use Experiments, e.g., testing starting-currency amounts. — [Creator Docs: Onboarding](https://create.roblox.com/docs/production/game-design/onboarding)
- **[ROBLOX]** Players "skip through text prompts to get to gameplay". Use contextual tutorials triggered by normal play and visual cues, keep onboarding short, and end it on a deliberate moment of joy. — [Creator Docs: Onboarding techniques](https://create.roblox.com/docs/production/game-design/onboarding-techniques)
- **[ROBLOX]** The New User First Session Retention chart shows the share of new users still playing X minutes after their first join. — [Creator Docs: Engagement analytics](https://create.roblox.com/docs/production/analytics/engagement)
- **[ROBLOX]** First-play bounce rate, split into under 60 s and 61-180 s, is a top-tier negative RFY signal. — [Creator Docs: Discovery](https://create.roblox.com/docs/discovery)
- **[ROBLOX] (Aug 2026):** Focus on "A great first session": make it "easy to understand what to do, remove early friction". — [DevForum Aug 6, 2026](https://devforum.roblox.com/t/boost-your-discovery-by-building-games-people-want-to-play/4779042)
- **[ANALYST]** The first two minutes are "table stakes". Clear first-60-second experiences and immediate rewards matter most for short-session games. — [GameAnalytics 2025 Roblox Report](https://www.gameanalytics.com/reports/2025-roblox-report)
- **[ROBLOX] (approx. Dec 2023, older):** Joining from a friend's invite bypasses matchmaking and lands both players on the same server. — [DevForum: Updates to Invites](https://devforum.roblox.com/t/updates-to-invites-joining-friends-just-got-easier/2729692)
- **[FOLKLORE]** Crashes on low-memory devices shortly after joining hurt bounce and PTR. — [DevForum June 2026 thread](https://devforum.roblox.com/t/recommended-for-you-algorithm-improvements-that-better-value-long-term-retention/4684575)

### Inferences
- For a round-based party game: drop late joiners into the current round, a spectator-with-agency mode or a mini-lobby activity within seconds. A player waiting 60+ s for the next round to start likely counts as a sub-60-s bounce.
- Fast loading and low memory use on mobile are now ranking issues, not just polish.

### Gaps
- I found no official Roblox guidance or numbers specifically on late-join, server fill size or round-wait times.

## 5. Update cadence, events, platform events and ads

### Takeaway
Roblox tells creators to keep shipping content and to use limited-time events. It does not publish any cadence-to-ranking link: updates matter only through their effect on per-user signals. Platform events like The Hunt bring large traffic, but I found no per-game uplift data. Ads (Ads Manager) are cheap per play, under $0.01 average per Roblox. Ad-acquired users are excluded from RFY signals, so ads help retrieval and total plays rather than organic ranking. Creators debate side-effects.

### Cited Findings
- **[ROBLOX] (Mar 2025):**
  - Frequent updates with new items, levels, challenges or storylines are recommended.
  - Limited-time rewards and exclusive content bring players back.
  - An events Charts sort is planned, a concurrent-user sort was launched, and Top Charts is getting genre filters.
  — [DevForum 2025 Discovery Roadmap](https://devforum.roblox.com/t/roblox%E2%80%99s-2025-discovery-roadmap-and-ways-to-reach-and-engage-your-audience/3557533)
- **[ROBLOX] (Aug 2026):** "Continue shipping content, improvements, and new reasons to play". Traffic peaks on Saturdays, with seasonal peaks in summer and the holidays. — [DevForum Aug 6, 2026](https://devforum.roblox.com/t/boost-your-discovery-by-building-games-people-want-to-play/4779042)
- **[ROBLOX] (FAQ):** "What you do, such as updates to your game or changes to gameplay, influences signals of Home recommendations." RFY retests daily. — [Discovery FAQ](https://create.roblox.com/docs/discovery-faq)
- **[ANALYST]** Games with 19+ minute sessions rely on seasonal updates, rotating events and regular content drops. — [GameAnalytics](https://www.gameanalytics.com/reports/2025-roblox-report)
- **[ROBLOX] (Apr 2025):** The Hunt: Mega Edition lasted 11 days, ran 24 hours a day, and drew "tens of millions" of players competing for a $1M prize. The hub had over 183M visits. — [Roblox Newsroom: Millions join The Hunt: Mega Edition (Apr 2025)](https://about.roblox.com/newsroom/2025/04/millions-join-hunt-mega-edition)
- **[ROBLOX] (Apr 2026):** Standout Games gives novel games "prime placement". — [Roblox Newsroom (Apr 2026)](https://about.roblox.com/newsroom/2026/04/roblox-fuels-high-fidelity-games-over-18-players-increases-qualifying-devex-rate-42); [DevForum Mar 2026](https://devforum.roblox.com/t/how-we-are-improving-home-this-year/4502571)
- **[ROBLOX] Ads:**
  - "Today, your RFY ranking is separate from ads." Ad users are excluded from RFY signals, so RFY impressions can dip while total acquisition rises. Sponsored tiles are labeled. — [Discovery FAQ](https://create.roblox.com/docs/discovery-faq)
  - Average cost per play (CPP): under $0.01 for Maximize Plays ($0.008), $0.007 for Drive Retention, $0.011 for Reactivate Users. — [DevForum: Leveling Up Ads Manager (2025, approx. Apr)](https://devforum.roblox.com/t/leveling-up-ads-manager-with-new-features/3587640)
  - A 44% fall in CPP and an 89% improvement in qPTR as of early May 2025. — [DevForum: More Ads Manager upgrades (approx. May 2025)](https://devforum.roblox.com/t/more-ads-manager-upgrades/3659656)
  - CPP is "over 71% cheaper". "The 5 newest experiences to reach the top 20 by earnings all started with Sponsored Experience ads". — [DevForum: Ads for Creators RDC Recap (approx. Sep 2025)](https://devforum.roblox.com/t/ads-for-creators-rdc-recap-and-what%E2%80%99s-next/3929106)
- **[ROBLOX] (Oct 2, 2026, RDC 2026 recap):**
  - All 21 campaigns studied were incremental, with a median +14% in play sessions and a median +10% in D7 retained users among exposed users.
  - About two in three games reinvesting up to 4% of earnings reached ROAS above 100%.
  - The Earnings objective is rolling out to about 30k games.
  - Example: Ink Game spent $250/day for a 277% return.
  — [DevForum: Ads Manager RDC Recap (Oct 2, 2026)](https://devforum.roblox.com/t/ads-manager-rdc-recap-earnings-roas-reporting-incrementality/4909790)
- **[FOLKLORE]** Anecdotes from the same Oct 2026 thread:
  - Ad-acquired players averaged about 5.4-min sessions vs about 12 min for RFY-acquired players.
  - Some creators say stopping ads doubled playtime or Home recommendations.
  - Some see Roblox Events, Standout Games and ads correlate with weaker RFY.
  - Others call this placebo.
  - Some report the new minimum bid works out to about 2.85 Robux per play, vs about 1 Robux per play under old sponsors.
  — [DevForum Oct 2026](https://devforum.roblox.com/t/ads-manager-rdc-recap-earnings-roas-reporting-incrementality/4909790); [DevForum: Sponsored Experiences moving to Ads Manager (2023-24)](https://devforum.roblox.com/t/sponsored-experiences-moving-to-ads-manager/2661756/171)

### Inferences
- Use ads to escape cold start (retrieval only needs "a very low minimum number of plays"), to test the FTUE and to gather data. Do not expect ads to raise RFY rank directly.
- Weekly updates matter only if they lift per-user D1-D28 return and playtime. Timing launches and events for Thursday or Friday ahead of Saturday peaks fits Roblox's seasonality note, though this is an inference.

### Gaps
- I found no data on per-participant-game uplift from The Hunt or The Games (2024). The Games (Jul-Aug 2024) was not researched in depth.
- I found no official statement on update cadence vs ranking.
- I found no official 2026 CPP figure.

## 6. Social features: Party, invites, co-play, notifications, Friend Referral

### Takeaway
"Intentional co-play days per user" is an official, secondary RFY signal. Roblox's June 2026 framing names co-play as one of three pillars, alongside retention and spend. Roblox provides invite prompts, invite toasts, a Friend Referral System (2025) with rewards for inviter and invitee, and same-server friend joins. Usage figures for these come mostly from older Roblox posts or from secondary reporting.

### Cited Findings
- **[ROBLOX]** Intentional co-play days per user is an "important" (second-tier) RFY signal. — [Creator Docs: Discovery](https://create.roblox.com/docs/discovery); [Discovery FAQ](https://create.roblox.com/docs/discovery-faq)
- **[ROBLOX] (Jun 2026):** Creators should "create long-term player value through retention, co-play, and spend". — [Roblox Newsroom (Jun 2026)](https://about.roblox.com/newsroom/2026/06/optimizing-discovery-great-games-reach-millions-players-roblox)
- **[ROBLOX] (Mar 2025):** RFY rewards how often users "interact with friends". The Friend Referral System creates a "viral loop" through referral links from invite prompts or the default invite menu. — [DevForum 2025 Discovery Roadmap](https://devforum.roblox.com/t/roblox%E2%80%99s-2025-discovery-roadmap-and-ways-to-reach-and-engage-your-audience/3557533)
- **[ROBLOX] (2025, approx. Apr):** Friend Referral lets players invite friends on and off Roblox. Roblox says players who play with friends spend more time in games. Creators can reward inviters (e.g., a badge or currency when a friend joins) and invitees (a welcome reward), and should use one-time rewards. — [DevForum: Announcing the Friend Referral System](https://devforum.roblox.com/t/announcing-the-new-friend-referral-system-for-your-experiences/3623795); [Creator Docs: Friend Invite Reward System](https://create.roblox.com/docs/production/promotion/referral-system)
- **[ROBLOX] (approx. Dec 2023, older):** Invite toast notifications, with mobile push opt-in, raised joins from experience invites by more than 200%. Joining a friend's invite bypasses matchmaking. — [DevForum: Updates to Invites](https://devforum.roblox.com/t/updates-to-invites-joining-friends-just-got-easier/2729692)
- **[ANALYST/secondary]** Gameranx, citing Roblox, reports co-play sessions are about 1.9x longer than solo sessions. I did not verify this against a primary source. — [Gameranx](https://gameranx.com/updates/id/536206/article/roblox-updates-friend-referral-system-for-games/)
- **[ANALYST]** GameAnalytics reports that friend-to-friend play gives longer sessions, more spending and more frequent returns. It recommends social hooks for games with 13-18 minute sessions. — [GameAnalytics](https://www.gameanalytics.com/reports/2025-roblox-report)

### Inferences
- Party games are naturally co-play-heavy, which suits the co-play signal. In-game invite prompts at natural moments (lobby, after a round), referral rewards and smooth friend-join should raise both co-play days and D1-D28 returns.
- "Intentional" co-play probably means play with friends or people the player chose to play with, not random server-mates. The exact definition was not found.

### Gaps
- I did not find the exact definition of "intentional co-play".
- I found no 2025-2026 official data on Experience Notifications (the opt-in push API) affecting retention or ranking.
- I found no data on Party (the platform party feature) and ranking.
- I found no primary source for the 1.9x co-play session figure.
