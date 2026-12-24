# Black Okanagan Connect

A community-first digital home for Black people across the Okanagan. Built with React, TypeScript, Vite, and a Supabase backend configuration. The original project brief is included as `product-brief.txt` (the original PDF remains in the project archive).

## Get started

Requirements: Node.js 20+ and npm.

```sh
npm ci
npm run dev
```

Open the URL printed in the terminal. With no Supabase credentials, the site runs in **demo mode**: fictional sample content is explicitly identified, and interactions are saved only in your browser. No email is sent in this mode. To make a production bundle, run `npm run build`.

## Connect a real backend

1. Create a Supabase project, open its SQL editor, and run `schema.sql` on a fresh project.
2. Copy `.env.example` to `.env.local`; fill in the project URL and public anon/publishable key. Never put a service-role key in a browser app or the repo.
3. Enable email confirmation in Supabase Auth; configure a real SMTP sender, verification and recovery templates, site URL and permitted redirect URLs. Enable and configure Google OAuth if desired.
4. Restart the development server. Create and confirm a real account, then complete the profile.
5. To grant the first administrator, insert that confirmed account's auth UUID into `public.admin_users` using the Supabase dashboard (not from the app).
6. Test permissions and all member workflows using at least two independent accounts before making the service public.

## Deployment

The production build is in `dist/`. It can be deployed with Vercel or Netlify (build command: `npm run build`, output: `dist`); set the public Supabase environment variables in the host settings and configure redirect URLs in Supabase. The navigation uses hash routes. For GitHub Pages, build using `npx vite build --base=./` and publish the output via a Pages deployment workflow. GitHub Pages serves the frontend only; Supabase provides authentication and the database. This repository does not automatically deploy anything.

## What is included

Responsive home, discovery, feed, member profiles, content creation and browsing, events, food and business directories, jobs, workshops, groups, resources, organizations, newcomer guide, calendar, saved items, messaging, notifications, moderation, and an administrator area. The SQL setup includes row-level security and storage upload rules. The design uses original illustrative imagery and fictional data rather than claiming that sample people, businesses or events are real.

## Current status

This is an initial implementation based on the supplied brief, not a certified or complete production release of all 71 sections. Supabase has not been provisioned or end-to-end tested. Private-group approval and member-only group content, ownership/verification requests, full events and review workflows, accessibility audits, abuse prevention/rate limits, transactional email deliverability, storage cleanup, account deletion/export, privacy and terms review, pagination/full-text search and production security testing remain necessary. Do not populate the public site with personal or sensitive information until the relevant protections are reviewed. Public media must be suitable for public visibility.
