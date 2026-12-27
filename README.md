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
