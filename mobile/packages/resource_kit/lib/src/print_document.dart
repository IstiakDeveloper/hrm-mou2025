/// Turns a website print page into a self-contained preview.
///
/// The page is the website's own official format. It already carries its data, so the
/// preview needs no login: network calls are switched off and only styles, scripts,
/// fonts and pictures are loaded from the site.
String preparePrintHtml(String html, {required Uri site, String? bodyClass, bool landscape = false, String language = 'bn'}) {
  final secure = site.scheme == 'https' ? html.replaceAll('http://${site.authority}', 'https://${site.authority}') : html;
  final width = landscape ? 1123 : 794;
  final head = '''
<style>@media only screen { html { box-sizing: border-box; padding: 24px; background: #fff; } }</style>
<script>
(function () {
  var send = function (m) { try { AppPrint.postMessage(m); } catch (e) {} };
  // Many pages print themselves on load. Only a real tap may open the print dialog.
  window.print = function () { if (navigator.userActivation && navigator.userActivation.isActive) send('print'); };
  var never = function () { return new Promise(function () {}); };
  window.fetch = never;
  XMLHttpRequest.prototype.send = function () {};
  if (navigator.sendBeacon) navigator.sendBeacon = function () { return true; };
  if (navigator.serviceWorker) navigator.serviceWorker.register = never;
  try { ['eval_lang', 'trainee_eval_lang'].forEach(function (k) { localStorage.setItem(k, '$language'); }); } catch (e) {}

  // Show the paper layout on screen: print rules apply, screen-only rules do not.
  var convert = function (rules) {
    for (var i = 0; i < rules.length; i++) {
      var rule = rules[i];
      if (rule.media && typeof rule.media.mediaText === 'string') {
        if (rule.media.mediaText === 'print') rule.media.mediaText = 'all';
        else if (rule.media.mediaText === 'screen') rule.media.mediaText = 'not all';
      }
      try { if (rule.cssRules) convert(rule.cssRules); } catch (e) {}
    }
  };
  var apply = function () {
    for (var i = 0; i < document.styleSheets.length; i++) {
      try { convert(document.styleSheets[i].cssRules); } catch (e) {}
    }
    ${bodyClass == null ? '' : "if (document.body) document.body.classList.add('$bodyClass');"}
    var view = document.querySelector('meta[name=viewport]');
    if (view && view.content !== 'width=$width') view.content = 'width=$width';
  };
  var tries = 0, told = false;
  var ready = function () {
    var root = document.getElementById('app');
    if (root && !root.children.length) return false;
    if (document.querySelector('[aria-busy="true"][role="status"]')) return false;
    return Array.prototype.every.call(document.images, function (img) { return img.complete; });
  };
  setInterval(function () {
    apply();
    if (told) return;
    tries++;
    if (document.readyState === 'complete' && ready()) { told = true; window.dispatchEvent(new Event('resize')); setTimeout(function () { apply(); send('ready'); }, 350); }
    else if (tries > 100) { told = true; send('timeout'); }
  }, 200);
})();
</script>''';
  final at = RegExp(r'<head[^>]*>', caseSensitive: false).firstMatch(secure);
  if (at == null) return '<!DOCTYPE html><html><head><meta name="viewport" content="width=$width">$head</head><body>$secure</body></html>';
  final viewport = secure.contains(RegExp('name=["\']viewport')) ? '' : '<meta name="viewport" content="width=$width">';
  return secure.replaceRange(at.end, at.end, '$viewport$head');
}
