# Robot Framework QA demo

Five independent checkout scenarios exercise a local HTTP service, SQLite and headless Chrome. Each case starts with five notebooks, an empty order table and its own loopback port. All five have both `smoke` and `regression` tags.

[Smoke](https://github.com/lakviat/demo_purpose/actions/workflows/smoke.yml) · [Regression](https://github.com/lakviat/demo_purpose/actions/workflows/regression.yml) · [Build image](https://github.com/lakviat/demo_purpose/actions/workflows/build_image.yml)

## Run in a terminal

Start in the repository root with Python 3.12 and Google Chrome installed. Allow internet access for the initial dependency installation. Browser Batteries includes the Playwright runtime.

```bash
python3.12 -m venv .venv
source .venv/bin/activate
python -m pip install -r requirements.txt
python scripts/run_tests.py
open results/local/report.html
```

The default is `testing`, `smoke`, two Pabot workers. On Windows, activate with `.venv\Scripts\activate` and open the HTML in a browser. Use `CHROME_BIN` to select a different Chromium executable, or use the Docker image.

```bash
python scripts/run_tests.py --environment staging --tag regression
python scripts/run_tests.py --environment dev --tag smoke --processes 1
python scripts/run_tests.py --tag regression --test-path tests/demo_purposes.robot
python -m robot -d results/single -v environment:testing -t "Read the notebook catalog" tests
```

Each run replaces its own generated output directory. Open `log.html` to inspect each step and `report.html` for totals.

## Run in PyCharm

1. Open the repository and select the project interpreter in `.venv`. Install `requirements.txt` in that environment.
2. Select **Demo suite** in the run menu and press **Run**. This runs the five cases directly with Robot and saves the logs in `results/ide`.
3. Select **Current Robot file** when a `.robot` tab is active to run that file. **Smoke** and **Regression** use Pabot and save results in `results/local`. All four configurations use the project interpreter and work without an editor plugin.
4. For one scenario, run `python -m robot -d results/single -t "Complete checkout in Playwright" tests` or use the same arguments after `robot` in a copy of the Demo suite configuration.

## Extend the suite

Open [tests/demo_purposes.robot](tests/demo_purposes.robot) for the Gherkin-style scenarios. Robot recognizes Given, When, Then and And as keyword prefixes. Each suite imports one [global resource](resources/global_resource.resource). That resource loads the [environment YAML](config) and exposes all step definitions, page interactions and libraries.

| Scenario | Verification |
| --- | --- |
| Read the notebook catalog | Store, price and stock |
| Buy two notebooks | HTTP 201 and a matching $9.00 row in SQLite |
| Reject an oversized order | HTTP 409 with unchanged inventory |
| Complete checkout | Playwright confirms $13.50 and two remaining notebooks |
| Prevent overselling | Playwright shows the warning and SQLite stays empty |

For an interview task, add a case to the existing suite or create a lowercase `tests/your_suite.robot` with the same resource import and `[Tags]    smoke    regression` on each case. Keep only the fixture setup and teardown your new scenario needs. Add shared keywords in the resource. Use Robot Framework Browser keywords such as `Browser.Click` for Playwright.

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

[Open the QA dashboard](https://lakviat.github.io/demo_purpose/) or use **Open dashboard** on an Actions summary to see that specific run. Choose a date, workflow, environment and run. Search, sort or filter the scenario list, then expand a row to inspect the steps and open its source, Allure report or download.

Use **Last 7 runs** to compare several executions on the same day. Open a scenario and select a run number to see its steps and elapsed time in that run. Copy the address bar to share the expanded scenario. Comparisons use the same workflow, profile, tag, source file and scenario name. A renamed test starts a new history. Failed scenarios include a suggested check based on the error category.

Publishing can take a minute after the tests finish. A link to an unpublished run checks again automatically and keeps the requested run separate from earlier results.

The [dashboard workflow](.github/workflows/dashboard_report.yaml) refreshes after smoke, regression and image builds on main. It also runs on dashboard changes and supports manual refresh. The [dashboard code](.github/actions/dashboard_report) reads up to 64 completed runs from the previous 14 days, subject to artifact availability. Dates use Eastern time. The last seven days show the latest result per day for the selected profile and workflow. Empty squares mean no recorded result. Retry counts use recorded reruns only.

GitHub Pages is public. The dashboard publishes source-verified scenario text, durations, statuses, links and general error categories. Raw execution logs, screenshots and request data stay out of the Pages site. Use only synthetic data in this public demo repository.

## GitHub Actions

Select a workflow above, then **Run workflow** on `main`. All three are scheduled daily at **9 a.m. America/New_York** with the testing profile. The two test workflows accept a profile, test path and worker count. Use a selection with at least two cases for two shards. To run a single scenario, use the local commands above.

The run summary shows totals, pass rate excluding skips, elapsed time, individual results and links. Sign in to GitHub to open the single-file Allure artifact or download the full ZIP. Extract the ZIP before opening `report.html`, `log.html` or `allure.html`. Combined reports are kept for 14 days. Shard diagnostics are kept for seven days, including when tests fail.

## Docker

```bash
docker build -f dockerfile -t demo_qa:local .
docker run --name demo_run demo_qa:local --environment dev --tag regression
docker cp demo_run:/qa/results/local ./container_results
docker rm demo_run
```

**Build image** verifies the selected suite inside the image and uploads Robot and Allure results. Select **Save a compressed image** for a three-day download you can load with `docker load -i demo_qa.tar.gz`. The workflow does not push an image to a registry.
