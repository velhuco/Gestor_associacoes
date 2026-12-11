// Minimal vanilla JS for the wireframes: tab switching and the group-mode preview toggle.
document.querySelectorAll('.tabs').forEach(function (tabs) {
  tabs.addEventListener('click', function (e) {
    var b = e.target.closest('button[data-tab]');
    if (!b) return;
    tabs.querySelectorAll('button').forEach(function (x) { x.classList.toggle('on', x === b); });
    var scope = tabs.parentElement;
    scope.querySelectorAll(':scope > .tab-panel').forEach(function (p) { p.classList.toggle('on', p.id === b.dataset.tab); });
  });
});
// ?mode=by_group previews screens that are disabled in open mode (e.g. season change).
if (new URLSearchParams(location.search).get('mode') === 'by_group') {
  document.querySelectorAll('[data-mode-gate]').forEach(function (el) { el.classList.remove('disabled'); });
  document.querySelectorAll('[data-mode-label]').forEach(function (el) { el.textContent = 'por grupo (by_group)'; });
  document.querySelectorAll('[data-open-only]').forEach(function (el) { el.hidden = true; });
}
