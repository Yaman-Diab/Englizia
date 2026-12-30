// Writes the app's drawings (assets/illustrations/) from art.js and people.js:
//   node tool/illustrations/export.mjs
// Each file carries only the gradients it uses, so flutter_svg can read it.
import {readFileSync, writeFileSync, mkdirSync} from 'node:fs';
import {dirname, join} from 'node:path';
import {fileURLToPath} from 'node:url';
import vm from 'node:vm';

const here = dirname(fileURLToPath(import.meta.url));
const out = join(here, '..', '..', 'assets', 'illustrations');

// The drawings were made in a page: their gradients are put in its body.
let defs = '';
const context = {
  document: {body: {insertAdjacentHTML: (_, html) => (defs += html)}},
};
context.window = context;
vm.createContext(context);
vm.runInContext(
  readFileSync(join(here, 'art.js'), 'utf8') +
    readFileSync(join(here, 'people.js'), 'utf8') +
    ';Object.assign(window, {A, SC, fig});',
  context,
);
const {A, SC, fig} = context;

const byId = new Map();
for (const [whole, , id] of defs.matchAll(
  /<(linearGradient|radialGradient|clipPath) id="([^"]+)".*?<\/\1>/gs,
)) {
  byId.set(id, whole);
}

const used = (svg, found = new Set()) => {
  for (const [, id] of svg.matchAll(/url\(#([^)]+)\)/g)) {
    if (found.has(id)) continue;
    if (!byId.has(id)) throw new Error(`no gradient named ${id}`);
    found.add(id);
    used(byId.get(id), found);
  }
  return found;
};

const tidy = svg =>
  svg
    .replace(/(\.\d*?[1-9])0+(?=\D)/g, '$1')
    .replace(/\.0+(?=\D)/g, '')
    .replace(/<g ?(transform="")?><\/g>|<defs><\/defs>/g, '')
    .replace(/>\s+</g, '><');

const write = (name, [x, y, w, h], body) => {
  const ids = [...used(body)].map(id => byId.get(id)).join('');
  writeFileSync(
    join(out, `${name}.svg`),
    tidy(
      `<svg xmlns="http://www.w3.org/2000/svg" viewBox="${x} ${y} ${w} ${h}">` +
        `${ids ? `<defs>${ids}</defs>` : ''}${body}</svg>`,
    ) + '\n',
  );
};

mkdirSync(out, {recursive: true});

// Things of a landscape: their feet are on y 0.
write('tree', [-38, -72, 76, 80], A.tree(0, 0, 1));
write('pine', [-28, -66, 56, 74], A.pine(0, 0, 1));
write('barn', [-52, -80, 118, 90], A.barn(0, 0, 1));
write('hay', [-28, -28, 56, 34], A.hay(0, 0, 1));
write('cow', [-44, -56, 98, 66], A.cow(0, 0, 1));
write('fence', [0, -24, 82, 28], A.fence(0, 0, 5));
write('flower_coral', [-8, -26, 16, 28], A.flower(0, 0, '#FF9F8F'));
write('flower_amber', [-8, -26, 16, 28], A.flower(0, 0, '#FFC247'));
write('flower_blue', [-8, -26, 16, 28], A.flower(0, 0, '#7FB0FF'));
write('cloud', [-6, -14, 92, 54], A.cloud(0, 0, 1));
write('sun', [-54, -54, 108, 108], A.sun(0, 0, 24));
write('house_peach', [-52, -98, 104, 108], A.house(0, 0, 76, 48, '#FFE6C9', '#EE7F55'));
write('house_blue', [-52, -98, 104, 108], A.house(0, 0, 76, 48, '#FFF6DC', '#5B8DEF'));
for (let i = 0; i < 5; i++) {
  write(`plant_${i}`, [-44, -108, 88, 122], A.plant(i, 0, 0, 1));
}

// People to the waist, which is on y 0.
for (const name of ['adult', 'kid', 'pupil', 'jake', 'lina', 'sami', 'maya']) {
  write(name, [-125, -236, 250, 236], fig(name, 0, 0, 1));
}

// Whole scenes, wide; a card crops their sides.
for (const name of ['box', 'street', 'market', 'cafe']) {
  write(`scene_${name}`, [0, 0, 340, 200], SC[name](340, 200));
  write(`strip_${name}`, [0, 0, 360, 92], SC[name](360, 104));
}
