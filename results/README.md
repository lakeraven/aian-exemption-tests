# Results

Full cucumber output from the runs the engine READMEs report. Every failing scenario carries its reason on the line under the failing step: either `engine has no input for <fact> (with only the facts it can accept, the engine returned: <outcome>)`, or `expected <outcome>, engine returned <outcome>` with the engine's own state.

## OSCER at `eccbedb`

Suite v1.1, OSCER [`eccbedb`](https://github.com/navapbc/oscer/commit/eccbedb2932807309446c433428f0dd5744d06b6). How to reproduce: [`adapters/oscer/README.md`](../adapters/oscer/README.md).

| File | Command | Passed |
|---|---|---|
| [`oscer-eccbedb-api.txt`](oscer-eccbedb-api.txt) | `bin/run oscer` | 10 of 26 |
| [`oscer-eccbedb-batch.txt`](oscer-eccbedb-batch.txt) | `OSCER_CHANNEL=batch bin/run oscer` | 6 of 26 |
| [`oscer-eccbedb-api-state-layer.txt`](oscer-eccbedb-api-state-layer.txt) | `OSCER_STATE_LAYER=1 bin/run oscer` | 20 of 26 |

By expected outcome:

| Expected outcome | Scenarios | API | Batch | API + state layer |
|---|---|---|---|---|
| Excluded | 14 | 3 | 0 | 12 |
| Not excluded | 8 | 7 | 6 | 8 |
| Pending, member asked | 4 | 0 | 0 | 0 |

No run excluded anyone the suite expects not to be excluded. Each not-excluded scenario that failed did so because the engine could not accept a fact the persona has, and the engine's answer was still not excluded.

The 14 excluded scenarios are every scenario whose first expected outcome is excluded, including the one whose status later ends (`09_status_not_rechecked`). The four pending scenarios are the ANCSA shareholder and the I/T/U claim (leads to confirm) and the two members with no documents (`08_no_document_denial`).
