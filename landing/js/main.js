// Starts the page: first what the opening needs, the rest while the toys are already on their way.
{
  const quiet = matchMedia('(prefers-reduced-motion: reduce)').matches, five = World.WHO, looks = five.flatMap(n => [n, `${n}+32`]);
  const first = ['tile', 'faces', 'flat', 'sign', 'bags', 'palm2', 'stall', 'cab0', 'sun', 'cloud1', 'cloud2', 'cloud3', 'b-cab', ...looks], then = ['tower', 'plane0', 'palm1', 'rocks', 'hut', 'table', 'boat0', 'wave1', 'wave2', 'wave3', 'tent', 'lights', 'fire', 'stool', 'b-takeoff', 'b-hut', 'b-curry', 'b-sailboat', 'b-tent'], later = ['lying', 'moon', ...five.flatMap(n => [`${n}@`, `${n}@+24`, `${n}@-24`, `${n}-32`]), 'dish-0', 'dish-1', 'dish-2', 'dish-3', 'b-pizza', 'b-cake', 'big-cake'];
  const fonts = Promise.all(['600 20px "Archivo Wide"', '600 20px Archivo', '450 20px Archivo'].map(f => document.fonts.load(f, '₹Aa0'))).catch(() => {});
  const go = async () => {
    await Promise.all([loadPictures(first), Promise.race([fonts, new Promise(r => setTimeout(r, 1500))])]);
    document.documentElement.classList.add('ready');
    if (quiet) { await loadPictures([...then, ...later]); Stage.start(true); return; }
    Stage.start(false); await loadPictures(then); await loadPictures(later);
  };
  const names = [...document.querySelectorAll('.page')].map(s => s.id), box = document.getElementById('pages');
  const follow = quick => { const n = names.indexOf(location.hash.slice(1)); if (n >= 0) Stage.go(n, quick); };
  addEventListener('hashchange', () => follow(false));
  go().then(() => { box.focus({ preventScroll: true }); follow(true); });
  const pause = document.getElementById('pause');
  pause.addEventListener('click', () => { Stage.playing = !Stage.playing; pause.setAttribute('aria-pressed', String(!Stage.playing)); pause.setAttribute('aria-label', Stage.playing ? 'Pause the trip' : 'Let the trip go on'); });
}
