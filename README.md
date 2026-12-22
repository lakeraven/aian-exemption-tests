# AI/AN community-engagement exclusion: behavior suite

Medicaid's community-engagement (work) requirement excludes anyone who meets the definition of "Indian" at 42 CFR 447.51 (42 CFR 435.554(c)(2)). That definition is legal and political, not racial. It reaches enrolled members of federally recognized tribes, urban residents who are members or first- or second-degree descendants of members of a tribe or group, Alaska Natives, California Indians, and anyone determined eligible under 42 CFR 136.12. The verification rules in 42 CFR 435.557 say how a state must confirm it: data first, no denial because documents do not exist, and no re-verification between scheduled redeterminations.

This suite checks whether an eligibility rules engine applies that exclusion correctly. It is written as Gherkin scenarios about synthetic people, so it runs against any engine through a small adapter. The first adapter targets Nava's OSCER ([`adapters/oscer/`](adapters/oscer/README.md)).

## What it checks

| Feature | Rule | Source |
|---|---|---|
| `01_tribal_members` | An enrolled member of a federally recognized tribe is excluded, with or without the race box | 447.51 (1) |
| `02_urban_and_descendants` | Urban residents who are members, or first- or second-degree descendants, of a tribe or group (including state-recognized and terminated tribes) are excluded; a third-degree descendant with no other basis is not | 447.51 (2)(i) |
| `03_alaska_natives` | Alaska Natives are excluded without tribal enrollment | 447.51 (2)(ii), (4) |
| `04_ihs_eligible` | A person determined eligible under 136.12 is excluded | 447.51 lead-in |
| `05_california_indians` | California Indians (25 U.S.C. 1679) are excluded without federal enrollment | 447.51 (4) |
| `06_race_is_not_the_test` | The AI/AN race box neither grants the exclusion nor is required for it | 447.51 |
| `07_data_first` | Reliable data the state already holds excludes the member without a request to them | 435.557(b), (c)(1) |
| `08_no_document_denial` | No denial solely because documents do not exist | 435.557(b)(2)(iii)(B) |
| `09_status_not_rechecked` | An exclusion carries forward to the next check unless the state has information it changed | 435.557(d)(4) |

Every feature has at least one person the engine must not exclude, beside the people it must exclude or hold open, so an engine that excludes everyone fails as surely as one that excludes no one.

**Invented people only.** Every persona is invented, and names were chosen to carry no tribal, ethnic or place association. Never add a real person, a real tribe, clinic or program, or any real record to a scenario, a fixture or a results file.

## Quick start

You need Ruby 3.3 or later with bundler. The OSCER runs have been checked on Ruby 3.3 and 4.0. The OSCER adapter also needs PostgreSQL and a clone of OSCER; see [`adapters/oscer/README.md`](adapters/oscer/README.md).

```bash
git clone https://github.com/lakeraven/aian-exemption-tests && cd aian-exemption-tests
bundle install
bin/run                                          # lists the engines that have adapters
export OSCER_APP=/path/to/oscer/reporting-app
bin/run oscer                                    # whole suite against OSCER
bin/run oscer features/07_data_first.feature     # one feature
```

At the end of a run the suite prints one table: personas, passes and failures for each feature. A failing scenario names the fact the engine could not accept and what it decided without it.

To try your own engine, copy `adapters/_template/` to `adapters/<engine>/` and run `bin/run <engine>` straight away. The template runs as written: every scenario that depends on a fact it cannot accept fails, which is the starting point. Then fill in the methods one at a time.

## Running it in a release pipeline

The suite is meant to run every time the system or its configuration changes, as a gate like any other test job. A state's configuration decides much of how the exclusion behaves, so run it against the **configured** system, not only the vendor's defaults.

1. Check out this repository next to your system's code, at a fixed version.
2. Point the adapter at your build, with your configuration loaded. For OSCER, set `OSCER_APP` to the `reporting-app` directory of your own build.
3. Run `bin/run <engine>`. It exits non-zero when any scenario fails, so the job fails with it.
4. Keep the output with the version and configuration it tested, so the agency can show how its system behaved at a given release.

A first run will usually have failures. Record the current count as the baseline and fail the job when it gets worse, until the gaps are fixed.

### Staging and production

- **Staging.** To test a deployed system end to end, write an adapter that goes through the system's own interfaces (for example its API) instead of loading its code. Use synthetic people only, mark everything the run creates, and remove it afterwards.
- **Production: never.** Every test applicant would become a real case, and could send a real notice or open a real staff task.

