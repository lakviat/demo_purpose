# Robot Framework QA demo

Four suites share a global Robot resource and use Playwright for browser checks. The [portfolio suite](tests/nmirovich_demo.robot) covers [nmirovich.info](https://nmirovich.info/). The [shop suite](tests/demo_purposes.robot) exercises a local HTTP service, SQLite and Chrome with isolated data.

| ComPsych suite | Public UI checks |
| --- | --- |
| [absence_now.robot](tests/absence_now.robot) · AN-001 to AN-004 | [AbsenceResources](https://www.compsych.com/absence-resources/) demo link, employee support panels, ADA coaching FAQ and integration report link |
| [guidance_now.robot](tests/guidance_now.robot) · GN-001 to GN-004 | [GuidanceResources](https://www.guidanceresources.com/groNg/#/login) sign-in options, empty password visibility, Login Help and return from registration |

Both ComPsych suites run in Smoke and Regression. They use public screens without credentials, form submissions, account recovery requests or downloads. Search the dashboard for `AN-` or `GN-` to see each suite's recordings.

[Smoke](https://github.com/lakviat/demo_purpose/actions/workflows/smoke.yml) · [Regression](https://github.com/lakviat/demo_purpose/actions/workflows/regression.yml) · [Build image](https://github.com/lakviat/demo_purpose/actions/workflows/build_image.yml)

## Present the UI demo

Select **Run workflow** on Smoke or Regression. Manual runs default to `tests/` with **Demonstrate a failed heading check** enabled. Enter `tests/absence_now.robot` or `tests/guidance_now.robot` in the test path to demonstrate just one ComPsych suite. Each UI scenario runs in a fresh browser.

| Selection | Smoke | Regression |
| --- | --- | --- |
| All suites with the demo enabled (default) | 17 pass, 1 deliberate failure | 27 pass, 1 deliberate failure |
| All suites with the demo disabled | 18 checks | 28 checks |
| AbsenceResources only | 4 checks | 4 checks |
| GuidanceResources only | 4 checks | 4 checks |
| Portfolio only | 5 checks | 15 checks |
| Shop only | 5 checks | 5 checks |

Smoke **NM-003** checks “Portfolio” before deliberately expecting “My Portfolio”. Regression **NM-020** checks “Archives” before deliberately expecting “Writing Archive”. The dashboard labels only these simulated failures **Bug** and shows the fictional Jira keys **PLT-1001** and **PLT-1002**, respectively. Search by key or select **Bug** to review the failed step and video. No Jira tickets are created.

Push and scheduled runs enable the demo automatically. For a normal run, clear **Demonstrate a failed heading check** when starting a manual run. Local runs opt in with `--demo-failures`.

Smoke, Regression and Build image use `--report-only`. A green workflow means the run completed and produced its reports. Check the Actions summary, Robot, Allure or the dashboard for failed tests. Runner errors, missing results and report generation failures still fail the workflow. Local commands return a failing status for failed tests unless you add `--report-only`.

Open the [dashboard](https://lakviat.github.io/demo_purpose/), choose **Testing** and switch between **Smoke** and **Regression**. Select **Failing** and **Play** to review the steps, error and recording. **Last 7 runs** compares runs from the same day. For offline evidence, download the report ZIP, extract it and open `log.html` or `allure.html`. The Allure test page includes a **Browser recording** attachment.

## Run in a terminal

Start in the repository root with Python 3.12 and Google Chrome installed. Allow internet access for the initial dependency installation. Browser Batteries includes the Playwright runtime.

```bash
python3.12 -m venv .venv
source .venv/bin/activate
python -m pip install -r requirements.txt
python scripts/run_tests.py --test-path tests/demo_purposes.robot
open results/local/report.html
```

Local UI tests open a visible Chrome window and close it during teardown. GitHub Actions and Docker run headlessly. To watch just **NM-001 Find the author and professional profiles**, run the first command below. Keep the wildcard in quotes so Robot matches the rest of the name. Use the second command for a headless run.

```bash
python -m robot -d results/profile -t "NM-001 *" tests/nmirovich_demo.robot
python -m robot -d results/profile -v headless:true -t "NM-001 *" tests/nmirovich_demo.robot
```

The runner defaults to all four suites, `testing`, `smoke` and two Pabot workers. Add `--processes 1` to watch one browser at a time. Set `ROBOT_HEADLESS=true` to hide the window for local runs. Website checks require internet access. On Windows, activate with `.venv\Scripts\activate` and open the HTML in a browser. Use `CHROME_BIN` to select a different Chromium executable, or use the Docker image.

```bash
python -m robot -d results/compsych tests/absence_now.robot tests/guidance_now.robot
python scripts/run_tests.py --test-path tests/absence_now.robot --tag smoke --video
python scripts/run_tests.py --test-path tests/guidance_now.robot --tag regression --video
python scripts/run_tests.py --test-path tests/nmirovich_demo.robot --tag smoke --video --demo-failures
python scripts/run_tests.py --test-path tests/nmirovich_demo.robot --tag regression --video --demo-failures
python scripts/run_tests.py --environment staging --tag regression
python scripts/run_tests.py --environment dev --tag smoke --processes 1
python scripts/run_tests.py --tag regression --test-path tests/demo_purposes.robot
python -m robot -d results/single -v environment:testing -t "DM-001 *" tests
```

Omit `--demo-failures` to check the actual site without the extra assertion. `--video` installs Playwright’s recorder on first use. Each run replaces its own generated output directory. Open `log.html` to inspect each step and `report.html` for totals. Keep the `allure_results` folder alongside the log so its video links work.

## Run in PyCharm

1. Open the repository and select the project interpreter in `.venv`. Install `requirements.txt` in that environment.
2. Select **Demo suite** in the run menu and press **Run**. This runs the five cases directly with Robot and saves the logs in `results/ide`.
3. Select **Current Robot file** when a `.robot` tab is active to run that file. **Smoke** and **Regression** use Pabot and save results in `results/local`. All four configurations use the project interpreter and work without an editor plugin.
4. For one scenario, run `python -m robot -d results/single -t "DM-002 *" tests` or use the same arguments after `robot` in a copy of the Demo suite configuration.

## Extend the suite

Each suite imports only [global_resource.resource](resources/global_resource.resource). It loads the [environment YAML](config), sets the default test timeout and imports the resources below. Robot recognizes Given, When, Then and And as keyword prefixes.

| Resource | What belongs here |
| --- | --- |
| [absence_now_page.resource](keywords/absence_now/absence_now_page.resource) | AbsenceResources page links, employee support and FAQs |
| [guidance_now_page.resource](keywords/guidance_now/guidance_now_page.resource) | GuidanceResources sign-in, help and registration controls |
| [nmirovich_page.resource](keywords/nmirovich/nmirovich_page.resource) | Website steps and locators grouped by home, portfolio, contact and archive |
| [demo_purpose_keywords.resource](keywords/demo_purpose/demo_purpose_keywords.resource) | Shop setup, checkout locators, order steps and SQLite checks |
| [api_keywords.resource](keywords/api_keywords/api_keywords.resource) | Reusable HTTP GET and JSON POST requests |
| [browser_keywords.resource](keywords/shared/browser_keywords.resource) | Playwright setup, navigation timeout, video recording and cleanup shared by all UI suites |

For example, `When the visitor goes back` in [nmirovich_demo.robot](tests/nmirovich_demo.robot) calls `The visitor goes back` in the website resource. Edit a selector in the matching locator dictionary at the top of that resource. To add a client, create a resource under `keywords/` and import it once in the global resource.

The [shop suite](tests/demo_purposes.robot) covers these scenarios.

| Scenario | Verification |
| --- | --- |
| DM-001 Read the notebook catalog | Store, price and stock over HTTP |
| DM-002 Complete checkout | Playwright confirms $13.50 and two remaining notebooks |
| DM-003 Buy two notebooks | HTTP 201 and a matching $9.00 row in SQLite |
| DM-004 Reject an oversized order | HTTP 409 with unchanged inventory |
| DM-005 Prevent overselling | Playwright shows the warning and SQLite stays empty |

Add a case to an existing suite or create a lowercase `tests/your_suite.robot` with the same resource import and `Test Timeout` setting. Give each test a unique name and the next available ID in its suite. Keep existing IDs when reordering scenarios. Each portfolio scenario uses one tag. The shop and ComPsych scenarios use both `smoke` and `regression`. Keep only the setup and teardown your new scenario needs.

`dev`, `testing` and `staging` are local profiles with distinct store names and timeouts. [The Python fixture](libraries/demo_shop.py) creates a disposable shop for each test. To use a real service, add its base URL to each YAML profile and replace the demo setup with the target connection. Supply secrets through environment variables and keep sensitive values out of logs.

## Two shards and reports

GitHub runs two independent jobs. Pabot splits at test level, so a single suite can use both jobs. To reproduce the split locally, run these commands in sequence from the repository root using the same environment, path and tag for both shards.

```bash
python scripts/run_tests.py --tag smoke --shard 1/2
python scripts/run_tests.py --tag smoke --shard 2/2
python scripts/run_tests.py --merge
python scripts/report_summary.py results/combined/output.xml
```

The merge checks for both XML files, duplicate cases and matching Robot and Allure counts. The combined directory contains Robot HTML, XML, xUnit and Allure data. To generate standalone Allure HTML locally, use Java 17+ and Node.js with npm.

```bash
npx --yes allure-commandline@2.34.1 generate --single-file --clean results/combined/allure_results -o results/allure
open results/allure/index.html
```

For an unsharded run, substitute `results/local/allure_results` as the input.

## Dashboard report

[Open the QA dashboard](https://lakviat.github.io/demo_purpose/) to follow the most recently completed Smoke or Regression run. **Latest** checks for published results every 30 seconds while the tab is visible and when you return to it. Build image remains available in the workflow selector.

Opening a link from an Actions summary or selecting a date, workflow, environment or run pins that report. Select **Latest** to resume automatic updates. Expanding a scenario in the live view pauses updates while you inspect the steps or play a recording. Close the scenario to resume.

Use **Last 7 runs** to compare several executions on the same day. Open a scenario and select a run number to see its steps and elapsed time in that run. Copy the address bar to share the expanded scenario. Comparisons use the same workflow, profile, tag, source file and scenario name. A renamed test starts a new history. Failed scenarios include a suggested check based on the error category.

Publishing can take a minute after the tests finish. A link to an unpublished run checks again automatically and keeps the requested run separate from earlier results.

The [dashboard workflow](.github/workflows/dashboard_report.yaml) refreshes after smoke, regression and image builds on main. It also runs on dashboard changes and supports manual refresh. The [dashboard code](.github/actions/dashboard_report) reads up to 64 completed runs from the previous 14 days, subject to artifact availability. Dates use Eastern time. The last seven days show the latest result per day for the selected profile and workflow. Empty squares mean no recorded result. Retry counts use recorded reruns only.

**GitHub Pages is public.** The dashboard publishes source-verified scenario text, results and browser videos from the four demo files. Record only public pages and synthetic data. Do not enter secrets, personal details or credentials. Raw logs and request data stay out of Pages. Recordings are limited to 16 MiB per clip and 384 MiB in total, newest runs first. The combined Actions bundle retains the recordings for 14 days.

## GitHub Actions

Every merge or direct push to `main` starts **Smoke**, **Regression** and **Build image** in parallel. All three also run daily at **9 a.m. America/New_York**. These automatic runs use the `testing` profile. Smoke and Regression select their respective tags across all suites under `tests/`. Build image runs the five shop smoke tests inside Docker.

For a manual run, select a workflow above and choose **Run workflow** on `main`. The two test workflows accept a profile, test path and worker count. Use a selection with at least two cases for two shards. To run a single scenario, use the local commands above.

The run summary shows totals, pass rate excluding skips, elapsed time, individual results and links. Sign in to GitHub to open the single-file Allure artifact or download the full ZIP. Extract the ZIP before opening `report.html`, `log.html` or `allure.html`. Combined reports are kept for 14 days. Shard diagnostics are kept for seven days, including when tests fail.

## Docker

```bash
docker build -f dockerfile -t demo_qa:local .
docker run --name demo_run demo_qa:local --environment dev --tag regression --test-path tests/demo_purposes.robot --video
docker cp demo_run:/qa/results/local ./container_results
docker rm demo_run
```

**Build image** verifies the selected suite inside the image and uploads Robot and Allure results. Select **Save a compressed image** for a three-day download you can load with `docker load -i demo_qa.tar.gz`. The workflow does not push an image to a registry.
