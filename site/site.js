const header = document.querySelector('header');
const menu = header.querySelector('.menu');
const updateHeader = () => header.classList.toggle('solid', window.scrollY > 20);
updateHeader();
window.addEventListener('scroll', updateHeader, { passive: true });
document.addEventListener('click', event => {
  const open = menu.contains(event.target) && menu.getAttribute('aria-expanded') === 'false';
  menu.setAttribute('aria-expanded', String(open));
  if (open && event.detail === 0) header.querySelector('#links a').focus();
});
document.addEventListener('focusin', event => {
  if (!header.contains(event.target)) menu.setAttribute('aria-expanded', 'false');
});
document.addEventListener('keydown', event => {
  if (event.key === 'Escape' && menu.getAttribute('aria-expanded') === 'true') {
    menu.setAttribute('aria-expanded', 'false');
    menu.focus();
  }
});

function setupPreview(demo) {
  const options = demo.querySelector('#options');
  const form = demo.querySelector('#custom');
  const countdown = demo.querySelector('#countdown');
  const title = countdown.querySelector('h3');
  const cancel = countdown.querySelector('.cancel');
  const remaining = countdown.querySelector('strong');
  const message = countdown.querySelector('p');
  const pad = n => String(n).padStart(2, '0');
  const startMinutes = 22 * 60 + 30; // Fixed evening clock for the preview.
  let endTime, startTime, interval, opener;

  function show(view, focus) {
    for (const panel of [options, form, countdown]) panel.hidden = panel !== view;
    demo.querySelector('.hint').hidden = view !== options;
    focus.focus({ preventScroll: true });
  }

  function clockTime(minutes) {
    const hour = Math.floor(minutes / 60) % 12 || 12;
    const suffix = minutes % 1440 < 720 ? ' AM' : ' PM';
    return hour + ':' + pad(minutes % 60) + suffix;
  }

  function update() {
    const now = Date.now();
    const seconds = Math.max(0, Math.ceil((endTime - now) / 1000));
    const minutes = startMinutes + Math.floor((endTime - startTime) / 60000);
    const target = clockTime(minutes);
    demo.querySelector('#menu-time').textContent = clockTime(startMinutes + Math.floor((now - startTime) / 60000));
    const displayOnly = options.querySelector('.segments button:last-child').ariaPressed === 'true';
    const subject = displayOnly ? 'Display' : 'Mac';
    remaining.textContent = [Math.floor(seconds / 3600), Math.floor(seconds / 60) % 60, seconds % 60].map(pad).join(':');
    let status = subject + ' sleeps at ' + target;
    if (seconds <= 60 && options.querySelector('input').checked) status = subject + ' will sleep soon';
    if (!seconds) {
      clearInterval(interval);
      status = 'Preview complete';
      cancel.textContent = 'Try another timer';
      countdown.querySelector('.extensions').hidden = true;
    }
    if (status !== message.textContent) message.textContent = status;
  }

  function start(minutes, label) {
    startTime = Date.now();
    endTime = startTime + minutes * 60000;
    title.textContent = label;
    cancel.textContent = 'Cancel Timer';
    countdown.querySelector('.extensions').hidden = false;
    update();
    show(countdown, title);
    interval = setInterval(update, 1000);
  }

  for (const button of options.querySelectorAll('[data-minutes]')) {
    const minutes = Number(button.dataset.minutes);
    button.querySelector('.target').textContent = clockTime(startMinutes + minutes);
    button.onclick = () => {
      opener = button;
      start(minutes, button.matches('.media') ? 'When media ends' : 'Sleep timer');
    };
  }
  for (const button of countdown.querySelectorAll('[data-add]')) {
    button.onclick = () => {
      endTime += Number(button.dataset.add) * 60000;
      update();
    };
  }
  cancel.onclick = () => {
    clearInterval(interval);
    demo.querySelector('#menu-time').textContent = clockTime(startMinutes);
    show(options, opener);
  };
  for (const group of demo.querySelectorAll('.segments')) {
    group.onclick = event => {
      if (!event.target.matches('button')) return;
      for (const button of group.children) button.ariaPressed = String(button === event.target);
      if (form.contains(group)) {
        form.querySelectorAll('.fields').forEach((row, i) => {
          row.hidden = group.children[i] !== event.target;
          for (const input of row.querySelectorAll('input')) input.disabled = row.hidden;
        });
      }
    };
  }
  options.querySelector('.custom-open').onclick = event => {
    opener = event.currentTarget;
    show(form, form.querySelector('h3'));
  };
  form.querySelector('.back').onclick = () => show(options, opener);
  const { hours, minutes, bedtime } = form.elements;
  form.oninput = () => minutes.setCustomValidity('');
  form.onsubmit = event => {
    event.preventDefault();
    let duration = hours.valueAsNumber * 60 + minutes.valueAsNumber;
    if (!bedtime.disabled) {
      duration = (bedtime.valueAsNumber / 60000 - startMinutes + 1440) % 1440 || 1440;
    }
    if (duration === 0) {
      minutes.setCustomValidity('Choose at least one minute.');
      minutes.reportValidity();
      return;
    }
    start(duration, 'Custom timer');
  };
  demo.hidden = false;
}

// The Pages redirect serves the repository changelog. Render its text as text,
// including when release-please adds Markdown issue and commit links.
async function loadReleases(container) {
  try {
    const response = await fetch('/CHANGELOG.md');
    if (!response.ok) return;
    const markdown = await response.text();
    const releases = markdown.split(/^## Future Releases/m)[0].split(/^## \[/m).slice(1);
    for (const release of releases.slice(0, 3)) {
      const heading = release.match(/^([\d.]+)\].*?(\d{2,4}-\d{2}-\d{2,4})/);
      if (!heading) continue;
      const details = document.createElement('details');
      const summary = document.createElement('summary');
      const date = document.createElement('span');
      date.textContent = heading[2];
      summary.textContent = 'Version ' + heading[1];
      summary.append(date);
      const list = document.createElement('ul');
      for (const [, text] of release.matchAll(/^[-*] (.+)$/gm)) {
        const item = document.createElement('li');
        item.textContent = text.replace(/\[([^\]]+)\]\([^)]+\)/g, '$1').replace(/\*\*|`/g, '').replace(/( \((#\d+|[a-f0-9]{7})\))+$/, '');
        list.append(item);
      }
      details.append(summary, list);
      container.append(details);
    }
  } catch {
    // Keep the static link to GitHub if fetching the changelog fails.
  }
}

const preview = document.querySelector('.demo');
if (preview) {
  setupPreview(preview);
  loadReleases(document.querySelector('#releases'));
  const copy = document.querySelector('.brew button');
  const code = document.querySelector('.brew code');
  let reset;
  copy.onclick = async () => {
    clearTimeout(reset);
    try {
      await navigator.clipboard.writeText(code.textContent);
      copy.textContent = 'Copied';
    } catch {
      window.getSelection().selectAllChildren(code);
      copy.textContent = 'Selected';
    }
    reset = setTimeout(() => { copy.textContent = 'Copy'; }, 2000);
  };
}
