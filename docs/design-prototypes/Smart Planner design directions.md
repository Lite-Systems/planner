# Smart Planner design directions

**Primary doc:** open [index.html](./index.html) in a browser.

Interactive **prototype** (not production): three Today layouts—**Focus**, **Day line**, and **Workbench**—with shared sample data, EN/AR, light/dark, and phone/desktop frames. The full design review, decision record (production ships **Direction B**), implementation status tables, and Flutter mapping live in that HTML file.

## Run locally

From this folder:

```bash
python3 -m http.server 8765
```

Then open `http://localhost:8765/`. You can also double-click `index.html`; HTTP is recommended so web fonts load reliably.