*** Settings ***
Documentation     End-to-end checkout scenarios against an isolated stationery shop.
Resource          ../resources/global_resource.resource
Test Setup        Start isolated shop
Test Teardown     Close isolated shop
Test Timeout      1 minute

*** Test Cases ***
Read the notebook catalog
    [Documentation]    Check the active store, unit price and initial inventory over HTTP.
    [Tags]    smoke    regression
    Given a shopper opens the catalog
    When the shopper requests the featured product
    Then the product is a notebook priced at 450 cents
    And there are 5 notebooks in stock

Complete checkout in Playwright
    [Documentation]    Submit a purchase in Chrome and check the receipt and remaining stock.
    [Timeout]    2 minutes
    [Tags]    smoke    regression
    Given a shopper visits the shop using Playwright
    When the shopper checks out 3 notebooks in Playwright
    Then the receipt shows an order total of $13.50
    And there are 2 notebooks in stock

Buy two notebooks and check the order record
    [Documentation]    Verify a successful API purchase against its persisted SQLite row.
    [Tags]    smoke    regression
    Given a shopper opens the catalog
    When the shopper orders 2 notebooks
    Then the order total is 900 cents
    And the database contains the order for 2 notebooks at 900 cents

Reject an order that exceeds stock
    [Documentation]    Confirm a rejected order returns a conflict and leaves inventory intact.
    [Tags]    smoke    regression
    Given a shopper opens the catalog
    When the shopper tries to order 6 notebooks
    Then the shop reports insufficient stock
    And there are 5 notebooks in stock

Prevent overselling in Playwright
    [Documentation]    Check that the browser displays a stock warning and no order is saved.
    [Timeout]    2 minutes
    [Tags]    smoke    regression
    Given a shopper visits the shop using Playwright
    When the shopper checks out 8 notebooks in Playwright
    Then the shopper sees the stock warning
    And the order table is empty
