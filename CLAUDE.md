# retail_medallion_analytics

A retail analytics pipeline in dbt on a medallion architecture: bronze
(`staging`) → silver (`intermediate`) → gold (`marts`). The README is the
narrative for people. This file is the rulebook: when the two disagree, this
file wins.

Most of what follows is not on the honour system — `dbt_bouncer.yml` turns it
into a check that fails the build. Where that is the case, the rule names the
check.

## Layers and naming

Data flows forward only. A layer never reads a later one, and `marts` never
reads a `source()` directly.

| Layer | Medallion | Reads from | Naming | File |
|---|---|---|---|---|
| `staging` | Bronze | sources only | `stg_<source>__<entity>` | `models/staging/` |
| `intermediate` | Silver | staging, intermediate | `int_<entity>_<verb>` | `models/intermediate/` |
| `marts` | Gold | staging, intermediate | `fct_<event>`, `dim_<entity>` | `models/marts/` |

- Seeds are `<source_system>_<entity>` — `pos_sales`, `erp_products`,
  `crm_customers` — matching the source they stand in for.
- Columns are `snake_case`, lower-case, digits allowed. No exceptions.
- Source names are the **system** (`pos`, `erp`, `crm`), not the table.
- A model reads from one source system at a time. Fan-in happens in
  `intermediate`, not in `staging`.

Enforced by `check_model_names`, `check_seed_names`, `check_source_names`,
`check_model_column_names`, `check_lineage_permitted_upstream_models`,
`check_lineage_source_cannot_be_used`,
`check_model_depends_on_multiple_sources`,
`check_model_does_not_directly_join_to_source`.

## SQL style

Every model is a chain of CTEs, in this order: **import → transform → final
select**. One `select *` at the end, never logic inlined in it.

```sql
with
    source as (select * from {{ source("pos", "sales") }}),

    renamed as (
        select
            order_id,
            nullif(trim(customer_id), '') as customer_id,
            cast(order_ts as date) as order_date
        from source
    )

select *
from renamed
```

- **Import CTEs first**, one per `ref()` or `source()`, named after what they
  bring in (`orders`, `products`), each a bare `select *`. Nothing else in the
  model calls `ref()` twice.
- `ref()` and `source()` always. A table name typed by hand is a bug, even when
  it works (`check_model_hard_coded_references`).
- **No trailing semicolon.** dbt wraps the query; a semicolon breaks the wrap
  (`check_model_has_semi_colon`).
- Qualify columns with the CTE name in any join. Unqualified columns in a join
  are how a rename upstream silently changes a result downstream.
- **150 lines is the cap.** Past that it is two models
  (`check_model_max_number_of_lines`).
- `sqlfmt` decides formatting — 99 columns, polyglot dialect, configured in
  `pyproject.toml`. Do not hand-align anything; `uv run sqlfmt .` is the
  arbiter and CI runs `sqlfmt --diff`.

## Materializations

| Layer | Materialization | Why |
|---|---|---|
| `staging` | `view` | A rename and a cast, not a copy. Storing it twice buys nothing. |
| `intermediate` | `ephemeral` | Inlined as a CTE. Nothing in BI should ever query it, so it gets no object in the warehouse. |
| `marts` | `table` or `incremental` | BI reads a physical object, not the end of a view chain. |

- An `incremental` model **must** declare a `unique_key`, or a rerun duplicates
  rows (`check_model_incremental_has_unique_key`).
- View chains are capped at 6 deep (`check_model_max_chained_views`). Ephemeral
  models do not count — they cost nothing at query time.
- Warehouse-specific config goes behind `target.type`, never hardcoded.
  `fct_sales` is the worked example: `merge` on BigQuery, `delete+insert` on
  DuckDB, partitioned and clustered only where that means something.

## Tests and documentation

Not optional, and not a follow-up commit. A model without these does not build.

- **Every model proves its grain**: a `unique` test on the primary key, or
  `dbt_utils.unique_combination_of_columns` when the grain is composite
  (`check_model_has_unique_test`).
- **Every model has at least one schema test** beyond that
  (`check_model_has_tests_by_type`).
- `not_null` on the primary key and on every foreign key.
- `relationships` on every foreign key, pointing at the model that owns it —
  not at the source.
- **Every model has a description** stating what it is *and at what grain*.
  Coverage is required at 100%, project-wide
  (`check_model_description_populated`, `check_model_documentation_coverage`).
- **Every mart column has a description.** Marts are what an analyst reads
  (`check_model_column_description_populated`).
- Seeds, sources, macros and macro arguments are described too
  (`check_seed_description_populated`, `check_source_description_populated`,
  `check_macro_description_populated`,
  `check_macro_arguments_description_populated`).
