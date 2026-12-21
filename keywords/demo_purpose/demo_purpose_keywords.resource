*** Settings ***
Documentation     Stationery shop setup, catalog and order steps, SQLite checks and checkout.
Library           ../../libraries/demo_shop.py
Library           DatabaseLibrary

*** Variables ***
&{shop_locators}
...    quantity=id=quantity
...    submit=id=submit
...    receipt=id=receipt

*** Keywords ***
# Isolated shop fixture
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

# Catalog and orders
A shopper opens the catalog
    ${page}=    Get API response    ${shop_url}/
    Should Contain    ${page.text}    Notebook

Read product
    ${response}=    Get API response    ${shop_url}/product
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
    ${response}=    Post JSON    ${shop_url}/orders    ${payload}    ${status}
    VAR    ${order}    ${response.json()}    scope=TEST

The shopper orders ${quantity} notebooks
    Submit order    ${quantity}    201

The shopper tries to order ${quantity} notebooks
    Submit order    ${quantity}    409

The order total is ${amount} cents
    Should Be Equal As Integers    ${order}[total_cents]    ${amount}

The shop reports insufficient stock
    Should Be Equal    ${order}[error]    Insufficient stock

# Order database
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

# Checkout page
A shopper visits the shop using Playwright
    Open a fresh Playwright page
    Browser.Go To    ${shop_url}

The shopper checks out ${quantity} notebooks in Playwright
    Browser.Fill Text    ${shop_locators.quantity}    ${quantity}
    Browser.Click    ${shop_locators.submit}

The receipt shows an order total of ${amount}
    Browser.Get Text    ${shop_locators.receipt}    ==    Order confirmed: ${amount}

The shopper sees the stock warning
    Browser.Get Text    ${shop_locators.receipt}    ==    Insufficient stock
