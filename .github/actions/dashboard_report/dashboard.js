'use strict';

const $ = id => document.getElementById(id);
const workflows = {smoke: 'Smoke', regression: 'Regression', build_image: 'Build image'};
const profiles = {dev: 'Dev', testing: 'Testing', staging: 'Staging'};
const labels = {PASS: 'Passed', FAIL: 'Failed', SKIP: 'Skipped', 'NOT RUN': 'Not run'};
const classes = {PASS: 'pass', FAIL: 'fail', SKIP: 'skip'};
const colors = {
  Bug: '#b42324', Browser: '#a8342f', Assertion: '#187795',
  Environment: '#665590', Timeout: '#b87820', Other: '#858d86'
};
const clock = new Intl.DateTimeFormat('en-US', {hour: 'numeric', minute: '2-digit', timeZone: 'America/New_York'});
const dateLabel = new Intl.DateTimeFormat('en-US', {month: 'short', day: 'numeric', year: 'numeric', timeZone: 'UTC'});

let runs = [], dates = [], run, comparable, historyDays;
let followingLatest = true;
let filter = 'All', category = '', orderBy = '', direction = 1;
const expanded = new Set();
const testKey = test => test.key || test.name;
const live = () => followingLatest && !expanded.size;

// Keep the timeline in start order, but follow the last QA job to finish.
function latestQA(results) {
  const finish = r => Date.parse(r.completed_at || r.started_at);
  return results.filter(r => r.suite === 'smoke' || r.suite === 'regression')
    .sort((a, b) => finish(b) - finish(a) || Date.parse(b.started_at) - Date.parse(a.started_at)
      || Number(b.id) - Number(a.id))[0];
}

function reportURL(selected, key) {
  const url = new URL(location.href);
  url.searchParams.set('run', selected.id);
  if (key) url.searchParams.set('test', key);
  else url.searchParams.delete('test');
  if ($('history-mode').value === 'runs') url.searchParams.set('history', 'runs');
  else url.searchParams.delete('history');
  return url;
}

function rememberSelection() {
  const index = Array.from(expanded).at(-1);
  const url = reportURL(run, index !== undefined ? testKey(run.tests[index]) : null);
  if (live()) url.searchParams.delete('run');
  history.replaceState(null, '', url);
  $('latest').setAttribute('aria-pressed', String(live()));
  $('latest').title = live() ? 'Pause automatic updates on this run' : 'Follow the latest Smoke or Regression report';
}

