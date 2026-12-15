# Daktarbari - ডাক্তারবাড়ী

**Slogan:** Always আপনার পাশে...
**Mobile:** 01721604349 · **WhatsApp:** +8801721604349
**Address:** কুচলীপাড়া, বেড়বাড়ী, নলুয়া, সখিপুর, টাঙ্গাইল

Phase 1 MVP — Flutter app (Android first), Bengali UI, big buttons/big text for elderly users.
Professional blue-green medical theme. Real client logo used throughout.

## Services (8)
মেডিসিন সাপ্লাই (E-Pharmacy) · দাঁতের ডাক্তার · ডাক্তার অ্যাপয়েন্টমেন্ট · হোমিও ডাক্তার ·
পরীক্ষা-নিরীক্ষা · হোম সার্ভিস · এম্বুলেন্স · ফ্রী পরামর্শ

## Backend decision: Supabase (not Firebase)
- **Supabase** = Postgres + Auth + Storage + Row Level Security, generous free tier.
- SQL schema is portable: if users grow, move the same Postgres schema to an own VPS later — no rewrite.
- Firebase would lock data into NoSQL/Firestore and make the VPS move painful.
- Website/domain: **not now** (Imran will ask later). When needed, free start = Cloudflare Pages + free subdomain, custom domain later.

## Structure
```
daktarbari/
├── lib/main.dart            # Whole app UI (splash, home, medicine+cart, prescription,
│                            # appointment, service forms, ambulance, my requests, contact)
├── assets/
│   ├── logo.jpg             # Client original logo (untouched)
│   ├── logo_circle.png      # Circular crop used in splash/home/contact
│   └── icon-1024/512/192.png# App icon (white bg + circular logo)
├── supabase/schema.sql      # Phase 2 backend schema + RLS (not deployed yet)
├── .github/workflows/build.yml  # CI: builds release APK, uploads artifact
└── pubspec.yaml
```

## Current state (Phase 1)
- Medicine list = **sample data** (20 common medicines, sample prices) with search + cart + checkout form.
- Prescription screen = placeholder photo flow (tap to "pick"); real upload in Phase 2
  (`image_picker: 1.0.8` pinned + Supabase Storage bucket `prescriptions`).
- All form submissions saved **locally** in-app ("আমার অর্ডার / অনুরোধ" screen).
  `BackendService` in `main.dart` is the stub where Supabase inserts will go.
- Call / WhatsApp buttons work (url_launcher).

## Build
Local (needs Flutter SDK):
```bash
flutter create --platforms=android --org com.daktarbari --project-name daktarbari .
flutter pub get
flutter build apk --release
```
Or push to GitHub — `.github/workflows/build.yml` builds the APK and uploads it as an artifact.
The CI APK is **debug-signed** (fine for testing/installing directly; Play Store needs a release keystore).

## Next steps (Phase 2)
1. Create Supabase project (free), run `supabase/schema.sql`, create private Storage bucket `prescriptions`.
2. Add `supabase_flutter` + `image_picker: 1.0.8`, wire `BackendService` to real inserts.
3. Phone OTP login (Supabase Auth) so orders/requests sync per patient.
4. Admin panel (web) for orders, prescriptions, appointments, medicine prices.
5. Release keystore + Play Store listing.

## Data needed from client
- [ ] Real medicine list with prices + stock (replace sample data)
- [ ] Doctor list: name, department, qualification, chamber time, visit fee
- [ ] Lab test list with prices
- [ ] Delivery area + delivery charge
- [ ] Ambulance fare / coverage area
- [x] Logo (received — `assets/logo.jpg`)


## Supabase connected (2026-12-13)
- Live project: https://wixoyxfllhgbnlnghvwz.supabase.co (publishable key in app; no secret keys in repo)
- App posts orders/order_items/appointments/service_requests/prescriptions via REST; offline => local save + Bengali call-fallback note.
- Medicine list fetched live from `medicines` table, falls back to sample data when empty/offline.
- Seed sample medicines once: run `supabase/seed.sql` in Supabase SQL Editor (not run automatically).
- Guest (anon) insert RLS policies required on orders/order_items/prescriptions/appointments/service_requests.

Note (2026-12-13): Imran decided repo stays PUBLIC — no problem. Do not re-raise.
