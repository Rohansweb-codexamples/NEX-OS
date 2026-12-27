# NEXORA OS

NEXORA OS is an online, browser-based desktop environment. It is not the separate Python RohanOS project. It runs as a static website and uses Supabase for authentication, profiles, settings, cloud files, app publishing and organisation membership.

## Deploy

1. Publish this repository with GitHub Pages, or connect it to Vercel as a static site.
2. In Supabase Dashboard → SQL Editor, run the complete `supabase/schema.sql` script.
3. Ensure Supabase Authentication email/password sign-in is enabled.
4. Open the deployed website and create a NEXORA account.

No Python, Node installation or local server is required for the deployed website.

## Supabase

The project URL and publishable key are configured in `app.js`. A Supabase publishable key is intended for browser use; security depends on Authentication, Row Level Security and Storage policies. Never put a Supabase secret/service-role key in browser code.

## Included in this foundation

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

This is a browser OS simulation, not a native OS. It cannot directly control host hardware or access the whole device filesystem. Browser security restrictions also apply to external sites loaded in embedded frames. Business app/device approval controls, MFA enforcement, full device inventory, app sandboxing and backup/restore are planned for subsequent iterations and should be implemented with server-side authorization before being used for sensitive company data.
