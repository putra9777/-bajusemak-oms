# BAJUSEMAK OMS

A responsive order-management web app for BAJUSEMAK: 1 admin + 2 staff, shared Supabase data, live order/activity updates, WhatsApp paste helper, and cream/brown styling.

## Status

This is an application project prepared for deployment. It is **not yet online**. Before production, apply `supabase/security_patch.sql` to the existing Supabase project and test using dummy orders.

## Database setup

If setting up a fresh Supabase project:
1. Run `supabase/schema.sql` in Supabase SQL Editor.
2. Run `supabase/security_patch.sql` (for a fresh project too).
3. Create the first user under **Authentication → Users**.
4. In SQL Editor, promote that user to admin (replace the UUID):

```sql
update public.profiles set full_name = 'Admin Bajusemak', role = 'admin'
where id = 'ADMIN-USER-UUID';
```

For the existing Supabase project already created during setup, **do not rerun the original schema**. The app expects columns `order_number`, `customer_name`, `address`, `product`, `quantity`, `total_amount`, `payment_status`, `order_status`, and `tracking_number`. Run only `supabase/security_patch.sql` in SQL Editor. This patch preserves existing data, tightens function permissions, and enables realtime publication if needed.

After the migration, new users created in Supabase Auth automatically receive a `staff` profile. To create staff accounts: Authentication → Users → Add user. The first admin profile should remain `role='admin'`.

## Environment variables

Copy `.env.example` to `.env` and set:

```env
VITE_SUPABASE_URL=https://YOUR_PROJECT.supabase.co
VITE_SUPABASE_PUBLISHABLE_KEY=YOUR_SUPABASE_PUBLISHABLE_KEY
```

Use only the Supabase publishable key (or legacy anon key) in the browser. The app supports either `VITE_SUPABASE_PUBLISHABLE_KEY` or `VITE_SUPABASE_ANON_KEY`. Never put a `service_role` or secret key in frontend code or GitHub.

## Run locally

Requires Node.js 20+.

```bash
npm install
npm run dev
```

Then open the local URL printed by Vite.

## Deploy

1. Push the project to a GitHub repository.
2. Import the repository into Vercel.
3. Add `VITE_SUPABASE_URL` and `VITE_SUPABASE_PUBLISHABLE_KEY` in Vercel Environment Variables.
4. Deploy. Vercel provides a `*.vercel.app` URL.

## Included

- Email/password login
- Orders dashboard, search and status filters
- Add order and WhatsApp text helper
- Status changes through a database function
- Admin-only order edit and delete
- Activity Log with actor and timestamp
- Realtime order and Activity Log refresh
- Responsive layout for phone and desktop

## Before real customer data

Test admin/staff permissions, create/update/status-change flows, realtime updates, and backup/restore with dummy records. Staff can add orders and change statuses; only admins can edit or delete complete order records. Status values stored in the database are `new`, `processing`, `shipped`, `completed`, and `cancelled`; the app displays Malay labels.

## Security patch for an existing Supabase project
If you already ran the original SQL in Supabase, run `supabase/security_patch.sql` once in the Supabase SQL Editor. It tightens execution permissions for the status-change function and reasserts admin-only direct edits/deletes. Do not use a Supabase `service_role` key in the browser.
