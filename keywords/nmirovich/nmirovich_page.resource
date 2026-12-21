*** Settings ***
Documentation     Navigation, page checks and unsent contact form interactions on nmirovich.info.
Library           String

*** Variables ***
${site_url}              https://nmirovich.info/
${navigation_timeout}    30s
${demo_failures}         ${False}
${sample_email}          avery@example.test

&{home_locators}
...    heading=css=.cv-hero h1
...    menu_link=css=.cv-nav nav a:text-is("{}")
...    profile_links=css=.cv-contact-links
...    email_link=css=.cv-contact-links a[href^="mailto:"]
...    github_link=css=.cv-contact-links a:has-text("GitHub")
...    linkedin_link=css=.cv-contact-links a[href*="linkedin.com/in/"]
...    experience=css=section[id="resume"] h2
...    cloud_delivery=css=section[id="resume"] h3:has-text("Cloud Infrastructure")
...    education=css=section[aria-label="Education and certifications"] h2
...    python_card=css=.cv-card h3:has-text("Python & Software Engineering")
...    contributions=css=.cv-contributions
...    reusable_tools=css=.cv-contributions h3:has-text("Reusable Engineering Tools")
...    container_workloads=css=.cv-contributions h3:has-text("Containerized Workloads")
...    portfolio_link=css=footer a[href="/portfolio/"]

${json_diff_card}    css=.pf-project:has(h2:text-is("JSON Diff"))
&{portfolio_locators}
...    heading=css=.pf-hero h1
...    featured_websites=css=.pf-section-title h2:has-text("Featured Websites")
...    summary=css=.pf-strip
...    project_count=css=.pf-strip article:first-child span
...    project_cards=css=.pf-grid .pf-project
...    featured_project=css=.pf-featured
...    featured_title=css=.pf-featured h2
...    live_site=css=.pf-featured a:text-is("Visit site")
...    repository=css=.pf-featured a[href^="https://github.com/"]
...    new_tab_links=css=.pf-featured .pf-actions a[target="_blank"]
...    json_card=${json_diff_card}
...    json_site=${json_diff_card} a:text-is("Visit site")
...    json_repository=${json_diff_card} a:text-is("GitHub")

${contact_email_input}    css=input[name="email"]
&{contact_locators}
...    first_name=css=input[name="first_name"]
...    last_name=css=input[name="last_name"]
...    email=${contact_email_input}
...    invalid_email=${contact_email_input}:invalid
...    valid_email=${contact_email_input}:valid
...    message=css=textarea[name="message"]
...    submit=css=form[data-contact-form] button[type="submit"]

&{archive_locators}
...    heading=css=h1.dynamic-title
...    articles=id=archives
...    year_2024=css=[id="archives"] .year:text-is("2024")
...    year_2023=css=[id="archives"] .year:text-is("2023")
...    ai_link=css=[id="archives"] a:has-text("Applied AI")
...    graphql_link=css=[id="archives"] a:has-text("GraphQL")
...    article_title=css=.post h1
...    first_paragraph=css=.post-content p >> nth=0

*** Keywords ***
# Public website navigation
A visitor opens the homepage
    Browser.Go To    ${site_url}    timeout=${navigation_timeout}    wait_until=domcontentloaded
    The homepage introduction is visible

The homepage introduction is visible
    Browser.Wait For Elements State    ${home_locators.heading}    visible
    Browser.Get Text    ${home_locators.heading}    ==    Nurlan Mirovich

The homepage address is correct
    Browser.Get Url    ==    ${site_url}

The visitor reviews the profile links
    Browser.Scroll To Element    ${home_locators.profile_links}
    Browser.Wait For Elements State    ${home_locators.email_link}    visible

The GitHub link points to the author
    Browser.Get Attribute    ${home_locators.github_link}    href    ==    https://github.com/lakviat

The LinkedIn link opens in a separate tab
    Browser.Get Attribute    ${home_locators.linkedin_link}    target    ==    _blank

The visitor chooses ${item} from the main menu
    ${link}=    String.Format String    ${home_locators.menu_link}    ${item}
    Browser.Click    ${link}

The experience section is displayed
    Browser.Get Url    ==    ${site_url}#resume
    Browser.Get Text    ${home_locators.experience}    ==    Engineering Experience

The resume covers cloud delivery
    Browser.Wait For Elements State    ${home_locators.cloud_delivery}    visible

The visitor switches to a phone viewport
    Browser.Set Viewport Size    390    844

The visitor scrolls to education
    Browser.Scroll To Element    ${home_locators.education}

The Python training card is visible
    Browser.Scroll To Element    ${home_locators.python_card}
    Browser.Wait For Elements State    ${home_locators.python_card}    visible

The visitor scrolls to selected contributions
    Browser.Scroll To Element    ${home_locators.contributions}

The contributions include reusable tooling
    Browser.Wait For Elements State    ${home_locators.reusable_tools}    visible

The contributions include containerized workloads
    Browser.Wait For Elements State    ${home_locators.container_workloads}    visible

# Portfolio
A visitor opens the portfolio
    Browser.Go To    ${site_url}portfolio/    timeout=${navigation_timeout}    wait_until=domcontentloaded
    Browser.Wait For Elements State    ${portfolio_locators.heading}    visible

The visitor follows the featured work link in the footer
    Browser.Scroll To Element    ${home_locators.portfolio_link}
    Browser.Click    ${home_locators.portfolio_link}

The portfolio address is correct
    Browser.Get Url    ==    ${site_url}portfolio/

The featured work section is available
    Browser.Get Text    ${portfolio_locators.featured_websites}    ==    Featured Websites

