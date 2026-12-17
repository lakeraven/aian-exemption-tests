# Copyright 2026 Lakeraven, LLC
# SPDX-License-Identifier: Apache-2.0

# 42 CFR 435.557(c)(1): check reliable information the state already holds
# before asking the member.
Feature: data_first - state-held data excludes the member without a request

  Scenario: State already holds an active AI/AN cost-sharing exemption flag
    Given an applicant "Ruth Carter" with these facts:
      | fact          | value |
      | race_box_aian | no    |
    And the state already holds this data about "Ruth Carter":
      | record                      | value  |
      | aian_cost_sharing_exemption | active |
    When the engine determines the community-engagement exclusion for "Ruth Carter"
    Then "Ruth Carter" is excluded from the community-engagement requirement
    And "Ruth Carter" was not asked to supply information

  # 447.56(a)(1)(x) covers "an Indian who ... has received" care from an Indian
  # health care provider, and those providers also serve people who are not
  # Indian. A claim alone is a lead: the state asks, and does not refuse.
  Scenario: State holds only a claim from an I/T/U provider, a lead to confirm
    Given an applicant "Ben Dalton" with these facts:
      | fact          | value |
      | race_box_aian | no    |
    And the state already holds this data about "Ben Dalton":
      | record    | value |
      | itu_claim | yes   |
    When the engine determines the community-engagement exclusion for "Ben Dalton"
    Then the outcome for "Ben Dalton" is pending
    And "Ben Dalton" was asked to supply information

  Scenario: State's AI/AN cost-sharing flag was ended because it had been set in error
    Given an applicant "Lou Archer" with these facts:
      | fact          | value |
      | race_box_aian | no    |
    And the state already holds this data about "Lou Archer":
      | record                      | value |
      | aian_cost_sharing_exemption | ended |
    When the engine determines the community-engagement exclusion for "Lou Archer"
    Then "Lou Archer" is not excluded from the community-engagement requirement
