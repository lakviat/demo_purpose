FROM python:3.12-slim-bookworm

ENV PYTHONDONTWRITEBYTECODE=1 PYTHONUNBUFFERED=1 ROBOT_HEADLESS=true \
    CHROME_BIN=/usr/bin/chromium PLAYWRIGHT_BROWSERS_PATH=/home/robot/.cache/ms-playwright
WORKDIR /qa
RUN apt-get update && apt-get install -y --no-install-recommends \
        chromium fonts-liberation libatomic1 \
    && rm -rf /var/lib/apt/lists/*

COPY requirements.txt .
RUN python -m pip install --no-cache-dir -r requirements.txt && python -m pip check
COPY . .
RUN useradd --create-home robot && chown robot:robot /qa
USER robot
RUN python .github/actions/dashboard_report/recordings.py install
ENTRYPOINT ["python", "scripts/run_tests.py"]
CMD ["--environment", "testing", "--tag", "smoke", "--test-path", "tests/demo_purposes.robot"]
