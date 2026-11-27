# AI Lead Scoring with Agentforce for Salesforce

Explainable lead scoring for real estate teams, with AI that explains the score and drafts the first touch, and Agentforce agent actions that any agent or flow can call.

Built by Sooner Tech Solutions, https://soonertechsolutions.com

> All data in this repo and in the demo org is fictional sample data, labeled "Fictional Sample Data (Lead Scoring demo)". No real people, clients, or results.

![Lead Scores dashboard showing fictional sample data](docs/screenshots/scoring-dashboard.png)

*The Lead Scores dashboard in a Developer Edition org: grade mix, score distribution, average score by source, and the hottest open leads. The counts include the 60 fictional scoring demo leads plus scored leads from the Speed to Lead demo in the same org.*

![Lead Score card on a fictional sample lead](docs/screenshots/scoring-lead.png)

*The Lead Score card on Casey Scoring Sample 51 (fictional sample data): score 92, grade A, reason chips, and next best action. This capture shows a rules fallback explanation. Running the Explain Lead Score agent action on the same lead now writes a Models API explanation, so a later recapture would show "Written by: Models API".*

## Why this design

Most "AI lead scoring" is a black box. Agents stop trusting a number they cannot explain. This project splits the job in two:

1. **The score is deterministic.** An Apex rules engine reads weights from Custom Metadata (source, intent, timeline, budget, financing, engagement, response speed) and returns a 0 to 100 score, an A to D grade, the top reasons with their points, and a next best action. Same inputs, same score, every time. Admins tune weights in Setup with no code.
2. **AI only does language.** The Models API and a Prompt Builder template turn the engine's facts into a plain English explanation and a first touch email or text. Prompts are grounded on the scoring facts and told not to invent listings, prices, or promises. If AI is off or unavailable, the app falls back to rule based text, so nothing breaks.

## What is in the box

| Piece | What it does |
| --- | --- |
| `LeadScoringEngine` | Rules engine over `Lead_Score_Factor__mdt` (24 starter rules). Best match per factor, clamp 0 to 100, top 3 reasons, next best action. |
| `LeadScoringTrigger` | Rescores a lead on insert and whenever a scoring field changes. |
| `LeadRescoreBatch` | Rescores every open lead after you change the weights. |
| `LeadAiService` | Explanation and first touch drafts through a provider chain: Prompt Template, then Models API, then rules fallback. Strips long dashes from model output. Saves the text on the lead. Never sends anything. |
| Agent actions | Four `@InvocableMethod` actions in the "Lead Scoring" category: **Score Lead**, **Explain Lead Score**, **Suggest Next Best Action**, **Draft First Touch Message**. Usable from Agentforce, Flow, and the REST actions API. |
| Agentforce metadata | `GenAiFunction` for each action (with input and output schemas) and a `GenAiPlugin` topic named **Lead Scoring** with instructions. |
| Prompt template | `Lead_First_Touch_Draft`, a Flex template with a Lead input, grounded on the score fields. |
| `leadScoreCard` LWC | Lead record page card: score ring, grade, green and red reason chips, next best action, and Explain, Draft email, Draft text buttons that show which engine wrote the text. |
| `leadScoreDashboard` LWC | Open lead KPIs, grade mix, score histogram, average score by source, and the hottest leads. |
| `Lead_Scoring_Admin` | Permission set for the app, tab, classes, and fields. |

## How it flows

```mermaid
flowchart LR
    L[Lead created or updated] --> T[LeadScoringTrigger]
    T --> E[LeadScoringEngine]
    M[(Lead_Score_Factor__mdt<br/>weights and reasons)] --> E
    E --> F[Score, grade, top reasons,<br/>next best action on the Lead]
    F --> C[leadScoreCard on the record page]
    F --> D[leadScoreDashboard]
    A[Agentforce topic: Lead Scoring] --> IA[Invocable agent actions]
    C --> S[LeadAiService]
    IA --> S
    IA --> E
    S --> P{AI mode}
    P -->|Prompt Template| PT[Lead_First_Touch_Draft]
    P -->|Models API| MA[Einstein Models API]
    P -->|Off or error| RF[Rules fallback text]
    PT --> O[Explanation or draft saved on the Lead,<br/>never sent]
    MA --> O
    RF --> O
```

## What actually works today (verified in our dev org)

We only list what we ran ourselves in a Salesforce Developer Edition org with Einstein generative AI turned on.

| Feature | Status |
| --- | --- |
| Rules engine, trigger, batch rescore, dashboard, record card | Working |
| Models API explanations and SMS drafts (`sfdc_ai__DefaultGPT4OmniMini`) | Working, called from Apex and through the agent actions |
| Prompt Builder template `Lead_First_Touch_Draft` for email drafts | Working, deployed as metadata and called through `ConnectApi.EinsteinLLM` |
| All four agent actions through the REST actions API (`/services/data/v66.0/actions/custom/apex/...`) | Working, including several leads in one call |
| `GenAiFunction` actions and `GenAiPlugin` topic | Deploy cleanly |
| Attaching the topic to a live Agentforce agent | Not verified. The demo org has not accepted the Agentforce terms, which Salesforce requires before agents can be turned on. See below. |
| Rules fallback when AI is off or fails | Working and covered by tests |

### Turning it into a live agent

