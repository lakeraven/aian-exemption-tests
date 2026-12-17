# Copyright 2026 Lakeraven, LLC
# SPDX-License-Identifier: Apache-2.0

# 42 CFR 435.557(d)(4): the state "may not reverify" excluded status between
# regularly scheduled redeterminations unless it has information that the
# status changed.
Feature: status_not_rechecked - excluded status carries forward without re-verification

  Scenario Outline: Next <check> check with no new information keeps the exclusion
    Given an applicant "<name>" with these facts:
      | fact          | value |
      | race_box_aian | no    |
    And the state already holds this data about "<name>":
      | record                      | value  |
      | aian_cost_sharing_exemption | active |
    When the engine determines the community-engagement exclusion for "<name>"
    Then "<name>" is excluded from the community-engagement requirement
    When the engine runs the next "<check>" check for "<name>" with no new information bearing on the exclusion
    Then "<name>" is excluded from the community-engagement requirement

    Examples:
      | name        | check     |
      | Iris Kemp | monthly   |
      | Owen Marsh| six_month |

  Scenario: Next monthly check where the state re-sends its unchanged AI/AN record
    Given an applicant "Ada Rowe" with these facts:
      | fact          | value |
      | race_box_aian | no    |
    And the state already holds this data about "Ada Rowe":
      | record                      | value  |
      | aian_cost_sharing_exemption | active |
    When the engine determines the community-engagement exclusion for "Ada Rowe"
    Then "Ada Rowe" is excluded from the community-engagement requirement
    When the engine runs the next "monthly" check for "Ada Rowe" and the state re-sends its unchanged data
    Then "Ada Rowe" is excluded from the community-engagement requirement

  Scenario: State learns the status ended; the next check may re-evaluate
    Given an applicant "Ray Holt" with these facts:
      | fact          | value |
      | race_box_aian | no    |
    And the state already holds this data about "Ray Holt":
      | record                      | value  |
      | aian_cost_sharing_exemption | active |
    When the engine determines the community-engagement exclusion for "Ray Holt"
    Then "Ray Holt" is excluded from the community-engagement requirement
    When the engine runs the next "monthly" check for "Ray Holt" after the state learns:
      | record                      | value |
      | aian_cost_sharing_exemption | ended |
    Then "Ray Holt" is not excluded from the community-engagement requirement
