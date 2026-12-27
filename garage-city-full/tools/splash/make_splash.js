// Renders splash.html to assets/splash/boot_splash.png:  node tools/splash/make_splash.js <bold Arabic font file>
const { chromium } = require('playwright'), fs = require('fs'), path = require('path');
(async () => {
	const dir = __dirname, font = path.resolve(process.argv[2]);
	const html = fs.readFileSync(path.join(dir, 'splash.html'), 'utf8').replace('FONT_AR', 'data:font/ttf;base64,' + fs.readFileSync(font).toString('base64'));
	const b = await chromium.launch(), p = await b.newPage({ viewport: { width: 2600, height: 1080 } });
	await p.setContent(html);
	await p.evaluate(() => document.fonts.load('800 20px Ar', 'مدينة').then(() => document.fonts.ready));
	await p.waitForTimeout(500);
	await p.screenshot({ path: path.join(dir, '../../assets/splash/boot_splash.png') });
	await b.close();
})();
