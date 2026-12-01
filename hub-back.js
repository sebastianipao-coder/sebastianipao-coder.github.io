/* Pulsante "App" per tornare alla schermata con tutte le app.
   Compare solo quando l'app è stata aperta da "Le mie app". */
(function () {
  var da; try { da = sessionStorage.getItem("hub"); } catch (e) {}
  if (!da || document.getElementById("hub-back")) return;
  var pos = (document.currentScript && document.currentScript.dataset.pos) || "top-left";
  var css = document.createElement("style");
  css.textContent =
    "#hub-back{position:fixed;z-index:2147483000;display:flex;align-items:center;gap:3px;height:28px;padding:0 11px 0 8px;border-radius:14px;" +
    "font:600 13px -apple-system,BlinkMacSystemFont,system-ui,sans-serif;color:#007aff;text-decoration:none;" +
    "background:rgba(255,255,255,.78);-webkit-backdrop-filter:blur(14px);backdrop-filter:blur(14px);box-shadow:0 1px 6px rgba(0,0,0,.16)}" +
    "#hub-back:active{opacity:.6}#hub-back svg{width:9px;height:14px}" +
    "#hub-back.top-left{top:calc(env(safe-area-inset-top) + 8px);left:10px}" +
    "#hub-back.top-right{top:calc(env(safe-area-inset-top) + 8px);right:10px}" +
    "#hub-back.bottom-left{bottom:calc(env(safe-area-inset-bottom) + 70px);left:10px}" +
    "@media (prefers-color-scheme:dark){#hub-back{background:rgba(44,44,46,.82);color:#0a84ff}}" +
    "#hub-back.inline{position:static;height:auto;padding:0;margin:0 0 2px -2px;background:none;box-shadow:none;-webkit-backdrop-filter:none;backdrop-filter:none;font-size:15px;font-weight:400;gap:4px}" +
    "#hub-back.inline svg{width:10px;height:16px}" +
    "@media print{#hub-back{display:none}}";
  document.head.appendChild(css);
  function add() {
    var a = document.createElement("a");
    a.id = "hub-back"; a.className = pos; a.href = "/"; a.setAttribute("aria-label", "Torna a Le mie app");
    a.innerHTML = '<svg viewBox="0 0 9 14"><path d="M7.5 1.5 2 7l5.5 5.5" fill="none" stroke="currentColor" stroke-width="2.2" stroke-linecap="round" stroke-linejoin="round"/></svg>App';
    // se l'app ha preparato un posto apposito (es. Garage), il pulsante va lì invece che sopra la pagina
    var slot = document.getElementById("hub-back-slot");
    if (slot) { a.className = "inline"; slot.appendChild(a); } else document.body.appendChild(a);
  }
  if (document.body) add(); else document.addEventListener("DOMContentLoaded", add);
})();
