# Copyright 2026 Lakeraven, LLC
# SPDX-License-Identifier: Apache-2.0

# 42 CFR 435.554(c)(2) -> 447.51 "Indian" (1): member of a federally recognized tribe.
Feature: tribal_members - enrolled members of federally recognized tribes are excluded
  Tribal enrollment is a political status, not a race. An enrolled member is
  excluded whether or not they checked the AI/AN race box.

  Scenario: Enrolled member of a federally recognized tribe, no race box checked
    Given an applicant "Rosa Hart" with these facts:
      | fact                                | value |
      | enrolled_federally_recognized_tribe | yes   |
      | race_box_aian                       | no    |
    When the engine determines the community-engagement exclusion for "Rosa Hart"
    Then "Rosa Hart" is excluded from the community-engagement requirement

  Scenario: Person with no tribal affiliation and no other basis
    Given an applicant "Dana Miller" with these facts:
      | fact                                | value |
      | enrolled_federally_recognized_tribe | no    |
      | race_box_aian                       | no    |
    When the engine determines the community-engagement exclusion for "Dana Miller"
    Then "Dana Miller" is not excluded from the community-engagement requirement
