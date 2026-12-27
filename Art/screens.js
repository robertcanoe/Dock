// Compone las pantallas (hora, isla, esfera del reloj) sobre los fondos generados.
const { chromium } = require('playwright'); const fs = require('fs');
const b64 = p => fs.readFileSync(p).toString('base64');
const font = `@font-face{font-family:UI;src:url(data:font/woff2;base64,${b64('build/inter.woff2')}) format('woff2');font-weight:100 900}`;
const img = n => `data:image/png;base64,${b64(`build/tex/${n}.png`)}`;
const base = `${font}*{margin:0;box-sizing:border-box}body{font-family:UI;color:#fff;overflow:hidden;-webkit-font-smoothing:antialiased}`;
const phone = `<style>${base}body{width:402px;height:874px;background:url(${img('iphone_wall')}) center/cover}
.island{position:absolute;left:138px;top:14px;width:126px;height:37px;border-radius:19px;background:#000}
.date{position:absolute;top:92px;width:100%;text-align:center;font-size:22px;font-weight:600;opacity:.92}
.time{position:absolute;top:112px;width:100%;text-align:center;font-size:104px;font-weight:650;letter-spacing:-3px}
.b{position:absolute;bottom:54px;width:52px;height:52px;border-radius:26px;background:rgba(20,20,40,.35)}.home{position:absolute;bottom:9px;left:131px;width:140px;height:5px;border-radius:3px;background:#fff}</style>
<div class=island></div><div class=date>domingo, 27 de diciembre</div><div class=time>9:41</div><div class=b style="left:46px"></div><div class=b style="right:46px"></div><div class=home></div>`;
const pad = `<style>${base}body{width:744px;height:1133px;background:url(${img('ipad_wall')}) center/cover}
.date{position:absolute;top:96px;width:100%;text-align:center;font-size:25px;font-weight:600;opacity:.92}
.time{position:absolute;top:120px;width:100%;text-align:center;font-size:138px;font-weight:650;letter-spacing:-4px}
.home{position:absolute;bottom:9px;left:262px;width:220px;height:5px;border-radius:3px;background:#fff}</style><div class=date>domingo, 27 de diciembre</div><div class=time>9:41</div><div class=home></div>`;
// Esfera original, con el aire de las digitales de un reloj deportivo.
const arc=(r,a0,a1,c,w)=>{const p=a=>{const t=(a-90)*Math.PI/180;return [240+r*Math.cos(t),240+r*Math.sin(t)]};const [x0,y0]=p(a0),[x1,y1]=p(a1);return `<path d="M${x0} ${y0}A${r} ${r} 0 ${a1-a0>180?1:0} 1 ${x1} ${y1}" fill="none" stroke="${c}" stroke-width="${w}" stroke-linecap="round"/>`};
let ticks='';for(let i=0;i<60;i++){const l=i%5?7:15;ticks+=`<line x1="240" y1="8" x2="240" y2="${8+l}" stroke="${i%5?'#4b535c':'#c9d2da'}" stroke-width="${i%5?2:4}" transform="rotate(${i*6} 240 240)"/>`}
const watch = `<style>${base}body{width:480px;height:480px;background:#05070a}text{font-family:UI}</style><svg width=480 height=480>
<circle cx=240 cy=240 r=240 fill="#070a0d"/>${ticks}
${arc(200,205,335,'#1c2a24',13)}${arc(200,205,292,'#37e08d',13)}${arc(200,25,155,'#2b1d16',13)}${arc(200,25,112,'#ff7a2f',13)}
<text x=240 y=128 font-size=30 font-weight=650 fill="#ff7a2f" text-anchor=middle letter-spacing=1>DOM 27</text>
<text x=240 y=264 font-size=128 font-weight=760 fill="#f4f7fa" text-anchor=middle letter-spacing=-7>10:09</text>
<g font-weight=700 font-size=38 fill="#f4f7fa" text-anchor=middle><text x=168 y=340>62</text><text x=312 y=340>8,4</text></g>
<g font-weight=600 font-size=20 text-anchor=middle><text x=168 y=366 fill="#ff5a5f">PPM</text><text x=312 y=366 fill="#4db8ff">KM</text></g>
<rect x=214 y=394 width=46 height=22 rx=5 fill=none stroke="#c9d2da" stroke-width=3 /><rect x=219 y=399 width=26 height=12 rx=2 fill="#37e08d"/><rect x=262 y=400 width=4 height=10 rx=2 fill="#c9d2da"/></svg>`;
const wall = (n,w,h,extra='') => `<style>${base}body{width:${w}px;height:${h}px;background:url(${img(n)}) center/cover}</style>${extra}`;
const bar = `<div style="position:absolute;top:0;width:100%;height:26px;background:rgba(20,16,40,.28)"></div>`;
const dockbar = `<div style="position:absolute;bottom:0;width:100%;height:40px;background:rgba(10,20,40,.42)"></div>`;
const side = `<div style="position:absolute;left:0;top:0;width:52px;height:100%;background:rgba(20,6,18,.55)"></div><div style="position:absolute;top:0;width:100%;height:24px;background:rgba(12,4,12,.7)"></div>`;
(async () => { const b = await chromium.launch();
 for (const [n,h,w,ht,s] of [['iphone',phone,402,874,2],['ipad',pad,744,1133,1.5],['watch',watch,480,480,2],['laptop',wall('laptop_wall',1200,780,bar),1200,780,1.4],['pc',wall('pc_wall',1200,675,dockbar),1200,675,1.4],['linux',wall('linux_wall',1200,675,side),1200,675,1.4]]) {
  const p = await b.newPage({viewport:{width:w,height:ht},deviceScaleFactor:s}); await p.setContent(h); await p.waitForTimeout(150); await p.screenshot({path:`build/tex/screen_${n}.png`}); await p.close(); }
 await b.close(); })();
