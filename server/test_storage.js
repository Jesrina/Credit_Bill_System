const puppeteer = require('puppeteer');
(async () => {
  const browser = await puppeteer.launch({ headless: true, executablePath: 'C:\\Program Files\\Google\\Chrome\\Application\\chrome.exe' });
  const page = await browser.newPage();
  page.on('console', msg => console.log('CONSOLE:', msg.text()));
  await page.goto('http://localhost:8240', { waitUntil: 'networkidle0' });
  await new Promise(r => setTimeout(r, 2000));
  // seed localStorage
  await page.evaluate(() => {
    const c = [{ id: 'test1', name: 'Seeded Customer', email: 'seed@test.com', phone: '123', creditLimit: 100, creditScore: 50, createdAt: new Date().toISOString(), isActive: true }];
    localStorage.setItem('customers', JSON.stringify(c));
    const u = { id: '1', name: 'admin', email: 'admin@test.com', role: 'merchant', createdAt: new Date().toISOString(), isActive: true };
    localStorage.setItem('flutter.auth_current_user', JSON.stringify(u));
  });
  await page.reload({ waitUntil: 'networkidle0' });
  await new Promise(r => setTimeout(r, 8000));
  const loadedCount = await page.evaluate(() => localStorage.getItem('flutter.debug_loaded_count'));
  const loadedError = await page.evaluate(() => localStorage.getItem('flutter.debug_loaded_error'));
  const ls = await page.evaluate(() => localStorage.getItem('customers'));
  console.log('LOADED COUNT:', loadedCount);
  console.log('LOADED ERROR:', loadedError);
  console.log('LOCALSTORAGE:', ls);
  await browser.close();
})();