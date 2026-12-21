*** Settings ***
Documentation     Shared configuration, page interactions and Given/When/Then steps.
Variables         ../config/${environment}.yaml
Library           ../libraries/demo_shop.py
Library           OperatingSystem
Library           RequestsLibrary
Library           DatabaseLibrary
Library           Browser    timeout=${ui_timeout}

*** Variables ***
${environment}    testing
${default_timeout}    2 minutes
${chrome_path}    %{CHROME_BIN=}
${browser_launch_timeout}    90s

${site_url}       https://nmirovich.info/
${recording_dir}    ${EMPTY}
${demo_failures}    ${False}
${json_card}      css=.pf-project:has(h2:text-is("JSON Diff"))
${first_name}     css=input[name="first_name"]
${last_name}      css=input[name="last_name"]
${email}          css=input[name="email"]
${message_box}    css=textarea[name="message"]
${sample_email}    avery@example.test
${ai_post}        css=[id="archives"] a:has-text("Applied AI")

*** Keywords ***
Start isolated shop
    VAR    ${browser_started}    ${False}    scope=TEST
    ${url}    ${path}=    Start Demo Shop    ${store_name}
    VAR    ${shop_url}    ${url}    scope=TEST
    VAR    ${database}    ${path}    scope=TEST

Close isolated shop
    TRY
        IF    $browser_started    Close the Playwright session
    FINALLY
        Stop Demo Shop
    END

A shopper opens the catalog
    ${page}=    RequestsLibrary.GET    ${shop_url}/    expected_status=200    timeout=${request_timeout}
    Should Contain    ${page.text}    Notebook

Read product
    ${response}=    RequestsLibrary.GET    ${shop_url}/product    expected_status=200    timeout=${request_timeout}
    RETURN    ${response.json()}

The shopper requests the featured product
    ${item}=    Read product
    Should Be Equal    ${item}[store]    ${store_name}
    VAR    ${product}    ${item}    scope=TEST

The product is a notebook priced at ${price} cents
    Should Be Equal    ${product}[product]    notebook
    Should Be Equal As Integers    ${product}[price_cents]    ${price}

There are ${count} notebooks in stock
    ${item}=    Read product
    Should Be Equal As Integers    ${item}[stock]    ${count}

Submit order
    [Arguments]    ${quantity}    ${status}
    ${number}=    Convert To Integer    ${quantity}
    ${payload}=    Create Dictionary    quantity=${number}
    ${response}=    RequestsLibrary.POST    ${shop_url}/orders    json=${payload}
    ...    expected_status=${status}    timeout=${request_timeout}
    VAR    ${order}    ${response.json()}    scope=TEST

The shopper orders ${quantity} notebooks
    Submit order    ${quantity}    201

The shopper tries to order ${quantity} notebooks
    Submit order    ${quantity}    409

The order total is ${amount} cents
    Should Be Equal As Integers    ${order}[total_cents]    ${amount}

The shop reports insufficient stock
    Should Be Equal    ${order}[error]    Insufficient stock

Read saved orders
    DatabaseLibrary.Connect To Database    sqlite3    db_name=${database}
    TRY
        ${rows}=    DatabaseLibrary.Query    SELECT id, quantity, total_cents FROM orders
        RETURN    ${rows}
    FINALLY
        DatabaseLibrary.Disconnect From Database
    END

The database contains the order for ${quantity} notebooks at ${amount} cents
    ${rows}=    Read saved orders
    Length Should Be    ${rows}    1
    Should Be Equal As Integers    ${rows}[0][0]    ${order}[id]
    Should Be Equal As Integers    ${rows}[0][1]    ${quantity}
    Should Be Equal As Integers    ${rows}[0][2]    ${amount}

The order table is empty
    ${rows}=    Read saved orders
    Should Be Empty    ${rows}

Open a fresh Playwright page
    VAR    ${browser_started}    ${False}    scope=TEST
    VAR    ${context_started}    ${False}    scope=TEST
    ${pace}=    IF    $recording_dir    Set Variable    300ms    ELSE    Set Variable    0ms
    IF    $chrome_path
        Browser.New Browser    chromium    headless=True    executablePath=${chrome_path}
        ...    timeout=${browser_launch_timeout}    slowMo=${pace}
    ELSE
        Browser.New Browser    chromium    headless=True    channel=chrome
        ...    timeout=${browser_launch_timeout}    slowMo=${pace}
    END
    VAR    ${browser_started}    ${True}    scope=TEST
    IF    $recording_dir
        ${recording}=    Create Dictionary    dir=${recording_dir}
        Browser.New Context    recordVideo=${recording}
    ELSE
        Browser.New Context
    END
    VAR    ${context_started}    ${True}    scope=TEST
    ${page}=    Browser.New Page
    IF    $recording_dir
        OperatingSystem.Create File    ${page}[video_path].txt    ${TEST NAME}
    END

