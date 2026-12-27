# NEXORA OS

NEXORA OS is a browser-based desktop environment powered by Vite and Supabase.

## Deploy to Vercel

1. Import `Rohansweb-codexamples/NEX-OS` into Vercel.
2. Vercel should detect **Vite** automatically.
3. Use these project settings:
   - Framework preset: **Vite**
   - Root directory: **./**
   - Install command: `npm install`
   - Build command: `npm run build`
   - Output directory: `dist`
4. Deploy. Future pushes to `main` will trigger production deployments when Git is connected.

The app uses the Supabase project URL and publishable key configured in `app.js`. The Supabase client is installed as an npm dependency and bundled by Vite. Never put a Supabase secret/service-role key in browser code.

## Local development (optional)

Requires Node.js 20.19+ or 22.12+.

```bash
npm install
npm run dev
```

## Supabase

Run the complete `supabase/schema.sql` script in Supabase Dashboard → SQL Editor. Enable email/password authentication. Supabase Row Level Security and Storage policies must remain enabled and correctly configured.

## Included foundation

- Nexora account sign-up, sign-in and password reset.
- Personal or Business first-run setup.
- Responsive desktop shell, app launcher, taskbar and quick settings.
- Nexora Browser with internal `.nex` addresses and external web navigation.
- RohanOS PC virtual cloud files and private Storage uploads.
- App Store catalogue and app installation.
- Developer Studio for creating private apps and publishing public apps.
- Settings for account, appearance, taskbar and devices foundation.
- Cloud settings and notes.
- Business organisation creation and enrollment-code join RPCs.

## Important

This is a browser OS simulation, not a native operating system. It cannot directly control host hardware or access the whole device filesystem. External sites may block embedding. Business app/device approval controls, MFA enforcement, full device inventory, app sandboxing and backup/restore still need further implementation and server-side authorization before being used for sensitive company data.

## NEXORA cloud server

Supabase is the backend/server for NEXORA. Vercel serves the Vite website; it does not need a second Express server. The browser signs in with Supabase Auth and sends the user's access token with every database/storage request. Never add a Supabase service-role key to `app.js`, Vite variables exposed to the browser, or GitHub.

### Install or repair the backend

1. Open the Supabase project connected to this NEXORA deployment.
2. Open **SQL Editor** and create a new query.
3. Open [supabase/schema.sql](./supabase/schema.sql) in this repository, copy the entire file and paste it into the SQL Editor.
4. Run it. The script is designed to be re-runnable and uses additive migrations; it does not drop NEXORA user data.
5. In Supabase **Authentication → Providers**, enable Email/password. Set your email confirmation preference deliberately.
6. In **Storage**, confirm the private `nexora-files` bucket exists. The SQL script creates it and adds per-user access policies.

### Server-side app workflows

The SQL schema exposes authenticated database RPCs:
- `nexora_save_app`: validates and saves a private or public app under the signed-in owner.
- `nexora_install_app`: installs a published app for the signed-in user.
- `nexora_uninstall_app`: removes an installation.
- `nexora_touch_device`: updates the last-seen time for the signed-in user's registered computer.
- `nexora_finish_setup`: creates the profile, computer registration and PIN hash in one transaction.
- `nexora_admin_authorize_device`: checks organisation administrator membership before enrolling a business computer.

The App Store, Developer Studio and Devices screen call these server/database workflows. Row Level Security remains enabled; these functions do not use a service-role credential.

### What is and is not a server app

This is a browser-based OS with a Supabase cloud backend, not a native Windows replacement. User-created apps are stored as HTML and run in a restricted iframe. The browser cannot run arbitrary Node.js server code for each published app. Features requiring server-side execution (for example, private API credentials, scheduled jobs, or a custom backend for an individual app) need a separately deployed, authenticated API and explicit configuration.
