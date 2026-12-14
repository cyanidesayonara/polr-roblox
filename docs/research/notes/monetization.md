# Ethical, kid-safe monetization on Roblox (2025-2026)

Research date: 2026-12-14. Not legal advice; this reports what the sources say. Most search summaries were produced by a summarizing tool and then checked against fetched pages where noted ("fetched"). Items marked "snippet only" were not fetched in full.

## 1. Revenue tools: how each works and what it earns

### Takeaway
Roblox now offers a wide menu: passes, developer products, private servers, Subscriptions, Roblox Plus payouts (new April 2026), Creator Rewards (since July 2025), Immersive/Rewarded Video ads, managed pricing and price optimization, paid access and catalog commissions. For a kid-facing party game, the safe earners are one-time passes, cosmetic developer products, paid private servers and passive platform payouts (Creator Rewards, Plus payouts), since rewarded video is barred for under-13s. Roblox publishes mechanics but almost no outcome figures.

### Cited Findings
**Official list of methods (Creator Hub monetization overview, fetched; page live Dec 2026)**
- Methods listed: Immersive ads, Roblox Plus payouts, Subscriptions (recurring monthly benefits), Passes (one-time Robux fee), Developer products (repeatable items: currency, potions etc.), Managed pricing, Price optimization, Paid access (Robux or local currency), Private servers (monthly Robux fee), Catalog fees/commissions on accessories and clothing, and Creator Store plugins/models (USD; minimum $4.99 for plugins and $2.99 for models) — [Roblox Creator Hub: Monetization](https://create.roblox.com/docs/en-us/production/monetization.md)
- Roblox holds the creator's share of each sale in escrow for 30 days — [Roblox Creator Hub: Monetization](https://create.roblox.com/docs/en-us/production/monetization.md)

**Creator Rewards (replaced Engagement-Based Payouts, formerly "Premium Payouts", and the Creator Affiliate program; fetched)**
- Daily Engagement Rewards: 5 Robux per qualifying user per day. The user must be an "Active Spender" who plays 10+ minutes, and the experience must be one of the first three the user launches that day. All creators began earning on 2025-07-24 with no enrollment — [Creator Hub: Creator Rewards](https://create.roblox.com/docs/en-us/creator-rewards.md)
- Active Spender: $9.99+ of qualifying purchases (Robux, Premium, UGC subscriptions) in the past 60 days, and not a New or Reactivated user in that window. The FAQ wording differs slightly ("active on the platform for at least 60 days") — [Creator Hub: Creator Rewards](https://create.roblox.com/docs/en-us/creator-rewards.md)
- Audience Expansion Rewards: a 35% revenue share on the first $100 of qualifying purchases anywhere on the platform, made over 60 days by New or Reactivated users the creator brings in by Share Link, direct link or search (10+ minutes of play on the join day). The experience must average 100+ DAU over those 60 days, and the creator must be ID-verified — [Creator Hub: Creator Rewards](https://create.roblox.com/docs/en-us/creator-rewards.md)
- Rewards are paid as Earned Robux with a 60-day hold — [Creator Hub: Creator Rewards](https://create.roblox.com/docs/en-us/creator-rewards.md)
- Roblox projected that twice as many experiences would earn 5+ Robux compared with Engagement-Based Payouts, and said payouts are uncapped (snippet only) — [DevForum: Introducing Creator Rewards (June 2025)](https://devforum.roblox.com/t/introducing-creator-rewards-earn-more-by-growing-the-community/3777628); [DevForum: Creator Rewards is Live (July 2025)](https://devforum.roblox.com/t/creator-rewards-is-live/3838257)
- Developers complained about the 60-day hold and asked for the old system back (community thread, snippet only) — [DevForum thread (2025)](https://devforum.roblox.com/t/shorten-the-hold-period-of-engagement-payouts-or-restore-the-old-premium-payouts-system/3956591)

**Roblox Plus (announced April 2026; replaces new Premium sign-ups)**
- Listed at $4.99/month. Roblox stopped taking new Premium sign-ups (snippet only) — [Roblox Newsroom: Introducing Roblox Plus (Apr 2026)](https://about.roblox.com/newsroom/2026/04/introducing-roblox-plus-subscription); [PCGamesN](https://www.pcgamesn.com/roblox/plus-subscription)
- Sign-up bonus: 250 Robux per month for each new subscriber's first three paid months (up to 750 Robux), but only when the player subscribes in your game via the `PromptRobloxSubscriptionPurchase` API. Free trials don't count (snippet only) — [Creator Hub: Roblox Plus](https://create.roblox.com/docs/production/monetization/roblox-plus); [Tubefilter (2026-04-13)](https://tubefilter.com/2026/04/13/roblox-plus-creator-payouts)
- Paid private server payout: up to 100 Robux per Plus subscriber who spends 60+ cumulative minutes in a game's *paid* private servers over 30 days. This is capped at the 5 paid servers the user spent most time in, and free private servers are not eligible (snippet only) — [Creator Hub: Roblox Plus](https://create.roblox.com/docs/production/monetization/roblox-plus)
- The one-per-game limit applies only to private servers Plus grants for free. Creators can still sell any number of private servers at their own price (snippet only) — [DevForum: Changes to Roblox Plus Private Server Limits (2026)](https://devforum.roblox.com/t/changes-to-roblox-plus-private-server-limits/4739922)

**DevEx (cash-out) rates**
- 2025-09-05: DevEx rate raised 8.5%, to about $0.0038 per Robux ($380 per 100,000 Robux) (snippet only) — [BusinessWire (2025-09-05)](https://www.businesswire.com/news/home/20250905587466/en); [PocketGamer.biz](https://www.pocketgamer.biz/roblox-creators-will-now-earn-85-more-from-developer-exchange)
- April 2026 announcement: a 42% higher DevEx rate (from $0.0038 to about $0.005396 per Robux) only for spend by US players aged 18+ in eligible games, starting 2026-06-08. It covers passes, Robux subscriptions, select in-game items and private servers (snippet only) — [Roblox Newsroom (Apr 2026)](https://about.roblox.com/newsroom/2026/04/roblox-fuels-high-fidelity-games-over-18-players-increases-qualifying-devex-rate-42); [Tubefilter (2026-05-01)](https://www.tubefilter.com/2026/05/01/roblox-hikes-developer-earnings-by-42-but-only-if-they-make-games-aimed-at-adults/)

**Ads**
- Rewarded Video earnings = EPM × impressions. In August 2025 Roblox said it expected Rewarded Video to make "up to 3%" of a creator's earnings in the first months. Rewarded Video opened to all ads-eligible creators in early 2026. Eligibility per docs: creator 13+, ID-verified, public game with 2,000+ unique monthly visitors (snippet only) — [DevForum: More Creators Can Now Use Rewarded Video Ads (Aug 2025)](https://devforum.roblox.com/t/more-creators-can-now-use-rewarded-video-ads/3838678); [DevForum: Rewarded Video available to all ads eligible creators (2026)](https://devforum.roblox.com/t/rewarded-video-ads-are-now-available-to-all-ads-eligible-creators/4063278); [Creator Hub: Rewarded video ads](https://create.roblox.com/docs/production/promotion/rewarded-video-ads)
- Rewarded Video launched with Google in April 2025 — [Roblox Newsroom (Apr 2025)](https://about.roblox.com/newsroom/2025/04/roblox-scales-video-ads-partners-with-google)
- Third-party estimate (not official): rewarded video eCPM of $6-12 — [rolearn.dev trend report](https://rolearn.dev/trend-reports/roblox-monetization-trends-devex-creator-rewards)

**Price optimization and managed pricing**
- Price optimization tests price points. Optimized prices are applied only when results show positive incremental total revenue. 98% of users see test prices and 2% see the originals. A 2024 announcement said tests complete in about two weeks (snippet only) — [Creator Hub: Price optimization](https://create.roblox.com/docs/production/monetization/price-optimization); [DevForum: Introducing Price Optimization (2024)](https://devforum.roblox.com/t/introducing-price-optimization-find-the-best-prices-for-in-experience-items-and-passes/3186081)
- Managed Pricing (2026) is a one-time opt-in that optimizes prices across products and regions over time — [DevForum: Managed Pricing (2026)](https://devforum.roblox.com/t/managed-pricing-one-system-for-better-pricing-and-earnings-growth/4684738); [Creator Hub: Monetization](https://create.roblox.com/docs/en-us/production/monetization.md)
- Pass Free Trials were announced in late 2026, with metrics for trial revenue, conversion and trials started (snippet only) — [DevForum: Introducing Pass Free Trials](https://devforum.roblox.com/t/introducing-pass-free-trials/4995943)

### Inferences
- A party game aimed at Select users should lean on passes, cosmetic developer products, paid private servers (which now also earn Plus payouts) and Creator Rewards. Rewarded video is closed to under-13s (see section 4) and is small anyway (about 3% of earnings, per Roblox).
- Creator Rewards favour games that kids open first each day (one of the first three launches) and that bring in new or lapsed players through Share Links. That suits party games, which are often shared among friends.
- The 42% DevEx bonus applies to 18+ US spend only, so a kid-focused game will not benefit from it.

### Gaps
- No official or credible figures for Subscriptions, Immersive Ads or Commerce/avatar-item earnings for typical games.
- No published uplift percentages from price optimization or managed pricing.
- I did not find the "R6 condition" the brief mentions in any source; it may be informal or misnamed.

## 2. Benchmarks: conversion, ARPPU, ARPDAU, Robux per visit, price points

### Takeaway
The best 2026 dataset (GameAnalytics, 500+ games with 1M+ MAU, Aug 2025 to Jul 2026) puts payer conversion at 3.8%, median ARPPU at $0.70 and top-5% ARPPU at $4.80. Results are extremely top-heavy. Roblox does not publish platform-wide targets. Platform-level bookings per DAU was about $12 per quarter in Q3 2026.

### Cited Findings
- GameAnalytics (published 2026-09-25; data Aug 2025 to Jul 2026; 500+ Roblox games with 1M+ MAU, fetched):
  - Payer conversion: 3.80% of players spent anything, down from 4.2% two years earlier.
  - Median ARPPU: $0.70 (top 10% $2.33; top 5% $4.80; top 1% $55.31).
  - Annual spend per paying player: median $0.81 (top 10% $8.88; top 1% $86.36).
  - Retention: median D1 10.3%, D7 1.6%, D30 0.5% (top 1%: 22.2/9.1/4.7%).
  - Median game session 9.8 minutes; median player daily time in a game 22.4 minutes.
  - No ARPDAU and no genre breakdown.
  - Since August 2026, Roblox guidance says games strong in both retention and monetization may get more Home exposure.
  
  — [GameDev Reports / GameAnalytics (2026-09-25)](https://gamedevreports.substack.com/p/gameanalytics-key-roblox-and-roblox)
- 2025 Roblox Benchmark Report (InvestGame): ARPPU is generally under $1 for most games, the median is just over $1.20, and only the very top games reach just over $5 (snippet only; the two medians conflict within the summary) — [InvestGame (2025)](https://investgame.net/news/pdf/the-2025-roblox-benchmark-report/)
- Informal guides give payer conversion of 1-2% or 2-5% and tycoon ARPPU of 100-300 Robux. These are low-quality and conflict with each other — [Medium guide (2026)](https://medium.com/@andy.a.g/the-complete-guide-to-monetizing-a-roblox-game-in-2026-c5e915a7c778); [GitHub game-designer guide](https://github.com/AlexWynn-AM/game-designer/blob/main/guides/monetization-retention-live-ops.md)
- Roblox's analytics dashboard shows "similar experiences" benchmarks for payer conversion and ARPPU, but no platform-wide averages are published (snippet only) — [Creator Hub: Analytics dashboard](https://create.roblox.com/docs/production/analytics/analytics-dashboard#developer-statistics); [metaclip guide](https://metaclip.app/guides/roblox-retention-benchmarks)
- Platform, Q3 2026 (reported 2026-10-29):
  - Bookings were $1,697M, down 12% year on year.
  - DAU was 138M, down 9% year on year.
  - Average monthly unique payers were 30M, down 16%.
  - Bookings per monthly unique payer rose 5%.
  - Average bookings per DAU was $12.29 (one secondary source; unverified against the letter).
  - Q4 2026 bookings guidance is $1.89-2.00B.
  
  — [Gaming.net](https://gaming.net/roblox-q3-revenue-rises-16-as-bookings-fall-12-to-1-7-billion); [GamesBeat](https://gamesbeat.com/roblox-grows-revenues-in-q3-by-16-but-stock-falls-in-after-hours-trading/); [Quartr](https://quartr.com/events/roblox-rblx-q3-2026_ozGBemPh)
- Robux per visit: one DevForum developer reported about 0.32 Robux per visit and called it low (anecdote) — [DevForum thread](https://devforum.roblox.com/t/how-can-i-monetize-my-game-better-low-revenue-per-visit/1625049)
- Price points: a guide argues that a 50-100 Robux pass converts far more than a 500 Robux one (opinion, not data) — [creation.dev blog](https://www.creation.dev/blog/monetize-your-roblox-game)

### Inferences
- At $0.0038/Robux, a median ARPPU of $0.70 is roughly 180 Robux of player spend. That is consumer dollars, not creator take, and the two should not be mixed.
- Payer counts fell 16% while spend per payer rose 5% in Q3 2026. Spending is concentrating among fewer payers, which raises the stakes of designing for whales versus a kid-safe broad base.

### Gaps
- No credible ARPDAU or Robux-per-visit benchmark by game size or genre.
- No reliable data on typical cosmetic price points; I found only opinion.

## 3. Kid-safe free progression systems

### Takeaway
Roblox's own guidance supports earned content and live-ops updates and discourages timers and appointment mechanics. I found no sourced case studies of specific top games' free battle passes or daily rewards.

### Cited Findings
- Roblox: "Don't be afraid to make users earn access to new content". It recommends weekly updates as ideal and monthly as the minimum cadence — [Creator Hub: Monetization](https://create.roblox.com/docs/en-us/production/monetization.md)
- Roblox says appointment mechanics and timers are unpopular with Roblox users "who take issue with their fun coming to a premature end", and that users may downvote games over monetization they dislike — [Creator Hub: Monetization](https://create.roblox.com/docs/en-us/production/monetization.md)
- ICO games guidance recommends checkpoints, natural breaks and break prompts, and asks designers to risk-assess time-limited offers aimed at children — [ICO: Top tips for games designers](https://ico.org.uk/for-organisations/childrens-code-hub/top-tips-for-games-designers-how-to-comply-with-the-children-s-code)

### Inferences
- A free track (cosmetics unlocked by play, generous daily rewards without streak loss penalties) fits both Roblox guidance and the ICO's break-friendly design. Creator Rewards also pays for daily early launches, which gives a business reason for daily-return features.

### Gaps
- No sourced examples of what top Roblox games currently do with season passes or daily rewards; a targeted look at individual top games would be needed.

## 4. Roblox policy 2025-2026: random items, monetization rules, under-13 and Kids/Select, dark patterns, parental controls, age checks

### Takeaway
Paid random items must disclose all outcomes with numerical odds and must be blocked via `PolicyService` where restricted. Roblox's monetization docs explicitly forbid false urgency and fake scarcity, and ask creators to avoid pushy language toward minors. Since June 2026, accounts are split into Kids (5-8), Select (9-15) and standard (16+). Reaching Kids/Select requires a creator who is ID-verified, has 2-Step Verification and pays a fee or holds a Plus/Premium subscription, plus a Minimal/Mild/Moderate rating and an engagement-based evaluation. Rewarded video ads and rewards for ad engagement are barred for under-13s.

### Cited Findings
**Paid random items (docs page shows last update 2026-10-15; snippet only)**
- Applies to random items bought directly or indirectly with Robux, including via paid in-game currency, such as a Robux prize wheel or gems spent on a wheel — [Creator Hub: Paid random items](https://create.roblox.com/docs/production/monetization/paid-random-items)
- Creators must show all possible outcomes with actual numerical odds before purchase. Odds-boosting items must be explained, and displayed odds must update dynamically — [Creator Hub: Paid random items](https://create.roblox.com/docs/production/monetization/paid-random-items)
- `PolicyService:GetPolicyInfoForPlayerAsync()` returns `ArePaidRandomItemsRestricted` and `IsPaidItemTradingAllowed`. If restricted, the user must not be able to use paid random generators. Creators may remove the item, block the purchase with a message, or teleport the user away, and must also block trading of outcomes — [Creator Hub: Paid random items](https://create.roblox.com/docs/production/monetization/paid-random-items)
- `PolicyService` must be used to check eligibility for subscriptions, commerce, paid random items, item trading and immersive ads — [Creator Hub: Monetization](https://create.roblox.com/docs/en-us/production/monetization.md)

**Dark patterns and fairness (Roblox's own rules, fetched)**
- "Users must never be misled, confused, or pressured into purchases in ways they did not intend." — [Creator Hub: Monetization](https://create.roblox.com/docs/en-us/production/monetization.md)
- Specific rules from the same page:
  - No false "almost out of stock" or "limited time" claims.
  - No countdown timers that are inaccurate or reset for the same item.
  - A discount is not genuine if the item is always on sale.
  - Very short discounts meant to pressure users are not fair.
  
  — [Creator Hub: Monetization](https://create.roblox.com/docs/en-us/production/monetization.md)
- Toward minors, promotions should suit all audiences by default and avoid pushy or urgent messages. Roblox suggests "View Item" instead of "GET IT NOW", "See Price" instead of "LAST CHANCE, ACT NOW", and "Open Shop" instead of "BUY BEFORE IT'S GONE!" — [Creator Hub: Monetization](https://create.roblox.com/docs/en-us/production/monetization.md)
- The monetization page does not mention "pay-to-win" — [Creator Hub: Monetization](https://create.roblox.com/docs/en-us/production/monetization.md)

**Kids and Select accounts (2026)**
- Roblox Kids (ages 5-8) allows Minimal/Mild content with chat off by default. Roblox Select (ages 9-15) allows up to Moderate content with chat introduced gradually. Rollout began in early June 2026, and users move to standard accounts at 16. Age comes from a linked parent or Roblox age checks. Roblox plans to move to IARC ratings — [NBC News (2026-04-13)](https://www.nbcnews.com/tech/tech-news/roblox-age-based-accounts-children-teens-rcna331582); [Creator Hub: Roblox Kids and Select](https://create.roblox.com/docs/production/publishing/kids-and-select)
- Publishing to Kids/Select (docs, fetched) requires:
  - An age-checked, verified creator (facial age estimation if under 18; government ID if 18+).
  - 2-Step Verification.
  - A one-time refundable per-game fee, or a Plus/Premium subscription of 2+ months.
  - A rating of Minimal, Mild or Moderate.
  - Passing evaluation: 100 unique plays by highly engaged age-checked users within 60 days. Until then, the game shows only to age-checked users 16+.
  
  — [Creator Hub: Roblox Kids and Select](https://create.roblox.com/docs/production/publishing/kids-and-select)
- Conflict on thresholds and fees:
  - The 2026-06-16 DevForum announcement (updated July 2026) says entry needs 500 Highly Engaged Players and maintenance needs 25 over 60 days (lowered from 100). It gives the expedited review fee as 100,000 Robux (refundable after 90 days, 48-hour review) and the publishing fee as 1,000 Robux or two months of Plus/Premium.
  - The docs page says 100 plays and an expedited fee of 50,000 Robux.
  - Check the live docs.
  
  — [DevForum: Kids and Select Global Launch (2026-06-16)](https://devforum.roblox.com/t/roblox-kids-and-select-global-launch-upcoming-updates-to-eligibility-ads-manager-and-expedited-review/4685717); [Creator Hub: Roblox Kids and Select](https://create.roblox.com/docs/production/publishing/kids-and-select)
- The Kids/Select docs page sets no monetization-specific rules (no extra random-item, ad or purchase rules beyond platform-wide ones) — [Creator Hub: Roblox Kids and Select](https://create.roblox.com/docs/production/publishing/kids-and-select)
- Parental controls (since 2024): linked parents can block games and users, set chat, screen time and spending limits. Kids get the full suite including Approved Experiences. Select gets the full suite through age 12 and certain controls through 15 — [NBC News (2026-04-13)](https://www.nbcnews.com/tech/tech-news/roblox-age-based-accounts-children-teens-rcna331582); [Creator Hub: Roblox Kids and Select](https://create.roblox.com/docs/production/publishing/kids-and-select)

**Ads and under-13s (secondary sources, 2026)**
- Under-13 ads are limited to direct deals with no programmatic buying. Home banners and some in-game placements (billboards) are allowed, but rewarded video is not — [AdExchanger](https://www.adexchanger.com/gaming/roblox-opens-up-advertising-to-kids-under-13/)
- Developers cannot reward under-13 users for viewing or engaging with ads, and personalized ads are barred for under-18s. Food, cosmetics, pharma and financial ads are reportedly barred for under-13s — [BigGo Finance (2026-03-23)](https://finance.biggo.com/news/202603230427_roblox-ad-platform-revamp-revenue-share-age-restrictions); [Cloudspress](https://www.cloudspress.com/roblox-isnt-banning-every-advert-for-under-13s-heres-what-the-rules-actually-do/)
- One analysis notes that Roblox has not published a full list of under-13 ad formats (June 2026) — [Cloudspress](https://www.cloudspress.com/roblox-isnt-banning-every-advert-for-under-13s-heres-what-the-rules-actually-do/)

**Outside criticism of Roblox monetization (2025-2026)**
- A University of Sydney study of 15 top-earning Roblox games found 14 misleading, deceptive or unfair monetization practices (2026-05-17, snippet only) — [University of Sydney](https://www.sydney.edu.au/news-opinion/news/2026/05/17/inside-the-pay-to-play-world-of-roblox-targeting-children-.html)
- An IEEE ConPro 2025 brief found that most popular Roblox worlds it reviewed used manipulative or deceptive monetization — [Eiger, ConPro 2025](https://ieee-security.org/TC/SPW2025/ConPro/papers/eiger-conpro25.pdf)
- A SOUPS 2025 study interviewed 20 Roblox developers. It names layered currencies (Robux, coins, gems, VIP, Premium) and obscured prices as predatory patterns — [SOUPS 2025 slides](https://www.usenix.org/sites/default/files/conference/protected-files/soups2025_slides_song.pdf)

### Inferences
- For Select, the practical requirements are: rating Moderate or below, an evaluation that is engagement-gated, no paid random items unless disclosed and `PolicyService`-gated, no reward-for-ads loops for under-13s, and no false urgency. Dropping paid random items entirely avoids the `PolicyService` branching.
- Layered premium currencies are both flagged by academics and conflict with the transparency spirit of Roblox's own rules, so direct Robux pricing is the safer design.

### Gaps
- I did not find primary text for the 2026 under-13 ad rules (only secondary sources).
- No details on the January 2026 facial age-check rollout for chat, or how many users it affected. One headline claims "29M users vanished" (unverified) — [tech-insider](https://tech-insider.org/roblox-age-verification-2026/)
- Unverified, single secondary source: an FTC complaint (May 2026) about Robux bundle exchange rates — [instreamly](https://instreamly.com/posts/loot-boxes-fomo-and-fake-scarcity-8-dark-patterns-brands-must-audit-before-launching-in-roblox/)

## 5. Party/minigame monetization vs simulators/tycoons

### Takeaway
There is no reliable public revenue data for Roblox party or minigame games. Third-party trackers suggest simulators earn the most in total and party/casual much less, but these are model estimates. Party-game monetization advice centres on cosmetics (emotes, trails, effects) and private servers, and is anecdotal.

### Cited Findings
- A third-party tracker estimates total revenue of about $3.6B for simulation, $2.3B for roleplay/avatar sim and $564M for party/casual. It notes that totals favour genres with many games — [profitable.app genres (Nov 2026)](https://profitable.app/roblox/genres)
- ROLearn Q3 2025: simulators averaged 1.50M concurrent users (+3% quarter on quarter) and tycoons 0.92M (flat) — [rolearn.dev Q3 2025](https://rolearn.dev/trend-reports/q3-2025-market-trends/)
- Calculator sites estimate payer conversion of about 4% for simulators and 3% for tycoons (community estimates) — [calculatorsuniverse](https://calculatorsuniverse.com/blog/roblox-game-revenue-genre-conversion-explained)
- One gaming-tools page has internally inconsistent figures for simulators, so I did not use it — [gaming-tools.com](https://gaming-tools.com/roblox/statistics/most-popular-game-genres/)
- Guides say clothing, accessories, emotes and chat effects drive revenue in social games, and that PvP games should sell cosmetics, trails, emotes and convenience (opinion) — [creation.dev](https://www.creation.dev/blog/monetize-your-roblox-game); [revix.tech](https://revix.tech/blog/how-to-make-money-on-roblox)

### Inferences
- Party games likely earn less per user than simulators, whose progression loops sell boosts. Party games must instead rely on visible social cosmetics and private servers for friend groups, which Plus now pays extra for.

### Gaps
- No developer postmortem with revenue figures for a Roblox party or minigame game was found.
- No per-genre ARPPU or ARPDAU from a credible source.

## 6. Ethical design guidance (Roblox, UK AADC/ICO, FTC)

### Takeaway
Regulators have penalised dark patterns and loot boxes aimed at kids: Epic paid $245M in refunds and HoYoverse paid $20M. The UK ICO's games guidance tells designers to avoid harmful nudges, risk-assess time-limited offers and loot boxes, and build in breaks. Roblox's own rules echo these.

### Cited Findings
- **FTC v. Epic (Fortnite):**
  - $520M total: a $275M COPPA penalty plus $245M for dark patterns that led to unwanted charges.
  - The order was finalized in March 2023.
  - The first refund round in December 2024 paid $72M+ across 629,344 refunds (average $114). A later round of about $126M was reported, date unclear.
  
  — [FTC press release (Dec 2024)](https://ftc.gov/news-events/news/press-releases/2024/12/ftc-sends-refund-payments-consumers-impacted-epic-games-unlawful-billing-practices?os=w); [PC Gamer](https://www.pcgamer.com/au/games/battle-royale/us-federal-trade-commission-sends-out-the-first-wave-of-usd72-million-in-refunds-to-fortnite-players-that-epic-used-dark-patterns-to-trick/); [Tom's Hardware](https://www.tomshardware.com/video-games/ftc-to-give-usd126-million-back-to-fortnite-players-who-were-charged-for-unwanted-items-950-000-payments-refunded-and-the-deadline-to-claim-your-cash-was-just-extended)
- **FTC v. HoYoverse (Genshin Impact), January 2025:**
  - $20M settlement.
  - The FTC alleged COPPA violations and misleading loot-box odds and costs.
  - HoYoverse must disclose odds and virtual-currency exchange rates, and is barred from selling loot boxes to under-16s without parental consent.
  - No admission of wrongdoing.
  
  — [FTC business blog (Jan 2025)](https://ftc.gov/business-guidance/blog/2025/01/level-tips-businesses-ftcs-settlement-genshin-impact-developer-hoyoverse); [PC Gamer](https://www.pcgamer.com/games/rpg/ftc-says-genshin-impact-deceived-children-and-orders-its-publisher-to-pay-a-usd20-million-fine-and-stop-selling-loot-boxes-to-kids); [Deceptive Patterns](https://www.deceptive.design/articles/genshin-impact-game-developer-will-be-banned-from-selling-lootboxes-to-teens-under-16-without-parental-consent-pay-a-20-million-fine-to-settle-ftc-charges)
- **UK ICO Children's code games tips (Feb 2023; flagged older):**
  - No nudges toward poor privacy choices; use positive nudges such as "sensible purchasing of in-game items".
  - Assess and document the risks of time-limited or one-time offers aimed at children.
  - Risk-assess randomised rewards and loot boxes.
  - Add checkpoints, natural breaks and break prompts.
  - The page says it is under review after the Data (Use and Access) Act (2025-06-19). The tips are best practice, not binding.
  
  — [ICO: Top tips for games designers](https://ico.org.uk/for-organisations/childrens-code-hub/top-tips-for-games-designers-how-to-comply-with-the-children-s-code); [ICO press release (Feb 2023)](https://ico.org.uk/about-the-ico/media-centre/news-and-blogs/2023/02/new-guidance-to-industry-issued-for-game-developers-on-protecting-children); [Wiggin commentary](https://wiggin.co.uk/?p=20707)
- **Roblox's own guidance:** see section 4 (no false urgency, no fake scarcity, genuine discounts, calm button wording for minors, odds transparency) — [Creator Hub: Monetization](https://create.roblox.com/docs/en-us/production/monetization.md)

### Inferences
- Common threads across the FTC, ICO and Roblox rules:
  - Clear prices, with no confusing currency layers.
  - Purchase flows that are hard to trigger by accident, with confirmation.
  - No disguised gambling.
  - No manufactured urgency.
  - Natural stopping points.
- A design built on these meets all three sets of expectations at once.

### Gaps
- I did not review EU-specific rules (DSA, the consumer protection network's 2025 virtual-currency principles) or Roblox's Terms/Community Standards text on monetization beyond the Creator Hub pages.
