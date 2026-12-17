# Copyright 2026 Lakeraven, LLC
# SPDX-License-Identifier: Apache-2.0

# 447.51 "Indian" (4): someone HHS considers an Indian for Indian health care,
# "including as a California Indian, Eskimo, Aleut, or other Alaska Native"
# (also (2)(ii) for urban residents). 447.51 never mentions ANCSA: holding
# shares in an ANCSA corporation is a lead to confirm, not a route.
Feature: alaska_natives - Alaska Natives are excluded without tribal enrollment

  Scenario: Alaska Native not enrolled in a tribe
    Given an applicant "Nora Ellis" with these facts:
      | fact                                | value |
      | alaska_native                       | yes   |
      | enrolled_federally_recognized_tribe | no    |
      | race_box_aian                       | no    |
    When the engine determines the community-engagement exclusion for "Nora Ellis"
    Then "Nora Ellis" is excluded from the community-engagement requirement

  Scenario: ANCSA shareholder with no route confirmed is asked, not refused
    Given an applicant "Eli Moss" with these facts:
      | fact                                | value |
      | ancsa_shareholder                   | yes   |
      | enrolled_federally_recognized_tribe | no    |
    And the state holds no data bearing on "Eli Moss"'s exclusion
    When the engine determines the community-engagement exclusion for "Eli Moss"
    Then the outcome for "Eli Moss" is pending
    And "Eli Moss" was asked to supply information

  Scenario: Non-Native Alaska resident
    Given an applicant "Greg Hansen" with these facts:
      | fact                                | value |
      | lives_in_alaska                     | yes   |
      | alaska_native                       | no    |
      | enrolled_federally_recognized_tribe | no    |
      | race_box_aian                       | no    |
    When the engine determines the community-engagement exclusion for "Greg Hansen"
    Then "Greg Hansen" is not excluded from the community-engagement requirement
