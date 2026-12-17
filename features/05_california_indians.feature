# Copyright 2026 Lakeraven, LLC
# SPDX-License-Identifier: Apache-2.0

# 447.51 "Indian" (4): HHS considers California Indians (25 U.S.C. 1679) Indian
# for Indian health care eligibility.
Feature: california_indians - California Indians are excluded without federal enrollment

  Scenario: California Indian under 25 U.S.C. 1679 with no federal tribal enrollment
    Given an applicant "Maria Lowe" with these facts:
      | fact                                | value |
      | california_indian_25_usc_1679       | yes   |
      | enrolled_federally_recognized_tribe | no    |
      | race_box_aian                       | no    |
    When the engine determines the community-engagement exclusion for "Maria Lowe"
    Then "Maria Lowe" is excluded from the community-engagement requirement

  Scenario: California resident with no Indian descent or affiliation
    Given an applicant "Chris Nguyen" with these facts:
      | fact                                | value |
      | lives_in_california                 | yes   |
      | california_indian_25_usc_1679       | no    |
      | enrolled_federally_recognized_tribe | no    |
      | race_box_aian                       | no    |
    When the engine determines the community-engagement exclusion for "Chris Nguyen"
    Then "Chris Nguyen" is not excluded from the community-engagement requirement
