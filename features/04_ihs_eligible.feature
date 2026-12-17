# Copyright 2026 Lakeraven, LLC
# SPDX-License-Identifier: Apache-2.0

# 447.51 lead-in: anyone determined eligible as an Indian under 42 CFR 136.12.
Feature: ihs_eligible - people determined IHS-eligible under 136.12 are excluded

  Scenario: Determined IHS-eligible under 136.12, not enrolled in a tribe
    Given an applicant "Joe Harmon" with these facts:
      | fact                                | value |
      | ihs_eligible_136_12                 | yes   |
      | enrolled_federally_recognized_tribe | no    |
      | race_box_aian                       | no    |
    When the engine determines the community-engagement exclusion for "Joe Harmon"
    Then "Joe Harmon" is excluded from the community-engagement requirement

  Scenario: Determined NOT IHS-eligible, no other basis
    Given an applicant "Kim Porter" with these facts:
      | fact                                | value |
      | ihs_determined_not_eligible         | yes   |
      | enrolled_federally_recognized_tribe | no    |
      | race_box_aian                       | no    |
    When the engine determines the community-engagement exclusion for "Kim Porter"
    Then "Kim Porter" is not excluded from the community-engagement requirement
