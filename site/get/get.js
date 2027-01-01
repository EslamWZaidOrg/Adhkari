// The one link the app is shared with. An Android phone goes straight to Google Play. An iPhone is
// shown its own button and the web page, without a jump: the App Store page may not open yet.
'use strict';
(() => {
  const agent = navigator.userAgent;
  // An iPad says it is a Mac, but a Mac has no touch screen.
  const apple = /iPhone|iPad|iPod/.test(agent) || (/Macintosh/.test(agent) && navigator.maxTouchPoints > 1);
  const play = document.getElementById('play');
  if (/Android/.test(agent)) {
    location.replace(play.href);
  } else if (apple) {
    play.hidden = true;
    document.getElementById('apple-note').hidden = false;
  }
})();