1. In Setup, open **Einstein Setup** and turn on Einstein, then open **Agentforce Agents** and accept the terms to turn on Agentforce.
2. Open Agent Builder, create or open an agent, and add the **Lead Scoring** topic. Its four actions come along with it.
3. Assign `Lead_Scoring_Admin` to the agent user so the actions can read and update leads.

### AI settings

`Lead_Score_Setting__mdt.Default` controls the AI layer:

| Field | Default | Meaning |
| --- | --- | --- |
| AI Mode | Prompt Template | `Prompt Template` (email drafts use the template, everything else the Models API), `Models API`, or `Off` (rules text only) |
| Model Name | `sfdc_ai__DefaultGPT4OmniMini` | Models API model |
| Prompt Template Name | `Lead_First_Touch_Draft` | Template for email drafts |
| Grade A, B, C minimums | 75, 55, 35 | Grade thresholds |

## Scoring rules (starter weights)

All rules live in `Lead_Score_Factor__mdt`. Each row has a factor group, a field, an operator (Equals, Between, Is True), a value or range, points, and the reason shown to the agent. Only the best match per group counts.

| Factor | Examples |
| --- | --- |
| Source | Referral +20, Phone Call +15, Web Form +10, Portal +8, Open House +5 |
| Intent | Sell +15, Buy +10, Invest +10, Rent +2 |
| Timeline | Now +25, within 3 months +18, 3 to 6 months +10, 6 to 12 months +4, just browsing minus 5 |
| Budget | $500K or more +12, $250K to $500K +8, $100K to $250K +4 |
| Financing | Pre approved +12 |
| Engagement | Showing requested +10, 10 or more property views +6, 3 to 9 views +3, 3 or more saved listings +5 |
| Response speed | First response in 5 minutes or less +5, an hour or more minus 8 |

These weights are a starting point for a demo, not a benchmark. Tune them to your own data.

## Install

Requirements: Salesforce CLI, Node 22, and an org with Lightning. For the AI features, Einstein generative AI must be on. In an org without it, add `force-app/main/default/genAiFunctions`, `genAiPlugins`, and `genAiPromptTemplates` to `.forceignore` and set AI Mode to `Off`; scoring still works.

```bash
sf org login web --alias lead-scoring
./scripts/deploy.sh lead-scoring
sf org open --target-org lead-scoring --path lightning/n/Lead_Score_Dashboard
```

`deploy.sh` deploys with tests, assigns the permission set, runs the tests with coverage, loads 60 fictional leads, and rescores every open lead. Remove the sample data with `sf apex run --file scripts/apex/remove-sample-data.apex`.

The repo sets a Lightning record page with the Lead Score card as the Lead default. If you already have a custom Lead page, drop the `leadScoreCard` component onto it in Lightning App Builder instead.

### Try an agent action from the command line

```bash
sf api request rest "/services/data/v66.0/actions/custom/apex/ExplainLeadScoreAction" \
  --method POST --body '{"inputs":[{"leadId":"00Q..."}]}' --target-org lead-scoring
```

## Tests

* 20 Apex tests across `LeadScoringEngineTest`, `LeadAiServiceTest`, `LeadScoringActionsTest`, and `LeadScoreControllersTest`, with 97% coverage in the demo org test run. AI providers are injected in tests, so the suite never calls a live model.
* 7 Jest tests for the two Lightning web components.
* CI on every push: Apex formatting check, Jest, and a metadata conversion check.

```bash
npm ci
npm run test:unit
npm run lint:apex
```

## Project layout

```
force-app/main/default/
  classes/               engine, AI service, providers, agent actions, controllers, tests
  customMetadata/        24 scoring rules and the Default setting
  genAiFunctions/        Agentforce action definitions with schemas
  genAiPlugins/          Lead Scoring topic
  genAiPromptTemplates/  Lead_First_Touch_Draft
  lwc/                   leadScoreCard, leadScoreDashboard
  objects/Lead/          scoring and AI fields, record page override
scripts/                 deploy.sh and sample data scripts
```

## Screenshots

All screenshots show fictional sample data from the demo org.

- [Dashboard](docs/screenshots/scoring-dashboard.png): scored open leads, grade mix, histogram, average score by source, and hottest leads.
- [Lead record](docs/screenshots/scoring-lead.png): the Lead Score card on Casey Scoring Sample 51. The explanation in this capture is labeled rules fallback.

## More Sooner Tech Salesforce demos

These three apps are standalone SFDX projects. They can run in the same Developer Edition org, and each has its own repo, tests, and clearly labeled fictional sample data.

- [Brokerage Speed to Lead](https://github.com/coltonpomeroy/salesforce-speed-to-lead): Routes inbound real estate leads to the right agent, times first response, and escalates the ones nobody has touched.
- [Nonprofit Volunteer and Donor Hub](https://github.com/coltonpomeroy/salesforce-nonprofit-volunteer-donor): Shift capacity and waitlists, volunteer hour rollups, gifts and recurring gifts, and donor status. No NPSP required.
- **AI Lead Scoring with Agentforce** (this repo): Explainable rule based scores, AI explanations and first touch drafts, and Agentforce agent actions.

## About

Sooner Tech Solutions builds Salesforce, automation, and AI systems for small and mid sized teams. If you want explainable scoring like this tuned to your own pipeline, reach out at https://soonertechsolutions.com.

## License

MIT. See [LICENSE](LICENSE).
