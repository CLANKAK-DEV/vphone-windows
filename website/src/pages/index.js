import React from 'react';
import Layout from '@theme/Layout';
import Link from '@docusaurus/Link';
import useBaseUrl from '@docusaurus/useBaseUrl';
import {translate} from '@docusaurus/Translate';
import {messages} from '../data/home';
import styles from './index.module.css';

const t = (key) => translate({id: `home.${key}`, message: messages[key]});
function Shot({name, label, hero = false}) {
  return <figure className={hero ? styles.heroShot : styles.shot}>
    <img src={useBaseUrl(`/img/window-${name}.png`)} alt={`${t(label)} — ${t('screenshot')}`} loading={hero ? 'eager' : 'lazy'} />
    {!hero && <figcaption>{t(label)}</figcaption>}
  </figure>;
}
export default function Home() {
  return <Layout title="vphone-windows" description={t('description')}>
    <header className={styles.hero}>
      <div className={`container ${styles.heroInner}`}>
        <div>
          <h1>vphone-windows</h1>
          <p className={styles.lead}>{t('description')}</p>
          <p>{t('intro')}</p>
          <div className={styles.buttons}>
            <Link className="button button--primary button--lg" href="https://github.com/atomsprout/vphone-windows/releases/latest">{t('download')}</Link>
            <Link className="button button--secondary button--lg" to="/docs/guide/install">{t('start')}</Link>
          </div>
        </div>
        <Shot name="home" label="home" hero />
      </div>
    </header>
    <main className={`container ${styles.main}`}>
      <section className={styles.shots} aria-label={t('screenshot')}>
        {['home', 'settings', 'safari', 'weather'].map(name => <Shot key={name} name={name} label={name} />)}
      </section>
      <div className={styles.columns}>
        <section className={styles.panel}>
          <h2>{t('worksTitle')}</h2>
          <ul>{[1,2,3,4].map(n => <li key={n}>{t(`works${n}`)}</li>)}</ul>
          <Link to="/docs/compatibility">{t('compatibility')}</Link>
        </section>
        <section className={styles.panel}>
          <h2>{t('limitsTitle')}</h2>
          <ul>{[1,2,3,4].map(n => <li key={n}>{t(`limits${n}`)}</li>)}</ul>
          <Link to="/docs/ROADMAP">{t('roadmap')}</Link>
        </section>
      </div>
      <section className={styles.panel}>
        <h2>{t('measured')}</h2>
        <dl className={styles.figures}>
          {['launch','scroll','idle'].map(key => <div key={key}><dt>{t(key)}</dt><dd>{t(`${key}Value`)}</dd></div>)}
        </dl>
        <p>{t('method')}</p>
        <Link to="/docs/benchmarks">{t('benchmarks')}</Link>
      </section>
      <section className={styles.panel}>
        <h2>{t('stepsTitle')}</h2>
        <ol className={styles.steps}>{[1,2,3,4,5].map(n => <li key={n}>{t(`step${n}`)}</li>)}</ol>
        <div className={styles.buttons}>
          <Link to="/docs/guide/install">{t('install')}</Link>
          <Link to="/docs/guide/phone-folder">{t('phoneFolder')}</Link>
        </div>
      </section>
      <p className={styles.notice}>{t('notice')}</p>
    </main>
  </Layout>;
}
