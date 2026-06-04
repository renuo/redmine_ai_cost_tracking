# CLAUDE.md — maintainer & upgrade guide

This plugin is a deliberate **clone of Redmine's built-in time tracking (time entries / timelog)**,
re-skinned for "AI costs" booked by AI-agent users.

> **The golden rule:** every file here should stay as structurally close as possible to its
> counterpart in Redmine core. When Redmine ships a new version that changes time tracking (new
> filters, a column, a view tweak, an API field…), upgrading this plugin should be a mechanical
> exercise: **diff the core counterpart between the two Redmine versions, then port the same change
> here applying the naming conventions below.** Do not "improve" or restructure beyond what core
> does, or future upgrades become hard.

## Why a clone (and not custom code)

The product requirement is "exactly like time booking, but for money spent by AI agents". Redmine's
time tracking already solves the hard parts (query/filter DSL, the Details + Report tabs, CSV export,
saved queries, per-issue totals, REST API). Mirroring it means we inherit all of that and can keep
inheriting future improvements cheaply.

## File map: plugin ↔ Redmine core

When core changes, compare against these paths (in the Redmine source tree at the target version).

| This plugin | Redmine core counterpart | Notes |
|---|---|---|
| `app/models/ai_cost.rb` | `app/models/time_entry.rb` | The record. |
| `app/models/ai_cost_query.rb` | `app/models/time_entry_query.rb` | Filters, columns, scopes, `sql_for_*`. |
| `app/models/ai_cost_amount_column.rb` | — (emulates the special `:hours` handling) | See QueriesHelper note below. |
| `app/models/ai_cost_report.rb` | `lib/redmine/helpers/time_report.rb` | The pivot/Report aggregation. |
| `app/controllers/ai_costs_controller.rb` | `app/controllers/timelog_controller.rb` | `index` (Details), `report`, CRUD, API, CSV. |
| `app/helpers/ai_costs_helper.rb` | `app/helpers/timelog_helper.rb` | `select_*`/`sum_*`/`*_report_to_csv`, plus `format_ai_cost`. |
| `app/views/ai_costs/index.html.erb` | `app/views/timelog/index.html.erb` | Details list. |
| `app/views/ai_costs/_list.html.erb` | `app/views/timelog/_list.html.erb` | Query result table. |
| `app/views/ai_costs/_date_range.html.erb` | `app/views/timelog/_date_range.html.erb` | Filter form + Details/Report tabs. |
| `app/views/ai_costs/report.html.erb` | `app/views/timelog/report.html.erb` | Report pivot. |
| `app/views/ai_costs/_report_criteria.html.erb` | `app/views/timelog/_report_criteria.html.erb` | Recursive criteria rows. |
| `app/views/ai_costs/_sidebar.html.erb` | `app/views/timelog/_sidebar.html.erb` | Saved queries sidebar. |
| `app/views/ai_costs/_form.html.erb` | `app/views/timelog/_form.html.erb` | New/edit form. |
| `app/views/ai_costs/new.html.erb`, `edit.html.erb` | `app/views/timelog/{new,edit}.html.erb` | |
| `app/views/ai_costs/{index,show}.api.rsb` | `app/views/timelog/{index,show}.api.rsb` | REST API templates. |
| `lib/redmine_ai_cost_tracking/patches/issue_patch.rb` | `app/models/issue.rb` | `time_entries` assoc, `spent_hours`, `total_spent_hours`. |
| `lib/redmine_ai_cost_tracking/patches/project_patch.rb` | `app/models/project.rb` | `time_entries` association. |
| `lib/redmine_ai_cost_tracking/patches/issues_helper_patch.rb` | `app/helpers/issues_helper.rb` | `issue_spent_hours_details`. |
| `lib/redmine_ai_cost_tracking/patches/queries_helper_patch.rb` | `app/helpers/queries_helper.rb` | The `:hours` special-casing in `column_value`/`total_tag`/`csv_value`. |
| `lib/redmine_ai_cost_tracking/hooks/view_issues_show_details_bottom_hook.rb` | `app/views/issues/show.html.erb` | The "Spent time" attribute row + a stylesheet include. |
| `config/routes.rb` | `config/routes.rb` (the `time_entries` entries) | Nested + shallow routes. |
| `init.rb` (module / permissions / menu) | `lib/redmine/preparation.rb` (`:time_tracking` module) and the `:time_entries` `project_menu` push | |
| `db/migrate/*_create_ai_costs.rb` | the `time_entries` table schema | Columns mirror time_entries (minus the ones we drop). |

