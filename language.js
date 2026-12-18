const buttons = document.querySelectorAll('[data-lang]');
const picker = document.querySelector('.language');
function selectLanguage(language) {
  document.documentElement.lang = language;
  document.title = language === 'zh-CN'
    ? '映桥 Mac 版 · UltraStudio Monitor 3G'
    : 'FrameBridge for Mac · UltraStudio Monitor 3G';
  for (const button of buttons) {
    button.setAttribute('aria-pressed', String(button.dataset.lang === language));
  }
}
const url = new URL(location.href);
selectLanguage(url.searchParams.get('lang') === 'zh' ? 'zh-CN' : 'en');
picker.hidden = false;
for (const button of buttons) {
  button.addEventListener('click', () => {
    const lang = button.dataset.lang;
    selectLanguage(lang);
    const next = new URL(location.href);
    if (lang === 'zh-CN') next.searchParams.set('lang', 'zh');
    else next.searchParams.delete('lang');
    if (location.protocol !== 'file:') history.replaceState(null, '', next);
  });
}
