// Compone las pantallas del iPhone, el iPad y los ordenadores sobre los fondos generados.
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
const wall = (n,w,h,extra='') => `<style>${base}body{width:${w}px;height:${h}px;background:url(${img(n)}) center/cover}</style>${extra}`;
const bar = `<div style="position:absolute;top:0;width:100%;height:26px;background:rgba(20,16,40,.28)"></div>`;
const dockbar = `<div style="position:absolute;bottom:0;width:100%;height:40px;background:rgba(10,20,40,.42)"></div>`;
const side = `<div style="position:absolute;left:0;top:0;width:52px;height:100%;background:rgba(20,6,18,.55)"></div><div style="position:absolute;top:0;width:100%;height:24px;background:rgba(12,4,12,.7)"></div>`;
(async () => { const b = await chromium.launch();
 for (const [n,h,w,ht,s] of [['iphone',phone,402,874,2],['ipad',pad,744,1133,1.5],['laptop',wall('laptop_wall',1200,780,bar),1200,780,1.4],['pc',wall('pc_wall',1200,675,dockbar),1200,675,1.4],['linux',wall('linux_wall',1200,675,side),1200,675,1.4]]) {
  const p = await b.newPage({viewport:{width:w,height:ht},deviceScaleFactor:s}); await p.setContent(h); await p.waitForTimeout(150); await p.screenshot({path:`build/tex/screen_${n}.png`}); await p.close(); }
 await b.close(); })();
