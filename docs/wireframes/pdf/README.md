# Client PDF of the wireframes

1. `node shoot.js`: screenshots every screen (and each athlete-record tab) into `shots/`.
2. Trim the empty space below the web screenshots into `trim/` (see the build session; any image tool works).
3. `python3 build.py`: builds `wireframes.html` (A4 landscape, Portuguese captions, club logos from `assets/`).
4. Print it to PDF with Playwright: `page.pdf({ width: '297mm', height: '210mm', printBackground: true })`.

Paths in the scripts point at a scratch folder; adjust `OUT`/`D` before re-running. The logos are not in git:
crop them from the club's material.
