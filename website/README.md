# Project site

Docusaurus reads the English documentation from `../docs`. Chinese Getting started pages are in `i18n/zh-CN/docusaurus-plugin-content-docs/current/guide`. Other documentation and blog posts fall back to English.

Run `npm run start` for local development or `npm run build` to validate both locales. The production URL is https://atomsprout.com/vphone-windows/. GitHub Pages must use **GitHub Actions** as its publishing source; `.github/workflows/site.yml` builds and deploys pushes to main, and builds pull requests without deploying.

Keep README images in `../docs/images`; site copies live in `static/img`. Update both copies if an image changes.
