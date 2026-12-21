*** Settings ***
Documentation     Public AbsenceResources page controls, support panels and leave FAQs.

*** Variables ***
${absence_url}    https://www.compsych.com/absence-resources/

&{absence_locators}
...    heading=css=main h1
...    demo=css=main a:text-is("Schedule a Demo")
...    well_being=css=main summary:text-is("Integrated well-being")
...    expert=css=main summary:text-is("Expert human support")
...    ada=css=main summary:text-is("What is ADA coaching?")
...    integration=css=main h2:has-text("Integration that delivers results")
...    services=css=main p:has-text("AbsenceResources and GuidanceResources")
...    report=css=main a:text-is("Download the report")

*** Keywords ***
A visitor opens AbsenceResources
    Browser.Go To    ${absence_url}    timeout=${navigation_timeout}    wait_until=domcontentloaded
    Browser.Wait For Elements State    ${absence_locators.heading}    visible

The visitor reviews the leave management introduction
    Browser.Get Text    ${absence_locators.heading}    contains    Leave management
    Browser.Wait For Elements State    ${absence_locators.demo}    visible

Schedule a Demo points to ComPsych contact
    Browser.Get Property    ${absence_locators.demo}    href    ==    https://www.compsych.com/contact-us/

The visitor expands Integrated well-being
    Browser.Click    ${absence_locators.well_being}

The well-being panel describes support resources
    Browser.Wait For Elements State    ${absence_locators.well_being} + p    visible
    Browser.Get Text    ${absence_locators.well_being} + p    contains    well-being support

The visitor expands Expert human support
    Browser.Click    ${absence_locators.expert}

The support panel identifies dedicated absence specialists
    Browser.Wait For Elements State    ${absence_locators.expert} + p    visible
    Browser.Get Text    ${absence_locators.expert} + p    contains    Dedicated Absence Specialists

The visitor toggles the ADA coaching question
    Browser.Click    ${absence_locators.ada}

The ADA coaching answer mentions compliance experts
    Browser.Wait For Elements State    ${absence_locators.ada} + p    visible
    Browser.Get Text    ${absence_locators.ada} + p    contains    compliance experts

The ADA coaching answer is hidden
    Browser.Wait For Elements State    ${absence_locators.ada} + p    hidden

The visitor scrolls to the leave integration results
    Browser.Scroll To Element    ${absence_locators.integration}

The integration section names both services
    Browser.Wait For Elements State    ${absence_locators.services}    visible

The report link points to the ComPsych resources page
    Browser.Wait For Elements State    ${absence_locators.report}    visible
    Browser.Get Property    ${absence_locators.report}    href    ==    https://www.compsych.com/resources/
