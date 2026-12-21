*** Settings ***
Documentation     HTTP requests with the timeout from the selected environment.
Library           RequestsLibrary

*** Keywords ***
Get API response
    [Documentation]    Check the HTTP status and return the response for text or JSON assertions.
    [Arguments]    ${url}    ${expected_status}=200
    ${response}=    RequestsLibrary.GET    ${url}
    ...    expected_status=${expected_status}    timeout=${request_timeout}
    RETURN    ${response}

Post JSON
    [Documentation]    Send a JSON payload and check the expected HTTP status.
    [Arguments]    ${url}    ${payload}    ${expected_status}
    ${response}=    RequestsLibrary.POST    ${url}    json=${payload}
    ...    expected_status=${expected_status}    timeout=${request_timeout}
    RETURN    ${response}
