---
title: Build the website
---

The site at [atomsprout.com/vphone-windows](https://atomsprout.com/vphone-windows/) is built with
[Docusaurus](https://docusaurus.io/) 3 from two places in the repository:

| Path | What it holds |
| --- | --- |
| `docs/` | Every documentation page, as Markdown. GitHub shows the same files. |
| `website/` | The Docusaurus project: configuration, home page, blog posts, images. |

The site is English only.

You need Node.js and Git. MSYS2, WSL and the emulator are not needed.

## Requirements

- [Node.js](https://nodejs.org/) 20 or later. The published site is built with Node.js 22; the
  local check for this page used Node.js 26.
- Git.
- About 450 MB of disk for `website/node_modules`.

## Build it locally

```powershell
git clone https://github.com/atomsprout/vphone-windows.git
```

```powershell
cd vphone-windows\website
```

```powershell
npm ci
```

```powershell
npm run build
```

The submodules under `external/` are not needed for the site, so there is no
`git submodule update` step. `npm ci` installs the exact versions in `package-lock.json`.
`npm run build` writes the finished site to `website/build` and stops with an error if a page
links to a page that does not exist.

To look at the result:

```powershell
npm run serve
```

Open `http://localhost:3000/vphone-windows/`. The `/vphone-windows/` part is required: the site
is built to live under that path.

## Edit with live reload

```powershell
npm run start
```

This opens a browser and reloads when you save a file under `docs/` or `website/`. It does not
check links; run `npm run build` before you push.

## Where things are

| To change | Edit |
| --- | --- |
| A documentation page | The Markdown file in `docs/` |
| The left-hand menu of the docs | `website/sidebars.js` (a new page must be added here) |
| The home page text | `website/src/data/home.js` |
| The home page layout | `website/src/pages/index.js` and `index.module.css` |
| The video on the home page | `video.id` in `website/src/data/home.js` (the YouTube id) |
| Top bar, footer, site address | `website/docusaurus.config.js` |
| Colours and fonts | `website/src/css/custom.css` |
| A blog post | A Markdown file in `website/blog/`, named `YYYY-MM-DD-title.md` |
| Images used by the site | `website/static/img/` |

Images shown in the GitHub README are in `docs/images/`; the site keeps its own copies in
`website/static/img/`. If you replace a picture, replace both.

### Add a documentation page

1. Create `docs/my-page.md` starting with:

   ```markdown
   ---
   title: My page
   ---
   ```

2. Add `'my-page'` to the right group in `website/sidebars.js`.
3. Add the page to `docs/README.md` too.
4. Link to other pages with relative paths, such as `[Install](guide/install.md)`.
5. Run `npm run build` to check the links.

### Add a blog post

Create `website/blog/2027-01-15-my-post.md`:

```markdown
---
title: My post
authors: [vphone-windows]
tags: [releases]
---

First paragraph, shown in the list of posts.

<!-- truncate -->

The rest of the post.
```

Tags must exist in `website/blog/tags.yml` and authors in `website/blog/authors.yml`.

## How it is published

`.github/workflows/site.yml` runs on GitHub Actions:

- A push to `main` that changes `docs/`, `website/` or the workflow builds the site and
  publishes it to GitHub Pages. It takes about two minutes.
- A pull request that changes those paths is built but not published, so a broken link fails
  the pull request.

The repository's **Settings > Pages > Source** must be **GitHub Actions**.

### Publishing a fork under your own address

1. In `website/docusaurus.config.js`, set `url` to your site's address (for example
   `https://yourname.github.io`) and `baseUrl` to the path (`/vphone-windows/` for a project
   site).
2. In your fork, set **Settings > Pages > Source** to **GitHub Actions**.
3. Push to `main`. The workflow publishes it.

## If it fails

**`npm ci` fails with a version error.** Check `node -v`; it must be 20 or later.

**`Docusaurus found broken links`.** The message lists the page and the link. Fix the link, or
add the missing page to `docs/` and `website/sidebars.js`.

**The page opens without styles, or shows "Page Not Found".** You opened `localhost:3000/`
instead of `localhost:3000/vphone-windows/`.

**Changes do not show.** Stop the server, then run:

```powershell
npm run clear
```

and start again.

**The workflow's deploy job fails with a Pages error.** The Pages source is still set to a
branch; change it to GitHub Actions and run the workflow again from the Actions tab.
