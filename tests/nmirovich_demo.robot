*** Settings ***
Documentation     Browser-only journeys on the public nmirovich.info site. No messages are sent.
Resource          ../resources/global_resource.resource
Test Setup        Open a fresh Playwright page
Test Teardown     Close the Playwright session
Test Timeout      ${default_timeout}

*** Test Cases ***
Find the author and professional profiles
    [Documentation]    Verify the author and destinations of the public profile links.
    [Tags]    smoke
    Given a visitor opens the homepage
    When the visitor reviews the profile links
    Then the GitHub link points to the author
    And the LinkedIn link opens in a separate tab

Reach engineering experience from the main menu
    [Documentation]    Follow Resume and verify the experience section and its cloud topic.
    [Tags]    smoke
    Given a visitor opens the homepage
    When the visitor chooses Resume from the main menu
    Then the experience section is displayed
    And the resume covers cloud delivery

Check the portfolio heading for the demo
    [Documentation]    Verify the portfolio landing page. Demo mode deliberately expects a different heading.
    [Tags]    smoke
    Given a visitor opens the homepage
    When the visitor chooses Portfolio from the main menu
    Then the featured work section is available
    And the portfolio heading matches the demonstration expectation

Browse the writing archive
    [Documentation]    Open Writing and locate an article in each of two publication years.
    [Tags]    smoke
    Given a visitor opens the homepage
    When the visitor chooses Writing from the main menu
    Then the archive lists articles from 2024 and 2023
    And the archive includes an article about applied AI

Prepare a contact message without sending it
    [Documentation]    Enter synthetic contact details and confirm the draft remains editable.
    [Tags]    smoke
    Given a visitor opens the homepage
    When the visitor chooses Contact from the main menu
    And the visitor fills in a sample inquiry
    Then the contact form retains the draft

Return home from the portfolio
    [Documentation]    Use Home in the portfolio menu to return to the introduction.
    [Tags]    regression
    Given a visitor opens the portfolio
    When the visitor chooses Home from the main menu
    Then the homepage introduction is visible
    And the homepage address is correct

Reach the contact form from the portfolio
    [Documentation]    Follow the cross-page contact link and check that a fresh form is ready.
    [Tags]    regression
    Given a visitor opens the portfolio
    When the visitor chooses Contact from the main menu
    Then the contact form is displayed
    And the email field is blank

Explore work from the homepage footer
    [Documentation]    Follow the lower call to action and verify the portfolio destination.
    [Tags]    regression
    Given a visitor opens the homepage
    When the visitor follows the featured work link in the footer
    Then the portfolio address is correct
    And the featured work section is available

Match the portfolio total to the project cards
    [Documentation]    Compare the displayed summary with the number of rendered projects.
    [Tags]    regression
    Given a visitor opens the portfolio
    When the visitor reads the project count
    Then the portfolio contains projects
    And the number of project cards matches the displayed count

Review the featured project links
    [Documentation]    Inspect the live site and repository links without leaving the portfolio.
    [Tags]    regression
    Given a visitor opens the portfolio
    When the visitor inspects the featured project
    Then the project offers a live site and a repository
    And both project links open in separate tabs

Find the JSON comparison tool
    [Documentation]    Locate the JSON Diff card and verify the product and source destinations.
    [Tags]    regression
    Given a visitor opens the portfolio
    When the visitor scrolls to the JSON Diff card
    Then the card links to the JSON comparison site
    And the card links to the source repository

Review education on a phone-sized screen
    [Documentation]    Read the education cards on a narrow viewport and locate the Python training.
    [Tags]    regression
    Given a visitor opens the homepage
    When the visitor switches to a phone viewport
    And the visitor scrolls to education
    Then the Python training card is visible

Review the engineering contributions
    [Documentation]    Scroll to the contributions and check the tools and container topics.
    [Tags]    regression
    Given a visitor opens the homepage
    When the visitor scrolls to selected contributions
    Then the contributions include reusable tooling
    And the contributions include containerized workloads

Catch a malformed contact email
    [Documentation]    Validate an invalid email and its correction in the browser without submitting.
    [Tags]    regression
    Given a visitor opens the contact form
    When the visitor types an incomplete email
    Then the browser marks the email invalid
    When the visitor corrects the email
    Then the browser accepts the corrected address

Identify the required contact fields
    [Documentation]    Verify that the three identity fields are required and the message is optional.
    [Tags]    regression
    Given a visitor opens the contact form
    When the visitor focuses the first name field
    Then the contact form requires a first name, last name and email
    And the message field is optional

Edit an unsent inquiry
    [Documentation]    Replace the message while keeping the synthetic contact details intact.
    [Tags]    regression
    Given a visitor opens the contact form
    When the visitor fills in a sample inquiry
    And the visitor revises the message
    Then the new message replaces the original
    And the sender address is unchanged

Move through the form with the keyboard
    [Documentation]    Check keyboard focus moves from first to last name and then to email.
    [Tags]    regression
    Given a visitor opens the contact form
    When the visitor tabs from the first name field
    Then the last name field has focus
    When the visitor tabs from the last name field
    Then the email field has focus

Read the GraphQL article
    [Documentation]    Select the GraphQL post from the archive and verify the article body loads.
    [Tags]    regression
    Given a visitor opens the writing archive
    When the visitor follows the GraphQL article
    Then the article title refers to GraphQL
    And the article contains readable paragraphs

Return to the archive after reading an article
    [Documentation]    Open an article about AI and use browser history to return to the archive.
    [Tags]    regression
    Given a visitor opens the writing archive
    When the visitor follows the applied AI article
    Then the article title refers to applied AI
    When the visitor goes back
    Then the archive includes an article about applied AI

Check the archive heading for the demo
    [Documentation]    Verify the archive reached from the portfolio. Demo mode expects a different heading.
    [Tags]    regression
    Given a visitor opens the portfolio
    When the visitor chooses Writing from the main menu
    Then the writing archive is displayed
    And the archive heading matches the demonstration expectation
