"""Insert branded cold-boot splash into the three app shells (QB-1)."""

apps = {
    "client/apps/technician_app/web/index.html": (
        "TrueReport Technician",
        "Inspection app loading",
    ),
    "client/apps/workshop_admin_app/web/index.html": (
        "TrueReport Workshop Admin",
        "Workshop console loading",
    ),
    "client/apps/platform_admin_app/web/index.html": (
        "TrueReport Platform Admin",
        "Platform console loading",
    ),
}
CSS = """
  <style>
    #app-splash __O__ position: fixed; inset: 0; display: flex; flex-direction: column;
      align-items: center; justify-content: center; gap: 14px;
      background: #f4f1ea; color: #1d2b26; font-family: system-ui, -apple-system, sans-serif;
      z-index: 9999; transition: opacity .3s ease; __C__
    #app-splash.hide __O__ opacity: 0; pointer-events: none; __C__
    #app-splash .mark __O__ width: 56px; height: 56px; border-radius: 16px; background: #0c6b4f;
      color: #fff; display: flex; align-items: center; justify-content: center;
      font-weight: 800; font-size: 22px; letter-spacing: .02em; __C__
    #app-splash .name __O__ font-weight: 700; font-size: 17px; __C__
    #app-splash .sub __O__ font-size: 12px; color: #5c6f68; __C__
    #app-splash .bar __O__ width: 148px; height: 3px; border-radius: 2px; background: #d8d2c4;
      overflow: hidden; __C__
    #app-splash .bar > i __O__ display: block; height: 100%; width: 38%; border-radius: 2px;
      background: #0c6b4f; animation: splash-slide 1.1s ease-in-out infinite; __C__
    @keyframes splash-slide __O__ 0% __O__ transform: translateX(-110%); __C__
      100% __O__ transform: translateX(400%); __C__ __C__
  </style>
"""
HTML = """
  <div id="app-splash" aria-label="{subtitle}">
    <div class="mark">TR</div>
    <div class="name">{title}</div>
    <div class="sub">{subtitle}</div>
    <div class="bar"><i></i></div>
  </div>
  <script>
    function __hideSplash() __O__
      var splash = document.getElementById('app-splash');
      if (splash) __O__ splash.classList.add('hide');
        setTimeout(function () __O__ splash.remove(); __C__, 400); __C__
    __C__
    window.addEventListener('flutter-first-frame', __hideSplash);
    setTimeout(__hideSplash, 10000);
  </script>
"""
for path, (title, subtitle) in apps.items():
    s = open(path, encoding="utf-8").read()
    assert '<div id="app-splash"' not in s, path
    block = (CSS + HTML).replace("__O__", "{").replace("__C__", "}")
    block = block.replace("{title}", title).replace("{subtitle}", subtitle)
    assert "<body>" in s
    s = s.replace("<body>", "<body>\n" + block, 1)
    open(path, "w", encoding="utf-8", newline="").write(s)
    print("splash in", path, flush=True)
