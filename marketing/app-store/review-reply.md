# App Review 2.1 — submission checklist

Use the same seven answers in the App Review reply and in App Review Information > Notes.
Replace every bracketed field after testing the submitted build on physical devices.
Provide passwords only in App Store Connect. Never commit them.
Check media rights, region availability, login options and enabled integrations before submitting.
Use a separate disposable account to demonstrate deletion. Keep both reviewer accounts active.
Use a second account’s genuine review for the report and block flow. Unblock after filming.

## Reply and Notes

Hello App Review team,

Thank you for the review. Here is the information requested.

**1. Screen recording**
Physical iPhone recording [link], [device], [latest iOS version], [submitted version and build]. It starts from launching the app and shows:
account registration, sign in, browsing places, a place page, booking a table, writing a review with a rating,
reporting a review, blocking and unblocking its author, claiming an offer code, the points and levels page, switching the language (Arabic/English) and appearance in Settings,
and account deletion (Account > Settings > Delete account). It also shows the venue-owner side (venue dashboard,
confirming a booking, scanning an offer code) using the demo venue account.
There is no paid content and there are no in-app purchases.

**2. Purpose and audience**
The app is a city guide for Baghdad, Iraq. It helps people decide where to go out (restaurants, cafes, entertainment venues):
they browse and search places, see opening hours, menus with prices, photos and reviews, open directions, ask the
built-in assistant in plain language, book a table (free), claim venue offers, and write reviews. Users earn points
for reviews and verified visits, which unlock levels. Target audience: adults and young adults in Baghdad who go out
with family and friends, and the owners/staff of those venues, who manage their page, bookings and offers.
Problem solved: there is no reliable, up-to-date, review-based guide to venues in Baghdad (are they open now, what do they
cost, are they good).

**3. How to access the main features**
Everything browsable (home, search, map, place pages, menus, reviews) works without an account.
Booking, reviewing, saving places, claiming offers and points require an account. Two ready demo accounts are provided:
- Customer: [login in Sign-in Information]. It has 300 points (table booking needs 250).
  Table booking switches on per venue once that venue's owner has joined the app; until then the place page shows
  "Call venue" (or Directions) instead of "Book a table". The sample venue used by the owner account is a demo listing,
  so it does not take bookings.
- Venue owner: [email and password in private Notes]. It is linked to the demo venue "Rooftop Zayouna" and opens the venue dashboard
  (Account > Venue dashboard): confirm bookings, create offers, reply to reviews, scan a customer's offer code.
Offer codes: as the customer, open an offer on the home screen or a place page and tap "Get the code" to see a QR and
a 6-character code; as the venue owner, tap "Scan code" on the dashboard and scan the QR (or type the code).

**4. External services used**
- Supabase (hosted database, authentication, file storage) for accounts, places, reviews, bookings and uploaded photos/videos.
- Email/password authentication and recovery via Supabase Auth.
- Anthropic (Claude API), through our Supabase server function, only to answer questions typed into the in-app assistant
  ("Ask"). Signed-in users can consent per request or search on device. If they consent, the text of the question is sent, together with our own list of venues.
- OpenStreetMap map tiles for the map.
- Device features: location (only when the user taps "My location"), camera and photo library (review media, QR scanning for venue staff).
No payment processors, no advertising or tracking SDKs.

**5. Regional differences**
The app functions identically in all regions. Its content (venues) is about Baghdad, Iraq; prices are shown in Iraqi dinar.
The interface is available in Arabic and English.

**6. Regulated industry / protected material**
Outly is a venue discovery guide. Map tiles use OpenStreetMap with attribution. [Describe sources and authorization for all venue photos, logos and menus. Attach relevant licenses or permissions.]

**7. In-App Purchase**
None. The app has no in-app purchases and no paid features.

**User-generated content safety**
Reviews are written by signed-in users and appear under the user's name. Open a venue > Reviews and tap (…) next to another user’s review or venue reply. Choose Report, pick a reason, optionally enter details and submit. Use the same menu to block the author and hide their reviews and replies. Manage blocks under Account > Settings > Blocked users. Text filters check for abusive language and repeated links. Administrators review reported content, including attached media, and can remove content and restrict posting. Support: https://outly-support-iraq.gabledblossom33.chatgpt.site/ Users can delete their account and all their content in Account > Settings > Delete account.