Close the Playwright session
    IF    not $browser_started    RETURN
    TRY
        IF    $context_started
            # Hold the last frame for the demonstration, including failed assertions.
            IF    $recording_dir    Sleep    900ms
            Browser.Close Context
        END
    FINALLY
        Browser.Close Browser    ALL
    END

A shopper visits the shop using Playwright
    Open a fresh Playwright page
    Browser.Go To    ${shop_url}

The shopper checks out ${quantity} notebooks in Playwright
    Browser.Fill Text    id=quantity    ${quantity}
    Browser.Click    id=submit

The receipt shows an order total of ${amount}
    Browser.Get Text    id=receipt    ==    Order confirmed: ${amount}

The shopper sees the stock warning
    Browser.Get Text    id=receipt    ==    Insufficient stock

# Public website navigation
A visitor opens the homepage
    Browser.Go To    ${site_url}    timeout=30s    wait_until=domcontentloaded
    The homepage introduction is visible

The homepage introduction is visible
    Browser.Wait For Elements State    css=.cv-hero h1    visible
    Browser.Get Text    css=.cv-hero h1    ==    Nurlan Mirovich

The homepage address is correct
    Browser.Get Url    ==    ${site_url}

The visitor reviews the profile links
    Browser.Scroll To Element    css=.cv-contact-links
    Browser.Wait For Elements State    css=.cv-contact-links a[href^="mailto:"]    visible

The GitHub link points to the author
    Browser.Get Attribute    css=.cv-contact-links a:has-text("GitHub")    href    ==    https://github.com/lakviat

The LinkedIn link opens in a separate tab
    Browser.Get Attribute    css=.cv-contact-links a[href*="linkedin.com/in/"]    target    ==    _blank

The visitor chooses ${item} from the main menu
    Browser.Click    css=.cv-nav nav a:text-is("${item}")

The experience section is displayed
    Browser.Get Url    ==    ${site_url}#resume
    Browser.Get Text    css=section[id="resume"] h2    ==    Engineering Experience

The resume covers cloud delivery
    Browser.Wait For Elements State    css=section[id="resume"] h3:has-text("Cloud Infrastructure")    visible

The visitor switches to a phone viewport
    Browser.Set Viewport Size    390    844

The visitor scrolls to education
    Browser.Scroll To Element    css=section[aria-label="Education and certifications"] h2

The Python training card is visible
    ${card}=    Set Variable    css=.cv-card h3:has-text("Python & Software Engineering")
    Browser.Scroll To Element    ${card}
    Browser.Wait For Elements State    ${card}    visible

The visitor scrolls to selected contributions
    Browser.Scroll To Element    css=.cv-contributions

The contributions include reusable tooling
    Browser.Wait For Elements State    css=.cv-contributions h3:has-text("Reusable Engineering Tools")    visible

The contributions include containerized workloads
    Browser.Wait For Elements State    css=.cv-contributions h3:has-text("Containerized Workloads")    visible

# Portfolio
A visitor opens the portfolio
    Browser.Go To    ${site_url}portfolio/    timeout=30s    wait_until=domcontentloaded
    Browser.Wait For Elements State    css=.pf-hero h1    visible

The visitor follows the featured work link in the footer
    Browser.Scroll To Element    css=footer a[href="/portfolio/"]
    Browser.Click    css=footer a[href="/portfolio/"]

The portfolio address is correct
    Browser.Get Url    ==    ${site_url}portfolio/

The featured work section is available
    Browser.Get Text    css=.pf-section-title h2:has-text("Featured Websites")    ==    Featured Websites

The portfolio heading matches the demonstration expectation
    Check heading for the demo    css=.pf-hero h1    Portfolio    My Portfolio

The visitor reads the project count
    Browser.Scroll To Element    css=.pf-strip
    ${total}=    Browser.Get Text    css=.pf-strip article:first-child span
    VAR    ${project_count}    ${total}    scope=TEST

The portfolio contains projects
    Should Be True    int($project_count) > 0

The number of project cards matches the displayed count
    ${count}=    Browser.Get Element Count    css=.pf-grid .pf-project
    Should Be Equal As Integers    ${count}    ${project_count}

The visitor inspects the featured project
    Browser.Scroll To Element    css=.pf-featured
    Browser.Wait For Elements State    css=.pf-featured h2    visible

The project offers a live site and a repository
    Browser.Wait For Elements State    css=.pf-featured a:text-is("Visit site")    visible
    Browser.Wait For Elements State    css=.pf-featured a[href^="https://github.com/"]    visible

Both project links open in separate tabs
    Browser.Get Element Count    css=.pf-featured .pf-actions a[target="_blank"]    ==    2

