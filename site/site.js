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

function setupScene(scene) {
  const hero = scene.closest('.hero');
  const reduced = matchMedia('(prefers-reduced-motion: reduce)');
  const motion = scene.querySelector('.motion');
  const effects = document.createElement('div');
  effects.className = 'starlight';
  effects.setAttribute('aria-hidden', 'true');
  scene.prepend(effects);
  const glow = effects.appendChild(document.createElement('div'));
  const hideGlow = () => glow.style.opacity = 0;
  const clearEffects = () => {
    hideGlow();
    effects.replaceChildren(glow);
  };
  reduced.addEventListener('change', clearEffects);
  motion.hidden = false;
  motion.onclick = () => {
    const paused = scene.classList.toggle('paused');
    clearEffects();
    motion.setAttribute('aria-label', (paused ? 'Play' : 'Pause') + ' background animation');
    motion.querySelector('path').setAttribute('d', paused ? 'M6 4l13 8-13 8Z' : 'M8 5v14M16 5v14');
  };

  // Listen on the hero so the artwork can stay behind the text and controls.
  function position(event) {
    if (scene.classList.contains('paused') || !motion.getClientRects().length ||
        event.target.closest('a, button, .demo')) return;
    const bounds = scene.getBoundingClientRect();
    const x = event.clientX - bounds.left;
    const y = event.clientY - bounds.top;
    if (y >= 0 && y < bounds.height) return { x, y, lake: y >= bounds.height * .82 };
  }

  function sparkle({ x, y, lake }, distance, angle, delay) {
    if (effects.childElementCount >= 36) return;
    const mark = document.createElement('i');
    mark.className = lake ? 'ring' : 'star';
    mark.style.left = x + 'px';
    mark.style.top = y + 'px';
    mark.style.setProperty('--drift', `translate(${distance * Math.cos(angle)}px, ${distance * Math.sin(angle)}px)`);
    mark.style.animationDelay = delay + 'ms';
    mark.onanimationend = () => mark.remove();
    effects.append(mark);
  }

  let last = 0;
  hero.addEventListener('pointerleave', hideGlow);
  hero.addEventListener('pointermove', event => {
    if (event.pointerType !== 'mouse') return;
    const point = position(event);
    if (!point) return hideGlow();
    glow.style.transform = `translate(${point.x}px, ${point.y}px)`;
    glow.style.opacity = 1;
    if (!point.lake && event.timeStamp - last > 90) {
      sparkle(point, 20, -Math.PI / 2, 0);
      last = event.timeStamp;
    }
  });
  hero.addEventListener('click', event => {
    const point = position(event);
    if (!point || !event.detail || !getSelection().isCollapsed) return;
    const count = point.lake ? 3 : 9;
    for (let i = 0; i < count; i++) {
      sparkle(point, 36 + Math.random() * 54, i * 2 * Math.PI / count, i * (point.lake ? 220 : 14));
    }
  });
}

function setupPreview(demo) {
  const quickStart = demo.querySelector('.menu-icon');
  const options = demo.querySelector('#options');
  const form = demo.querySelector('#custom');
  const countdown = demo.querySelector('#countdown');
  const title = countdown.querySelector('h2');
  const skip = countdown.querySelector('.fast-forward');
  const sleeping = demo.querySelector('#sleeping');
  const clock = demo.querySelector('#menu-time');
  const remaining = countdown.querySelector('strong');
  const message = countdown.querySelector('p');
  const pad = n => String(n).padStart(2, '0');
  const startMinutes = 22 * 60 + 30; // Fixed evening clock for the preview.
  let endTime, startTime, interval, opener;

  function show(view, focus) {
    for (const panel of [options, form, countdown, sleeping]) panel.hidden = panel !== view;
    quickStart.disabled = view !== options;
    demo.querySelector('.hint').hidden = view !== options;
    focus?.focus({ preventScroll: true });
  }

  function clockTime(minutes) {
    const hour = Math.floor(minutes / 60) % 12 || 12;
    const suffix = minutes % 1440 < 720 ? ' AM' : ' PM';
    return hour + ':' + pad(minutes % 60) + suffix;
  }

  function finish(displayOnly) {
    clearInterval(interval);
    const heading = sleeping.querySelector('h2');
    heading.textContent = displayOnly ? 'Lights out.' : 'Good night.';
    sleeping.querySelector('p').textContent = displayOnly
      ? 'Your screen would go dark while your podcast keeps playing.'
      : 'Your Mac would be asleep now, with your apps ready for the morning.';
    // A long timer can finish after the visitor has moved on to another section.
    show(sleeping, countdown.contains(document.activeElement) ? heading : null);
  }

  function update() {
    const now = Math.min(Date.now(), endTime);
    const seconds = Math.ceil((endTime - now) / 1000);
    const displayOnly = options.querySelector('.segments button:last-child').ariaPressed === 'true';
    clock.textContent = clockTime(startMinutes + Math.floor((now - startTime) / 60000));
    if (seconds === 0) return finish(displayOnly);

    const target = clockTime(startMinutes + Math.floor((endTime - startTime) / 60000));
    const subject = displayOnly ? 'Display' : 'Mac';
    remaining.textContent = [Math.floor(seconds / 3600), Math.floor(seconds / 60) % 60, seconds % 60].map(pad).join(':');
    const warn = seconds <= 60 && options.querySelector('input').checked;
    const status = warn ? subject + ' will sleep soon' : subject + ' sleeps at ' + target;
    if (status !== message.textContent) message.textContent = status;
    skip.disabled = seconds <= 5;
    countdown.classList.toggle('ending', seconds <= 5);
  }

  function run() {
    clearInterval(interval);
    interval = setInterval(update, 1000);
    update();
  }

  function start(seconds, label) {
    startTime = Date.now();
    endTime = startTime + seconds * 1000;
    title.textContent = label;
    show(countdown, title);
    run();
  }

  quickStart.onclick = () => {
    opener = quickStart;
    start(5, 'Sleep timer preview');
    demo.scrollIntoView({ block: 'nearest' });
  };

  skip.onclick = () => {
    // Advance the simulated clock without changing the selected bedtime.
    const duration = endTime - startTime;
    endTime = Date.now() + 5000;
    startTime = endTime - duration;
    title.focus({ preventScroll: true });
    run();
  };

  for (const button of options.querySelectorAll('[data-minutes]')) {
    const minutes = Number(button.dataset.minutes);
    button.querySelector('.target').textContent = clockTime(startMinutes + minutes);
    button.onclick = () => {
      opener = button;
      start(minutes * 60, button.matches('.media') ? 'When media ends' : 'Sleep timer');
    };
  }
  for (const button of countdown.querySelectorAll('[data-add]')) {
    button.onclick = () => {
      endTime += Number(button.dataset.add) * 60000;
      update();
    };
  }
  function reset() {
    clearInterval(interval);
    clock.textContent = clockTime(startMinutes);
    show(options, opener);
  }
  countdown.querySelector('.cancel').onclick = reset;
  sleeping.querySelector('.restart').onclick = reset;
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
    show(form, form.querySelector('h2'));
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
    start(duration * 60, 'Custom timer');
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
  setupScene(document.querySelector('.scene'));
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
