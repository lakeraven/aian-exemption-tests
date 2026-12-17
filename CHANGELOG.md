# Changelog

## 1.1.1

- The OSCER adapter README says how to check out OSCER at the published commit, and correctly describes the per-run database (#8).

## 1.1

- **A claim from an IHS, tribal or urban Indian provider is a lead, not proof.** 42 CFR 447.56 covers "an Indian who ... has received" care from an Indian health care provider, and those providers also serve people who are not Indian. With only a claim, the expected outcome is now pending, with the member asked for information, not excluded (`07_data_first`).
- **ANCSA shareholding is a lead, not a route.** 447.51 never mentions ANCSA, and shares can be inherited. The new fact `alaska_native` stands for route (4), "including as a California Indian, Eskimo, Aleut, or other Alaska Native". `ancsa_shareholder` replaces `alaska_native_ancsa_shareholder` and `alaska_native_descendant_of_ancsa_shareholder` (`03_alaska_natives`).
- New steps: `the outcome for "<name>" is pending` and `"<name>" was asked to supply information`.
- OSCER adapter: a labelled state-layer mode (`OSCER_STATE_LAYER=1`) that stands in for the state's own systems. Results for all three runs at OSCER `eccbedb` on Ruby 4.0.10.

## 1.0

- 26 scenarios across nine features, the engine-neutral adapter contract, and the OSCER adapter.