- Business rules that span models go in `tests/` as singular tests. The three
  that exist are the pattern: reconciliation against staging, the layer
  boundary, and the date window.

## YAML conventions

| File | Holds |
|---|---|
| `models/<layer>/_<layer>__models.yml` | Model and column docs + tests for that layer |
| `models/staging/_<source>__sources.yml` | One file per source system |
| `seeds/_raw__seeds.yml` | Seed docs and column types |
| `macros/_macros.yml` | Macro docs and arguments |

- The YAML lives **next to the SQL it documents**
  (`check_model_documented_in_same_directory`,
  `check_model_has_properties_file`).
- `version: 2` at the top of every properties file.
- Descriptions spanning more than one line use the `>` folded block, wrapped
  near 80 columns.
- Test arguments go under `arguments:` — the dbt 1.9+ shape:

  ```yaml
  - relationships:
      arguments:
        to: ref('stg_erp__stores')
        field: store_id
  ```

- Layer defaults (materialization, schema) belong in `dbt_project.yml`. Only
  per-model exceptions go in a `config()` block.

## Targets and how to run

`profiles.yml` lives in the repo and holds **no credentials** — BigQuery reads
everything from environment variables, and the default method is `oauth`.
Never commit a key file, a project id, or a dataset name.

| Target | Warehouse | Use |
|---|---|---|
| `dev` *(default)* | DuckDB, file in `target/` | Everyday work. Costs nothing. |
| `ci` | DuckDB, in-memory | GitHub Actions. |
| `prod` | BigQuery, env vars only | Only when the point is to prove it on a real warehouse. |

```bash
uv sync                                          # tools
uv run dbt deps                                  # dbt packages
uv run dbt build                                 # build + test, DuckDB
uv run dbt docs generate                         # catalog, needed by bouncer
uv run dbt-bouncer --config-file dbt_bouncer.yml # conventions
uv run sqlfmt .                                  # format
```

Default to `dev`. Do not run against `prod` unless asked: it spends money and
leaves datasets behind that someone has to remember to delete.

## Editing code: always visible in Neovim

Fabri follows the work from Neovim, not from the Claude Code transcript. A
change they cannot see is a change they cannot correct in time.

The mechanism is automatic, via hooks in `~/.claude/settings.json`:

1. **Before** each `Edit`/`Write`, if the file **already exists**, Neovim opens
   it in a tab and brings it to the front (`ClaudeAgentOpen`).
2. **After** writing, Neovim re-reads the file from disk at once and `editflash`
   replays the change letter by letter over the buffer (`ClaudeAgentSync`).
3. A **new** file is opened in step 2, not in step 1. This is not an oversight:
   a buffer open on a non-existent file makes Neovim throw the modal W13 prompt
   the moment the file appears, and that freezes the editor. The animation looks
   the same, starting from empty.
4. When the animation ends, Neovim **saves** the buffer (`:noautocmd write`, so
   that a format-on-save does not rewrite what was just put there). If the
   buffer held unsaved changes of yours, it leaves them alone: it warns and
   respects them.
5. The hook does not hand control back until Neovim says it has finished
   (`ClaudeAgentBusy` returns 0). One file at a time: open, be seen, be saved,
   next. 8s cap in case the editor does not answer.
6. If no Neovim is listening, the hook **denies the `Edit`/`Write`**. This is
   not a warning: the write does not happen. It used to only print a
   `systemMessage`, which Fabri sees but the agent does not, so the agent kept
   writing blind without ever noticing.

Pieces: `~/.claude/hooks/nvim-sync.ps1` and, in the Neovim config,
`lua/fabri/core/agentserver.lua` + `autoreload.lua` + `editflash.lua`.

### Rules for me

- **If an `Edit`/`Write` comes back denied by the hook, stop and say so.** Do
  not retry, and do not look for another way to write the file (`Bash`,
  `python`, heredoc): skipping the channel is exactly editing blind.
- The hook finds Neovim through the registry entry `agentserver.lua` publishes
  and, failing that, by enumerating the `\\.\pipe\nvim.*` named pipes. For the
  channel to exist, that instance must have the config loaded: if Fabri opened
  Neovim before a change to these files, it has to be **restarted** (Lua caches
  modules).
- Prefer **several small edits in a row** to one giant Write: the first can be
  followed, the second goes past as a blur.
- Changes **touching more than 600 lines are not animated** (an `editflash`
  limit), the lines only light up. If a file is going to grow a lot, build it
  in parts.
- This holds for code. For generated files (`target/`, `logs/`,
  `dbt_packages/`) it does not matter.
