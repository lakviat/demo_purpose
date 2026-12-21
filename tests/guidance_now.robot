*** Settings ***
Documentation     Public GuidanceResources sign-in, help and registration controls. No credentials or submissions.
Resource          ../resources/global_resource.resource
Test Setup        Open a fresh Playwright page
Test Teardown     Close the Playwright session
Test Timeout      ${default_timeout}

*** Test Cases ***
GN-001 Review GuidanceResources sign-in options
    [Documentation]    Verify the required username and password fields and the standard and SSO sign-in options.
    [Tags]    smoke    regression
    Given a visitor opens GuidanceResources
    When the visitor reviews the GuidanceResources sign-in form
    Then both GuidanceResources sign-in fields are required
    And Login and Continue with SSO are visible

GN-002 Show and hide the empty password field
    [Documentation]    Check that the visibility control changes the field type and restores masking without typing a password.
    [Tags]    smoke    regression
    Given a visitor opens GuidanceResources
    And the GuidanceResources password field is empty and masked
    When the visitor selects Show password
    Then the GuidanceResources password field is unmasked
    When the visitor selects Hide password
    Then the GuidanceResources password field is empty and masked

GN-003 Find account recovery options through Login Help
    [Documentation]    Open Login Help and verify the separate username and password recovery links without requesting an email.
    [Tags]    smoke    regression
    Given a visitor opens GuidanceResources
    When the visitor opens GuidanceResources login help
    Then the Login Help page is displayed
    And the help page links to both recovery options

GN-004 Return to login from registration
    [Documentation]    Check that registration requires an Organization Web ID and return to the sign-in form.
    [Tags]    smoke    regression
    Given a visitor opens GuidanceResources
    When the visitor opens GuidanceResources registration
    Then registration is disabled with an empty organization ID
    When the visitor returns to GuidanceResources login
    Then Login and Continue with SSO are visible
