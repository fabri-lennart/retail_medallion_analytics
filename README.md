# Retail Medallion Analytics

A retail analytics pipeline built with **dbt** on a **medallion architecture** (bronze → silver → gold), developed with modern conventions and AI agents.

This repo is built to be worked on by people *and* AI agents (such as [Claude Code](https://claude.com/claude-code)) together. Rules, architecture decisions and coding standards are not kept in people's heads. They live in files the agent reads, tools the agent can call, and checks that run on everything the agent writes.

> Structure follows [Structuring Your dbt Project for AI-Powered Development](https://xebia.com/blog/structuring-your-dbt-project-for-ai-powered-development/) (Xebia).

**Status:** the pipeline is built and green. `dbt build` runs 226 nodes — 6 seeds, 6 staging views, 3 ephemeral intermediate models, 4 mart tables, 1 incremental fact and 209 tests — in about 11 seconds on DuckDB, and the same project has been built end to end on BigQuery. What is still open is tooling around it, not the pipeline: see [Roadmap](#roadmap).

---

## Contents

- [What this project is for](#what-this-project-is-for)
- [Quick start](#quick-start)
- [Targets](#targets)
- [Repository layout](#repository-layout)
- [Medallion layers](#medallion-layers)
- [How the agent reads this project](#how-the-agent-reads-this-project)
- [**How to submit an issue**](#how-to-submit-an-issue) ← start here if you want to propose work
- [Branch strategy](#branch-strategy)
- [Commit conventions](#commit-conventions)
- [Pull request checklist](#pull-request-checklist)
- [Roadmap](#roadmap)
- [References](#references)

---

## What this project is for

There are two deliverables, and the second one is the real point.

### 1. A working retail analytics pipeline

Turn raw retail data (sales, products, customers, stores, inventory) into **reliable, tested, documented analytics tables** that answer business questions:

- How much revenue do we make per store, product and day?
- Who are our customers, and how does their behaviour change over time?
- Which products sell well, and which are running low on stock?

### 2. A portfolio piece: data engineering as practised in the agent era

The pipeline is the artefact. The *way it is built* is the demonstration. This repo exists to show, in a form anyone can inspect, that I can:

| Skill | Where you can see it |
|---|---|
| **Classic data engineering** | A medallion architecture implemented in dbt with enforced layer boundaries, grain, keys, tests and incremental strategy — `models/`, `dbt_project.yml`. |
| **Writing specs an agent can execute** | Issues are specifications with explicit scope, data contract and acceptance criteria, written *before* a branch exists — see [How to submit an issue](#how-to-submit-an-issue). |
| **Writing Markdown for machines and humans** | `CLAUDE.md` is a rulebook: unambiguous, testable statements an agent can follow and a reviewer can check. `README.md` is the human narrative. Different audiences, written differently on purpose. |
| **Agentic development** | The agent is constrained by hooks, and every rule it must follow is written down in `CLAUDE.md` rather than re-explained each session. *(`.mcp.json`, skills and slash commands are on the [roadmap](#roadmap), not built.)* |
| **Quality that is automatic, not optional** | `dbt-bouncer` for conventions, `sqlfmt` on every edit, `dbt build` for proof. CI runs `sqlfmt --diff` and `dbt parse` today; the full build is on the [roadmap](#roadmap). |
| **Engineering discipline** | A documented [branch strategy](#branch-strategy), [commit conventions](#commit-conventions) followed from the first commit, and a six-point issue spec. *(Branch protection and AI review are on the [roadmap](#roadmap).)* |

Three principles hold it together:

1. **Rules before code.** Every convention is written down first, so an agent can follow it.
2. **Specs before branches.** Work that is not specified is not started — by me or by an agent.
3. **Quality is automatic.** Formatting, naming, tests and docs are checked identically locally and in CI.

---

## Quick start

**Prerequisites:** Python 3.11+, [`uv`](https://docs.astral.sh/uv/), and git.

```bash
git clone <repo-url> && cd retail_medallion_analytics

uv sync                                          # install Python tools
uv run dbt deps                                  # install dbt packages
uv run dbt build                                 # build + test everything
uv run dbt-bouncer --config-file dbt_bouncer.yml # check conventions
```

That runs against **DuckDB**, the default `dev` target — no cloud account, no cost. A `prod` target for BigQuery exists and reads everything from environment variables; see [Targets](#targets).

To develop with an agent, open the repo in Claude Code. It picks up `CLAUDE.md` on its own.

---

## Targets

| Target | Warehouse | Use |
|---|---|---|
| `dev` *(default)* | DuckDB, file under `target/` | Everyday work. Costs nothing. |
| `ci` | DuckDB, in-memory | GitHub Actions. |
| `prod` | BigQuery | Proving it on a real warehouse. |

`profiles.yml` is committed and holds **no credentials**. BigQuery takes its project, dataset and location from environment variables and defaults to `oauth`:

```bash
export DBT_BIGQUERY_PROJECT=<your-gcp-project>
export DBT_BIGQUERY_DATASET=retail_analytics
export DBT_BIGQUERY_LOCATION=US        # must match where your datasets live
uv run dbt build --target prod
```

Building on `prod` creates three datasets — `raw_retail`, `staging` and `marts`. They are small, but they are yours to delete when you are done.

---

## Repository layout

```
retail_medallion_analytics/
│
├── CLAUDE.md                 ← 1. The agent's rulebook (read first)
├── README.md                 ←    Project overview for humans (this file)
│
├── dbt_project.yml           ← 2. dbt configuration (layers, materializations)
├── profiles.yml              ←    Targets: dev/ci on DuckDB, prod on BigQuery
├── dbt_bouncer.yml           ← 3. Convention checks (naming, tests, docs)
├── pyproject.toml            ←    Pinned tools (dbt, sqlfmt, dbt-bouncer)
│
├── seeds/                    ← 4. Raw CSVs standing in for POS, ERP and CRM
├── models/                   ← 5. The actual pipeline
│   ├── staging/              ←    Bronze: clean copy of each source
│   ├── intermediate/         ←    Silver: business logic and joins
│   └── marts/                ←    Gold: final facts and dimensions
├── macros/                   ←    generate_schema_name: one schema per layer
├── tests/                    ←    Singular tests: reconciliation, boundaries
│
├── scripts/
│   └── generate_seed_data.py ←    Deterministic, deliberately dirty seed data
│
└── .github/
    └── workflows/
        └── lint.yml          ← 6. CI: sqlfmt --diff + dbt parse
```

> `.mcp.json` and `.claude/settings.local.json` exist locally as gitignored placeholders. Skills, slash commands and the MCP server are on the [roadmap](#roadmap).

<details>
<summary>File-by-file reference</summary>

| Path | Who reads it | What it contains |
|---|---|---|
| `CLAUDE.md` | Agent + humans | Naming per layer, SQL style, materializations, required tests and docs, YAML conventions, targets. **The single source of truth.** |
| `README.md` | Humans | What the project is, why it exists, how it is organized. |
| `dbt_project.yml` | dbt | Paths, default materialization and schema per layer, `quoting`, project vars. |
| `profiles.yml` | dbt | The three targets. No credentials: BigQuery reads env vars. |
| `dbt_bouncer.yml` | [`dbt-bouncer`](https://github.com/godatadriven/dbt-bouncer) | ~35 checks: "staging starts with `stg_`", "every model has a description", "marts never reference a source". |
| `pyproject.toml` | `uv` / pip | Pinned tool versions and `sqlfmt` / `ruff` line length, so local and CI match. |
| `seeds/*` | dbt | Six CSVs standing in for POS, ERP and CRM, with their docs in `_raw__seeds.yml`. |
| `models/*` | dbt | The three layers — see below. |
| `macros/generate_schema_name.sql` | dbt | Gives each layer its own schema instead of prefixing the target's. |
| `tests/*` | dbt | Three singular tests: `fct_sales` reconciles with staging, marts never read staging directly, no sales outside the expected window. |
| `scripts/generate_seed_data.py` | Humans | Regenerates the seeds. Fixed RNG seed, with seasonality, guest checkouts and returns, so a broken model cannot look fine against flat data. |
| `.github/workflows/lint.yml` | GitHub Actions | The cheap half of CI: `sqlfmt --diff` and `dbt parse --target ci`. No warehouse needed. |

</details>

---

## Medallion layers

| Medallion | dbt layer | Purpose | Naming | Materialization |
|---|---|---|---|---|
| Bronze | `staging` | Clean, typed copy of raw data | `stg_<source>__<entity>` | view |
| Silver | `intermediate` | Business logic, joins | `int_<entity>_<verb>` | view / ephemeral |
| Gold | `marts` | Ready for analytics and BI | `fct_<event>`, `dim_<entity>` | table / incremental |

Data flows **forward only**: `sources → staging → intermediate → marts`. A layer never references a later layer, and marts never read sources directly.

YAML files: `_<source>__sources.yml` for sources, `_<layer>__models.yml` for model docs and tests.

---

## How the agent reads this project

```
 1. CLAUDE.md        → the rules. Conflicts with anything else? CLAUDE.md wins.
 2. README.md        → the goal and where things live.
 3. the YAML         → read _<layer>__models.yml and _<source>__sources.yml.
                       Never invent a table or a column: they are all declared.
 4. write the code   → correct layer, correct naming, correct CTE pattern.
 5. sqlfmt + bouncer → formatting and conventions checked automatically.
 6. dbt build        → prove it: the model, its tests, and everything downstream.
```

CI runs against the same `CLAUDE.md`, so a rule improved once applies locally *and* in pull request reviews.

---

## How to submit an issue

> **The rule: an issue is accepted only when it is a specification.**
>
> This is what the whole project rests on. In agentic development, an underspecified issue does not produce a slow result — it produces a confident wrong one. The spec is the interface between the person and the agent; the clearer it is, the less of the work is review and rework.

### Before you open one

- **Search first.** If an open issue covers it, comment there instead of opening a duplicate.
- **One issue, one concern.** If it needs two titles, it is two issues.
- **Know which kind it is** — the six-point spec below applies to all of them, but what you fill in differs:

| Kind | Use it for | Title format |
|---|---|---|
| `feat` | A new model, column, test or capability | `feat: add stg_sales__orders` |
| `fix` | A defect in existing logic, grain, or data | `fix: fct_sales duplicates on order_line_id` |
| `docs` | Descriptions, YAML docs, README, diagrams | `docs: document dim_customer columns` |
| `chore` | Tooling, CI, dependencies, config | `chore: pin dbt-bouncer to 1.4.0` |
| `spec` | Writing or revising a spec, `CLAUDE.md`, or a skill | `spec: define incremental strategy rules` |

### The six points

An issue is **Ready** only when it answers all six:

| # | Point | What it must contain |
|---|---|---|
| 1 | **Why** | The business question or the defect, in one or two sentences. Not "improve X" — what decision does this unblock, or what is wrong today? |
| 2 | **Scope** | Which medallion layer(s) and which model(s) this touches. Name the files. |
| 3 | **Data contract** | The **grain** of the output ("one row per order line per day"), the **primary key**, and the **columns** expected with their types. |
| 4 | **Acceptance criteria** | A checkable list. Each item must be something a reviewer or a test can confirm true or false. |
| 5 | **Tests required** | Which dbt tests must exist and pass for this to be done. |
| 6 | **Out of scope** | What this issue deliberately does *not* do. This is what keeps the agent inside the lines. |

### Copy-paste template

```markdown
## 1. Why
<The business question this answers, or the defect observed. 1–2 sentences.>

## 2. Scope
Layer(s): <staging | intermediate | marts>
Model(s) touched:
- `models/<layer>/<name>.sql`
- `models/<layer>/_<layer>__models.yml`
Sources used:
- `<source>.<table>`

## 3. Data contract
Grain: one row per <...>
Primary key: `<column>`
Expected columns:

| Column | Type | Description |
|---|---|---|
| `order_line_id` | string | Surrogate key, unique per row |
| `order_date` | date | Date the order was placed |
| `revenue_amount` | numeric(18,2) | Net revenue, excluding tax |

## 4. Acceptance criteria
- [ ] <Checkable statement — a reviewer or test can say true/false>
- [ ] <...>
- [ ] `dbt build --select <model>+` passes
- [ ] `dbt-bouncer` and `sqlfmt` are clean

## 5. Tests required
- [ ] `unique` + `not_null` on `<primary key>`
- [ ] `relationships` from `<column>` to `<upstream model>.<column>`
- [ ] `accepted_values` on `<column>`: [...]

## 6. Out of scope
- <Thing this issue deliberately does not do>
- <...>
```

### Worked example

<details>
<summary><b>Good</b> — <code>feat: add fct_sales daily revenue by store and product</code></summary>

```markdown
## 1. Why
Commercial can't answer "which stores are growing week over week" without
re-querying raw sales by hand. We need a mart table that holds revenue at a
stable grain so BI can slice it.

## 2. Scope
Layer(s): marts (new), intermediate (new)
Model(s) touched:
- `models/marts/fct_sales.sql` (new)
- `models/intermediate/int_sales_joined.sql` (new)
- `models/marts/_marts__models.yml`
Sources used: `stg_pos__sales`, `stg_erp__products`, `stg_erp__stores`

## 3. Data contract
Grain: one row per store per product per day
Primary key: `sales_key` (surrogate of store_id + product_id + sales_date)
Expected columns:

| Column | Type | Description |
|---|---|---|
| `sales_key` | string | Surrogate key, unique per row |
| `store_id` | string | FK to `dim_store` |
| `product_id` | string | FK to `dim_product` |
| `sales_date` | date | Date of sale |
| `units_sold` | integer | Sum of units, >= 0 |
| `revenue_amount` | numeric(18,2) | Net revenue excluding tax |

## 4. Acceptance criteria
- [ ] `fct_sales` is materialized as `incremental` on `sales_date`
- [ ] Row count matches `stg_pos__sales` aggregated at the same grain (±0 rows)
- [ ] `revenue_amount` excludes tax and refunds
- [ ] Model and all columns have descriptions in `_marts__models.yml`
- [ ] `dbt build --select fct_sales+` passes
- [ ] Lineage is `staging → intermediate → marts`; no source referenced directly

## 5. Tests required
- [ ] `unique` + `not_null` on `sales_key`
- [ ] `not_null` on `store_id`, `product_id`, `sales_date`
- [ ] `relationships`: `store_id` → `dim_store.store_id`
- [ ] `dbt_utils.expression_is_true`: `units_sold >= 0`

## 6. Out of scope
- Returns and refunds (separate issue)
- Currency conversion — single currency assumed for now
- `dim_product` / `dim_store` themselves, which already exist
```

</details>

<details>
<summary><b>Not an issue</b> — <code>Make the sales model better</code></summary>

No *why*, no scope, no grain, nothing checkable. This is a request *for* an issue, not an issue. It gets the `needs-spec` label and a comment asking for the six points.

</details>

### What happens after you submit

```
 open  →  triage  →  ready  →  in progress  →  in review  →  closed
             │
             └─ missing any of the six points? → label `needs-spec`, not started
```

| Stage | Label | Meaning |
|---|---|---|
| Triage | *(none)* | Being read. Usually within a day. |
| Needs spec | `needs-spec` | One or more of the six points is missing. **No branch is created and no agent is pointed at it** until it is filled in. |
| Ready | `ready` | Accepted as a specification. Eligible to be picked up. |
| In progress | `in-progress` | A branch exists: `<type>/<issue-number>-<short-slug>`. |
| In review | *(PR linked)* | A PR is open and the [merge checklist](#pull-request-checklist) is being worked through. |
| Closed | — | Merged via squash, every acceptance criterion ticked. |

**The rule for the agent**

> Do not start work on an issue that has no acceptance criteria. Write the proposed spec, in the six-point shape above, and wait for approval before touching a model.

---

## Branch strategy

Trunk-based, with short-lived branches. `main` is always releasable.

```
main ───────●────────●─────────────●────────▶   protected, always green
             \      /               \      /
              ●────●                 ●────●     short-lived branch, one issue, one PR
```

| Rule | Detail |
|---|---|
| No direct commits to `main` | Everything arrives through a pull request. |
| One issue → one branch → one PR | If a branch needs two titles, it is two issues. |
| Branch naming | `<type>/<issue-number>-<short-slug>` — e.g. `feat/14-stg-sales-orders`, `fix/22-fct-sales-duplicate-grain`. |
| Branch types | `feat/` · `fix/` · `docs/` · `chore/` · `spec/` — matching the issue kinds above. |
| Short-lived | Rebase on `main` rather than long-running merges. A branch older than a few days is a scope problem. |
| Merge style | Squash merge, then delete the branch. One issue = one commit on `main`, referencing the issue. |
| No force push to shared branches | Blocked by a hook in `.claude/settings.local.json`, for agents and humans alike. |

---

## Commit conventions

Commits follow [Conventional Commits](https://www.conventionalcommits.org/). The history is a log a person *and* a changelog generator can both read, so the format is enforced, not suggested.

### Format

```
<type>(<scope>): <subject>

<body — optional, wrapped at 72 chars>

<footer — optional, issue references>
```

**One real example:**

```
feat(marts): add fct_sales at store-product-day grain

Builds the incremental sales fact from int_sales_joined. Grain is one
row per store per product per day, keyed on sales_key. Revenue excludes
tax and refunds; refunds are handled separately in #31.

Closes #14
```

### The rules

| Rule | Detail |
|---|---|
| **Type is required** | One of the types in the table below. Lowercase, no exceptions. |
| **Scope is the layer or tool** | `staging`, `intermediate`, `marts`, `ci`, `deps`, `claude`, `bouncer`. Omit it only when the change is genuinely global. |
| **Subject: imperative, lowercase, no full stop** | "add fct_sales", not "Added fct_sales." or "adds fct_sales". Read it as *"this commit will… add fct_sales"*. |
| **Subject ≤ 72 characters** | If it does not fit, the commit is doing too much. |
| **Body explains *why*, not *what*** | The diff already shows what changed. The body is for the reasoning, the trade-off, the thing that will be non-obvious in six months. |
| **Reference the issue in the footer** | `Closes #14` for work that completes an issue, `Refs #14` for partial work. |
| **Breaking changes are marked** | `!` after the type/scope (`feat(marts)!:`) **and** a `BREAKING CHANGE:` footer explaining what consumers must do. A changed grain or dropped column is breaking. |
| **One concern per commit** | If the subject needs an "and", split it. |
| **Squash on merge** | The branch may have messy work-in-progress commits; the squashed message landing on `main` must follow this format. That is the one that matters. |

### Types

| Type | Use it for | Lands in changelog |
|---|---|---|
| `feat` | A new model, column, test or capability | Yes — Features |
| `fix` | A defect in logic, grain, or data | Yes — Fixes |
| `docs` | Descriptions, YAML docs, README, diagrams | No |
| `chore` | Tooling, dependencies, config, housekeeping | No |
| `ci` | Workflows, pipelines, automation | No |
| `refactor` | Restructuring with no change to the output | No |
| `test` | Adding or correcting tests only | No |
| `spec` | Writing or revising a spec, `CLAUDE.md`, or a skill | No |

These are the same types as the [issue kinds](#how-to-submit-an-issue) and the [branch prefixes](#branch-strategy), on purpose: `feat/14-stg-sales-orders` → `feat(staging): add stg_sales__orders` → `Closes #14`. One vocabulary from issue to merge.

### Good and bad

| ❌ Don't | ✅ Do |
|---|---|
| `Update model` | `fix(marts): dedupe fct_sales on order_line_id` |
| `fixed bug.` | `fix(staging): cast order_date to date, not timestamp` |
| `WIP` | *(fine on a branch — never in the squashed message)* |
| `feat: add model and fix tests and update docs` | Three commits, or one issue that was too big |
| `feat(marts): Added New Fct Sales Table.` | `feat(marts): add fct_sales at store-product-day grain` |

### Rules for the agent

> - Never commit or push unless the person has asked for it.
> - Never commit directly to `main`. Branch first.
> - Never use `--no-verify`, `--force`, or `--amend` on a shared branch. The hooks exist for a reason; a failing hook is a problem to fix, not to bypass.
> - Never commit `.env`, credentials, profile files with secrets, or `target/`.
> - When an AI agent co-authors a commit, say so in the trailer:
>
>   ```
>   Co-Authored-By: Claude <noreply@anthropic.com>
>   ```

---

## Pull request checklist

A pull request may be merged only when **all** of these pass:

- [ ] `dbt build` succeeds for the changed models *and* everything downstream
- [ ] `sqlfmt` clean, `dbt-bouncer` clean
- [ ] Every new model has a description and at least `unique` + `not_null` on its primary key
- [ ] Lineage respects the layer order: `sources → staging → intermediate → marts`
- [ ] The AI review workflow has run and its findings are resolved or explicitly declined *(once it exists — see [Roadmap](#roadmap))*
- [ ] Every acceptance criterion in the linked issue is ticked
- [ ] The squash commit message follows the [commit conventions](#commit-conventions) and references the issue

---

## Roadmap

Built step by step, in the order the reference article recommends:

**Done**

- [x] Create the folder structure (medallion layers, `.claude/`, `.github/`)
- [x] Write `CLAUDE.md` with project conventions
- [x] Set up `dbt_project.yml`, `profiles.yml` and `pyproject.toml`
- [x] Add `dbt-bouncer` rules (~35 checks: naming, lineage, materialization, docs, tests)
- [x] Add hooks to enforce formatting and safety automatically
- [x] Generate the seed data: deterministic, deliberately dirty
- [x] Build the retail pipeline: sources → staging → intermediate → marts
- [x] Add CI for the cheap half: `sqlfmt --diff` and `dbt parse`
- [x] Prove it on a real warehouse: full build on BigQuery

**Open**

- [ ] Add a CI workflow running `dbt build --target ci` on DuckDB — free, and it closes the gap between what CI checks and what the PR checklist demands
- [ ] Snapshots (SCD2) on `erp_products` price and `crm_customers` address
- [ ] Custom generic tests in `tests/generic/`, beyond the three singular ones
- [ ] Exposures, so lineage reaches the dashboard that consumes `fct_sales`
- [ ] Configure the dbt MCP server in `.mcp.json`
- [ ] Add skills and slash commands as repeated patterns show up
- [ ] Enable the AI pull request review workflow
- [ ] Add issue and pull request templates that enforce the six-point spec
- [ ] Protect `main` (required checks, no force push, no direct commits)

---

## References

- [Structuring Your dbt Project for AI-Powered Development](https://xebia.com/blog/structuring-your-dbt-project-for-ai-powered-development/) (Xebia)
- [dbt: How we structure our dbt projects](https://docs.getdbt.com/best-practices/how-we-structure/1-guide-overview)
- [dbt-mcp](https://github.com/dbt-labs/dbt-mcp)
- [dbt-bouncer](https://github.com/godatadriven/dbt-bouncer)
- [dbt-agent-skills](https://github.com/dbt-labs/dbt-agent-skills)
