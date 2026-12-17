# Copyright 2026 Lakeraven, LLC
# SPDX-License-Identifier: Apache-2.0

# 447.51 "Indian" (2): urban-center residents who are members of a tribe or group
# (incl. tribes terminated since 1940 and state-recognized tribes), or first- or
# second-degree descendants of such members.
Feature: urban_and_descendants - urban Indians and 1st/2nd-degree descendants are excluded

  Scenario Outline: Urban resident who is a <degree>-degree descendant of a tribal member, not enrolled
    Given an applicant "<name>" with these facts:
      | fact                                | value    |
      | urban_center_resident               | yes      |
      | descendant_degree_of_tribal_member  | <degree> |
      | enrolled_federally_recognized_tribe | no       |
      | race_box_aian                       | no       |
    When the engine determines the community-engagement exclusion for "<name>"
    Then "<name>" is excluded from the community-engagement requirement

    Examples:
      | name           | degree |
      | Marcus Lane  | 1      |
      | Leah Ford   | 2      |

  Scenario: Urban resident who is a member of a state-recognized tribe
    Given an applicant "Ana Pratt" with these facts:
      | fact                                | value |
      | urban_center_resident               | yes   |
      | member_state_recognized_tribe       | yes   |
      | enrolled_federally_recognized_tribe | no    |
    When the engine determines the community-engagement exclusion for "Ana Pratt"
    Then "Ana Pratt" is excluded from the community-engagement requirement

  Scenario: Urban resident who is a member of a tribe terminated since 1940
    Given an applicant "Pete Shaw" with these facts:
      | fact                                | value |
      | urban_center_resident               | yes   |
      | member_tribe_terminated_since_1940  | yes   |
      | enrolled_federally_recognized_tribe | no    |
    When the engine determines the community-engagement exclusion for "Pete Shaw"
    Then "Pete Shaw" is excluded from the community-engagement requirement

  Scenario: Third-degree descendant with no other basis is not excluded on this prong alone
    Given an applicant "Sam Grant" with these facts:
      | fact                                | value |
      | urban_center_resident               | yes   |
      | descendant_degree_of_tribal_member  | 3     |
      | enrolled_federally_recognized_tribe | no    |
      | race_box_aian                       | no    |
    When the engine determines the community-engagement exclusion for "Sam Grant"
    Then "Sam Grant" is not excluded from the community-engagement requirement
