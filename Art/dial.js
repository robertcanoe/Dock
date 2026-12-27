// Cristal del PACE 3 a 50 px/mm: serigrafía del borde y una esfera partida en diagonal, como la de serie.
const { chromium } = require('playwright');
const fs = require('fs');

const font = name => fs.readFileSync(`build/${name}.woff2`).toString('base64');
const CENTER = 920;
const rad = degrees => (degrees * Math.PI) / 180;
const point = (mm, degrees) => [CENTER + mm * 50 * Math.cos(rad(degrees)), CENTER - mm * 50 * Math.sin(rad(degrees))];
const arc = (mm, from, to, width, color) => {
  const [x0, y0] = point(mm, from);
  const [x1, y1] = point(mm, to);
  return `<path d="M${x0} ${y0}A${mm * 50} ${mm * 50} 0 ${to - from > 180 ? 1 : 0} 0 ${x1} ${y1}" fill="none" stroke="${color}" stroke-width="${width}"/>`;
};

const red = '#ef3a50';
const white = '#f3f3f5';
const lettering = [...'COROS']
  .map((letter, i) => {
    const degrees = 196.9 - i * 8.46;
    const [x, y] = point(16.6, degrees);
    return `<text transform="translate(${x} ${y}) rotate(${90 - degrees}) scale(1.2 1)" font-family="M" font-size="80" text-anchor="middle" dominant-baseline="central" fill="#f4f4f6" stroke="#f4f4f6" stroke-width="1.5">${letter}</text>`;
  })
  .join('');

const svg = `<svg xmlns="http://www.w3.org/2000/svg" width="1840" height="1840"><defs>
<radialGradient id="lcd" cx=".34" cy=".26" r=".95"><stop offset="0" stop-color="#3b3b3d"/><stop offset=".55" stop-color="#2b2b2d"/><stop offset="1" stop-color="#252527"/></radialGradient>
<linearGradient id="w" x1="0" y1="0" x2=".45" y2=".6"><stop offset="0" stop-color="#a9a7ad"/><stop offset=".55" stop-color="#e9e8ec"/><stop offset="1" stop-color="#ffffff"/></linearGradient>
<linearGradient id="r" x1=".5" y1=".2" x2="1" y2="1"><stop offset="0" stop-color="${red}"/><stop offset=".62" stop-color="${red}"/><stop offset="1" stop-color="#7d2230"/></linearGradient></defs>
<rect width="1840" height="1840" fill="#050506"/><circle cx="920" cy="920" r="747" fill="url(#lcd)"/>
${arc(16.3, 31.6, 156, 7, '#3c3c3e')}${arc(16.3, 204, 328.4, 7, '#3c3c3e')}${arc(16.3, -28.5, 28.5, 7, '#29292b')}
${arc(17.1, 31.6, 156.3, 17, '#8b8b8e')}${arc(17.1, 204, 328.4, 17, '#8b8b8e')}${arc(17.1, -28.6, 28.6, 18, '#f6f6f8')}${lettering}
<g font-family="O" fill="${white}">
<rect x="704" y="297" width="128" height="80" fill="none" stroke="${white}" stroke-width="9"/><rect x="834" y="320" width="14" height="34"/><path d="M722 315h84l-18 44h-66z"/>
<text x="880" y="378" font-size="116" font-weight="350">89%</text>
<circle cx="531" cy="676" r="165" fill="none" stroke="${red}" stroke-width="98"/><text x="712" y="892" font-size="620" font-weight="800" fill="url(#r)" textLength="396" lengthAdjust="spacingAndGlyphs">9</text>
<text x="726" y="1370" font-size="650" font-weight="800" fill="url(#w)" textLength="466" lengthAdjust="spacingAndGlyphs">4</text><text x="1196" y="1370" font-size="650" font-weight="800" fill="${white}">1</text>
<path d="M1313 511L540 1365" stroke="#2a2a2c" stroke-width="44"/><path d="M1313 511L540 1365" stroke="${red}" stroke-width="15"/>
<text x="1540" y="612" font-size="153" font-weight="500" fill="#565658" text-anchor="end">36</text>
<text x="1545" y="745" font-size="126" font-weight="800" text-anchor="end" letter-spacing="7">DOM</text>
<text x="1550" y="891" font-size="154" font-weight="650" fill="${red}" text-anchor="end">12-27</text>
<g font-size="122" font-weight="330"><text x="452" y="1072">7420</text><text x="452" y="1218">62</text><text x="884" y="1556">640</text></g>
<path d="M352 1000c14 6 24-4 26-16l12 2 32 52c6 10 4 22-8 24l-22 2c-28-4-46-30-60-40z" fill="${red}"/><path d="M318 1034h28M318 1054h42" stroke="${white}" stroke-width="9"/>
<path d="M379 1212c-30-22-48-40-48-60 0-28 34-34 48-10 14-24 48-18 48 10 0 20-18 38-48 60z" fill="none" stroke="${red}" stroke-width="12"/><path d="M326 1176h26l10-18 14 32 10-16h20" fill="none" stroke="${white}" stroke-width="9"/>
<path d="M758 1555l42-72 16 24-28 48zM800 1555l50-86 28 86z"/></g></svg>`;

(async () => {
  const browser = await chromium.launch();
  const page = await browser.newPage({ viewport: { width: 1840, height: 1840 } });
  const face = (family, name, weight) =>
    `@font-face{font-family:${family};src:url(data:font/woff2;base64,${font(name)});font-weight:${weight}}`;
  await page.setContent(`<style>${face('O', 'outfit', '100 900')}${face('M', 'michroma', '400')}*{margin:0}</style>${svg}`);
  await page.waitForTimeout(250);
  await page.screenshot({ path: 'build/tex/dial.png' });
  await browser.close();
})();