## Naming / translation conventions

Apply these consistently when porting a core change:

- `TimeEntry` → `AiCost`; `time_entries` table → `ai_costs`; `timelog` controller/views → `ai_costs`.
- `hours` (float) → **`amount_cents` (integer, source of truth)** plus a decimal `amount` accessor.
  Money is stored in the currency's smallest unit to avoid floating-point issues.
- `time_tracking` project module → **`ai_cost_tracking`** (its own module).
- Permissions `view/log/edit/edit_own_time_entries` → `view/log/edit/edit_own_ai_costs`.
- `spent_on`, `tyear`, `tmonth`, `tweek` are **kept verbatim** (the report relies on them).
- Amounts are rendered as a plain decimal via `AiCostsHelper#format_ai_cost(cents)` (no currency
  symbol/setting — keep it that way unless the product asks for one).

## Intentional divergences from core (keep these)

These are deliberate; don't "fix" them to match core during an upgrade:

1. **No `activity`.** Time entries have a `TimeEntryActivity`; AI costs don't. Drop activity columns,
   filters, the report `activity` criterion, and the activity `<select>` in the form.
2. **No estimations / "total spent time" toggles** in the Report — those are hours-only concepts.
3. **The agent is a user.** `user_id` = the agent the cost belongs to, `author_id` = who recorded it
   (the agent's own user when booked via the API). There is no free-text "agent" field.
4. **Amount rendering.** Core special-cases `:hours` in `QueriesHelper`. We mirror that for the
   amount column via `AiCostAmountColumn` + `QueriesHelperPatch` (using `alias_method_chain`, **not**
   `prepend`, so it composes with other plugins that chain the same methods e.g. redmine_contacts).
5. **Simplified visibility.** Core has per-role `time_entries_visibility` (all/own). We gate purely on
   the `:view_ai_costs` permission. If you ever need the own/all split, copy it from `TimeEntry`.

## Gotchas learned the hard way

- **Zeitwerk:** one constant per file. `AiCostAmountColumn` lives in its own file because the patched
  `column_value` runs on pages (e.g. an issue with a subtasks table) that never load `AiCostQuery`.
- **Period columns** (`tyear/tmonth/tweek`) are set in `AiCost#spent_on=`. They must be populated or
  the Report's period cells render blank. The create migration includes them; new records fill them
  automatically.
- **Helper availability:** the issue-page hook renders in `IssuesController`'s context, so the
  `IssuesHelper` patch `include`s `AiCostsHelper` to make `format_ai_cost` available there.

## Running the tests

Plugin tests run inside a Redmine checkout (they `require "../../../test/test_helper"`):

```sh
# from a Redmine root that has this plugin in plugins/redmine_ai_cost_tracking
RAILS_ENV=test bundle exec rake redmine:plugins:migrate
RAILS_ENV=test bundle exec rake redmine:plugins:test NAME=redmine_ai_cost_tracking
```

CI (`.github/workflows/test.yml`) runs the suite against a matrix of Redmine versions
(`6.0-stable` and `master`/head). Keep it green on both; a failure on `master` is an early warning
that core changed something we mirror.

## Upgrade checklist (new Redmine version)

1. Add/adjust the Redmine version in the CI matrix and see what breaks.
2. For each red area, `git diff <old-tag>..<new-tag> -- <core counterpart>` (see the file map) in a
   Redmine checkout.
3. Port the change here applying the naming conventions; respect the intentional divergences.
4. Re-run the suite against all matrix versions until green.
5. Bump `RedmineAiCostTracking::VERSION` and note it in the README/commit.
