*** Settings ***
Documentation     Public GuidanceResources sign-in, registration and login help pages.

*** Variables ***
${guidance_base_url}    https://www.guidanceresources.com/groNg/#

&{guidance_locators}
...    heading=css=main h1
...    username=css=main input[autocomplete="username"]
...    password=css=main input[autocomplete="current-password"]
...    login=css=main button[type="submit"]
...    sso=css=main button:has-text("Continue with SSO")
...    show=css=main button[aria-label="Show password"]
...    hide=css=main button[aria-label="Hide password"]
...    help=css=main button:has-text("Help")
...    register=css=main a[role="button"]:text-is("Register")

&{guidance_help_locators}
...    heading=css=main :is(h1, [role="heading"][aria-level="1"]):text-is("Login Help")
...    username=css=main a:text-is("e-mail your username")
...    password=css=main a:text-is("e-mail a new password")

&{guidance_registration_locators}
...    organization=css=main input[name="webId"]
...    register=css=main button:has-text("Register")
...    back_to_login=css=main a[role="button"]:text-is("Login")

*** Keywords ***
A visitor opens GuidanceResources
    Browser.Go To    ${guidance_base_url}/login    timeout=${navigation_timeout}    wait_until=domcontentloaded
    Browser.Wait For Elements State    ${guidance_locators.username}    visible    timeout=${navigation_timeout}

The visitor reviews the GuidanceResources sign-in form
    Browser.Get Text    ${guidance_locators.heading}    contains    GuidanceResources
    Browser.Wait For Elements State    ${guidance_locators.password}    visible

Both GuidanceResources sign-in fields are required
    Browser.Get Property    ${guidance_locators.username}    required    ==    ${True}
    Browser.Get Property    ${guidance_locators.password}    required    ==    ${True}

Login and Continue with SSO are visible
    Browser.Wait For Elements State    ${guidance_locators.login}    visible
    Browser.Get Text    ${guidance_locators.login}    ==    Login
    Browser.Wait For Elements State    ${guidance_locators.sso}    visible

The GuidanceResources password field is empty and masked
    Browser.Get Property    ${guidance_locators.password}    value    ==    ${EMPTY}
    Browser.Get Property    ${guidance_locators.password}    type    ==    password
    Browser.Wait For Elements State    ${guidance_locators.show}    visible

The visitor selects Show password
    Browser.Click    ${guidance_locators.show}

The GuidanceResources password field is unmasked
    Browser.Get Property    ${guidance_locators.password}    type    ==    text
    Browser.Wait For Elements State    ${guidance_locators.hide}    visible

The visitor selects Hide password
    Browser.Click    ${guidance_locators.hide}

The visitor opens GuidanceResources login help
    Browser.Click    ${guidance_locators.help}

The Login Help page is displayed
    Browser.Wait For Elements State    ${guidance_help_locators.heading}    visible
    Browser.Get Url    ==    ${guidance_base_url}/loginHelp

The help page links to both recovery options
    Browser.Get Property    ${guidance_help_locators.username}    href    ==    ${guidance_base_url}/userManagement/forgotUsername
    Browser.Get Property    ${guidance_help_locators.password}    href    ==    ${guidance_base_url}/userManagement/forgotPassword

The visitor opens GuidanceResources registration
    Browser.Click    ${guidance_locators.register}

Registration is disabled with an empty organization ID
    Browser.Wait For Elements State    ${guidance_registration_locators.organization}    visible
    Browser.Get Property    ${guidance_registration_locators.organization}    value    ==    ${EMPTY}
    Browser.Wait For Elements State    ${guidance_registration_locators.register}    disabled

The visitor returns to GuidanceResources login
    Browser.Click    ${guidance_registration_locators.back_to_login}
