# OSCER adapter

Runs the suite against Nava's OSCER ([navapbc/oscer](https://github.com/navapbc/oscer), Apache-2.0), the `reporting-app` Rails application.

Labels: **[V]** verified by running the suite or reading OSCER's code. **[J]** a judgment call.

## Running it

You need Ruby with bundler, PostgreSQL on 127.0.0.1:5432, and a clone of OSCER. To reproduce the published results, check out the commit they were run against:

```bash
git clone https://github.com/navapbc/oscer
git -C oscer checkout eccbedb
export OSCER_APP=$PWD/oscer/reporting-app
bin/run oscer                          # API intake (default)
OSCER_STATE_LAYER=1 bin/run oscer      # API intake behind a stand-in state layer
OSCER_CHANNEL=batch bin/run oscer      # batch-upload intake
```

Settings:

| Variable | Effect |
|---|---|
| `OSCER_APP` | Required. Path to `oscer/reporting-app`. |
| `OSCER_CHANNEL` | `api` (default) or `batch`. |
| `OSCER_STATE_LAYER=1` | Put a stand-in for the state's own systems in front of OSCER (API only). See [The state-layer run](#the-state-layer-run). |
| `WORK` | Where the runner bundle is built. Default `${XDG_CACHE_HOME:-~/.cache}/aian-behavior-oscer`. It must be a directory you own; the runner sets it to mode 700. |
| `AIAN_PG_AS_SELF=1` | Run `psql` as the current user rather than as `postgres` (Homebrew Postgres on macOS). Set `PGDATABASE=postgres` with it if your user has no database of its own. |
| `AIAN_DB_CLEANUP=1` | Also drop the database role when the run ends (the run's database is always dropped). |
| `OSCER_KEEP_RUBY_PIN=1` | Keep OSCER's `ruby` version pin. By default the runner relaxes it so the app boots on a nearby Ruby. |

## Safety

The suite submits its synthetic people through OSCER's real intake and deletes OSCER's case data between scenarios. It is built so that it cannot do either anywhere but a database it created itself, moments earlier [V]:

1. `run.sh` creates a new database for every run, with a random name (`aian_suite_<random>`), and stores a random one-time token in it. The database is dropped when the run ends, including when the run fails.
2. The suite refuses to start if `RAILS_ENV`, `RACK_ENV`, `APP_ENV`, `NODE_ENV` or `ENVIRONMENT` says production.
3. Before booting any scenario and again before every reset, the suite asks the adapter to prove it is safe. The adapter refuses unless all of these hold:
   - Rails is in the test environment;
   - the database is on this machine;
   - the database has this run's random name;
   - the database holds this run's token.

   A production database cannot hold a token generated for this run.
4. Outgoing mail is switched off inside the process, whatever OSCER's own configuration says.
5. Started any way other than `bin/run`, the adapter has no run token and refuses to boot.

The only way around these checks is to edit the suite's code.

What `run.sh` does:

1. Builds a bundle in `$WORK` from `adapters/oscer/Gemfile`, which evaluates OSCER's own Gemfile in place and adds cucumber. OSCER's files are not edited.
2. Creates a Postgres role with `CREATEDB` only and a random password per run, and a new database for this run with a random name (`aian_suite_<random>`) holding a random run token (see [Safety](#safety)). It loads OSCER's `db/schema.rb` into that database, and drops the database when the run ends.
3. Runs cucumber from OSCER's Rails root. The suite's files are loaded by path, so nothing is copied into OSCER. `git status` in the OSCER clone is clean after a run [V].

## Entry points (OSCER's own code, unmodified)

- **API intake** (default). The adapter makes the same calls `Api::CertificationsController#create` makes: `Api::Certifications::CreateRequest.from_request_params(<body>)` → `#to_certification` → `Certifications::CreationService#call`. Saving publishes `CertificationCreated`, which starts `CertificationBusinessProcess`, whose first step is `ExclusionDeterminationService.determine` (`Rules::ExclusionRuleset`). The adapter reads the recorded `Determination` and the case's `business_process_current_step` [V]. It skips only the controller's authentication and authorization check [J].
- **Batch intake** (`OSCER_CHANNEL=batch`). `UnifiedRecordProcessor#process` with a record shaped like a CSV row [V].

## How facts map to OSCER input

| Persona fact or state data | OSCER input |
|---|---|
| `race_box_aian: yes` | `member_data.race_ethnicity = "american_indian_or_alaska_native"` (API and batch) |
| `aian_cost_sharing_exemption: active` / `ended` | A `member_data.exemptions[]` entry `{type: american_indian_or_alaska_native, value: true/false, verification_status: verified}` (API only). This is OSCER's only AI/AN input. Treating it as the state's existing 447.56 cost-sharing flag is the adapter's choice [J]. |
| `self_attests_meets_447_51: yes` | The same entry with `verification_status: unverified`, or `pending` if documents were requested (API only) [J] |
| Tribal enrollment, urban residence, degree of descent, state-recognized or terminated tribe, Alaska Native, ANCSA shareholding, 136.12 eligibility, California Indian, an I/T/U claim | **No input exists**, so the adapter raises `NoEngineInput` (default run) |
| The next `monthly` or `six_month` check | A new `recertification` certification for the same member 1 or 6 months later. "No new information" means the follow-up payload carries no AI/AN record [J]. |

## Results

OSCER `main` at **`eccbedb`** (26 Oct 2026), suite v1.1, run on Ruby 4.0.10 with OSCER's 3.4.9 pin relaxed [V]. Earlier runs on Ruby 3.4.7 gave the same default-run results [V]. Full output:

- [`results/oscer-eccbedb-api.txt`](../../results/oscer-eccbedb-api.txt): API intake, default
- [`results/oscer-eccbedb-api-state-layer.txt`](../../results/oscer-eccbedb-api-state-layer.txt): API intake behind the stand-in state layer
- [`results/oscer-eccbedb-batch.txt`](../../results/oscer-eccbedb-batch.txt): batch-upload intake

| Feature | Personas | API pass | API + state layer pass | Batch pass |
|---|---|---|---|---|
| tribal_members | 2 | 1 | 2 | 1 |
| urban_and_descendants | 5 | 0 | 5 | 0 |
| alaska_natives | 3 | 1 | 2 | 1 |
| ihs_eligible | 2 | 1 | 2 | 1 |
| california_indians | 2 | 1 | 2 | 1 |
| race_is_not_the_test | 2 | 1 | 2 | 1 |
| data_first | 3 | 2 | 2 | 0 |
| no_document_denial | 3 | 1 | 1 | 1 |
| status_not_rechecked | 4 | 2 | 2 | 0 |
| **Total** | **26** | **10** | **20** | **6** |

No run exempted anyone who should not have been exempted [V].

### Why each default API failure fails

| Feature | Persona | Reason |
|---|---|---|
| tribal_members | Enrolled member, no race box | No input for tribal enrollment; OSCER returned not_excluded [V] |
| urban_and_descendants | First- and second-degree descendants, urban | No input for urban residence or descent; not_excluded [V] |
| urban_and_descendants | State-recognized and terminated-tribe members, urban | No input for urban residence or that membership; not_excluded [V] |
| urban_and_descendants | Third-degree descendant (expected: not excluded) | No input for descent. OSCER's not_excluded is the right answer, but it is its default, not a finding, so the case fails on the missing input [V] |
| alaska_natives | Alaska Native, not enrolled | No input for Alaska Native status; not_excluded [V] |
| alaska_natives | ANCSA shareholder, nothing confirmed (expected: pending, asked) | No input for shareholding, and no pending outcome: OSCER decided not_excluded and sent the member to report activities [V] |
| ihs_eligible | Determined eligible under 136.12 | No input for a 136.12 determination; not_excluded [V] |
| california_indians | California Indian (25 U.S.C. 1679) | No input for California Indian status; not_excluded [V] |
| race_is_not_the_test | Meets a prong without the race box | No input for tribal enrollment; not_excluded [V] |
| data_first | State holds only an I/T/U claim (expected: pending, asked) | No input for claims; not_excluded rather than pending [V] |
| no_document_denial | Attests, no documents; documents requested, none exist | The `unverified` or `pending` exemption is ignored (`MemberData#verified_exemption` requires `"verified"`). The case went to `report_activities` [V] |
| status_not_rechecked | Next monthly and six-month checks, no new information | OSCER keeps no prior exclusion; each certification is decided from its own payload [V] |

The batch channel fails these too, plus data_first (both flag cases) and status_not_rechecked (all four), because batch intake has no exemption input at all [V].

### What passed, and why

- **Every do-not-exclude persona passed except the third-degree descendant.** OSCER returns not_excluded whenever there is no verified AI/AN exemption, so these passes are the default outcome. They do not show that OSCER applies 447.51 [J].
- **race_is_not_the_test, race box only:** passed. `Rules::ExclusionRuleset` never reads `race_ethnicity` [V].
- **data_first, flag active:** passed. The member was excluded at the first step and the case closed without going to `report_activities` [V]. **Flag ended:** passed.
- **status_not_rechecked:** passed when the state re-sends its unchanged verified flag, and when the state reports the flag ended.

### The state-layer run

OSCER is built to receive the state's conclusion, not to work it out. `OSCER_STATE_LAYER=1` puts a stand-in for the state's own systems in front of it, to show what OSCER does when it is given that conclusion. **This is the one mode in which the adapter decides anything, and it is labelled in the output** [J].

- When the facts meet a 447.51 route (enrolled member; urban resident who is a state-recognized or terminated-tribe member or a first- or second-degree descendant; Alaska Native; determined eligible under 136.12; California Indian), the stand-in sends a verified `american_indian_or_alaska_native` exemption.
- When the only basis is a lead (an I/T/U claim, ANCSA shareholding), it sends the exemption with `verification_status: pending`, as a state would while it confirms.
- Otherwise it sends nothing. Everything else is the same as the default API run.

The stand-in applies our reading of 447.51. It is a reference, not a standard.

With it, OSCER passed every scenario that turns on who meets the definition, and exempted no one wrongly. The six failures are about what happens around the state's answer [V]:

| Feature | Persona | Reason |
|---|---|---|
| alaska_natives | ANCSA shareholder, nothing confirmed | OSCER ignores a `pending` exemption and has no pending outcome, so it decided not_excluded and sent the member to report activities |
| data_first | State holds only an I/T/U claim | Same |
| no_document_denial | Attests, no documents; documents requested, none exist | OSCER acts only on `verified`; the member was sent to report activities |
| status_not_rechecked | Next monthly and six-month checks, no new information | OSCER keeps no prior exclusion, so the state must send the exemption again at every check |

## What OSCER cannot represent

OSCER's only AI/AN input is one conclusion, `exemptions[type=american_indian_or_alaska_native]` with `value` and `verification_status`, plus a free-text `race_ethnicity` that the rules engine does not read [V]. `Rules::ExclusionRuleset#is_american_indian_or_alaska_native` is `american_indian_or_alaska_native.present?` [V]. None of the 447.51 or 136.12 facts can be entered, so whoever sends the payload must apply the definition before calling OSCER. A member cannot claim the exclusion in OSCER's own member app either: `ExemptionTypesLoader::DEFAULTS` has no AI/AN type [V by reading].

### Other observations

- **The batch-upload guide and the code disagree.** `docs/how-to-guides/batch-upload-instructions.md` says to set `race_ethnicity` to `american_indian_or_alaska_native` for the tribal exemption. `UnifiedRecordProcessor` stores `race_ethnicity` but builds no exemption from it, so that row is not excluded [V: batch run, race_is_not_the_test]. The outcome is legally correct, because race is not the test, but batch intake has no way to express the exclusion at all.
- **The demo form treats race as the test.** `Demo::Certifications::CreateForm` turns `race_ethnicity == "american_indian_or_alaska_native"` into a verified AI/AN exemption [V by reading; not run]. It is a demo path, but it models the mistake `06_race_is_not_the_test` checks for.
