# Reply to App Review: Guideline 2.1, Information Needed

Paste the "Reply" part into App Store Connect (Resolution Center), and the "Notes" part into
App Information > App Review Information > Notes. Put the two demo accounts in the Sign-in fields / Notes.
(Passwords are NOT stored in this file: copy them from the chat.)

## Reply (Resolution Center)

Hello App Review team,

Thank you for the review. Here is the information requested.

**1. Screen recording**
A screen recording captured on a physical iPhone (latest iOS) is attached. It starts from launching the app and shows:
account registration, sign in, browsing places, a place page, booking a table, writing a review with a rating,
claiming an offer code, the points and levels page, switching the language (Arabic/English) and appearance in Settings,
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
Everything browsable (home, search, map, place pages, menus, reviews, the assistant) works without an account.
Booking, reviewing, saving places, claiming offers and points require an account. Two ready demo accounts are provided:
- Customer: see Sign-in information (email + password). It has 300 points, so booking a table (needs 250 points) works.
- Venue owner: see Sign-in information. It is linked to the demo venue "Rooftop Zayouna" and opens the venue dashboard
  (Account > Venue dashboard): confirm bookings, create offers, reply to reviews, scan a customer's offer code.
Offer codes: as the customer, open an offer on the home screen or a place page and tap "Get the code" to see a QR and
a 6-character code; as the venue owner, tap "Scan code" on the dashboard and scan the QR (or type the code).

**4. External services used**
- Supabase (hosted database, authentication, file storage) for accounts, places, reviews, bookings and uploaded photos/videos.
- Sign in with Apple for authentication (alongside email and password).
- Anthropic (Claude API), through our Supabase server function, only to answer questions typed into the in-app assistant
  ("Ask"). Only signed-in users can use it; the text of the question is sent, together with our own list of venues.
- OpenStreetMap map tiles for the map.
- Device features: location (only when the user taps "My location"), camera and photo library (review media, QR scanning for venue staff).
No payment processors, no advertising or tracking SDKs.

**5. Regional differences**
The app functions identically in all regions. Its content (venues) is about Baghdad, Iraq; prices are shown in Iraqi dinar.
The interface is available in Arabic and English.

**6. Regulated industry / protected material**
The app is not in a regulated industry and contains no protected third-party material. Venue names, addresses and coordinates come
from public sources (OpenStreetMap) and from the venues themselves.

**7. In-App Purchase**
None. The app has no in-app purchases and no paid features.

**User-generated content safety**
Reviews are written by signed-in users and appear under the user's name. [FILL IN AFTER THE NEXT BUILD: reporting and blocking
features, see below.] Users can delete their account and all their content in Account > Settings > Delete account.

## Notes (App Review Information > Notes)

Purpose: city guide for restaurants/cafes/entertainment venues in Baghdad, with reviews, free table booking, venue offers and a points system.
Demo accounts (also in Sign-in fields): customer (300 points) and venue owner (linked to "Rooftop Zayouna").
Main flows: browse without account; sign in to book, review, save places, claim offers; venue owner dashboard under Account.
Account deletion: Account > Settings > Delete account.
External services: Supabase (backend), Sign in with Apple, Anthropic Claude API (assistant only), OpenStreetMap tiles.
No in-app purchases. Same functionality in all regions. Languages: Arabic and English.
