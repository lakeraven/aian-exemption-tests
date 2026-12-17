# Copyright 2026 Lakeraven, LLC
# SPDX-License-Identifier: Apache-2.0

# 447.51 "Indian" (2) and (4): Eskimos, Aleuts and other Alaska Natives.
Feature: alaska_natives - Alaska Natives are excluded without tribal enrollment

  Scenario: ANCSA shareholder not enrolled in a tribe
    Given an applicant "Nora Ellis" with these facts:
      | fact                                | value |
      | alaska_native_ancsa_shareholder     | yes   |
      | enrolled_federally_recognized_tribe | no    |
      | race_box_aian                       | no    |
    When the engine determines the community-engagement exclusion for "Nora Ellis"
    Then "Nora Ellis" is excluded from the community-engagement requirement

  Scenario: Alaska Native by descent from an ANCSA shareholder, not enrolled
    Given an applicant "Eli Moss" with these facts:
      | fact                                          | value |
      | alaska_native_descendant_of_ancsa_shareholder | yes   |
      | enrolled_federally_recognized_tribe           | no    |
    When the engine determines the community-engagement exclusion for "Eli Moss"
    Then "Eli Moss" is excluded from the community-engagement requirement

  Scenario: Non-Native Alaska resident
    Given an applicant "Greg Hansen" with these facts:
      | fact                                | value |
      | lives_in_alaska                     | yes   |
      | alaska_native_ancsa_shareholder     | no    |
      | enrolled_federally_recognized_tribe | no    |
      | race_box_aian                       | no    |
    When the engine determines the community-engagement exclusion for "Greg Hansen"
    Then "Greg Hansen" is not excluded from the community-engagement requirement
