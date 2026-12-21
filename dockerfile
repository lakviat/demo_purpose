FROM python:3.12-slim-bookworm

ENV PYTHONDONTWRITEBYTECODE=1 PYTHONUNBUFFERED=1 \
    CHROME_BIN=/usr/bin/chromium SE_OFFLINE=true DEMO_CONTAINER=true
WORKDIR /qa
RUN apt-get update && apt-get install -y --no-install-recommends \
        chromium chromium-driver fonts-liberation libatomic1 \
    && rm -rf /var/lib/apt/lists/*

COPY requirements.txt .
RUN python -m pip install --no-cache-dir -r requirements.txt && python -m pip check
COPY . .
RUN useradd --create-home robot && chown robot:robot /qa
USER robot
ENTRYPOINT ["python", "scripts/run_tests.py"]
CMD ["--environment", "testing", "--tag", "smoke"]
