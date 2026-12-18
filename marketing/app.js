/*
 * TrueReport marketing site behaviour (M7-05). No framework, no build step.
 *
 * Progressive enhancement: every page is complete without this file. It
 * points the sign-up CTAs at the configured workshop-app URL and upgrades
 * the pricing page from its fallback message to live plan cards fetched from
 * GET /api/v1/public/plans (the same endpoint the Spring Boot server exposes).
 */
(() => {
  'use strict';

  const config = window.TRUEREPORT_CONFIG || {};
  // M3-01 seed convention: Enterprise stores "unlimited" branches as 999.
  const UNLIMITED_BRANCHES = 999;

  function text(value, fallback) {
    return typeof value === 'string' && value.trim() !== '' ? value.trim() : fallback;
  }

  function wireSignupLinks() {
    const url = text(config.signupUrl, '');
    if (url === '') return;
    for (const link of document.querySelectorAll('[data-signup]')) {
      link.href = url;
    }
  }

  function plansEndpoint() {
    const base = String(config.apiBaseUrl || '').replace(/\/+$/, '');
    return `${base}/api/v1/public/plans`;
  }

  function limitLines(plan) {
    const limits = plan && plan.limits ? plan.limits : {};
    const lines = [];
    if (Number.isFinite(limits.seats)) {
      lines.push(`Up to ${limits.seats} team members`);
    }
    if (Number.isFinite(limits.branches)) {
      lines.push(
        limits.branches >= UNLIMITED_BRANCHES
          ? 'Unlimited branches'
          : `${limits.branches} branch${limits.branches === 1 ? '' : 'es'}`,
      );
    }
    if (Number.isFinite(limits.jobsMonthly)) {
      lines.push(`${limits.jobsMonthly} inspections / month`);
    }
    if (Number.isFinite(limits.storageGb)) {
      lines.push(`${limits.storageGb} GB storage`);
    }
    if (Number.isFinite(limits.deliveriesMonthly)) {
      lines.push(`${limits.deliveriesMonthly} report deliveries / month`);
    }
    return lines;
  }

  function planCard(template, plan) {
    const card = template.content.firstElementChild.cloneNode(true);
    card.querySelector('[data-plan-name]').textContent =
      text(plan.name, text(plan.code, 'Plan'));

    const price = text(plan.priceAed, '');
    card.querySelector('[data-plan-currency]').textContent =
      price === '' ? '' : text(plan.currency, 'AED');
    card.querySelector('[data-plan-price]').textContent = price === '' ? 'Contact us' : price;
    const vat = text(plan.vatPercent, '');
    card.querySelector('[data-plan-vat]').textContent =
      price === '' || vat === '' ? '' : `+ ${vat}% VAT`;

    const list = card.querySelector('[data-plan-limits]');
    for (const line of limitLines(plan)) {
      const item = document.createElement('li');
      item.textContent = line;
      list.append(item);
    }

    const cta = card.querySelector('[data-signup]');
    const signupUrl = text(config.signupUrl, '');
    if (cta && signupUrl !== '') {
      cta.href = signupUrl;
    }
    return card;
  }

  async function loadPlans() {
    const grid = document.querySelector('[data-plans]');
    const fallback = document.querySelector('[data-plans-fallback]');
    const template = document.getElementById('plan-template');
    if (!grid || !fallback || !template) return;

    grid.setAttribute('aria-busy', 'true');
    try {
      const controller = new AbortController();
      const timer = setTimeout(() => controller.abort(), 8000);
      let response;
      try {
        response = await fetch(plansEndpoint(), {
          headers: { Accept: 'application/json' },
          signal: controller.signal,
        });
      } finally {
        clearTimeout(timer);
      }
      if (!response.ok) {
        throw new Error(`plans request failed: ${response.status}`);
      }
      const plans = await response.json();
      if (!Array.isArray(plans) || plans.length === 0) {
        throw new Error('plans response is empty');
      }
      grid.replaceChildren(...plans.map((plan) => planCard(template, plan)));
      fallback.hidden = true;
      grid.hidden = false;
    } catch {
      // Fail soft: offline or a broken API keeps the fallback copy (with the
      // contact link) visible and the rest of the page untouched.
      grid.replaceChildren();
      grid.hidden = true;
      fallback.hidden = false;
    } finally {
      grid.removeAttribute('aria-busy');
    }
  }

  function init() {
    wireSignupLinks();
    const retry = document.querySelector('[data-plans-retry]');
    if (retry) {
      retry.addEventListener('click', loadPlans);
    }
    loadPlans();
  }

  if (document.readyState === 'loading') {
    document.addEventListener('DOMContentLoaded', init, { once: true });
  } else {
    init();
  }
})();
