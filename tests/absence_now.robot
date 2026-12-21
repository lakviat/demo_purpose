*** Settings ***
Documentation     Public leave management information and support on ComPsych AbsenceResources.
Resource          ../resources/global_resource.resource
Test Setup        Open a fresh Playwright page
Test Teardown     Close the Playwright session
Test Timeout      ${default_timeout}

*** Test Cases ***
AN-001 Find the AbsenceResources demo request
    [Documentation]    Check that the leave management page directs employers to the ComPsych contact page.
    [Tags]    smoke    regression
    Given a visitor opens AbsenceResources
    When the visitor reviews the leave management introduction
    Then Schedule a Demo points to ComPsych contact

AN-002 Explore support during a leave of absence
    [Documentation]    Expand two employee support options and verify the guidance shown under each one.
    [Tags]    smoke    regression
    Given a visitor opens AbsenceResources
    When the visitor expands Integrated well-being
    Then the well-being panel describes support resources
    When the visitor expands Expert human support
    Then the support panel identifies dedicated absence specialists

AN-003 Open and close the ADA coaching FAQ
    [Documentation]    Read the answer about compliance experts and collapse the question again.
    [Tags]    smoke    regression
    Given a visitor opens AbsenceResources
    When the visitor toggles the ADA coaching question
    Then the ADA coaching answer mentions compliance experts
    When the visitor toggles the ADA coaching question
    Then the ADA coaching answer is hidden

AN-004 Locate the integrated leave report
    [Documentation]    Find the AbsenceResources and GuidanceResources report and verify its destination without downloading it.
    [Tags]    smoke    regression
    Given a visitor opens AbsenceResources
    When the visitor scrolls to the leave integration results
    Then the integration section names both services
    And the report link points to the ComPsych resources page
