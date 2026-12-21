'use strict';

const $ = id => document.getElementById(id);
const workflows = {smoke: 'Smoke', regression: 'Regression', build_image: 'Build image'};
const profiles = {dev: 'Dev', testing: 'Testing', staging: 'Staging'};
const labels = {PASS: 'Passed', FAIL: 'Failed', SKIP: 'Skipped', 'NOT RUN': 'Not run'};
const classes = {PASS: 'pass', FAIL: 'fail', SKIP: 'skip'};
const colors = {Browser: '#a8342f', Assertion: '#187795', Environment: '#665590', Timeout: '#b87820', Other: '#858d86'};
const clock = new Intl.DateTimeFormat('en-US', {hour: 'numeric', minute: '2-digit', timeZone: 'America/New_York'});
const dateLabel = new Intl.DateTimeFormat('en-US', {month: 'short', day: 'numeric', year: 'numeric', timeZone: 'UTC'});

let runs = [], dates = [], run, historyDays;
let filter = 'All', category = '', orderBy = '', direction = 1;
const expanded = new Set();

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

function notice(text) {
  $('notice').textContent = text;
  $('notice').hidden = !text;
}

function optionsFor(group, choices, available, selected) {
  $(group).innerHTML = Object.entries(choices).map(([key, label]) => {
    const latest = available.find(r => r[group === 'suites' ? 'suite' : 'environment'] === key);
    const failed = latest?.tests.filter(test => test.status === 'FAIL').length;
    const title = latest ? `${failed} failed in latest run` : 'No runs on this date';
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
  $('links').innerHTML = link(run.url, 'GitHub run') + link(run.allure_url, 'Allure') +
    link(run.download_url, 'Download reports', 'down');
}

function statusMatch(test, key) {
  return key === 'All' || (key === 'Retry' ? test.retried && test.status === 'PASS' : test.status === key);
}

function filters() {
  const keys = {All: 'All', FAIL: 'Failing', PASS: 'Passed', SKIP: 'Skipped'};
  if (run.tests.some(t => statusMatch(t, 'Retry'))) keys.Retry = 'Passed on retry';
  $('statuses').innerHTML = Object.entries(keys).map(([key, label]) => {
    const count = run.tests.filter(test => statusMatch(test, key)).length;
    return `<button data-value="${key}" aria-pressed="${key === filter}">${label} <b>${count}</b></button>`;
  }).join('');

  const failed = run.tests.filter(t => t.status === 'FAIL');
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

// The last square always represents the selected run. Earlier dates use the last
// recorded run of the same workflow, profile and tag on that Eastern calendar day.
function collectHistory() {
  const matching = runs.filter(r => r.environment === run.environment && r.suite === run.suite && r.tag === run.tag);
  return Array.from({length: 7}, (_, i) => {
    const date = new Date(run.date);
    date.setUTCDate(date.getUTCDate() - 6 + i);
    const daily = i === 6 ? run : matching.find(r => r.date === date.toISOString().slice(0, 10));
    const statuses = new Map(daily?.tests.map(t => [t.name, t.status]));
    return {date: dateLabel.format(date), daily, statuses};
  });
}

function historyCells(test) {
  return historyDays.map(({date, daily, statuses}) => {
    const status = statuses.get(test.name);
    const title = esc(`${date} · ${labels[status] || 'No run'}${status ? ' · Run #' + daily.number : ''}`);
    const attrs = `class="day ${classes[status] || 'absent'}" title="${title}" aria-label="${title}"`;
    if (status && daily !== run) return `<button ${attrs} data-run="${esc(daily.id)}"></button>`;
    return `<span ${attrs} role="img"></span>`;
  }).join('');
}

function details(test) {
  const links = link(run.url, 'GitHub run') + link(run.allure_url, 'Allure') +
    link(run.download_url, 'Download reports', 'down');
  const source = link(test.source_url, 'Test file');
  const entry = (label, value, style = '') => value ?
    `<dt>${label}</dt><dd class="${style}">${esc(value)}</dd>` : '';
  return `<td colspan="5"><dl>
    ${entry('Expected', test.doc)}
    ${entry('Failed at', test.failed_at)}
    ${entry('Error', test.error, 'error')}
    ${entry('Category', test.category)}
    ${test.retried ? entry('Retry', 'Yes') : ''}
    <dt>Evidence</dt><dd>${links}</dd>
    ${source ? `<dt>Source</dt><dd>${source}</dd>` : ''}
  </dl>${test.steps.length ? `<h3>Scenario steps</h3>` : ''}
  ${test.steps.map(step =>
    `<div class="step">${badge(step.status)}<span>${esc(step.name)}</span><span class="time">${elapsed(step.duration)}</span></div>`
  ).join('')}</td>`;
}

function table() {
  const query = $('search').value.trim().toLowerCase();
  const visible = run.tests.map((test, index) => ({test, index})).filter(({test}) =>
    statusMatch(test, filter) && (!category || (test.category || 'Other') === category) &&
    [test.name, test.doc, test.error, test.failed_at, test.category].join(' ').toLowerCase().includes(query));
  const rank = {FAIL: 0, SKIP: 1, PASS: 2};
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
      <td><span class="snippet${test.error ? ' error' : ''}">${esc(test.error || test.doc || '—')}</span></td>
      <td>${badge(test.status)}${test.category ? `<span class="category">${esc(test.category)}</span>` : ''}</td>
      <td class="time">${elapsed(test.duration)}</td>
      <td><div class="history">${historyCells(test)}</div></td>
    </tr><tr class="detail" id="detail-${index}" ${open ? '' : 'hidden'}>${open ? details(test) : ''}</tr>`;
  }).join('');
  $('count').textContent = `Showing ${visible.length.toLocaleString()} of ${run.tests.length.toLocaleString()} tests`;
  $('empty').hidden = visible.length > 0;
}

function selectRun(selected, updateURL = true) {
  run = selected;
  if (updateURL) {
    const url = new URL(location.href);
    url.searchParams.set('run', run.id);
    history.replaceState(null, '', url);
    notice('');
  }
  historyDays = collectHistory();
  expanded.clear();
  filter = 'All';
  category = orderBy = $('search').value = '';
  controls();
  overview();
  filters();
  table();
  document.title = `${workflows[run.suite]} #${run.number} · ${profiles[run.environment]} · QA dashboard`;
  $('dashboard').hidden = false;
}

function chooseDate(date) {
  const options = runs.filter(r => r.date === date);
  const suite = options.filter(r => r.suite === run.suite);
  selectRun(suite.find(r => r.environment === run.environment) || suite[0] || options[0]);
}

$('day').onchange = event => chooseDate(event.target.value);
$('prev').onclick = () => chooseDate(dates[dates.indexOf(run.date) + 1]);
$('next').onclick = () => chooseDate(dates[dates.indexOf(run.date) - 1]);
$('run').onchange = event => selectRun(runs.find(r => r.id === event.target.value));
$('search').oninput = table;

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
$('rows').onclick = event => {
  const previous = event.target.closest('[data-run]');
  if (previous) {
    selectRun(runs.find(r => r.id === previous.dataset.run));
    return;
  }
  const row = event.target.closest('[data-test]');
  if (!row || window.getSelection()?.toString()) return;
  const index = Number(row.dataset.test);
  const detail = row.nextElementSibling;
  const open = detail.hidden;
  if (open) {
    expanded.add(index);
    detail.innerHTML = details(run.tests[index]);
  } else {
    expanded.delete(index);
  }
  detail.hidden = !open;
  row.classList.toggle('open', open);
  row.querySelector('button').setAttribute('aria-expanded', String(open));
};

async function load() {
  $('reload').disabled = true;
  try {
    const response = await fetch('./runs.json', {cache: 'no-store'});
    if (!response.ok) throw new Error('Could not load runs');
    const data = await response.json();
    runs = data.runs;
    dates = [...new Set(runs.map(r => r.date))].sort().reverse();
    if (!runs.length) {
      $('dashboard').hidden = true;
      notice('No published results yet. Refresh after a workflow finishes.');
      return;
    }
    const id = new URLSearchParams(location.search).get('run');
    const requested = runs.find(r => r.id === id);
    notice(id && !requested ? 'This run is not available yet or has expired. Showing the latest published run.' : '');
    selectRun(requested || runs[0], false);
  } catch (error) {
    console.error(error);
    notice('Results could not be loaded. Please refresh to try again.');
  } finally {
    $('reload').disabled = false;
  }
}
$('reload').onclick = load;
load();
