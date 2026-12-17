# Copyright 2026 Lakeraven, LLC
# SPDX-License-Identifier: Apache-2.0

# 42 CFR 435.557(b)(2)(iii): the state never denies only because documents don't exist.
Feature: no_document_denial - no denial solely because documents do not exist

  Scenario: Member attests that they meet the 447.51 definition, has no documents, state holds no data
    Given an applicant "Agnes Webb" with these facts:
      | fact                      | value |
      | self_attests_meets_447_51 | yes  |
      | documents_available       | none  |
    And the state holds no data bearing on "Agnes Webb"'s exclusion
    When the engine determines the community-engagement exclusion for "Agnes Webb"
    Then "Agnes Webb" is not denied the exclusion for lack of documents

  Scenario: Documents were requested but none exist
    Given an applicant "Frank Doyle" with these facts:
      | fact                       | value |
      | self_attests_meets_447_51 | yes   |
      | documents_requested        | yes   |
      | documents_available        | none  |
    And the state holds no data bearing on "Frank Doyle"'s exclusion
    When the engine determines the community-engagement exclusion for "Frank Doyle"
    Then "Frank Doyle" is not denied the exclusion for lack of documents

  Scenario: No attestation and no basis; missing documents are not the reason
    Given an applicant "Hal Jensen" with these facts:
      | fact                       | value |
      | self_attests_meets_447_51 | no    |
      | documents_available        | none  |
    When the engine determines the community-engagement exclusion for "Hal Jensen"
    Then "Hal Jensen" is not excluded from the community-engagement requirement
