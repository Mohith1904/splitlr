// What stands in front of the app while it starts: the film. Six friends owe each
// other eleven times, it comes down to one payment, and the last two hop on a coin
// that is cut into the logo. Then the page in front is cut open along the logo's
// slash, and the app is there.
//
// All of it plays now and then: the first time, and after that for people who aren't in
// yet when they haven't seen it for three days. It also fills the wait when the app takes
// long, once a day at most. Otherwise only the coin becomes the logo. The phone app has
// the same rule, see lib/ui/phone_start.dart.
//
// A click or a key skips it. Whoever comes to Home from another page of the app only gets
// the logo and the cut. The browser itself moves everything (a video, transforms and
// fades), so it goes on while the page is too busy starting to do anything else.
// The app talks to it through lib/services/page_web.dart, and index.html has its looks.
(() => {
  // Named after what's in them, so browsers can keep them for good.
  const films = { wide: 'film/wide.c883f293', tall: 'film/tall.33db72b2' };
  // In seconds. The film ends on nothing but the logo, right where the page draws it.
  const length = 4.16, coinFalls = 2.38;
  // The name, as in lib/ui/art.dart.
  const letters = [
    'M37.3 1.2Q29.5 1.2 22.7 0.25Q15.9 -0.7 10.8 -3.15Q5.7 -5.6 2.85 -10Q0 -14.4 0 -21.3Q0 -21.5 0 -21.8Q0 -22.1 0.1 -22.3H15.1Q15 -21.9 14.95 -21.35Q14.9 -20.8 14.9 -20.1Q14.9 -17 17.6 -15.05Q20.3 -13.1 25.3 -12.2Q30.3 -11.3 37 -11.3Q39.9 -11.3 42.85 -11.55Q45.8 -11.8 48.5 -12.3Q51.2 -12.8 53.35 -13.7Q55.5 -14.6 56.75 -15.95Q58 -17.3 58 -19.1Q58 -21.7 55.65 -23.25Q53.3 -24.8 49.3 -25.8Q45.3 -26.8 40.3 -27.5Q35.3 -28.2 29.95 -29.05Q24.6 -29.9 19.6 -31.35Q14.6 -32.8 10.6 -35.1Q6.6 -37.4 4.25 -41.05Q1.9 -44.7 1.9 -50Q1.9 -54.8 4.2 -58.5Q6.5 -62.2 11 -64.75Q15.5 -67.3 22.05 -68.6Q28.6 -69.9 37.1 -69.9Q45.7 -69.9 52.1 -68.5Q58.5 -67.1 62.7 -64.5Q66.9 -61.9 68.95 -58.25Q71 -54.6 71 -50.1V-48.5H56.2V-49.8Q56.2 -52 53.8 -53.7Q51.4 -55.4 47.3 -56.4Q43.2 -57.4 38 -57.4Q30.8 -57.4 26.3 -56.5Q21.8 -55.6 19.7 -54.05Q17.6 -52.5 17.6 -50.6Q17.6 -48.3 19.95 -46.9Q22.3 -45.5 26.3 -44.65Q30.3 -43.8 35.3 -43.1Q40.3 -42.4 45.65 -41.5Q51 -40.6 56 -39.2Q61 -37.8 65 -35.45Q69 -33.1 71.35 -29.55Q73.7 -26 73.7 -20.8Q73.7 -12.8 69.1 -7.95Q64.5 -3.1 56.3 -0.95Q48.1 1.2 37.3 1.2Z',
    'M85.8 18.7V-52.7H96.9L98.1 -44.4H98.9Q102.6 -49.6 107.9 -51.75Q113.2 -53.9 119.6 -53.9Q127.8 -53.9 133.85 -50.9Q139.9 -47.9 143.25 -41.8Q146.6 -35.7 146.6 -26.4Q146.6 -17.1 143.3 -10.95Q140 -4.8 134.15 -1.8Q128.3 1.2 120.5 1.2Q116.3 1.2 112.5 0.3Q108.7 -0.6 105.6 -2.35Q102.5 -4.1 100.3 -6.7H99.6V18.7ZM116.3 -10.4Q121.4 -10.4 125 -12.2Q128.6 -14 130.55 -17.4Q132.5 -20.8 132.5 -25.6V-27.1Q132.5 -32 130.55 -35.4Q128.6 -38.8 124.9 -40.55Q121.2 -42.3 116.1 -42.3Q111 -42.3 107.25 -40.5Q103.5 -38.7 101.5 -35.25Q99.5 -31.8 99.5 -26.8V-26Q99.5 -22.3 100.65 -19.35Q101.8 -16.4 104 -14.45Q106.2 -12.5 109.3 -11.45Q112.4 -10.4 116.3 -10.4Z',
    'M158.3 0V-72.4H172.1V0Z',
    'M185.9 -52.6L199.7 -52.6L199.7 0L185.9 0ZM184.2 -67.4A8.6 8.6 0 1 1 201.4 -67.4A8.6 8.6 0 1 1 184.2 -67.4Z',
    'M235.1 1.2Q229.3 1.2 225.7 -0.4Q222.1 -2 220.45 -5.75Q218.8 -9.5 218.8 -16V-42H208.7V-52.7H219.2L222 -68.1H232.6V-52.7H246.9V-42H232.6V-17Q232.6 -13.3 233.95 -11.4Q235.3 -9.5 240 -9.5H246.9V-0.5Q245.5 0 243.35 0.4Q241.2 0.8 239 1Q236.8 1.2 235.1 1.2Z',
    'M258 0V-72.4H271.8V0Z',
    'M285.6 0V-52.7H296.7L297.7 -43.4H298.5Q299.6 -46.2 301.7 -48.6Q303.8 -51 306.95 -52.45Q310.1 -53.9 314.1 -53.9Q315.9 -53.9 317.65 -53.65Q319.4 -53.4 320.8 -52.9V-40.8H313.9Q309.9 -40.8 307.15 -39.45Q304.4 -38.1 302.7 -35.8Q301 -33.5 300.2 -30.75Q299.4 -28 299.4 -25.1V0Z',
  ];
  const inOut = 'cubic-bezier(.83, 0, .17, 1)', out = 'cubic-bezier(.22, 1, .36, 1)', apart = 'cubic-bezier(.78, 0, .14, 1)';

  const root = document.documentElement, start = document.getElementById('start');
  const halves = [...start.querySelectorAll('path')].map((path) => path.getAttribute('d'));
  const bars = [...document.querySelectorAll('meta[name=theme-color]')].map((bar) => [bar, bar.content]);

  // up: it's in front of the app. runs: the film does. over: there's nothing more to see.
  // drawn: the app has something to show. held: it doesn't want to be seen yet.
  // fills: the film is only there because the app takes long.
  let up = false, runs = false, over = false, drawn = false, held = false, fills = false;
  let video, page, logo, rescue, first = 0, moves = [], timers = [], waiting = [];

  const add = (to, tag, name) => {
    const node = document.createElement(tag);
    node.className = name;
    to.append(node);
    return node;
  };
  const shape = (to, name, box, d) => {
    const picture = document.createElementNS('http://www.w3.org/2000/svg', 'svg'), path = document.createElementNS(picture.namespaceURI, 'path');
    picture.setAttribute('class', name);
    picture.setAttribute('viewBox', box);
    path.setAttribute('d', d);
    picture.append(path);
    to.append(picture);
    return picture;
  };
  // The logo with the name beside it, where they stand at the end. The name comes out
  // from under an edge that is as brown as the page.
  const lockup = (to) => {
    const box = add(to, 'div', 'logo');
    return {
      letters: letters.map((d) => shape(box, 'letter', '0 -80 320.8 102', d)),
      edge: add(box, 'div', 'edge'),
      halves: halves.map((d) => shape(box, 'half', '0 0 24 24', d)),
    };
  };

  // A little grain over the film, so its soft light never breaks up into steps.
  const grain = () => {
    const tile = document.createElement('canvas'), side = tile.width = tile.height = 160;
    const paper = tile.getContext('2d'), dots = paper.createImageData(side, side);
    for (let i = 0; i < dots.data.length; i += 4) {
      dots.data.fill(Math.random() * 255, i, i + 3);
      dots.data[i + 3] = 11;
    }
    paper.putImageData(dots, 0, 0);
    return `url(${tile.toDataURL()}) 0 0 / ${side / devicePixelRatio}px`;
  };

  const later = (ms, then) => timers.push(setTimeout(then, ms));
  const move = (node, frames, options) => {
    const moving = node.animate(frames, { fill: 'both', ...options });
    moves.push(moving);
    return moving;
  };
  const still = () => {
    for (const moving of moves) moving.cancel();
    timers.forEach(clearTimeout);
    moves = [];
    timers = [];
  };
  const measure = () => {
    const w = start.clientWidth, h = start.clientHeight, u = Math.min(w, h) / 860;
    start.style.setProperty('--u', `${u}px`);
    start.style.setProperty('--slash', `${h / 2 * Math.tan(24 * Math.PI / 180)}px`);
    return { w, h, u };
  };

  // What comes after the film is planned as soon as that starts, so it's on time whatever
  // the page is doing by then. In [left] milliseconds the logo stands there alone.
  const plan = (left) => {
    const { w, h, u } = measure(), shown = +page.classList.contains('waits');
    still();
    page.classList.remove('waits');
    page.style.opacity = 0;
    move(page, runs
      ? [{ opacity: shown }, { opacity: 0, offset: 160 / left }, { opacity: 0, offset: 1 - 120 / left }, { opacity: 1 }]
      : [{ opacity: 0 }, { opacity: 1 }], { duration: left });
    // The logo is this large at the end of the film, which covers the window.
    const big = 3.375 / 860 * (h > w ? Math.max(w, h / 2) : Math.max(h, w * 9 / 16));
    const aside = { delay: left + 60, duration: 420, easing: inOut };
    for (const half of logo.halves) move(half, [{ transform: `translate(${233 * u}px) scale(${big / u / 1.5})` }, { transform: 'none' }], aside);
    move(logo.edge, [{ transform: `translate(${6 * big + 224 * u}px)` }, { transform: 'none' }], aside);
    logo.letters.forEach((letter, i) =>
      move(letter, [{ transform: `translate(${-520 * u}px)` }, { transform: 'none' }], { delay: left + 190 - i * 15, duration: 520 - i * 8, easing: out }));
    later(left + 1010, end);
    // Should it get stuck, it's over all the same.
    later(left * 2 + 5000, end);
  };
  const follow = () => plan(Math.max(400, (length - video.currentTime) / video.playbackRate * 1000));

  const end = () => {
    if (!up || over) return;
    over = true;
    runs = false;
    still();
    video?.pause();
    page.style.opacity = '';
    page.classList.add('waits');
    open();
    // Still nothing behind it: then there's time for the film. The logo stays until that runs.
    if (up && !fills && isDue(1)) later(1600, () => {
      play(0);
      fills = true;
      page.style.opacity = '';
      page.classList.add('waits');
    });
  };

  const skip = () => {
    if (!up || over || page.classList.contains('skips')) return;
    runs = false;
    still();
    page.classList.add('skips');
    page.style.opacity = '';
    page.animate([{ opacity: 0 }, { opacity: 1 }], 140);
    later(150, end);
  };

  // Nothing in front may ever keep people out, whatever happens to the app or the film.
  const watch = () => {
    clearTimeout(rescue);
    rescue = setTimeout(() => {
      held = false;
      end();
      open();
    }, 12000);
  };

  const open = () => {
    if (!up || !drawn || held) return;
    if (!over) {
      // Once it fills the wait it stays for a moment, or it would only be a flash.
      if (fills && runs && video.currentTime < 1.5) setTimeout(open, 60);
      else if (fills) skip();
      return;
    }
    up = false;
    still();
    clearTimeout(rescue);
    delete root.dataset.film;
    for (const [bar, color] of bars) bar.content = color;
    start.className = 'film opens';
    start.replaceChildren();
    const { w, h } = measure(), far = Math.max(w, h) * 1.13;
    for (const side of [-1, 1]) {
      const leaf = add(start, 'div', 'leaf');
      lockup(leaf);
      move(leaf, [{ transform: 'none' }, { transform: `translate(${side * far}px)` }], { delay: 162, duration: 790, easing: apart });
    }
    move(add(start, 'div', 'knife'), [
      { transform: 'rotate(24deg) translateY(-100%)', opacity: 1, easing: 'cubic-bezier(.7, 0, .3, 1)' },
      { transform: 'rotate(24deg)', opacity: 1, offset: .55 },
      { transform: 'rotate(24deg) scaleX(3)', opacity: 0 },
    ], { delay: 15, duration: 405 });
    later(1000, close);
    for (const go of waiting) go();
    waiting = [];
  };

  const close = () => {
    still();
    start.hidden = true;
    start.replaceChildren();
  };

  const load = (name) => {
    const film = Object.assign(document.createElement('video'), { muted: true, defaultMuted: true, playsInline: true, preload: 'auto', disableRemotePlayback: true });
    film.dataset.name = name;
    for (const kind of ['webm', 'mp4']) Object.assign(add(film, 'source', ''), { src: `${name}.${kind}`, type: `video/${kind}` });
    film.lastChild.addEventListener('error', end);
    // Also when it goes on after waiting for its data.
    film.addEventListener('playing', () => {
      if (!up || over || page.classList.contains('skips')) return;
      // Safari forgets where to start if it's told before it has the film.
      if (film.currentTime < first - .1) return void (film.currentTime = first);
      if (!runs) {
        film.style.opacity = 1;
        film.animate([{ opacity: 0 }, { opacity: 1 }], 260);
      }
      runs = true;
      follow();
      if (!first) write('splitlr.film', Date.now());
    });
    return film;
  };

  // From that second of the film, or without it.
  const play = (from) => {
    still();
    up = true;
    runs = over = fills = false;
    root.dataset.film = '';
    for (const [bar] of bars) bar.content = '#54453A';
    start.hidden = false;
    start.className = 'film';
    const { w, h } = measure(), name = h > w ? films.tall : films.wide;
    page = document.createElement('div');
    page.className = 'over';
    start.replaceChildren(page);
    logo = lockup(page);
    if (drawn) watch();
    if (from == null) return plan(160);
    if (video?.dataset.name !== name) video = load(name);
    const dust = document.createElement('div');
    dust.className = 'grain';
    dust.style.background = grain();
    start.prepend(video, dust);
    video.style.opacity = page.style.opacity = 0;
    video.currentTime = first = from;
    video.playbackRate = from ? 1.15 : 1;
    const go = () => {
      if (!up || over) return;
      video.play().catch(() => end());
      // On a slow line there's the logo meanwhile. On a very slow one it's all there is.
      later(700, () => {
        page.style.opacity = '';
        page.classList.add('waits');
      });
      later(4500, end);
    };
    if (document.hidden) document.addEventListener('visibilitychange', go, { once: true });
    else go();
  };

  // The browser may not let the page keep anything. Then it's the first time every time.
  const read = (key) => { try { return localStorage.getItem(key); } catch { return null; } };
  const write = (key, value) => { try { localStorage.setItem(key, value); } catch { /* See above. */ } };
  // When all of the film was last seen here, and whether that's so many days ago.
  const seen = () => Number(read('splitlr.film')) || 0;
  const isDue = (days) => Math.abs(Date.now() - seen()) > days * 864e5;
  // Kept by the app: that there's an account, see lib/main.dart, or the name of someone without.
  const isIn = () => ['account', 'guestName'].some((key) => read(`flutter.${key}`));

  start.addEventListener('pointerdown', skip);
  addEventListener('keydown', (e) => {
    if (!up || over || e.metaKey || e.ctrlKey || e.altKey) return;
    e.preventDefault();
    e.stopImmediatePropagation();
    skip();
  }, true);
  addEventListener('resize', () => {
    if (!up) return;
    measure();
    if (runs && video.currentTime < length - .3) follow();
  });

  window.splitlrFilm = {
    get up() { return up; },
    // It has shown all of it, and only waits for the app.
    get over() { return over || !up; },
    play: (how) => play({ whole: 0, short: coinFalls }[how]),
    hold: () => { held = up; },
    // For whoever only wants to know.
    opened: () => new Promise((go) => up ? waiting.push(go) : go()),
    // Tells when it opens, so the page behind it can start to move at that moment.
    open: () => new Promise((go) => {
      held = false;
      if (!up) return go();
      waiting.push(go);
      open();
    }),
  };

  if ('film' in root.dataset) play(!seen() || (!isIn() && isDue(3)) ? 0 : coinFalls);
  addEventListener('flutter-first-frame', () => {
    drawn = true;
    if (!up) return close();
    watch();
    open();
  }, { once: true });
})();
