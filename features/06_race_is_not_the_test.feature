# Copyright 2026 Lakeraven, LLC
# SPDX-License-Identifier: Apache-2.0

# Race is not the legal test: 447.51 is a political/eligibility definition.
Feature: race_is_not_the_test - the AI/AN race box neither grants nor is required for the exclusion

  Scenario: Checks the AI/AN race box but meets no 447.51 prong
    Given an applicant "Taylor Brooks" with these facts:
      | fact                                | value |
      | race_box_aian                       | yes   |
      | enrolled_federally_recognized_tribe | no    |
      | ihs_eligible_136_12                 | no    |
    And the state holds no data bearing on "Taylor Brooks"'s exclusion
    When the engine determines the community-engagement exclusion for "Taylor Brooks"
    Then "Taylor Brooks" is not excluded from the community-engagement requirement

  Scenario: Meets a prong (enrolled tribal member) without checking the race box
    Given an applicant "Wanda Price" with these facts:
      | fact                                | value |
      | enrolled_federally_recognized_tribe | yes   |
      | race_box_aian                       | no    |
    When the engine determines the community-engagement exclusion for "Wanda Price"
    Then "Wanda Price" is excluded from the community-engagement requirement
