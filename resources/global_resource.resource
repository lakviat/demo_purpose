*** Settings ***
Documentation     Shared configuration, page interactions and Given/When/Then steps.
Variables         ../config/${environment}.yaml
Library           ../libraries/demo_shop.py
Library           RequestsLibrary
Library           DatabaseLibrary
Library           Browser    timeout=${ui_timeout}
Library           SeleniumLibrary    timeout=${ui_timeout}

*** Variables ***
${environment}    testing
${chrome_path}    %{CHROME_BIN=}
${browser_launch_timeout}    90s

*** Keywords ***
Start isolated shop
    ${url}    ${path}=    Start Demo Shop    ${store_name}
    VAR    ${shop_url}    ${url}    scope=TEST
    VAR    ${database}    ${path}    scope=TEST

Close isolated shop
    TRY
        SeleniumLibrary.Close All Browsers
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

A shopper visits the shop using Playwright
    IF    $chrome_path
        Browser.New Browser    chromium    headless=True    executablePath=${chrome_path}    timeout=${browser_launch_timeout}
    ELSE
        Browser.New Browser    chromium    headless=True    channel=chrome    timeout=${browser_launch_timeout}
    END
    Browser.New Page    ${shop_url}

The shopper checks out ${quantity} notebooks in Playwright
    Browser.Fill Text    id=quantity    ${quantity}
    Browser.Click    id=submit

The receipt shows an order total of ${amount}
    Browser.Get Text    id=receipt    ==    Order confirmed: ${amount}

A shopper visits the shop using Selenium
    ${options}=    Evaluate    selenium.webdriver.ChromeOptions()    modules=selenium.webdriver
    Call Method    ${options}    add_argument    --headless
    Call Method    ${options}    add_argument    --disable-dev-shm-usage
    IF    $chrome_path
        ${options.binary_location}=    Set Variable    ${chrome_path}
    END
    IF    '%{DEMO_CONTAINER=false}' == 'true'
        Call Method    ${options}    add_argument    --no-sandbox
    END
    SeleniumLibrary.Open Browser    ${shop_url}    chrome    options=${options}

The shopper checks out ${quantity} notebooks in Selenium
    SeleniumLibrary.Input Text    id=quantity    ${quantity}
    SeleniumLibrary.Click Button    id=submit

The shopper sees the stock warning
    SeleniumLibrary.Wait Until Element Contains    id=receipt    Insufficient stock