// Escape all result text, including exceptions and test names, before inserting markup.
const esc = value => String(value ?? '').replace(/[&<>"']/g, c =>
  ({'&': '&amp;', '<': '&lt;', '>': '&gt;', '"': '&quot;', "'": '&#39;'}[c]));
const icon = id => `<svg aria-hidden="true"><use href="#${id}"/></svg>`;
const option = (value, label, selected) =>
  `<option value="${esc(value)}" ${selected ? 'selected' : ''}>${esc(label)}</option>`;

function link(url, label, symbol = 'out') {
  if (!url?.startsWith('https://github.com/')) return '';
  return `<a class="link" href="${esc(url)}" target="_blank" rel="noopener noreferrer">${esc(label)}${icon(symbol)}</a>`;
}

function elapsed(seconds) {
  if (seconds < 1) return `${Math.round(seconds * 1000)} ms`;
  if (seconds < 60) return `${seconds.toFixed(2)} s`;
  return `${Math.floor(seconds / 60)}m ${Math.floor(seconds % 60)}s`;
}

function badge(status) {
  return `<span class="badge ${classes[status] || 'absent'}">${esc(labels[status] || status)}</span>`;
}

function statusCell(test) {
  const status = badge(test.status);
  if (test.demo_issue) {
    return `${status}<span class="badge fail bug">Bug</span>
      <span class="category">${esc(test.demo_issue)} · Demo</span>`;
  }
  return status + (test.category ? `<span class="category">${esc(test.category)}</span>` : '');
}

function notice(text) {
  $('notice').textContent = text;
  $('notice').hidden = !text;
}

function optionsFor(group, choices, available, selected) {
  $(group).innerHTML = Object.entries(choices).map(([key, label]) => {
    const latest = available.find(r => r[group === 'suites' ? 'suite' : 'environment'] === key);
    const result = key === selected ? run : latest;
    const failed = result?.tests.filter(test => test.status === 'FAIL').length;
    const title = result ? `${failed} failed in run #${result.number}` : 'No runs on this date';
    return `<button data-value="${key}" title="${title}" aria-pressed="${key === selected}"
      ${latest ? '' : 'disabled'}>${label}${group === 'profiles' && failed ? `<b>${failed}</b>` : ''}</button>`;
  }).join('');
}

function controls() {
  const onDay = runs.filter(r => r.date === run.date);
  const bySuite = onDay.filter(r => r.suite === run.suite);
  $('day').innerHTML = dates.map(d => option(d, dateLabel.format(new Date(d)), d === run.date)).join('');
  $('prev').disabled = run.date === dates.at(-1);
  $('next').disabled = run.date === dates[0];
  optionsFor('suites', workflows, onDay, run.suite);
  optionsFor('profiles', profiles, bySuite, run.environment);
  $('run').innerHTML = bySuite.filter(r => r.environment === run.environment).map(r => {
    const tag = r.suite === 'build_image' ? ` · ${workflows[r.tag]}` : '';
    return option(r.id, `Run #${r.number}${tag} · ${clock.format(new Date(r.started_at))} ET`, r === run);
  }).join('');
}

function overview() {
  const passed = run.tests.filter(t => t.status === 'PASS').length;
  const failed = run.tests.filter(t => t.status === 'FAIL').length;
  const executed = passed + failed;
  const ratio = executed ? passed / executed : 0;
  const passTicks = failed ? Math.min(59, Math.round(60 * ratio)) : 60;
  $('meter').innerHTML = Array.from({length: 60}, (_, i) => {
    const color = !executed ? '#c9d2c5' : i < passTicks ? '#287439' : colors.Browser;
    return `<path d="M60 3v11" transform="rotate(${i * 6} 60 60)" stroke="${color}"/>`;
  }).join('');
  $('rate').textContent = executed ? `${+(100 * ratio).toFixed(1)}%` : '—';
  $('total').textContent = run.tests.length.toLocaleString();
  $('title').textContent = `${workflows[run.suite]} · ${profiles[run.environment]}`;
  $('branch').textContent = run.branch;
  $('sha').textContent = run.sha.slice(0, 7);
  $('duration').textContent = elapsed(run.duration);
  $('trigger').textContent = run.trigger || '';
  $('links').innerHTML = link(run.url, 'GitHub run') + link(run.allure_url, 'Allure') +
    link(run.download_url, 'Download reports', 'down');
}

function statusMatch(test, key) {
  if (key === 'Video') return Boolean(test.video_url);
  return key === 'All' || (key === 'Retry' ? test.retried && test.status === 'PASS' : test.status === key);
}

function filters() {
  const keys = {All: 'All', FAIL: 'Failing', PASS: 'Passed', SKIP: 'Skipped'};
  if (run.tests.some(t => t.status === 'NOT RUN')) keys['NOT RUN'] = 'Not run';
  if (run.tests.some(t => statusMatch(t, 'Retry'))) keys.Retry = 'Passed on retry';
  if (run.tests.some(t => t.video_url)) keys.Video = `${icon('camera')}Videos`;
  $('statuses').innerHTML = Object.entries(keys).map(([key, label]) => {
    const count = run.tests.filter(test => statusMatch(test, key)).length;
    return `<button data-value="${key}" aria-pressed="${key === filter}">${label} <b>${count}</b></button>`;
  }).join('');

  const failed = run.tests.filter(t => t.status === 'FAIL');
  $('details-heading').textContent = filter === 'FAIL' ? 'Error' : 'Details';
  $('categories').hidden = !failed.length;
  const groups = new Map();
  for (const test of failed) {
    const key = test.category || 'Other';
    groups.set(key, (groups.get(key) || 0) + 1);
  }
  let x = 0;
  const bars = [], legend = [];
  for (const [name, count] of groups) {
    const width = count * 100 / failed.length;
    const color = colors[name] || colors.Other;
    bars.push(`<rect x="${x}" width="${width}" height="1" fill="${color}"/>`);
    x += width;
    legend.push(`<button data-value="${esc(name)}" aria-pressed="${category === name}">
      <svg viewBox="0 0 8 8" aria-hidden="true"><circle cx="4" cy="4" r="4" fill="${color}"/></svg>${esc(name)} ${count}</button>`);
  }
  $('breakdown').innerHTML = bars.join('');
  $('legend').innerHTML = legend.join('');
}

// Always end the strip at the selected run, even if a later run exists that day.
function collectHistory() {
  const byRun = $('history-mode').value === 'runs';
  const current = comparable.indexOf(run);
  return Array.from({length: 7}, (_, i) => {
    const date = new Date(run.date);
    date.setUTCDate(date.getUTCDate() - 6 + i);
    const result = byRun ? comparable[current + 6 - i] :
      i === 6 ? run : comparable.find(r => r.date === date.toISOString().slice(0, 10));
    const label = result ? `${dateLabel.format(new Date(result.date))} · Run #${result.number}` :
      byRun ? 'No earlier run' : dateLabel.format(date);
    return {label, result};
  });
}

function historyCells(test) {
  return historyDays.map(({label, result}) => {
    const status = result?.byKey.get(testKey(test))?.status;
    const title = esc(`${label} · ${labels[status] || 'No result'}`);
    const attrs = `class="day ${classes[status] || 'absent'}" title="${title}" aria-label="${title}"`;
    if (status && result !== run) return `<a ${attrs} href="${esc(reportURL(result, testKey(test)))}"></a>`;
    return `<span ${attrs} role="img"></span>`;
  }).join('');
}

function comparison(test) {
  const key = testKey(test);
  const matches = comparable.filter(r => r.byKey.has(key));
  if (matches.length < 2) return '';
  const start = Math.max(0, Math.min(matches.indexOf(run) - 3, matches.length - 7));
  const items = matches.slice(start, start + 7).reverse().map(r => {
    const other = r.byKey.get(key);
    const when = `${dateLabel.format(new Date(r.date))} · ${clock.format(new Date(r.started_at))} ET`;
    return `<a href="${esc(reportURL(r, key))}" class="${classes[other.status] || 'absent'}"
      title="${esc(when)}" ${r === run ? 'aria-current="true"' : ''}>#${r.number} ${labels[other.status]}<small>${elapsed(other.duration)}</small></a>`;
  });
  return `<dt>Compare runs</dt><dd class="compare">${items.join('')}</dd>`;
}

function recording(test) {
  if (!test.video_url) return '';
  const filename = test.video_url.replace('videos/', 'run_').replace('/', '_test_');
  return `<figure class="recording">
    <figcaption>
      <strong>${icon('camera')}Test video</strong>
      <button class="link replay">${icon('refresh')}Replay</button>
      <a class="link" href="${test.video_url}" download="${filename}">Download video${icon('down')}</a>
    </figcaption>
    <video controls playsinline preload="none" tabindex="0"
      aria-label="Recording of ${esc(test.name)}" src="${test.video_url}"></video>
    <p role="status"></p>
  </figure>`;
}

function details(test) {
  const links = link(run.url, 'GitHub run') + link(run.allure_url, 'Allure') +
    link(run.download_url, 'Download reports', 'down');
  const source = link(test.source_url, (test.source_path || 'Test file') + (test.line ? `:${test.line}` : ''));
  const entry = (label, value, style = '') => value ?
    `<dt>${label}</dt><dd class="${style}">${esc(value)}</dd>` : '';
  return `<td colspan="5">${recording(test)}<dl>
    ${entry('Expected', test.doc)}
    ${entry('Failed at', test.failed_at)}
    ${entry('What happened', test.error, 'error')}
    ${entry('Jira (demo)', test.demo_issue)}
    ${entry('What to check', test.guidance)}
    ${test.retried ? entry('Retry', 'Yes') : ''}
    <dt>Evidence</dt><dd class="evidence">${links}</dd>
    ${source ? `<dt>Test file</dt><dd class="source">${source}</dd>` : ''}
    ${comparison(test)}
  </dl>${test.steps.length ? `<h3>Scenario steps</h3>` : ''}
  ${test.steps.map(step =>
    `<div class="step">${badge(step.status)}<span>${esc(step.name)}</span><span class="time">${elapsed(step.duration)}</span></div>`
  ).join('')}</td>`;
}

function table() {
  const query = $('search').value.trim().toLowerCase();
  const visible = run.tests.map((test, index) => ({test, index})).filter(({test}) =>
    statusMatch(test, filter) && (!category || (test.category || 'Other') === category) &&
    (!query || [test.name, test.doc, test.error, test.failed_at, test.category, test.demo_issue, test.source_path,
      ...test.steps.map(step => step.name)].join(' ').toLowerCase().includes(query)));
  const rank = {FAIL: 0, SKIP: 1, 'NOT RUN': 2, PASS: 3};
  visible.sort(({test: a}, {test: b}) => {
    if (orderBy === 'duration') return direction * (a.duration - b.duration);
    if (orderBy === 'name') return direction * a.name.localeCompare(b.name);
    return rank[a.status] - rank[b.status];
  });
  for (const button of document.querySelectorAll('[data-sort]')) {
    const active = button.dataset.sort === orderBy;
    const header = button.closest('th');
    if (active) header.setAttribute('aria-sort', direction === 1 ? 'ascending' : 'descending');
    else header.removeAttribute('aria-sort');
    button.querySelector('span').textContent = active ? (direction === 1 ? '↑' : '↓') : '↕';
  }
  $('rows').innerHTML = visible.map(({test, index}) => {
    const open = expanded.has(index);
    return `<tr class="case${open ? ' open' : ''}" data-test="${index}">
      <td><button class="toggle" aria-expanded="${open}" aria-controls="detail-${index}">${icon('arrow')}<span>${esc(test.name)}</span></button></td>
      <td><div class="description">
        <span class="snippet${test.error ? ' error' : ''}">${esc(test.error || test.doc || '—')}</span>
        ${test.video_url ? `<button class="play" aria-label="Play video for ${esc(test.name)}"
          aria-controls="detail-${index}">${icon('play')}Play</button>` : ''}
      </div></td>
      <td>${statusCell(test)}</td>
      <td class="time">${elapsed(test.duration)}</td>
      <td><div class="history">${historyCells(test)}</div></td>
    </tr><tr class="detail" id="detail-${index}" ${open ? '' : 'hidden'}>${open ? details(test) : ''}</tr>`;
  }).join('');
  $('count').textContent = `Showing ${visible.length.toLocaleString()} of ${run.tests.length.toLocaleString()} tests`;
  $('empty').hidden = visible.length > 0;
}

function selectRun(selected, key = null, follow = false) {
  const keepFilters = follow && live() && selected.id === run?.id && selected.download_url === run.download_url;
  followingLatest = follow;
  run = selected;
  comparable = runs.filter(r => r.environment === run.environment && r.suite === run.suite && r.tag === run.tag);
  historyDays = collectHistory();
  expanded.clear();
  const index = key ? run.tests.findIndex(test => testKey(test) === key) : -1;
  if (index >= 0) expanded.add(index);
  rememberSelection();
  notice(key && index < 0 ? 'That scenario is unavailable in this run. Showing all tests.' : '');
  if (!keepFilters) {
    filter = 'All';
    category = orderBy = $('search').value = '';
  }
  controls();
  overview();
  filters();
  table();
  document.title = `${workflows[run.suite]} #${run.number} · ${profiles[run.environment]} · QA dashboard`;
  $('dashboard').hidden = false;
  if (index >= 0) $('rows').querySelector('.open').scrollIntoView({block: 'start'});
}

function chooseDate(date) {
  const options = runs.filter(r => r.date === date);
  const suite = options.filter(r => r.suite === run.suite);
  const profile = suite.filter(r => r.environment === run.environment);
  selectRun(profile.find(r => r.tag === run.tag) || profile[0] || suite[0] || options[0]);
}

$('day').onchange = event => chooseDate(event.target.value);
$('prev').onclick = () => chooseDate(dates[dates.indexOf(run.date) + 1]);
$('next').onclick = () => chooseDate(dates[dates.indexOf(run.date) - 1]);
$('run').onchange = event => selectRun(runs.find(r => r.id === event.target.value));
$('latest').onclick = () => {
  if (live()) {
    followingLatest = false;
    rememberSelection();
    return;
  }
  selectRun(latestQA(runs), null, true);
  load(true);
};
$('search').oninput = table;
$('history-mode').onchange = () => {
  historyDays = collectHistory();
  rememberSelection();
  table();
};

function onChoice(id, action) {
  $(id).addEventListener('click', event => {
    const button = event.target.closest('button[data-value]');
    if (!button) return;
    action(button.dataset.value);
    if (event.detail === 0) $(id).querySelector('[aria-pressed=true]')?.focus();
  });
}

onChoice('suites', suite => {
  const options = runs.filter(r => r.date === run.date && r.suite === suite);
  selectRun(options.find(r => r.environment === run.environment) || options[0]);
});
onChoice('profiles', environment =>
  selectRun(runs.find(r => r.date === run.date && r.suite === run.suite && r.environment === environment)));
onChoice('statuses', key => {
  filter = key;
  category = '';
  filters();
  table();
});
onChoice('legend', key => {
  category = category === key ? '' : key;
  filter = category ? 'FAIL' : 'All';
  filters();
  table();
});
$('clear').onclick = () => {
  filter = 'All';
  category = $('search').value = '';
  filters();
  table();
  $('search').focus();
};

for (const button of document.querySelectorAll('[data-sort]')) {
  button.onclick = () => {
    const field = button.dataset.sort;
    direction = field === orderBy ? -direction : field === 'duration' ? -1 : 1;
    orderBy = field;
    table();
  };
}
function playVideo(video) {
  video.scrollIntoView({block: 'center'});
  video.focus({preventScroll: true});
  if (video.readyState) video.currentTime = 0;
  video.play().catch(error => {
    if (error.name !== 'AbortError' && !video.error) {
      video.nextElementSibling.textContent = 'Use the player controls to start the video.';
    }
  });
}

// Media events do not bubble. Listen on the table in the capture phase.
$('rows').addEventListener('play', ({target}) => {
  target.nextElementSibling.textContent = '';
  for (const other of $('rows').querySelectorAll('video')) {
    if (other !== target && !other.paused) other.pause();
  }
}, true);
$('rows').addEventListener('error', ({target}) => {
  if (target.matches('video')) {
    target.nextElementSibling.textContent = 'Video unavailable. Check the reports for this run.';
  }
}, true);

$('rows').onclick = event => {
  const anchor = event.target.closest('a');
  if (anchor) {
    if (anchor.hasAttribute('download') || anchor.origin !== location.origin ||
        event.metaKey || event.ctrlKey || event.shiftKey || event.altKey) return;
    event.preventDefault();
    history.pushState(null, '', anchor.href);
    showLocation();
    return;
  }
  const replay = event.target.closest('.replay');
  if (replay) return playVideo(replay.closest('figure').querySelector('video'));
  const row = event.target.closest('[data-test]');
  const play = event.target.closest('.play');
  if (!row || (!play && window.getSelection()?.toString())) return;
  const index = Number(row.dataset.test);
  const detail = row.nextElementSibling;
  const open = detail.hidden || Boolean(play);
  expanded.delete(index);
  if (open) {
    expanded.add(index);
    if (detail.hidden) detail.innerHTML = details(run.tests[index]);
  } else {
    detail.querySelector('video')?.pause();
    detail.replaceChildren();
  }
  detail.hidden = !open;
  row.classList.toggle('open', open);
  row.querySelector('.toggle').setAttribute('aria-expanded', String(open));
  rememberSelection();
  if (play) playVideo(detail.querySelector('video'));
};

// A workflow summary can be opened while Pages is still deploying. Keep a
// pending link pinned to its own run so an older success cannot be mistaken for it.
let refreshTimer, attempts = 0;
function showLocation() {
  clearTimeout(refreshTimer);
  const params = new URLSearchParams(location.search);
  const id = params.get('run');
  followingLatest = !id;
  const latest = latestQA(runs);
  const requested = id ? runs.find(r => r.id === id) : latest;
  $('latest').disabled = !latest;
  $('history-mode').value = params.get('history') === 'runs' ? 'runs' : 'days';
  if (requested) {
    attempts = 0;
    selectRun(requested, params.get('test'), !id);
    return;
  }
  $('dashboard').hidden = true;
  expanded.clear();
  if (!id) {
    notice('Waiting for the first Smoke or Regression report. ');
    if (runs.length) {
      const image = document.createElement('a');
      image.href = reportURL(runs[0]);
      image.textContent = 'View Build image';
      $('notice').append(image);
    }
    return;
  }
  document.title = 'Run unavailable · QA dashboard';
  const retry = /^\d+$/.test(id) && attempts < 20;
  notice(retry ? 'This report is not available yet. Checking again in 15 seconds. ' :
    'This report has not been published or has expired. ');
  const link = document.createElement('a');
  link.href = location.pathname;
  link.textContent = 'View latest report';
  $('notice').append(link);
  if (retry) {
    attempts++;
    refreshTimer = setTimeout(load, 15000);
  }
}
window.addEventListener('popstate', showLocation);

async function load(background = false) {
  if ($('reload').disabled || (background && !live())) return;
  clearTimeout(refreshTimer);
  $('reload').disabled = true;
  try {
    const response = await fetch('./runs.json', {cache: 'no-cache'});
    if (!response.ok) throw new Error('Could not load runs');
    const data = await response.json();
    // A user may have opened a recording or selected a historical run during the fetch.
    if (background && !live()) return;
    if (!data.runs?.length) throw new Error('No published runs');
    // Unchanged reports need no redraw. A rerun can reuse its ID with a new artifact.
    if (background && run && !$('dashboard').hidden && runs.length === data.runs.length &&
        runs.every((r, i) => r.id === data.runs[i].id && r.completed_at === data.runs[i].completed_at &&
          r.download_url === data.runs[i].download_url)) {
      notice('');
      return;
    }
    for (const result of data.runs) {
      // Only accept a same-run recording for the original, unsorted test position.
      result.tests.forEach((test, index) => {
        if (!/^\d+$/.test(result.id) || test.video_url !== `videos/${result.id}/${index + 1}.webm`) {
          test.video_url = null;
        }
      });
      result.byKey = new Map(result.tests.map(t => [testKey(t), t]));
    }
    runs = data.runs;
    dates = [...new Set(runs.map(r => r.date))].sort().reverse();
    showLocation();
  } catch (error) {
    console.error(error);
    if (background && !live()) return;
    notice($('dashboard').hidden ? 'Results could not be loaded. Please refresh to try again.' :
      'Refresh failed. Displaying previously loaded results.');
  } finally {
    $('reload').disabled = false;
  }
}
$('reload').onclick = () => load();
function refreshLatest() {
  if (!document.hidden) load(true);
}
setInterval(refreshLatest, 30000);
document.addEventListener('visibilitychange', refreshLatest);
load();
