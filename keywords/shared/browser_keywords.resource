*** Settings ***
Documentation     Playwright session lifecycle and optional video recording for both clients.
Library           Browser    timeout=${ui_timeout}
Library           OperatingSystem

*** Variables ***
${chrome_path}                %{CHROME_BIN=}
${browser_launch_timeout}     90s
${recording_dir}              ${EMPTY}

*** Keywords ***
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
