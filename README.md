# My Messenger deployment

The static app is hosted by GitHub Pages. Shared account authentication and account profiles use a Supabase-hosted PostgreSQL database; the schema migrations live in `supabase/migrations` and are applied by the GitHub Actions workflow.

GitHub is not a database host. The workflow deploys the database schema to your Supabase project and publishes the app to GitHub Pages. Chat messages, friend lists, posts, and other app content still use this browser's local storage and do not sync between devices.

## One-time setup

1. Create a Supabase project and configure email/password authentication. Keep email confirmations enabled. Set the Supabase Auth site URL and redirect URL to your GitHub Pages URL.
2. In the GitHub repository, add these Actions secrets:
   - `SUPABASE_ACCESS_TOKEN`: Supabase personal access token used by the migration workflow.
   - `SUPABASE_DB_PASSWORD`: the database password for the project.
   - `SUPABASE_PROJECT_ID`: the project reference, not the project name.
   - `SUPABASE_URL`: the project's API URL.
   - `SUPABASE_ANON_KEY`: the project's publishable/anon key. This key is public in a browser app; never use a service-role or secret key here.
3. Push the repository to the `main` branch and enable GitHub Pages using **GitHub Actions** as the build source. The workflow applies pending migrations, generates the public client config from Actions secrets, and deploys the site.
4. In Supabase SQL Editor, after creating the account intended to administer signups, promote that exact account. Replace the email before running:

   ```sql
   update public.profiles
   set role = 'admin', status = 'approved'
   where email = lower('admin@example.com');
   ```

   Only promote an account you control. Admin access is checked by the database; it is not granted by a username in browser code.

## Signup and login

Create an account with a unique username, email, password, display name, and mobile number in international E.164 format (for example `+14155552671`). Supabase sends the email confirmation, and new accounts remain pending until an administrator approves them in **Admin dashboard → Approvals**. Login uses the confirmed email and password.

Password reset uses Supabase's email recovery. Configure the recovery redirect URL in Supabase Auth if you enable custom recovery pages.

## Local preview

`supabase-config.js` is intentionally empty in source control. For a local hosted preview, enter the Supabase URL and publishable/anon key in that file, then serve the directory over HTTP. Do not put database passwords, access tokens, or service-role keys in browser files.

Existing browser-only accounts are not automatically migrated: Supabase cannot safely import their original passwords. Users need to sign up again; promote the intended administrator in Supabase SQL Editor as described above.