## Adding an engine

1. Copy `adapters/_template/` to `adapters/<engine>/` and rename the class to `AianBehavior::<Engine>Adapter`.
2. Implement `boot!`, `reset!`, `applicant`, `determine` and `next_check` (the contract is in [`lib/aian_behavior.rb`](lib/aian_behavior.rb)).
3. If the engine needs its own environment (a bundle, a database, a service), add `adapters/<engine>/run.sh`. It must set things up and then run cucumber with `-r features/support -r features/step_definitions`.

Nothing else in the suite changes. The registry finds the adapter by directory name.

### The adapter contract

The adapter turns persona facts into the engine's own input, runs the engine's own determination, and reports what the engine decided. **It must not decide the outcome itself.** The one exception is a clearly labelled stand-in mode, such as the OSCER adapter's state-layer run, which plays the part of the state's own systems for an engine built to receive the state's conclusion.

**Test environments only.** The suite submits its synthetic people through the engine's real intake and clears its data between cases, so it must never reach production. Every adapter inherits from the abstract `AianBehavior::Adapter` and must implement `self.assert_safe_environment!`: positive proof that it is connected to a throwaway environment its runner created, not just a name check. The default refuses, so an adapter that has not written this check cannot run. The suite calls it before the first scenario and before every reset, and refuses outright if a common environment variable says production. At boot, `check_contract!` lists any required method an adapter is missing. The OSCER adapter's README describes its proof.

When a fact is true for the persona and the engine has no input for it, the adapter still runs the engine with the facts it can accept, then raises `NoEngineInput`. The scenario fails with a message that shows both the gap and the engine's answer:

```
engine has no input for <fact> (with only the facts it can accept, the engine returned: <outcome>)
```

Facts that are false, and facts with no legal weight on their own (`lives_in_alaska`, `lives_in_california`, `documents_available: none`), may be left out without failing the scenario.

The full fact vocabulary, with the legal basis each fact stands for, is `PERSON_FACTS`, `CONTEXT_FACTS` and `STATE_DATA` in `lib/aian_behavior.rb`.

## Layout

| Path | What it is |
|---|---|
| `features/*.feature` | The scenarios. Engine-neutral. |
| `features/step_definitions/persona_steps.rb` | Steps. They call only the loaded adapter. |
| `features/support/env.rb` | Loads the adapter named by `AIAN_ENGINE` (required, no default) and prints a per-feature results table at the end of the run. |
| `lib/aian_behavior.rb` | The adapter contract, the fact vocabulary, `NoEngineInput`, and the adapter registry. |
| `adapters/<engine>/` | One directory per engine: `adapter.rb`, an optional `run.sh`, and a README with its results. |
| `adapters/_template/` | A skeleton adapter. Never loaded. |
| `results/` | Full cucumber output from the runs each engine README reports. |

## What a pass means

A pass on a do-not-exclude scenario can be an engine's default outcome rather than evidence that it applies 447.51. Each engine README says which passes are which.

The suite tests whether an engine *can* reach the right outcome from the facts. It does not test:

- where a state gets those facts, or whether its data sources are right;
- the notices a member receives, or what staff see;
- route (3) of 447.51, a person the Secretary of the Interior considers an Indian, which has no scenario yet ([#6](https://github.com/lakeraven/aian-exemption-tests/issues/6));
- any state's deployed or configured system, unless you run it there yourself.

The scenarios are our reading of the regulations, not CMS guidance. Decide with your own counsel what counts as passing.

## Reporting a wrong or missing case

If a scenario reads the rule wrongly, or a person the rule covers has no scenario, [open an issue](https://github.com/lakeraven/aian-exemption-tests/issues/new). Say:

1. which feature and scenario (file and line), or which kind of person is missing;
2. the regulation or statute text you read differently, with its citation;
3. the outcome you expect: excluded, not excluded, or pending with the member asked.

Describe invented people only. Never put a real person's details, or a real case, in an issue. A change to an expected outcome is recorded in [`CHANGELOG.md`](CHANGELOG.md) with its reason, and published results are re-run.

## License

Copyright 2026 Lakeraven, LLC. Apache License 2.0. See [`LICENSE`](LICENSE) and [`NOTICE`](NOTICE); redistributions keep the NOTICE file.
