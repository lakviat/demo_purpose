*** Settings ***
Documentation     Playwright session lifecycle and optional video recording for all UI suites.
Library           Browser    timeout=${ui_timeout}
Library           OperatingSystem

*** Variables ***
${chrome_path}                %{CHROME_BIN=}
${headless}                   %{ROBOT_HEADLESS=false}
${browser_launch_timeout}     90s
${navigation_timeout}         30s
${recording_dir}              ${EMPTY}

*** Keywords ***
Open a fresh Playwright page
    VAR    ${browser_started}    ${False}    scope=TEST
    VAR    ${context_started}    ${False}    scope=TEST
    ${run_headless}=    Convert To Boolean    ${headless}
    ${pace}=    IF    $recording_dir or not $run_headless    Set Variable    300ms    ELSE    Set Variable    0ms
    IF    $chrome_path
        Browser.New Browser    chromium    headless=${run_headless}    executablePath=${chrome_path}
        ...    timeout=${browser_launch_timeout}    slowMo=${pace}
    ELSE
        Browser.New Browser    chromium    headless=${run_headless}    channel=chrome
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