The portfolio heading matches the demonstration expectation
    Check heading for the demo    ${portfolio_locators.heading}    Portfolio    My Portfolio

The visitor reads the project count
    Browser.Scroll To Element    ${portfolio_locators.summary}
    ${total}=    Browser.Get Text    ${portfolio_locators.project_count}
    VAR    ${project_count}    ${total}    scope=TEST

The portfolio contains projects
    Should Be True    int($project_count) > 0

The number of project cards matches the displayed count
    ${count}=    Browser.Get Element Count    ${portfolio_locators.project_cards}
    Should Be Equal As Integers    ${count}    ${project_count}

The visitor inspects the featured project
    Browser.Scroll To Element    ${portfolio_locators.featured_project}
    Browser.Wait For Elements State    ${portfolio_locators.featured_title}    visible

The project offers a live site and a repository
    Browser.Wait For Elements State    ${portfolio_locators.live_site}    visible
    Browser.Wait For Elements State    ${portfolio_locators.repository}    visible

Both project links open in separate tabs
    Browser.Get Element Count    ${portfolio_locators.new_tab_links}    ==    2

The visitor scrolls to the JSON Diff card
    Browser.Scroll To Element    ${portfolio_locators.json_card}

The card links to the JSON comparison site
    Browser.Get Attribute    ${portfolio_locators.json_site}    href    ==    https://www.jsondiff.info

The card links to the source repository
    Browser.Get Attribute    ${portfolio_locators.json_repository}    href    ==    https://github.com/lakviat/json_diff

# Contact form. Never submit the public form.
A visitor opens the contact form
    A visitor opens the homepage
    The visitor chooses Contact from the main menu
    The contact form is displayed

The contact form is displayed
    Browser.Get Url    ==    ${site_url}#contact
    Browser.Wait For Elements State    ${contact_locators.submit}    enabled

The email field is blank
    Browser.Get Property    ${contact_locators.email}    value    ==    ${EMPTY}

The visitor fills in a sample inquiry
    Browser.Fill Text    ${contact_locators.first_name}    Avery
    Browser.Fill Text    ${contact_locators.last_name}    Tester
    Browser.Fill Text    ${contact_locators.email}    ${sample_email}
    Browser.Type Text    ${contact_locators.message}    QA demo draft    delay=40ms

The contact form retains the draft
    Browser.Get Property    ${contact_locators.first_name}    value    ==    Avery
    Browser.Get Property    ${contact_locators.last_name}    value    ==    Tester
    The sender address is unchanged
    Browser.Get Property    ${contact_locators.message}    value    ==    QA demo draft
    Browser.Wait For Elements State    ${contact_locators.message}    editable

The visitor types an incomplete email
    Browser.Fill Text    ${contact_locators.email}    missing-domain@

The browser marks the email invalid
    Browser.Wait For Elements State    ${contact_locators.invalid_email}    visible

The visitor corrects the email
    Browser.Fill Text    ${contact_locators.email}    ${sample_email}

The browser accepts the corrected address
    Browser.Wait For Elements State    ${contact_locators.valid_email}    visible
    The sender address is unchanged

The visitor focuses the first name field
    Browser.Click    ${contact_locators.first_name}
    Browser.Wait For Elements State    ${contact_locators.first_name}    focused

The contact form requires a first name, last name and email
    FOR    ${field}    IN    ${contact_locators.first_name}    ${contact_locators.last_name}    ${contact_locators.email}
        Browser.Get Property    ${field}    required    ==    ${True}
    END

The message field is optional
    Browser.Get Property    ${contact_locators.message}    required    ==    ${False}

The visitor revises the message
    Browser.Fill Text    ${contact_locators.message}    Revised QA draft

The new message replaces the original
    Browser.Get Property    ${contact_locators.message}    value    ==    Revised QA draft

The sender address is unchanged
    Browser.Get Property    ${contact_locators.email}    value    ==    ${sample_email}

The visitor tabs from the first name field
    Browser.Press Keys    ${contact_locators.first_name}    Tab

The last name field has focus
    Browser.Wait For Elements State    ${contact_locators.last_name}    focused

The visitor tabs from the last name field
    Browser.Press Keys    ${contact_locators.last_name}    Tab

The email field has focus
    Browser.Wait For Elements State    ${contact_locators.email}    focused

# Writing archive
A visitor opens the writing archive
    Browser.Go To    ${site_url}archives/    timeout=${navigation_timeout}    wait_until=domcontentloaded
    The writing archive is displayed

The writing archive is displayed
    Browser.Get Url    ==    ${site_url}archives/
    Browser.Wait For Elements State    ${archive_locators.articles}    visible

The archive lists articles from 2024 and 2023
    The writing archive is displayed
    Browser.Wait For Elements State    ${archive_locators.year_2024}    visible
    Browser.Wait For Elements State    ${archive_locators.year_2023}    visible

The archive includes an article about applied AI
    Browser.Wait For Elements State    ${archive_locators.ai_link}    visible

The visitor follows the GraphQL article
    Browser.Click    ${archive_locators.graphql_link}

The article title refers to GraphQL
    Browser.Get Text    ${archive_locators.article_title}    contains    GraphQL

The article contains readable paragraphs
    Browser.Wait For Elements State    ${archive_locators.first_paragraph}    visible

The visitor follows the applied AI article
    Browser.Click    ${archive_locators.ai_link}

The article title refers to applied AI
    Browser.Get Text    ${archive_locators.article_title}    contains    Applied AI

The visitor goes back
    Browser.Go Back    timeout=${navigation_timeout}    wait_until=domcontentloaded

The archive heading matches the demonstration expectation
    Check heading for the demo    ${archive_locators.heading}    Archives    Writing Archive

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