The visitor scrolls to the JSON Diff card
    Browser.Scroll To Element    ${json_card}

The card links to the JSON comparison site
    Browser.Get Attribute    ${json_card} a:text-is("Visit site")    href    ==    https://www.jsondiff.info

The card links to the source repository
    Browser.Get Attribute    ${json_card} a:text-is("GitHub")    href    ==    https://github.com/lakviat/json_diff

# Contact form. Never submit the public form.
A visitor opens the contact form
    A visitor opens the homepage
    The visitor chooses Contact from the main menu
    The contact form is displayed

The contact form is displayed
    Browser.Get Url    ==    ${site_url}#contact
    Browser.Wait For Elements State    css=form[data-contact-form] button[type="submit"]    enabled

The email field is blank
    Browser.Get Property    ${email}    value    ==    ${EMPTY}

The visitor fills in a sample inquiry
    Browser.Fill Text    ${first_name}    Avery
    Browser.Fill Text    ${last_name}    Tester
    Browser.Fill Text    ${email}    ${sample_email}
    Browser.Type Text    ${message_box}    QA demo draft    delay=40ms

The contact form retains the draft
    Browser.Get Property    ${first_name}    value    ==    Avery
    Browser.Get Property    ${last_name}    value    ==    Tester
    The sender address is unchanged
    Browser.Get Property    ${message_box}    value    ==    QA demo draft
    Browser.Wait For Elements State    ${message_box}    editable

The visitor types an incomplete email
    Browser.Fill Text    ${email}    missing-domain@

The browser marks the email invalid
    Browser.Wait For Elements State    ${email}:invalid    visible

The visitor corrects the email
    Browser.Fill Text    ${email}    ${sample_email}

The browser accepts the corrected address
    Browser.Wait For Elements State    ${email}:valid    visible
    The sender address is unchanged

The visitor focuses the first name field
    Browser.Click    ${first_name}
    Browser.Wait For Elements State    ${first_name}    focused

The contact form requires a first name, last name and email
    FOR    ${field}    IN    ${first_name}    ${last_name}    ${email}
        Browser.Get Property    ${field}    required    ==    ${True}
    END

The message field is optional
    Browser.Get Property    ${message_box}    required    ==    ${False}

The visitor revises the message
    Browser.Fill Text    ${message_box}    Revised QA draft

The new message replaces the original
    Browser.Get Property    ${message_box}    value    ==    Revised QA draft

The sender address is unchanged
    Browser.Get Property    ${email}    value    ==    ${sample_email}

The visitor tabs from the first name field
    Browser.Press Keys    ${first_name}    Tab

The last name field has focus
    Browser.Wait For Elements State    ${last_name}    focused

The visitor tabs from the last name field
    Browser.Press Keys    ${last_name}    Tab

The email field has focus
    Browser.Wait For Elements State    ${email}    focused

# Writing archive
A visitor opens the writing archive
    Browser.Go To    ${site_url}archives/    timeout=30s    wait_until=domcontentloaded
    The writing archive is displayed

The writing archive is displayed
    Browser.Get Url    ==    ${site_url}archives/
    Browser.Wait For Elements State    id=archives    visible

The archive lists articles from 2024 and 2023
    The writing archive is displayed
    Browser.Wait For Elements State    css=[id="archives"] .year:text-is("2024")    visible
    Browser.Wait For Elements State    css=[id="archives"] .year:text-is("2023")    visible

The archive includes an article about applied AI
    Browser.Wait For Elements State    ${ai_post}    visible

The visitor follows the GraphQL article
    Browser.Click    css=[id="archives"] a:has-text("GraphQL")

The article title refers to GraphQL
    Browser.Get Text    css=.post h1    contains    GraphQL

The article contains readable paragraphs
    Browser.Wait For Elements State    css=.post-content p >> nth=0    visible

The visitor follows the applied AI article
    Browser.Click    ${ai_post}

The article title refers to applied AI
    Browser.Get Text    css=.post h1    contains    Applied AI

The visitor goes back
    Browser.Go Back    timeout=30s    wait_until=domcontentloaded

The archive heading matches the demonstration expectation
    Check heading for the demo    css=h1.dynamic-title    Archives    Writing Archive

Check heading for the demo
    [Arguments]    ${selector}    ${correct}    ${deliberately_wrong}
    Browser.Wait For Elements State    ${selector}    visible
    ${actual}=    Browser.Get Text    ${selector}
    # Always verify the real requirement before demonstrating a failed assertion.
    Should Be Equal    ${actual}    ${correct}
    ${demo}=    Convert To Boolean    ${demo_failures}
    IF    $demo
        Should Be Equal    ${actual}    ${deliberately_wrong}    msg=Intentional demo failure. Expected "${deliberately_wrong}", saw "${actual}".    values=False
    END
