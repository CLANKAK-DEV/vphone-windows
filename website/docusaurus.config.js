import {themes as prismThemes} from 'prism-react-renderer';

const repo = 'https://github.com/atomsprout/vphone-windows';
const config = {
  title: 'vphone-windows',
  tagline: 'A full virtual iPhone in a window, on an ordinary x86-64 Windows PC.',
  favicon: 'img/icon.png',
  url: 'https://atomsprout.com',
  baseUrl: '/vphone-windows/',
  organizationName: 'atomsprout',
  projectName: 'vphone-windows',
  trailingSlash: false,
  onBrokenLinks: 'throw',
  markdown: {hooks: {onBrokenMarkdownLinks: 'throw'}},
  i18n: {defaultLocale: 'en', locales: ['en']},
  markdown: {mermaid: true},
  themes: ['@docusaurus/theme-mermaid'],
  presets: [['classic', {
    docs: {
      path: '../docs', sidebarPath: './sidebars.js',
      exclude: ['**/research/**', '**/research-full-ios-emulation.md', '**/research-ipa-compat-layers.md', '**/research-legal-and-drm.md', '**/research-recent-projects.md', '**/research-routes-and-plan.md', '**/research-windows-building-blocks.md', '**/experiment-log.md'],
      // The content directory is outside website/, so construct repository paths directly.
      editUrl: ({docPath}) => repo + '/edit/main/docs/' + docPath,
    },
    blog: {
      showReadingTime: true,
      editUrl: repo + '/edit/main/website/',
      feedOptions: {type: ['rss', 'atom'], xslt: true},
      onInlineTags: 'throw', onInlineAuthors: 'throw', onUntruncatedBlogPosts: 'throw',
    },
    theme: {customCss: './src/css/custom.css'},
  }]],
  themeConfig: {
    image: 'img/window-home.png',
    colorMode: {respectPrefersColorScheme: true},
    navbar: {
      title: 'vphone-windows', logo: {alt: 'vphone-windows', src: 'img/icon.png'},
      items: [
        {type: 'docSidebar', sidebarId: 'docsSidebar', label: 'Docs', position: 'left'},
        {to: '/blog', label: 'Blog', position: 'left'},
        {href: repo + '/releases/latest', label: 'Download', position: 'left'},
        {href: repo, label: 'GitHub', position: 'right'},
      ],
    },
    footer: {
      style: 'dark',
      links: [
        {title: 'Docs', items: [
          {label: 'Getting started', to: '/docs/guide/overview'},
          {label: 'Compatibility', to: '/docs/compatibility'},
          {label: 'Build from source', to: '/docs/build'},
        ]},
        {title: 'Community', items: [
          {label: 'X @everettjf', href: 'https://x.com/everettjf'},
          {label: 'Discord', href: 'https://discord.gg/eGzEaP6TzR'},
          {label: 'Telegram', href: 'https://t.me/atomsprout'},
          {label: 'Issues', href: repo + '/issues'},
        ]},
        {title: 'More', items: [
          {label: 'Blog', to: '/blog'}, {label: 'Download', href: repo + '/releases/latest'},
          {label: 'GitHub', href: repo},
        ]},
      ],
      copyright: 'vphone-windows · An AtomSprout project. Built with Docusaurus.',
    },
    prism: {theme: prismThemes.github, darkTheme: prismThemes.dracula},
  },
};
export default config;
