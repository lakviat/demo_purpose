*** Settings ***
Documentation     Shared settings and the single resource import for all test suites.
Variables         ../config/${environment}.yaml
Resource          ../keywords/api_keywords/api_keywords.resource
Resource          ../keywords/shared/browser_keywords.resource
Resource          ../keywords/absence_now/absence_now_page.resource
Resource          ../keywords/demo_purpose/demo_purpose_keywords.resource
Resource          ../keywords/guidance_now/guidance_now_page.resource
Resource          ../keywords/nmirovich/nmirovich_page.resource

*** Variables ***
${environment}        testing
${default_timeout}    2 minutes
